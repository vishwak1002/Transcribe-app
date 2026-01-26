//
//  ChatRequest.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//


import Foundation
struct ChatRequest: Codable {
    let content: String
    let model: String?
    
    init(content: String, model: String? = nil) {
        self.content = content
        self.model = model
    }
}
