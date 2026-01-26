//
//  SettingsScreen.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//



import SwiftUI
import KeyboardShortcuts

struct SettingsScreen: View {
    var body: some View {
        VStack(spacing: 20) {
            Text("Settings")
                .font(.title2)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            Form {
                KeyboardShortcuts.Recorder("Recording Shortcut:", name: .startTranscribing)
                KeyboardShortcuts.Recorder("Summarise Text Shortcut:" , name: .summarizeText)
            }
            .formStyle(.grouped)
        }
        .padding()
        .frame(width: 500, height: 250)
    }
}
