//
//  SettingsScreen.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//



import SwiftUI
import KeyboardShortcuts

struct SettingsScreen: View {
    @AppStorage(RecognitionEngine.defaultsKey) private var engineRaw = RecognitionEngine.tinyASR.rawValue
    @AppStorage(RecognitionEngine.packDefaultsKey) private var packID = TinyASRPacks.defaultPack.id
    @AppStorage(RecognitionEngine.languageDefaultsKey) private var languageCode = ""

    private var engine: RecognitionEngine {
        RecognitionEngine(rawValue: engineRaw) ?? .tinyASR
    }

    private var pack: TinyASRPack {
        TinyASRPacks.pack(forID: packID)
    }

    var body: some View {
        VStack(spacing: 20) {
            Text("Settings")
                .font(.title2)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)

            Form {
                Picker("Recognition Engine:", selection: $engineRaw) {
                    ForEach(RecognitionEngine.allCases, id: \.rawValue) { option in
                        Text(option.displayName).tag(option.rawValue)
                    }
                }

                if engine == .tinyASR {
                    Picker("TinyASR Language Pack:", selection: $packID) {
                        ForEach(TinyASRPacks.all) { option in
                            Text(option.displayName).tag(option.id)
                        }
                    }
                    Picker("Recognition Language:", selection: $languageCode) {
                        ForEach(pack.selectableLanguages, id: \.self) { code in
                            Text(TinyASRPacks.displayName(for: code)).tag(code)
                        }
                    }
                    .onChange(of: packID) {
                        // Keep the picker on a language the new pack supports.
                        if !pack.supports(language: languageCode) {
                            languageCode = pack.defaultLanguage
                        }
                    }
                    .onAppear {
                        // stored language is "" until changed; the picker has
                        // no matching tag then, so it would show blank.
                        if !pack.supports(language: languageCode) {
                            languageCode = pack.defaultLanguage
                        }
                    }
                    Text(
                        "Downloads once (~34 MB) from Hugging Face " +
                        "(TelegramMessenger/TinyASR) into Application Support, " +
                        "then runs fully offline."
                    )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                KeyboardShortcuts.Recorder("Recording Shortcut:", name: .startTranscribing)
                KeyboardShortcuts.Recorder("Summarise Text Shortcut:" , name: .summarizeText)
            }
            .formStyle(.grouped)
        }
        .padding()
        .frame(width: 500, height: engine == .tinyASR ? 360 : 250)
    }
}
