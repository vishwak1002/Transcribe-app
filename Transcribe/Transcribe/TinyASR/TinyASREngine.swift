//
//  TinyASREngine.swift
//  Transcribe
//
//  Swift wrapper around Telegram TinyASR's C API (tinyasr.h), using the
//  whole-file ("file") recognition pass — the accurate pass for finished
//  push-to-talk recordings. Audio must be mono 16 kHz float in [-1, 1];
//  AudioFileLoader produces that from the recorder's WAV file.
//
//  The C objects are not thread-safe per object, so every call is
//  serialized with a lock. Calls block; callers run them off the main actor.
//

import Foundation
import os

private let engineLog = Logger(subsystem: "com.vishwa.Transcribe", category: "tinyasr")

enum TinyASRError: LocalizedError {
    case loadFailed(String)
    case recognitionFailed(String)

    var errorDescription: String? {
        switch self {
        case .loadFailed(let message): return "TinyASR model load failed: \(message)"
        case .recognitionFailed(let message): return "TinyASR recognition failed: \(message)"
        }
    }
}

struct TinyASRWord: Decodable {
    let text: String
    let start: Double?
    let end: Double?
    /// true means: append directly with no intervening space
    /// (tinypar inserts "\n"/"\n\n" words this way).
    let join: Bool?
}

nonisolated final class TinyASREngine: @unchecked Sendable {
    private var models: OpaquePointer?
    private var loadedModelPath: String?
    private let lock = NSLock()

    deinit {
        if let models { tinyasr_free(models) }
    }

    /// Loads (or reloads, if the pack changed) the model files.
    func load(model: URL, vad: URL, para: URL?) throws {
        lock.lock()
        defer { lock.unlock() }

        if models != nil, loadedModelPath == model.path { return }

        if let models {
            tinyasr_free(models)
            self.models = nil
            loadedModelPath = nil
        }

        var err = [CChar](repeating: 0, count: 512)
        guard let loaded = tinyasr_load_file(model.path, vad.path, &err, err.count) else {
            throw TinyASRError.loadFailed(String(cString: err))
        }
        models = loaded
        loadedModelPath = model.path

        if let para, tinyasr_set_para_file(loaded, para.path, &err, err.count) == 0 {
            // Paragraph formatting is optional, but a failure here used to
            // vanish silently — log it so missing punctuation is diagnosable.
            engineLog.error("tinypar load failed, continuing without it: \(String(cString: err), privacy: .public)")
        }
        tinyasr_set_threads(loaded, Self.performanceCoreCount)
    }

    /// Transcribes 16 kHz mono float PCM in a single language code of the
    /// loaded pack (e.g. "en" for en-ru-uk). Returns the joined text.
    func transcribe(pcm: [Float], language: String) throws -> String {
        lock.lock()
        defer { lock.unlock() }

        guard let models else { throw TinyASRError.recognitionFailed("model not loaded") }

        var err = [CChar](repeating: 0, count: 512)
        guard let file = tinyasr_file_new(models, language, 0, &err, err.count) else {
            throw TinyASRError.recognitionFailed(String(cString: err))
        }
        defer { tinyasr_file_free(file) }

        var words: [TinyASRWord] = []
        func drain() {
            while let json = tinyasr_file_next(file) {
                do {
                    let pieces = try JSONDecoder().decode(
                        [TinyASRWord].self,
                        from: Data(String(cString: json).utf8)
                    )
                    words.append(contentsOf: pieces)
                } catch {
                    engineLog.error(
                        "Dropping undecodable recognizer output: \(error.localizedDescription, privacy: .public)"
                    )
                }
            }
        }

        let chunk = 1600 // 100 ms at 16 kHz
        var offset = 0
        while offset < pcm.count {
            let count = min(chunk, pcm.count - offset)
            pcm.withUnsafeBufferPointer { buffer in
                guard let base = buffer.baseAddress else { return }
                tinyasr_file_push(file, base.advanced(by: offset), count)
            }
            drain()
            offset += count
        }
        tinyasr_file_finish(file)
        drain()

        return Self.join(words: words)
    }

    /// "Put a space between words unless a word has join: true" (INTEGRATION.md).
    static func join(words: [TinyASRWord]) -> String {
        var result = ""
        for word in words {
            if result.isEmpty {
                result = word.text
            } else if word.join == true {
                result += word.text
            } else {
                result += " " + word.text
            }
        }
        return result
    }

    /// Performance-core count for tinyasr_set_threads (upstream guidance:
    /// hw.perflevel0.physicalcpu on Apple Silicon), clamped to a sane range.
    static var performanceCoreCount: UInt32 {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        if sysctlbyname("hw.perflevel0.physicalcpu", &value, &size, nil, 0) == 0, value > 0 {
            return UInt32(min(value, 8))
        }
        return 4
    }
}
