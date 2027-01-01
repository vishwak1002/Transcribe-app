//
//  TinyASRModelStore.swift
//  Transcribe
//
//  Downloads TinyASR model packs from Hugging Face
//  (TelegramMessenger/TinyASR) into Application Support, unpacks them,
//  and caches them so recognition afterwards runs fully offline.
//
//  Follows the upstream INTEGRATION.md rules that matter here:
//  - resolve() per file from models.json (refetched at most once a day,
//    cached on disk in between), never loading a file whose `version`
//    is newer than the library's tinyasr_version();
//  - unpack to a temporary file, then rename into place.
//

import Foundation

enum TinyASRModelStoreError: LocalizedError {
    case downloadFailed(String)
    case libraryTooOld(file: String, modelVersion: Int, libraryVersion: Int)
    case gunzipFailed(String)

    var errorDescription: String? {
        switch self {
        case .downloadFailed(let detail):
            return "Model download failed: \(detail)"
        case .libraryTooOld(let file, let modelVersion, let libraryVersion):
            return "\(file) needs TinyASR library v\(modelVersion), this build has v\(libraryVersion)."
        case .gunzipFailed(let detail):
            return "Model unpack failed: \(detail)"
        }
    }
}

actor TinyASRModelStore {
    static let shared = TinyASRModelStore()

    /// ~/Library/Application Support/Transcribe/TinyASR
    let directory: URL

    private let manifestURL =
        URL(string: "https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models.json")!

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        directory = base.appendingPathComponent("Transcribe/TinyASR", isDirectory: true)
    }

    // MARK: - Public

    struct Files {
        var model: URL      // unpacked .tzf
        var vad: URL        // unpacked silero_vad.onnx
        var para: URL?      // unpacked tinypar.tpar (optional)
    }

    /// Returns the unpacked files for a pack, downloading + unpacking any
    /// that are missing. Safe to call on every launch (no-ops when cached).
    func ensureFiles(for pack: TinyASRPack) async throws -> Files {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let manifest = await resolvedManifest()
        let model = try await ensureUnpacked(
            gzURL: manifestURL(for: pack.gzFileName, manifest: manifest, fallback: pack.downloadURL),
            unpackedName: pack.fileName
        )
        let vad = try await ensureUnpacked(
            gzURL: manifestURL(for: TinyASRPacks.vadGZFileName, manifest: manifest,
                               fallback: TinyASRPacks.helperURL(gzFileName: TinyASRPacks.vadGZFileName)),
            unpackedName: TinyASRPacks.vadFileName
        )
        let para = try? await ensureUnpacked(
            gzURL: manifestURL(for: TinyASRPacks.paraGZFileName, manifest: manifest,
                               fallback: TinyASRPacks.helperURL(gzFileName: TinyASRPacks.paraGZFileName)),
            unpackedName: TinyASRPacks.paraFileName
        )
        return Files(model: model, vad: vad, para: para)
    }

    // MARK: - models.json resolution

    private struct ManifestEntry: Decodable {
        let languages: [String]
        let model: String
        let version: Int
    }

    /// Cached manifest (refetched at most once a day); nil if unavailable,
    /// in which case callers fall back to the hardcoded URLs.
    private func resolvedManifest() async -> [ManifestEntry]? {
        let cacheURL = directory.appendingPathComponent("models.json")
        if let data = try? Data(contentsOf: cacheURL),
           let modified = try? FileManager.default.attributesOfItem(atPath: cacheURL.path)[.modificationDate] as? Date,
           Date().timeIntervalSince(modified) < 24 * 60 * 60,
           let entries = try? JSONDecoder().decode([ManifestEntry].self, from: data) {
            return entries
        }
        guard let (data, response) = try? await URLSession.shared.data(from: manifestURL),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let entries = try? JSONDecoder().decode([ManifestEntry].self, from: data) else {
            // Keep serving the stale cache if the network is down.
            if let data = try? Data(contentsOf: cacheURL) {
                return try? JSONDecoder().decode([ManifestEntry].self, from: data)
            }
            return nil
        }
        try? data.write(to: cacheURL, options: .atomic)
        return entries
    }

    /// Per INTEGRATION.md: for each file use the entry with the highest
    /// `version` that is <= the library's version; newer entries are ignored
    /// entirely, and an older entry must still be used when one exists.
    private func manifestURL(for gzFileName: String, manifest: [ManifestEntry]?, fallback: URL) throws -> URL {
        guard let manifest else { return fallback }
        return try Self.resolveURL(
            for: gzFileName,
            manifest: manifest.map { ($0.model, $0.version) },
            libraryVersion: Int(tinyasr_version()),
            fallback: fallback
        )
    }

    /// Pure resolution rule, split out so it is testable without a network.
    static func resolveURL(
        for fileName: String,
        manifest: [(model: String, version: Int)],
        libraryVersion: Int,
        fallback: URL
    ) throws -> URL {
        let matches = manifest.filter { URL(string: $0.model)?.lastPathComponent == fileName }
        guard !matches.isEmpty else { return fallback }

        let usable = matches.filter { $0.version <= libraryVersion }
        guard let entry = usable.max(by: { $0.version < $1.version }) else {
            // Every known file for this name needs a newer library.
            let newest = matches.map(\.version).max() ?? 0
            throw TinyASRModelStoreError.libraryTooOld(
                file: fileName, modelVersion: newest, libraryVersion: libraryVersion
            )
        }
        return URL(string: entry.model) ?? fallback
    }

    // MARK: - Download + unpack

    private func ensureUnpacked(gzURL: URL, unpackedName: String) async throws -> URL {
        let destination = directory.appendingPathComponent(unpackedName)

        // A leftover .part from an interrupted download would otherwise be
        // renamed into place below and fail tinyasr_load forever.
        let partURL = directory.appendingPathComponent(unpackedName + ".part")
        try? FileManager.default.removeItem(at: partURL)

        if isUsable(destination) {
            return destination
        }
        // A zero-byte file left by an earlier failed run is not usable, and
        // moveItem below refuses to overwrite an existing file — so every
        // retry would fail at the same place. Drop it first.
        try? FileManager.default.removeItem(at: destination)

        let (gzData, response) = try await URLSession.shared.data(from: gzURL)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw TinyASRModelStoreError.downloadFailed(gzURL.lastPathComponent +
                " (HTTP \((response as? HTTPURLResponse)?.statusCode ?? -1))")
        }

        // Unpack to .part, then rename: an interrupted run never leaves a
        // half-written file at `destination`.
        defer { try? FileManager.default.removeItem(at: partURL) }
        let temp = directory.appendingPathComponent(unpackedName + ".tmp")
        let unpacked = try Self.gunzip(gzData)
        try unpacked.write(to: temp, options: .atomic)
        try FileManager.default.moveItem(at: temp, to: partURL)
        if isUsable(destination) {
            // Another task finished it first; keep theirs.
            return destination
        }
        try FileManager.default.moveItem(at: partURL, to: destination)
        return destination
    }

    /// Both the model and the VAD are multi-MB; anything tiny is a failed
    /// download, so treat it as missing and fetch again.
    private func isUsable(_ url: URL) -> Bool {
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? 0
        return size > 0
    }

    /// gzip decompression via zlib's inflateInit2 with the gzip window bit.
    static func gunzip(_ data: Data) throws -> Data {
        guard !data.isEmpty else { throw TinyASRModelStoreError.gunzipFailed("empty input") }
        var stream = z_stream()
        guard inflateInit2_(&stream, 16 + MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else {
            throw TinyASRModelStoreError.gunzipFailed("inflateInit2 failed")
        }
        defer { inflateEnd(&stream) }

        var output = Data()
        output.reserveCapacity(data.count * 3)
        let chunkSize = 256 * 1024

        try data.withUnsafeBytes { (inputPtr: UnsafeRawBufferPointer) in
            stream.next_in = UnsafeMutablePointer<Bytef>(mutating: inputPtr.bindMemory(to: Bytef.self).baseAddress!)
            stream.avail_in = uInt(data.count)

            var buffer = [Bytef](repeating: 0, count: chunkSize)
            var status = Z_OK
            buffer.withUnsafeMutableBufferPointer { bufferPtr in
                while status == Z_OK {
                    stream.next_out = bufferPtr.baseAddress
                    stream.avail_out = uInt(chunkSize)
                    status = inflate(&stream, Z_NO_FLUSH)
                    let produced = chunkSize - Int(stream.avail_out)
                    if produced > 0, let base = bufferPtr.baseAddress {
                        output.append(base, count: produced)
                    }
                }
            }
            guard status == Z_STREAM_END else {
                throw TinyASRModelStoreError.gunzipFailed("inflate ended with status \(status)")
            }
        }
        return output
    }
}
