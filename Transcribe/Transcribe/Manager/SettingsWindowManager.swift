//
//  SettingsWindowManager.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//


import AppKit
import SwiftUI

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
