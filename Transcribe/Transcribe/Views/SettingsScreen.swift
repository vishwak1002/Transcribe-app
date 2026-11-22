//
//  SettingsScreen.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//



import SwiftUI
import KeyboardShortcuts
import AVFoundation

struct SettingsScreen: View {
    @AppStorage(AudioRecorder.microphoneKey) private var microphoneUID = ""
    @AppStorage(AudioRecorder.noiseReductionKey) private var noiseReduction = true
    @State private var microphones: [AVCaptureDevice] = []

    var body: some View {
        VStack(spacing: 20) {
            Text("Settings")
                .font(.title2)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            Form {
                Picker("Microphone:", selection: $microphoneUID) {
                    Text("System Default").tag("")
                    ForEach(microphones, id: \.uniqueID) { microphone in
                        Text(microphone.localizedName).tag(microphone.uniqueID)
                    }
                    if !microphoneUID.isEmpty && !microphones.contains(where: { $0.uniqueID == microphoneUID }) {
                        Text("Selected microphone (disconnected)").tag(microphoneUID)
                    }
                }
                Toggle("Reduce background noise", isOn: $noiseReduction)
                Text("Choose your AirPods to use their microphone. Noise reduction uses Apple's voice processing; nearby speech may still be recorded. Changes apply to the next recording.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                KeyboardShortcuts.Recorder("Recording Shortcut:", name: .startTranscribing)
                KeyboardShortcuts.Recorder("Summarise Text Shortcut:" , name: .summarizeText)
            }
            .formStyle(.grouped)
        }
        .padding()
        .frame(width: 500, height: 410)
        .onAppear { microphones = AudioRecorder.microphones() }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureDevice.wasConnectedNotification)) { _ in
            microphones = AudioRecorder.microphones()
        }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureDevice.wasDisconnectedNotification)) { _ in
            microphones = AudioRecorder.microphones()
        }
    }
}
