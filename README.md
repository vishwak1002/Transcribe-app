# MacTranscriber

A native macOS menu bar application that provides real-time speech-to-text transcription using WhisperKit. Record audio with a customizable keyboard shortcut and automatically inject the transcribed text into any active application.

## Features

- 🎤 **Push-to-Talk Recording**: Hold a keyboard shortcut to record audio
- 🤖 **AI-Powered Transcription**: Uses WhisperKit for accurate speech-to-text conversion
- ⚡ **Telegram TinyASR Engine (default)**: Optional lightweight on-device engine (~34 MB model, very fast, fully offline after first download) — selectable in Settings
- 📝 **Universal Text Injection**: Automatically pastes transcribed text into the active application
- ⚙️ **Customizable Shortcuts**: Configure your preferred keyboard shortcut in settings
- 🚀 **Fast & Efficient**: Pre-loads the AI model on startup for instant transcription
- 🎯 **Menu Bar Integration**: Lightweight menu bar app that stays out of your way

## Requirements

- macOS 15.6 or later
- Xcode 15.0 or later
- Swift 5.0+
- Microphone access permissions

## Installation

### Building from Source

1. Clone the repository:
```bash
git clone https://github.com/YOUR_USERNAME/MacTranscriber.git
cd MacTranscriber
```

2. Open the project in Xcode:
```bash
open Transcribe/Transcribe.xcodeproj
```

3. Build and run the project (⌘R) or archive for distribution

### Dependencies

The project uses Swift Package Manager. Dependencies are automatically resolved:

- **WhisperKit**: AI transcription engine
- **KeyboardShortcuts**: Keyboard shortcut management
- **whisperkit-cli**: Command-line tools for WhisperKit

## Usage

1. **Launch the App**: After building, launch MacTranscriber from your Applications folder or Xcode
2. **First Launch**: The app will pre-load the WhisperKit model (this may take a moment)
3. **Record Audio**: 
   - Press and hold ⌘⌥Space (or your configured shortcut in Settings)
   - Speak into your microphone
   - Release the shortcut to stop recording
4. **Transcription**: The app will automatically transcribe your audio and paste it into the active application

### Settings

- Open settings from the menu bar: Click the microphone icon → "Settings..." (or press ⌘,)
- Customize your recording keyboard shortcut
- The shortcut can be any key combination you prefer

## Project Structure

```
MacTranscriber/
├── Transcribe/
│   ├── Transcribe/
│   │   ├── Audio/
│   │   │   └── AudioRecorder.swift      # Audio recording functionality
│   │   ├── Manager/
│   │   │   └── TranscriptionManager.swift  # Main app state management
│   │   ├── Transcriber/
│   │   │   └── Transcriber.swift        # WhisperKit integration
│   │   ├── Utilities/
│   │   │   └── TextInjector.swift       # Text injection into active app
│   │   └── TranscribeApp.swift         # Main app entry point
│   └── Transcribe.xcodeproj/
└── README.md
```

## How It Works

1. **Audio Recording**: Uses `AVAudioEngine` to capture audio from the default input device
2. **Model Loading**: WhisperKit model is loaded once at app startup for optimal performance
3. **Transcription**: Audio is processed through WhisperKit's transcription pipeline
4. **Text Injection**: Transcribed text is injected into the active application using:
   - Accessibility API (when supported)
   - Clipboard + simulated Cmd+V (fallback method)

## TinyASR Engine (Telegram)

By default the app now transcribes with [Telegram's TinyASR](https://huggingface.co/TelegramMessenger/TinyASR)
(INT4 Zipformer models, ~30–38 MiB per language pack) via its C API, instead of WhisperKit.
WhisperKit is still available — switch engines in **Settings → Recognition Engine**.

- **Language packs** (Settings → TinyASR Language Pack): English/Russian/Ukrainian,
  Hindi/Marathi/Urdu, and English/Spanish/Italian/Portuguese. Each pack's languages are
  selectable under **Recognition Language**.
- **First launch** downloads the selected pack plus the Silero VAD and tinypar helpers once
  from Hugging Face (`TelegramMessenger/TinyASR`) into
  `~/Library/Application Support/Transcribe/TinyASR/`, unpacks and caches them there.
  Recognition afterwards runs **fully offline**; the pack is resolved from the repo's
  `models.json` (newest version the bundled library supports), and a load **fails with an
  error in the menu** — with a Retry button — if every listed version needs a newer library.
- **Speed**: model loads in ~0.2 s and transcribes at ~60× realtime on Apple Silicon — push-to-talk
  dictation returns effectively instantly.
- **Native library**: the Rust library is vendored as `Transcribe/Vendor/TinyASR/libtinyasr.a`
  (3 MB stripped) with `tinyasr.h`, linked via `Transcribe-Bridging-Header.h`.
  Rebuild it from upstream ([github.com/dkaraush/tinyasr](https://github.com/dkaraush/tinyasr), Apache-2.0) with
  `./scripts/build-tinyasr.sh` (requires Rust ≥ 1.85).

## Permissions

The app requires the following permissions:

- **Microphone Access**: Required for audio recording
  - Grant permission when prompted on first launch
  - Can be managed in System Settings → Privacy & Security → Microphone

- **Accessibility**: Required for text injection into applications
  - Enable in System Settings → Privacy & Security → Accessibility
  - Add MacTranscriber to the list of allowed apps

## Troubleshooting

### App won't record audio
- Check microphone permissions in System Settings
- Ensure a microphone is connected and selected as the default input device

### Text not being injected
- Enable Accessibility permissions for MacTranscriber
- Some applications may not support text injection; try using the clipboard manually

### Model loading fails
- Ensure you have an active internet connection (for first-time model download)
- Check available disk space (models can be several GB)
- Review console logs for specific error messages

## Development

### Building

```bash
# Open in Xcode
open Transcribe/Transcribe.xcodeproj

# Or build from command line
xcodebuild -project Transcribe/Transcribe.xcodeproj -scheme Transcribe -configuration Release
```

### Code Style

- Follow Swift API Design Guidelines
- Use SwiftUI for UI components
- Maintain separation of concerns (Audio, Manager, Transcriber, Utilities)

## Future Enhancements

- [ ] Support for multiple WhisperKit models
- [ ] Real-time transcription (streaming)
- [ ] Transcription history
- [ ] Multiple language support
- [ ] Custom model selection
- [ ] Export transcriptions to files
- [x] Telegram TinyASR engine (selectable in Settings, alongside WhisperKit)

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

[Add your license here]

## Acknowledgments

- [WhisperKit](https://github.com/argmaxinc/whisperkit) - AI transcription engine
- [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) - Keyboard shortcut management

## Author

Created by Karnati Vishwasai

---

**Note**: This app requires macOS 15.6+ and may require significant disk space for the WhisperKit model on first launch.
