//
//  AudioRecorder.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//


import AVFoundation
import Combine
import CoreAudio
import os

@MainActor
class AudioRecorder: ObservableObject {
//    var objectWillChange: ObservableObjectPublisher

    static let microphoneKey = "microphoneUID"
    static let noiseReductionKey = "noiseReductionEnabled"

    enum RecordingError: LocalizedError {
        case alreadyRecording, microphonePermission, microphoneUnavailable, invalidFormat, noAudio
        case deviceSelection(OSStatus)
        case noiseReductionUnavailable(String)

        var errorDescription: String? {
            switch self {
            case .alreadyRecording: return "A recording is already running."
            case .microphonePermission:
                return "Allow Transcribe in System Settings > Privacy & Security > Microphone, then hold the shortcut again."
            case .microphoneUnavailable:
                return "The selected microphone is disconnected. Connect your AirPods or choose another microphone in Settings."
            case .invalidFormat: return "The microphone is not ready. Reconnect it and try again."
            case .noAudio: return "No audio was recorded. Check the selected microphone and try again."
            case .deviceSelection(let status): return "Could not select the microphone (audio error \(status))."
            case .noiseReductionUnavailable(let reason):
                return "Noise reduction could not start: \(reason) Turn off Reduce background noise in Settings and try again."
            }
        }
    }

    private var audioEngine: AVAudioEngine?
    private var audioFile: AVAudioFile?
    private var writeError: OSAllocatedUnfairLock<Error?>?
    private var configurationObserver: NSObjectProtocol?
    private var disconnectObserver: NSObjectProtocol?
    var onInterruption: (() -> Void)?

    static func microphones() -> [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone, .external], mediaType: .audio, position: .unspecified
        ).devices
    }

    static func inputDeviceID(for uid: String) throws -> AudioDeviceID? {
        guard !uid.isEmpty else { return nil } // Follow the current system input on each recording.
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslateUIDToDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var qualifier = uid as CFString
        var deviceID = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = withUnsafePointer(to: &qualifier) { pointer in
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject), &address,
                UInt32(MemoryLayout<CFString>.size), pointer, &size, &deviceID
            )
        }
        guard status == noErr, deviceID != kAudioObjectUnknown else {
            throw RecordingError.microphoneUnavailable
        }
        return deviceID
    }

    func startRecording(microphoneUID: String = "", noiseReduction: Bool = true) throws -> URL {
        guard audioEngine == nil else { throw RecordingError.alreadyRecording }
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            throw RecordingError.microphonePermission
        }
        let deviceID = try Self.inputDeviceID(for: microphoneUID)
        let recordingUID = microphoneUID.isEmpty
            ? AVCaptureDevice.default(for: .audio)?.uniqueID : microphoneUID
        // Bluetooth connections can change channel count and sample rate between recordings.
        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        if noiseReduction {
            do {
                try inputNode.setVoiceProcessingEnabled(true)
            } catch {
                throw RecordingError.noiseReductionUnavailable(error.localizedDescription)
            }
        }
        if var deviceID {
            guard let audioUnit = inputNode.audioUnit else { throw RecordingError.microphoneUnavailable }
            let status = AudioUnitSetProperty(
                audioUnit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0,
                &deviceID, UInt32(MemoryLayout<AudioDeviceID>.size)
            )
            guard status == noErr else { throw RecordingError.deviceSelection(status) }
        }
        let inputFormat = inputNode.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw RecordingError.invalidFormat
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("transcribe-\(UUID().uuidString).wav")
        // Create audio file with the recording format
        let file = try AVAudioFile(forWriting: url, settings: inputFormat.settings)
        let failure = OSAllocatedUnfairLock<Error?>(initialState: nil)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { buffer, _ in
            do {
                try file.write(from: buffer)
            } catch {
                failure.withLock { if $0 == nil { $0 = error } }
            }
        }
        do {
            engine.prepare()
            try engine.start()
        } catch {
            engine.stop()
            inputNode.removeTap(onBus: 0)
            try? FileManager.default.removeItem(at: url)
            throw error
        }
        audioEngine = engine
        audioFile = file
        writeError = failure
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
        ) { [weak self, weak engine] _ in
            // The notification runs on an audio queue; tear down only on the main actor.
            Task { @MainActor [weak self, weak engine] in
                guard let self, let engine, self.audioEngine === engine, !engine.isRunning else { return }
                self.onInterruption?()
            }
        }
        disconnectObserver = NotificationCenter.default.addObserver(
            forName: AVCaptureDevice.wasDisconnectedNotification, object: nil, queue: nil
        ) { [weak self, weak engine] notification in
            guard let device = notification.object as? AVCaptureDevice,
                  device.uniqueID == recordingUID else { return }
            Task { @MainActor [weak self, weak engine] in
                guard let self, let engine, self.audioEngine === engine else { return }
                self.onInterruption?()
            }
        }
        return url
    }

    func stopRecording() throws {
        guard let engine = audioEngine else { return }
        if let configurationObserver {
            NotificationCenter.default.removeObserver(configurationObserver)
        }
        if let disconnectObserver {
            NotificationCenter.default.removeObserver(disconnectObserver)
        }
        configurationObserver = nil
        disconnectObserver = nil
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        let failure = writeError?.withLock { $0 }
        let frameCount = audioFile?.length ?? 0
        audioEngine = nil
        audioFile = nil
        writeError = nil
        if let failure { throw failure }
        guard frameCount > 0 else { throw RecordingError.noAudio }
    }
}
