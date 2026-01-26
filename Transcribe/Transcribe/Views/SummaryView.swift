//
//  SummaryView.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//


import SwiftUI

// 4. The UI Components
struct SummaryView: View {
    @ObservedObject var manager: SummarisationManager
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("AI Insight", systemImage: "sparkles")
                    .font(.system(size: 12, weight: .bold))
                Spacer()
                Button(action: {manager.closePanel() }) {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
                }.buttonStyle(.plain)
            }
            
            if manager.isLoading {
                ShimmerLines()
            } else if let error = manager.errorMessage {
                Text(error).foregroundColor(.red).font(.callout)
            } else {
                Text(manager.summary)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding()
        .background(VisualEffectView().clipShape(RoundedRectangle(cornerRadius: 16)))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.1), lineWidth: 1))
        .frame(width: 400)
    }
}


