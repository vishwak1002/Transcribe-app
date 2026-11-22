//
//  TranscribeTests.swift
//  TranscribeTests
//
//  Created by Karnati Vishwasai on 26/01/26.
//

import Testing
import AVFoundation
import CoreAudio
@testable import Transcribe

@MainActor
struct TranscribeTests {

    @Test func systemDefaultDoesNotPinADevice() throws {
        #expect(try AudioRecorder.inputDeviceID(for: "") == nil)
    }

    @Test func disconnectedMicrophoneDoesNotFallBackToAnotherDevice() {
        do {
            _ = try AudioRecorder.inputDeviceID(for: "transcribe-test-missing-microphone")
            Issue.record("A disconnected microphone must report an error.")
        } catch AudioRecorder.RecordingError.microphoneUnavailable {
            // Expected: never silently record from a different microphone.
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test func discoveredMicrophoneUIDsResolveToCoreAudioDevices() throws {
        for microphone in AudioRecorder.microphones() {
            let resolved = try AudioRecorder.inputDeviceID(for: microphone.uniqueID)
            let deviceID = try #require(resolved)
            #expect(deviceID != kAudioObjectUnknown)
        }
    }

    @Test func stoppingBeforeStartingIsSafeAndRepeatable() throws {
        let recorder = AudioRecorder()
        try recorder.stopRecording()
        try recorder.stopRecording()
    }

    @Test func microphonePermissionIsCheckedBeforeOpeningTheDevice() throws {
        guard AVCaptureDevice.authorizationStatus(for: .audio) != .authorized else { return }
        let recorder = AudioRecorder()
        do {
            _ = try recorder.startRecording()
            Issue.record("Recording must require microphone permission.")
        } catch AudioRecorder.RecordingError.microphonePermission {
            try recorder.stopRecording()
        }
    }

}
