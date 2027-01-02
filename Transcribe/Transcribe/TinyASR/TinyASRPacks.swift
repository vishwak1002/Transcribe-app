//
//  TinyASRPacks.swift
//  Transcribe
//
//  Telegram TinyASR language packs hosted on Hugging Face
//  (https://huggingface.co/TelegramMessenger/TinyASR).
//
//  Each pack is one INT4 Zipformer model file (~30–38 MiB gzipped) covering
//  several languages; TinyASR recognizes exactly one language code per
//  recognition, so the user picks one of the pack's languages.
//  The authoritative download list is models.json in that repo —
//  TinyASRModelStore resolves packs from it and falls back to these URLs.
//

import Foundation

struct TinyASRPack: Identifiable, Equatable {
    /// Stable id persisted in UserDefaults.
    let id: String
    /// Human-readable name shown in Settings.
    let displayName: String
    /// Quantized model file name, gzipped ("en-ru-uk.tzf.gz").
    let gzFileName: String
    /// Every language code the pack's model names (from models.json).
    /// The first entry per base language is the default variant.
    let languages: [String]

    /// Unpacked file name used on disk ("en-ru-uk.tzf").
    var fileName: String { gzFileName.hasSuffix(".gz") ? String(gzFileName.dropLast(3)) : gzFileName }

    var downloadURL: URL {
        URL(string: "https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models/\(gzFileName)")!
    }

    /// One entry per base language, default variant first.
    var selectableLanguages: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for code in languages {
            let base = code.split(separator: "-", maxSplits: 1)[0].lowercased()
            if seen.insert(base).inserted {
                result.append(code)
            }
        }
        return result
    }

    var defaultLanguage: String { selectableLanguages.first ?? languages.first ?? "en" }

    func supports(language code: String) -> Bool {
        languages.contains { $0.caseInsensitiveCompare(code) == .orderedSame }
    }
}

enum TinyASRPacks {
    static let english = TinyASRPack(
        id: "en-ru-uk",
        displayName: "English / Russian / Ukrainian",
        gzFileName: "en-ru-uk.tzf.gz",
        languages: ["en", "ru", "uk"]
    )

    static let hindi = TinyASRPack(
        id: "hi-mr-ur",
        displayName: "Hindi / Marathi / Urdu",
        gzFileName: "hi-mr-ur.tzf.gz",
        languages: ["hi", "hi-Deva", "mr", "mr-Deva", "ur"]
    )

    static let european = TinyASRPack(
        id: "en-es-it-pt",
        displayName: "English / Spanish / Italian / Portuguese",
        gzFileName: "en-es-it-pt.tzf.gz",
        languages: ["en", "es", "it", "pt"]
    )

    static let all: [TinyASRPack] = [english, hindi, european]
    static let defaultPack = english

    static func pack(forID id: String) -> TinyASRPack {
        all.first { $0.id == id } ?? defaultPack
    }

    /// Settings label for a recognition language code.
    static func displayName(for languageCode: String) -> String {
        let parts = languageCode.split(separator: "-", maxSplits: 1)
        let base = String(parts[0])
        let baseName = Locale.current.localizedString(forLanguageCode: base) ?? base
        guard parts.count > 1 else { return baseName }

        let suffix = String(parts[1])
        let label = Locale.current.localizedString(forScriptCode: suffix)
            ?? Locale.current.localizedString(forRegionCode: suffix)
            ?? suffix
        return "\(baseName) (\(label))"
    }

    /// Helper models every pack needs (from the same Hugging Face repo).
    static let vadGZFileName = "silero_vad.onnx.gz"
    static let vadFileName = "silero_vad.onnx"
    static let paraGZFileName = "tinypar.tpar.gz"
    static let paraFileName = "tinypar.tpar"

    static func helperURL(gzFileName: String) -> URL {
        URL(string: "https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models/\(gzFileName)")!
    }
}
