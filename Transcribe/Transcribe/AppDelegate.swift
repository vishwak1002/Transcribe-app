//
//  AppDelegate.swift
//  Transcribe
//
//  Guarantees the hotkey handlers and model pre-load are installed at
//  launch, independent of when SwiftUI evaluates the MenuBarExtra scene.
//
//  With only a MenuBarExtra, the scene's @StateObject (TranscriptionManager)
//  is not reliably instantiated before the user opens the menu — and the
//  KeyboardShortcuts library only registers the Carbon hotkey inside
//  onKeyDown/onKeyUp, which TranscriptionManager.init() sets up. That made
//  the recording shortcut dead until the menu was opened. An NSApplication
//  delegate's applicationDidFinishLaunching always runs at launch.
//

import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Touching the shared manager here creates it at launch, before the
        // MenuBarExtra scene is evaluated, so its init() registers the
        // shortcut handlers immediately.
        _ = TranscriptionManager.shared
    }
}
