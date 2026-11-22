//
//  Transcriber.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//


import WhisperKit
import Foundation
//TODO- Need to Rewrite to have multiple models 
class Transcriber {
    private var pipe: WhisperKit?
    private var isLoading = false
    private var loadTask: Task<WhisperKit, Error>?
    
    init() {
        // Start loading the model asynchronously
        loadTask = Task {
            try await WhisperKit()
        }
    }
    
    func loadModel() async throws {
        if let pipe = pipe {
            return // Already loaded
        }
        
        if let task = loadTask {
            // Model is already loading, wait for it
            pipe = try await task.value
            loadTask = nil
            return
        }
        
        // Load the model
        pipe = try await WhisperKit()
    }
    
    func processAudio(url: URL) async throws -> String {
        // Ensure model is loaded
        try await loadModel()

        guard let pipe = pipe else {
            throw NSError(domain: "Transcribe", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "The transcription model is not loaded."
            ])
        }

        let result = try await pipe.transcribe(audioPath: url.path)
        return result.map(\.text).joined(separator: " ")
    }
}
