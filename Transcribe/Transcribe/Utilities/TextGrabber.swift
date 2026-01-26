//
//  TextGrabber.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//

import Cocoa
import ApplicationServices
import AppKit


struct TextGrabber {
    static func getSelectedText() -> String? {
        let systemWide = AXUIElementCreateSystemWide()
        var focusedElement: CFTypeRef?
        
        let error = AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedElement)
        
        if error == .success, let element = focusedElement as! AXUIElement? {
            var selectedText: CFTypeRef?
            let textError = AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &selectedText)
            
            if textError == .success, let text = selectedText as? String {
                return text
            }
        }
        
        // Fallback: Try Cmd+C if Accessibility fails
        return self.extractViaClipboard()
    }
    
    private static func extractViaClipboard() -> String? {
        let pasteboard = NSPasteboard.general
        let prevCount = pasteboard.changeCount
        
        let source = CGEventSource(stateID: .combinedSessionState)
        let cKeyCode: UInt16 = 8
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: cKeyCode, keyDown: true)
        keyDown?.flags = .maskCommand
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: cKeyCode, keyDown: false)
        keyUp?.flags = .maskCommand
        
        keyDown?.post(tap: .cgAnnotatedSessionEventTap)
        keyUp?.post(tap: .cgAnnotatedSessionEventTap)
        
        // Wait briefly for clipboard update
        usleep(200000)
        
        return pasteboard.string(forType: .string)
    }
}
