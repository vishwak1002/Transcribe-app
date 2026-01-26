//
//  SettingsWindowDelegate.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//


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
