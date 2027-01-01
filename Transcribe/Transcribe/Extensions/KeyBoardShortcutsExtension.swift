//
//  KeyBoardShortcutsExtension.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//

import AppKit
import KeyboardShortcuts
extension KeyboardShortcuts.Name {
    // Defaults so push-to-talk works on first launch; without them no
    // Carbon hotkey is ever registered and both shortcuts stay dead
    // until the user records one in Settings. The library only writes
    // a default when the stored shortcut is unset, so a shortcut the
    // user records in Settings always wins.
    static let startTranscribing = Self(
        "startTranscribing",
        default: .init(.space, modifiers: [.command, .option])
    )
    static let summarizeText = Self(
        "summarizeText",
        default: .init(.s, modifiers: [.command, .option, .shift])
    )
}
