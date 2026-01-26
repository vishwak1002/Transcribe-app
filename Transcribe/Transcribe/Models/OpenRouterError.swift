//
//  OpenRouterError.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//




enum OpenRouterError: Error {
    case invalidURL
    case invalidResponse
    case httpError(Int)
    case decodingError
    case networkError(Error)
}
