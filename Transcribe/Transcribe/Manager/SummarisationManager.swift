//
//  SummarisationManager.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//


import Combine
import Foundation
import KeyboardShortcuts
import SwiftUI

@MainActor
class SummarisationManager: ObservableObject {

    @Published var summary: String = ""
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var text:String = ""
    

    @MainActor
    func processRequest() async {
        // A. Grab text and location
        let (selectedText, bounds) = grabTextAndLocation()
        
        guard let text = selectedText, !text.isEmpty else { return }
        
        
        // B. Setup and Show Panel
        showPanel(at: bounds)
        
        // C. Fetch from LLM
        self.isLoading = true
        self.errorMessage = nil
        self.text = text
        
  
    }

    private func grabTextAndLocation() -> (String?, CGRect) {
       
        var text: String?
        if let selectedText = TextGrabber.getSelectedText(){
            text = selectedText
        }
        var rect = CGRect(x: 500, y: 500, width: 400, height: 200) // Default center
        print("the text is \(text)")
        return (text, rect)
    }
    func showPanel(at rect: CGRect) {
        if panel == nil {
            let controller = NSHostingController(rootView: SummaryView(manager: self))
            
            // Added .titled and .resizable to allow interaction
            panel = NSPanel(
                contentRect: rect,
                styleMask: [.titled, .nonactivatingPanel, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            
            panel?.level = .floating
            panel?.isFloatingPanel = true
            panel?.titleVisibility = .hidden
            panel?.titlebarAppearsTransparent = true
            panel?.isMovableByWindowBackground = true // This allows clicking and dragging anywhere!
            panel?.backgroundColor = .clear
            panel?.isOpaque = false
            panel?.hasShadow = true
            panel?.contentViewController = controller
            
            // Ensures it shows up on all Desktops/Spaces
            panel?.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        }
        
        panel?.setFrameOrigin(rect.origin)
        panel?.makeKeyAndOrderFront(nil)
        panel?.orderFrontRegardless()
    }

    
    func closePanel() {
        panel?.orderOut(nil)
    }
    private func fetchSummaryFromLLM(text: String) async throws -> String {
        // Placeholder for real API Call (OpenAI / Ollama)
       
         do {
         let response = try  await OpenRouterClient.shared.summarize(content: text)
            return response
        }
        catch{
            print("The error is \(error)")
            return ""
        }
   
    }
    
    
    private func sendToLLM() async  {
        do {
            self.summary = try await fetchSummaryFromLLM(text: text)
        } catch {
            self.errorMessage = "Connection error. Please try again."
        }
        self.isLoading = false
    }
    
    private var panel: NSPanel?
    
    init() {
        setUpKeyBoardShortcuts()
    }


    func setUpKeyBoardShortcuts() {
        KeyboardShortcuts.onKeyDown(for: .summarizeText) { [weak self] in
            Task { @MainActor in
                await self?.processRequest()
            }
        }
        
        KeyboardShortcuts.onKeyUp(for: .summarizeText) { [weak self] in
            Task{
                 await self?.sendToLLM()
            }
        }
    }
    
    
 
}
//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
