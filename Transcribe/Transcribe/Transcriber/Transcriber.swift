//
//  Transcriber.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//
//  Recognition engines:
//  - TinyASR (Telegram, default): INT4 Zipformer via the vendored
//    libtinyasr.a, ~34 MB download, fully offline after first download.
//  - WhisperKit: the original engine, kept as an alternative.
//
//  The selected engine and TinyASR language pack live in UserDefaults
//  (see SettingsScreen); TranscriptionManager reloads a Transcriber
//  when they change.
//

import Foundation
import WhisperKit
import os

private let transcriberLog = Logger(subsystem: "com.vishwa.Transcribe", category: "transcription")

enum RecognitionEngine: String, CaseIterable {
    case tinyASR
    case whisperKit

    var displayName: String {
        switch self {
        case .tinyASR: return "TinyASR (Telegram)"
        case .whisperKit: return "WhisperKit"
        }
    }

    static let defaultsKey = "recognitionEngine"
    static let packDefaultsKey = "tinyASRPackID"
    static let languageDefaultsKey = "tinyASRLanguageCode"

    static var current: RecognitionEngine {
        RecognitionEngine(rawValue: UserDefaults.standard.string(forKey: defaultsKey) ?? "") ?? .tinyASR
    }

    static var currentPack: TinyASRPack {
        TinyASRPacks.pack(forID: UserDefaults.standard.string(forKey: packDefaultsKey) ?? "")
    }

    /// The language to recognize in: the stored choice when the selected
    /// pack supports it, else that pack's default (keeping the picker and
    /// the recognizer from disagreeing after a pack switch).
    static func currentLanguage(for pack: TinyASRPack) -> String {
        let stored = UserDefaults.standard.string(forKey: languageDefaultsKey) ?? ""
        return pack.supports(language: stored) ? stored : pack.defaultLanguage
    }
}

protocol Transcribing: Sendable {
    func loadModel() async throws
    /// nil means "nothing to inject" (empty audio, or recognition failed).
    /// Errors are logged, never returned as text: the caller pastes the
    /// result into the user's active app, so an "Error: ..." string
    /// must not be able to reach the pasteboard.
    func processAudio(url: URL) async -> String?
}

// MARK: - TinyASR (Telegram)

/// Owns the TinyASR model load state. An actor (not a lock) so concurrent
/// loadModel() calls serialize without holding a lock across an await.
actor TinyASRModelLoader {
    private let store = TinyASRModelStore.shared
    private let engine = TinyASREngine()
    private let pack: TinyASRPack
    private var loaded = false
    private var loadTask: Task<Void, Error>?

    init(pack: TinyASRPack) {
        self.pack = pack
    }

    func load() async throws {
        // Coalesce concurrent loads onto one in-flight task; every caller
        // awaits the same result.
        while true {
            if loaded { return }
            if let loadTask {
                try await loadTask.value
                continue
            }
            let task = Task { try await self.performLoad() }
            loadTask = task
            do {
                try await task.value
            } catch {
                loadTask = nil
                throw error
            }
            loaded = true
            loadTask = nil
            return
        }
    }

    private func performLoad() async throws {
        // Downloading/unpacking and the C load call all block — keep them
        // off the main actor.
        let files = try await store.ensureFiles(for: pack)
        try await Task.detached(priority: .userInitiated) {
            try self.engine.load(model: files.model, vad: files.vad, para: files.para)
        }.value
    }

    /// Runs the blocking recognition pass off the actor.
    func transcribe(pcm: [Float], language: String) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            try self.engine.transcribe(pcm: pcm, language: language)
        }.value
    }
}

final class TinyASRTranscriber: Transcribing {
    private let loader: TinyASRModelLoader
    private let language: String

    init(pack: TinyASRPack = RecognitionEngine.currentPack,
         language: String = RecognitionEngine.currentLanguage(for: RecognitionEngine.currentPack)) {
        self.loader = TinyASRModelLoader(pack: pack)
        self.language = language
    }

    func loadModel() async throws {
        try await loader.load()
    }

    func processAudio(url: URL) async -> String? {
        do {
            try await loadModel()

            let pcm = try await Task.detached(priority: .userInitiated) {
                try AudioFileLoader.loadMono16k(url: url)
            }.value
            guard !pcm.isEmpty else { return nil }

            let text = try await loader.transcribe(pcm: pcm, language: language)
            return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
        } catch {
            transcriberLog.error("TinyASR transcription failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}

// MARK: - WhisperKit (original engine)

final class WhisperKitTranscriber: Transcribing {
    private var pipe: WhisperKit?
    private var loadTask: Task<WhisperKit, Error>?

    init() {
        // Start loading the model asynchronously
        loadTask = Task {
            try await WhisperKit()
        }
    }

    func loadModel() async throws {
        if let pipe {
            return // Already loaded
        }

        if let task = loadTask {
            // Model is already loading, wait for it
            pipe = try await task.value
            loadTask = nil
            return
        }

        // Load the model
        pipe = try await WhisperKit()
    }

    func processAudio(url: URL) async -> String? {
        do {
            // Ensure model is loaded
            try await loadModel()

            guard let pipe else {
                transcriberLog.error("WhisperKit transcription failed: model not loaded")
                return nil
            }

            let result = try await pipe.transcribe(audioPath: url.path)
            let text = result.first?.text ?? ""
            return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
        } catch {
            transcriberLog.error("WhisperKit transcription failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}

// MARK: - Facade used by TranscriptionManager

class Transcriber {
    private let engine: any Transcribing

    init(engine: RecognitionEngine = .current,
         pack: TinyASRPack = RecognitionEngine.currentPack,
         language: String = RecognitionEngine.currentLanguage(for: RecognitionEngine.currentPack)) {
        switch engine {
        case .tinyASR:
            self.engine = TinyASRTranscriber(pack: pack, language: language)
        case .whisperKit:
            self.engine = WhisperKitTranscriber()
        }
    }

    func loadModel() async throws {
        try await engine.loadModel()
    }

    func processAudio(url: URL) async -> String? {
        await engine.processAudio(url: url)
    }
}
