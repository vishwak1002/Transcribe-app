//
//  TranscriptionManager.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//
import Combine
import Foundation
import KeyboardShortcuts
import AVFoundation

@MainActor
class TranscriptionManager: ObservableObject {
    @Published var isRecording = false
    @Published var isProcessing = false // AI is transcribing
    @Published var loadingProgress: Double = 0 // For initial model download
    @Published var lastError: String?
    
    let recorder = AudioRecorder()
    var transcriber: Transcriber? // Optional, so we can track loading
    var tempURL: URL?
    private var shortcutHeld = false
    private var recordingStartTask: Task<Void, Never>?

    init() {
        recorder.onInterruption = { [weak self] in
            guard let self, self.isRecording else { return }
            try? self.recorder.stopRecording()
            self.isRecording = false
            self.removeRecording()
            self.lastError = "The microphone connection changed. Check your AirPods, then hold the shortcut again."
        }
        // 1. Pre-load the model when the app starts
        Task {
            await setupModel()
        }

            
        setUpKeyBoardShortcuts()
    }

    func setupModel() async {
        // Pre-load the model when the app starts
        self.isProcessing = true
        let transcriber = Transcriber()
        do {
            try await transcriber.loadModel()
            self.transcriber = transcriber
            print("Model loaded successfully")
        } catch {
            lastError = "Could not load the transcription model: \(error.localizedDescription)"
            print("Error loading model: \(error.localizedDescription)")
        }
        self.isProcessing = false
    }

    func setUpKeyBoardShortcuts() {
        KeyboardShortcuts.onKeyDown(for: .startTranscribing) { [weak self] in
//            print("Hotkey Pressed!")
            guard let self = self else { return }
            guard !self.shortcutHeld, !self.isProcessing else { return }
            self.shortcutHeld = true
            self.recordingStartTask = Task { await self.startRecording() }
        }
        
        KeyboardShortcuts.onKeyUp(for: .startTranscribing) { [weak self] in
            guard let self = self else { return }
            self.shortcutHeld = false
            self.recordingStartTask?.cancel()
            guard self.isRecording else { return }
            self.finishRecording()

        }
    }

    private func startRecording() async {
        let allowed: Bool
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: allowed = true
        case .notDetermined: allowed = await AVCaptureDevice.requestAccess(for: .audio)
        default: allowed = false
        }
        guard !Task.isCancelled, shortcutHeld else { return }
        guard allowed else {
            lastError = AudioRecorder.RecordingError.microphonePermission.localizedDescription
            return
        }
        guard transcriber != nil else {
            lastError = "The transcription model is not ready. Restart Transcribe to try loading it again."
            return
        }
        do {
            let defaults = UserDefaults.standard
            tempURL = try recorder.startRecording(
                microphoneUID: defaults.string(forKey: AudioRecorder.microphoneKey) ?? "",
                noiseReduction: defaults.object(forKey: AudioRecorder.noiseReductionKey) as? Bool ?? true
            )
            lastError = nil
            isRecording = true
        } catch {
            lastError = "Recording failed: \(error.localizedDescription)"
        }
    }

    private func finishRecording() {
        isRecording = false
        do {
            try recorder.stopRecording()
        } catch {
            lastError = "Recording failed: \(error.localizedDescription)"
            removeRecording()
            return
        }
        guard let url = tempURL, let transcriber else { return }
        isProcessing = true // Show "Thinking" icon
        Task {
            defer {
                isProcessing = false
                removeRecording()
            }
            do {
                let text = try await transcriber.processAudio(url: url)
                if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    TextInjector.inject(text)
                }
            } catch {
                lastError = "Transcription failed: \(error.localizedDescription)"
            }
        }
    }

    private func removeRecording() {
        if let tempURL { try? FileManager.default.removeItem(at: tempURL) }
        tempURL = nil
    }
}


