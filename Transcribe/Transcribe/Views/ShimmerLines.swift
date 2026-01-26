//
//  ShimmerLines.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//

import SwiftUI

struct ShimmerLines: View {
    @State private var opacity = 0.3
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<3) { i in
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(opacity))
                    .frame(height: 12)
                    .frame(width: i == 2 ? 200 : nil)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                opacity = 0.6
            }
        }
    }
}
