import SwiftUI
import Combine
import KeyboardShortcuts
import AppKit

@main
struct TranscribeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    // One manager for the process, created at launch before the
    // MenuBarExtra scene is evaluated. (See AppDelegate.swift and
    // TranscriptionManager.shared — a second instance would register the
    // hotkey handlers twice and paste every dictation twice.)
    @StateObject private var transcriptionManager = TranscriptionManager.shared
    @StateObject private var summarisationManager = SummarisationManager()

    var body: some Scene {
        MenuBarExtra {
            if transcriptionManager.isLoadingModel {
                Text("Loading model...")
            } else if transcriptionManager.isProcessing {
                Text("AI is thinking...")
            } else if let error = transcriptionManager.modelLoadError {
                Text("Model failed to load: \(error)")
                Button("Retry") {
                    Task { await transcriptionManager.setupModel() }
                }
            } else if let error = transcriptionManager.recordingError {
                Text("Could not start recording: \(error)")
            }
            Button("Settings...") {
                SettingsWindowManager.shared.openSettings()
            }
            .keyboardShortcut(",", modifiers: .command)
            Divider()
            Button("Quit") {

                NSApplication.shared.terminate(nil)
            }
        } label: {
            HStack {
                if transcriptionManager.isRecording {
                    // Pulse icon for recording
                    Image(systemName: "mic.circle.fill")
                        .foregroundStyle(.red)
                } else if transcriptionManager.isProcessing || transcriptionManager.isLoadingModel {
                    // Spinning icon for transcribing / loading the model
                    Image(systemName: "waveform.and.mic")
                        .symbolEffect(.variableColor.iterative.reversing)
                } else if transcriptionManager.modelLoadError != nil
                            || transcriptionManager.recordingError != nil {
                    // Unavailable — the menu explains why
                    Image(systemName: "mic.slash.fill")
                        .foregroundStyle(.orange)
                } else {
                    // Standard idle icon
                    Image(systemName: "mic.fill")
                }
            }
        }
    }
}
