//
//  AudioRecorder.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//


import AVFoundation
import Combine

class AudioRecorder: ObservableObject {
//    var objectWillChange: ObservableObjectPublisher
    
    private var audioEngine = AVAudioEngine()
    private var audioFile: AVAudioFile?

    func startRecording() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("transcribe-\(UUID().uuidString).wav")
        let inputNode = audioEngine.inputNode
        
        let inputFormat = inputNode.outputFormat(forBus: 0)
        // Create audio file with the recording format
        audioFile = try AVAudioFile(forWriting: url, settings: inputFormat.settings)
      
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { buffer, _ in
            try? self.audioFile?.write(from: buffer)
        }
        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            audioFile = nil
            try? FileManager.default.removeItem(at: url)
            throw error
        }
        return url
    }

    func stopRecording() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        audioFile = nil
    }
}
