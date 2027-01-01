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
    /// Set when startRecording() failed (e.g. microphone denied), so the menu
    /// can explain why nothing was recorded.
    @Published var recordingError: String?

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
    /// The configuration currently loaded or being loaded — the *requested*
    /// one, which can differ from the last successful load while a switch is
    /// in flight.
    private var requestedConfiguration: String?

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
                let signature = Self.configurationSignature()
                // Compare against the *requested* configuration, not just the
                // last successful one: reverting A -> B -> A while B is still
                // loading must not be skipped, or B would become active while
                // Settings shows A.
                guard signature != self.requestedConfiguration else { return }
                Task { await self.setupModel() }
            }

        setUpKeyBoardShortcuts()
    }

    private static func configurationSignature() -> String {
        let pack = RecognitionEngine.currentPack
        return "\(RecognitionEngine.current.rawValue)|\(pack.id)|\(RecognitionEngine.currentLanguage(for: pack))"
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
        self.requestedConfiguration = Self.configurationSignature()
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
            let loadedSummary = "engine=\(engine.rawValue) pack=\(pack.id) language=\(language)"
            modelLog.info("Model loaded (\(loadedSummary, privacy: .public))")
        } catch {
            guard generation == setupGeneration else { return }
            // Drop the previous engine so a failed switch cannot keep
            // transcribing in the old pack/language without saying so. Clear
            // the loaded markers too, otherwise re-selecting the previously
            // working configuration looks "already loaded" and never retries,
            // leaving the hotkey disabled.
            self.transcriber = nil
            self.loadedEngine = nil
            self.loadedPackID = nil
            self.loadedLanguage = nil
            self.requestedConfiguration = nil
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
            let state = "recording=\(self.isRecording) processing=\(self.isProcessing) "
                + "loading=\(self.isLoadingModel) model=\(self.transcriber != nil)"
            hotkeyLog.info("keyDown: \(state, privacy: .public)")
            guard !self.isRecording, !self.isProcessing,
                  !self.isLoadingModel, self.transcriber != nil else { return }
            do {
                self.tempURL = try self.recorder.startRecording()
                self.isRecording = true
                self.recordingError = nil
            } catch {
                // e.g. microphone permission denied — surface it instead of
                // showing the recording icon and silently dropping the dictation.
                recorderLog.error(
                    "startRecording failed: \(error.localizedDescription, privacy: .public)"
                )
                self.tempURL = nil
                self.isRecording = false
                self.recordingError = error.localizedDescription
            }
        }

        KeyboardShortcuts.onKeyUp(for: .startTranscribing) { [weak self] in
            guard let self = self else { return }
            let state = "recording=\(self.isRecording) hasURL=\(self.tempURL != nil)"
            hotkeyLog.info("keyUp: \(state, privacy: .public)")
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
