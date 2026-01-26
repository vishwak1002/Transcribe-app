import SwiftUI
import Combine
import KeyboardShortcuts
import AppKit

class SettingsWindowManager {
    static let shared = SettingsWindowManager()
    private var windowController: NSWindowController?
    
    func openSettings() {
        // Check if window controller exists and window is still valid
        if let existingController = windowController,
           let window = existingController.window,
           window.isVisible {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        
        // Create new window
        let contentView = SettingsScreen()
        let hostingController = NSHostingController(rootView: contentView)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 250),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.contentViewController = hostingController
        window.title = "Settings"
        window.center()
        window.identifier = NSUserInterfaceItemIdentifier("settings-window")
        
        // Set window delegate to clean up when closed
        let delegate = SettingsWindowDelegate { [weak self] in
            self?.windowController = nil
        }
        window.delegate = delegate
        
        // Create and store window controller
        let windowController = NSWindowController(window: window)
        self.windowController = windowController
        
        windowController.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

class SettingsWindowDelegate: NSObject, NSWindowDelegate {
    private let onClose: () -> Void
    
    init(onClose: @escaping () -> Void) {
        self.onClose = onClose
        super.init()
    }
    
    func windowWillClose(_ notification: Notification) {
        onClose()
    }
}

@main
struct TranscribeApp: App {
    @StateObject private var manager = TranscriptionManager()

    var body: some Scene {
        MenuBarExtra {
            if manager.isProcessing {
                Text("AI is thinking...")
            }
            Button("Settings...") {
                SettingsWindowManager.shared.openSettings()
            }
            .keyboardShortcut(",", modifiers: .command)
            Divider()
            Button("Quit") { NSApplication.shared.terminate(nil) }
        } label: {
            HStack {
                if manager.isRecording {
                    // Pulse icon for recording
                    Image(systemName: "mic.circle.fill")
                        .foregroundStyle(.red)
                } else if manager.isProcessing {
                    // Spinning icon for transcribing
                    Image(systemName: "waveform.and.mic")
                        .symbolEffect(.variableColor.iterative.reversing)
                } else {
                    // Standard idle icon
                    Image(systemName: "mic.fill")
                }
            }
        }
    }
}


import SwiftUI
import KeyboardShortcuts

struct SettingsScreen: View {
    var body: some View {
        VStack(spacing: 20) {
            Text("Settings")
                .font(.title2)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            Form {
                KeyboardShortcuts.Recorder("Recording Shortcut:", name: .startTranscribing)
            }
            .formStyle(.grouped)
        }
        .padding()
        .frame(width: 500, height: 250)
    }
}
