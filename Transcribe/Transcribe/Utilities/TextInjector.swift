//
//  InsertEverywhere.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//


import ApplicationServices
import Foundation
import AppKit



import Cocoa
import ApplicationServices

struct TextInjector {
    
    static func inject(_ text: String) {
        let systemWideElement = AXUIElementCreateSystemWide()
        var focusedElement: CFTypeRef?
        
        // 1. Grab the currently focused UI element
        let result = AXUIElementCopyAttributeValue(systemWideElement, kAXFocusedUIElementAttribute as CFString, &focusedElement)
        
        if result == .success, let element = focusedElement as! AXUIElement? {
            // 2. Try Direct Accessibility Injection
            // This is the fastest method but fails in many modern apps
            let status = AXUIElementSetAttributeValue(element, kAXSelectedTextAttribute as CFString, text as CFTypeRef)
            
            if status == .success {
                return // Success!
            }
        }
        
        // 3. Fallback: Clipboard + Command+V Simulation
        // This is the "Universal" method
        performPasteFallback(with: text)
    }
    
    private static func performPasteFallback(with text: String) {
        let pasteboard = NSPasteboard.general
        let oldContents = pasteboard.string(forType: .string) // Optional: Save old clipboard
        
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        
        // Simulate Cmd+V
        let source = CGEventSource(stateID: .combinedSessionState)
        
        let vKeyCode: UInt16 = 0x09
        let cmdDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true)
        let cmdUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        
        cmdDown?.flags = .maskCommand
        cmdUp?.flags = .maskCommand
        
        cmdDown?.post(tap: .cgAnnotatedSessionEventTap)
        cmdUp?.post(tap: .cgAnnotatedSessionEventTap)
        
        // Optional: Restore old clipboard after a slight delay
        /*
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if let old = oldContents {
                pasteboard.clearContents()
                pasteboard.setString(old, forType: .string)
            }
        }
        */
    }
}

