import SwiftUI
import Combine
import KeyboardShortcuts
import AppKit


@main
struct TranscribeApp: App {
    @StateObject private var transcriptionManager = TranscriptionManager()
    @StateObject private var summarisationManager = SummarisationManager()

    var body: some Scene {
        MenuBarExtra {
            if transcriptionManager.isProcessing {
                Text("AI is thinking...")
            }
            if let error = transcriptionManager.lastError {
                Text(error)
                Divider()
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
                } else if transcriptionManager.isProcessing {
                    // Spinning icon for transcribing
                    Image(systemName: "waveform.and.mic")
                        .symbolEffect(.variableColor.iterative.reversing)
                } else if transcriptionManager.lastError != nil {
                    Image(systemName: "mic.badge.xmark")
                        .accessibilityLabel("Recording error. Open the menu for details.")
                } else {
                    // Standard idle icon
                    Image(systemName: "mic.fill")
                }
            }
        }
    }
}

