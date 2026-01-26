//
//  ChatRequest.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//

import Foundation

class OpenRouterClient {
    static let shared = OpenRouterClient()
    private let baseURL: String
    private let session: URLSession
    
    init(baseURL: String = "http://localhost:3000") {
        self.baseURL = baseURL
        self.session = URLSession.shared
    }
    
    /// Summarize content using the OpenRouter API
    /// - Parameters:
    ///   - content: The text content to summarize
    ///   - model: Optional model name (defaults to server default)
    /// - Returns: The summarized content string
    func summarize(content: String, model: String? = nil) async throws -> String {
        guard let url = URL(string: "\(baseURL)/api/chat") else {
            throw OpenRouterError.invalidURL
        }
        print("the base url is \(baseURL)")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let requestBody = ChatRequest(content: content, model: model)
        
        do {
            request.httpBody = try JSONEncoder().encode(requestBody)
        } catch {
            throw OpenRouterError.networkError(error)
        }
        
        do {
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw OpenRouterError.invalidResponse
            }
            
            guard (200...299).contains(httpResponse.statusCode) else {
                throw OpenRouterError.httpError(httpResponse.statusCode)
            }
            
            do {
                let chatResponse = try JSONDecoder().decode(ChatResponse.self, from: data)
                return chatResponse.content
            } catch {
                throw OpenRouterError.decodingError
            }
        } catch let error as OpenRouterError {
            throw error
        } catch {
            throw OpenRouterError.networkError(error)
        }
    }
    
    /// Check if the server is running
    func checkHealth() async throws -> Bool {
        guard let url = URL(string: "\(baseURL)/health") else {
            throw OpenRouterError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        
        do {
            let (_, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw OpenRouterError.invalidResponse
            }
            
            return (200...299).contains(httpResponse.statusCode)
        } catch {
            throw OpenRouterError.networkError(error)
        }
    }
}
