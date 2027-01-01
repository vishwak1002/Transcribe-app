//
//  TranscriptionManager.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//
import AppKit
import Combine
import Foundation
import KeyboardShortcuts
import os

private let modelLog = Logger(subsystem: "com.vishwa.Transcribe", category: "model")
private let recorderLog = Logger(subsystem: "com.vishwa.Transcribe", category: "recorder")
private let hotkeyLog = Logger(subsystem: "com.vishwa.Transcribe", category: "hotkey")

@MainActor
class TranscriptionManager: ObservableObject {
    @Published var isRecording = false
    @Published var isProcessing = false // AI is transcribing
    @Published var isLoadingModel = false // model (down)loading, distinct from transcribing
    @Published var loadingProgress: Double = 0 // For initial model download
    /// Set when the last model load failed, so the menu bar shows it instead
    /// of silently keeping an older model (or none) active.
    @Published var modelLoadError: String?

    let recorder = AudioRecorder()
    var transcriber: Transcriber? // Optional, so we can track loading
    var tempURL: URL?

    private var defaultsObserver: AnyCancellable?
    private var loadedEngine: RecognitionEngine?
    private var loadedPackID: String?
    private var loadedLanguage: String?
    /// Incremented per setupModel() call; a stale (slower, older) load must
    /// not overwrite the transcriber of a newer request when it finishes.
    private var setupGeneration = 0

    /// The one manager for the process.
    ///
    /// `KeyboardShortcuts.onKeyDown/onKeyUp` append handlers and never
    /// replace them, so a second instance would register a second pair and
    /// every dictation would be transcribed and pasted twice. SwiftUI may
    /// evaluate the scene more than once (and the delegate adaptor creates
    /// its own instance), so construction is funnelled through here.
    static let shared: TranscriptionManager = TranscriptionManager()

    /// Private so no second instance can double-register the hotkey handlers;
    /// use `.shared`.
    private init() {
        // 1. Pre-load the model when the app starts
        Task {
            await setupModel()
        }

        // 2. Reload when the recognition engine / TinyASR pack changes in
        //    Settings (UserDefaults changes for unrelated keys are ignored).
        defaultsObserver = NotificationCenter.default
            .publisher(for: UserDefaults.didChangeNotification)
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                let pack = RecognitionEngine.currentPack
                let needsReload = RecognitionEngine.current != self.loadedEngine
                    || pack.id != self.loadedPackID
                    || RecognitionEngine.currentLanguage(for: pack) != self.loadedLanguage
                guard needsReload else { return }
                Task { await self.setupModel() }
            }

        setUpKeyBoardShortcuts()
    }

    func setupModel() async {
        // Pre-load the model when the app starts (or when Settings changes it)
        setupGeneration += 1
        let generation = setupGeneration
        let engine = RecognitionEngine.current
        let pack = RecognitionEngine.currentPack
        let language = RecognitionEngine.currentLanguage(for: pack)
        self.isLoadingModel = true
        self.modelLoadError = nil
        let transcriber = Transcriber(engine: engine, pack: pack, language: language)
        do {
            try await transcriber.loadModel()
            guard generation == setupGeneration else { return } // superseded by a newer load
            self.transcriber = transcriber
            // Mark loaded only on success — marking before the load (as
            // before) wedged a failed offline load forever: the defaults
            // observer saw "no change" and never retried.
            self.loadedEngine = engine
            self.loadedPackID = pack.id
            self.loadedLanguage = language
            modelLog.info(
                "Model loaded (engine=\(engine.rawValue, privacy: .public), pack=\(pack.id, privacy: .public), language=\(language, privacy: .public))"
            )
        } catch {
            guard generation == setupGeneration else { return }
            // Drop the previous engine so a failed switch cannot keep
            // transcribing in the old pack/language without saying so.
            self.transcriber = nil
            self.modelLoadError = error.localizedDescription
            modelLog.error(
                "Error loading model: \(error.localizedDescription, privacy: .public)"
            )
        }
        if generation == setupGeneration {
            self.isLoadingModel = false
        }
    }


    func setUpKeyBoardShortcuts() {
        KeyboardShortcuts.onKeyDown(for: .startTranscribing) { [weak self] in
            guard let self = self else { return }
            hotkeyLog.info("keyDown received (recording=\(self.isRecording, privacy: .public) processing=\(self.isProcessing, privacy: .public) loading=\(self.isLoadingModel, privacy: .public) model=\(self.transcriber != nil, privacy: .public))")
            guard !self.isRecording, !self.isProcessing,
                  !self.isLoadingModel, self.transcriber != nil else { return }
            do {
                self.tempURL = try self.recorder.startRecording()
                self.isRecording = true
            } catch {
                // e.g. microphone permission denied — surface it instead of
                // showing the recording icon and silently dropping the dictation.
                recorderLog.error(
                    "startRecording failed: \(error.localizedDescription, privacy: .public)"
                )
                self.tempURL = nil
                self.isRecording = false
            }
        }

        KeyboardShortcuts.onKeyUp(for: .startTranscribing) { [weak self] in
            guard let self = self else { return }
            hotkeyLog.info("keyUp received (recording=\(self.isRecording, privacy: .public) hasURL=\(self.tempURL != nil, privacy: .public))")
            guard self.isRecording, let url = self.tempURL else { return }
            self.isRecording = false
            self.tempURL = nil
            self.recorder.stopRecording()

            Task {
                self.isProcessing = true // Show "Thinking" icon
                defer {
                    self.isProcessing = false
                    try? FileManager.default.removeItem(at: url)
                }
                guard let transcriber = self.transcriber else { return }
                // nil = nothing recognized / recognition failed (already
                // logged by the engine). Never inject errors or empty text:
                // injection replaces the user's pasteboard contents.
                guard let text = await transcriber.processAudio(url: url) else {
                    recorderLog.error("Transcription produced no text; nothing injected")
                    return
                }
                TextInjector.inject(text)
            }
        }
    }
}


