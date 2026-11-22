# MacTranscriber

A native macOS menu bar application that provides real-time speech-to-text transcription using WhisperKit. Record audio with a customizable keyboard shortcut and automatically inject the transcribed text into any active application.

## Features

- 🎤 **Push-to-Talk Recording**: Hold a keyboard shortcut to record audio
- 🤖 **AI-Powered Transcription**: Uses WhisperKit for accurate speech-to-text conversion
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
   - Press and hold your configured keyboard shortcut (default can be set in settings)
   - Speak into your microphone
   - Release the shortcut to stop recording
4. **Transcription**: The app will automatically transcribe your audio and paste it into the active application

### Settings

- Open settings from the menu bar: Click the microphone icon → "Settings..." (or press ⌘,)
- Customize your recording keyboard shortcut
- The shortcut can be any key combination you prefer
- **Microphone**: Select your AirPods explicitly, or choose **System Default** to follow the current macOS input on each recording. The choice is saved across launches.
- **Reduce background noise**: Enabled by default. Uses Apple's native voice processing before transcription. Changes apply to the next recording. If the microphone does not support voice processing, turn this off and try again; the app reports the failure instead of silently disabling it.

### AirPods and noisy surroundings

1. Connect your AirPods to the Mac and open the app's **Settings**.
2. Set **Microphone** to your AirPods. A Bluetooth output connection alone does not select their microphone.
3. Leave **Reduce background noise** enabled, hold the recording shortcut, speak, and release it.
4. If recording fails, open the menu bar icon to read the error. Allow microphone access under **System Settings → Privacy & Security → Microphone** if requested, then hold the shortcut again.

The recorder creates a fresh audio engine for every recording and uses the microphone's current format. If a device disconnects or its audio configuration changes during recording, that recording is discarded with an error; reconnect and record again. An explicitly selected, disconnected microphone never silently falls back to the laptop microphone.

Noise reduction can reduce background sound, but cannot guarantee that other people's speech will be excluded. For best results, wear both AirPods and speak close to their microphones.

#### Hardware verification

- Record twice with AirPods selected and verify both transcriptions.
- Switch between the Mac microphone and AirPods between recordings.
- With **System Default** selected, change the macOS input and record again.
- Disconnect AirPods during a recording: verify the app reports an interruption, then reconnect and retry.
- Disconnect AirPods before recording: verify the app reports the unavailable microphone and does not use the laptop microphone.
- Compare noise reduction on and off in the same noisy room.

These checks require connected AirPods. Automated tests cover device UID resolution, disconnected-device rejection, permission gating, and repeated stopping without an active recording; they do not verify microphone audio or noise suppression quality.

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

1. **Audio Recording**: Uses a fresh `AVAudioEngine` to capture the chosen microphone, with optional native voice processing
2. **Model Loading**: WhisperKit model is loaded once at app startup for optimal performance
3. **Transcription**: Audio is processed through WhisperKit's transcription pipeline
4. **Text Injection**: Transcribed text is injected into the active application using:
   - Accessibility API (when supported)
   - Clipboard + simulated Cmd+V (fallback method)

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
- Ensure a microphone is connected and selected in the app's Settings, or choose System Default and select an input in macOS Sound settings
- Open the menu bar icon for recording errors. Reconnect AirPods if the microphone connection changed
- If noise reduction cannot start on the selected device, turn off Reduce background noise in Settings and try again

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
