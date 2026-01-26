//
//  TranscriptionManager.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//
import Combine
import Foundation
import KeyboardShortcuts

@MainActor
class TranscriptionManager: ObservableObject {
    @Published var isRecording = false
    @Published var isProcessing = false // AI is transcribing
    @Published var loadingProgress: Double = 0 // For initial model download
    
    let recorder = AudioRecorder()
    var transcriber: Transcriber? // Optional, so we can track loading
    var tempURL: URL?

    init() {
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
            print("Error loading model: \(error.localizedDescription)")
        }
        self.isProcessing = false
    }

    func setUpKeyBoardShortcuts() {
        KeyboardShortcuts.onKeyDown(for: .startTranscribing) { [weak self] in
            print("Hotkey Pressed!")
            guard let self = self else { return }
            self.isRecording = true
            self.tempURL = try? self.recorder.startRecording()
        }
        
        KeyboardShortcuts.onKeyUp(for: .startTranscribing) { [weak self] in
            guard let self = self else { return }
            self.isRecording = false
            self.recorder.stopRecording()
            
            Task {
                self.isProcessing = true // Show "Thinking" icon
                if let url = self.tempURL, let transcriber = self.transcriber {
                    let text = await transcriber.processAudio(url: url)
                    TextInjector.inject(text)
                }
                self.isProcessing = false
            }
            
            
        }
    }
}



extension KeyboardShortcuts.Name {
    static let startTranscribing = Self("startTranscribing")
}
