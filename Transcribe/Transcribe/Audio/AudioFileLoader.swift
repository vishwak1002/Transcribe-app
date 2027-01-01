//
//  AudioFileLoader.swift
//  Transcribe
//
//  Loads an audio file (the recorder's WAV, at whatever sample rate /
//  channel count the microphone produced) and converts it to the
//  mono 16 kHz float PCM that TinyASR expects.
//

import AVFoundation
import Foundation

enum AudioFileLoaderError: LocalizedError {
    case unsupportedFile(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedFile(let detail): return "Could not load audio: \(detail)"
        }
    }
}

enum AudioFileLoader {
    nonisolated static func loadMono16k(url: URL) throws -> [Float] {
        let file = try AVAudioFile(forReading: url)

        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16000,
            channels: 1,
            interleaved: false
        ), let converter = AVAudioConverter(from: file.processingFormat, to: targetFormat) else {
            throw AudioFileLoaderError.unsupportedFile(url.lastPathComponent)
        }

        let ratio = 16000.0 / file.processingFormat.sampleRate
        var pcm: [Float] = []
        pcm.reserveCapacity(Int(Double(file.length) * ratio) + 1024)

        // The converter pulls input through this block until end-of-stream;
        // feed it successive buffers read straight from the file.
        var inputEnded = false
        let nextInput: (UnsafeMutablePointer<AVAudioConverterInputStatus>) -> AVAudioBuffer? = { status in
            guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 8192) else {
                inputEnded = true
                status.pointee = .endOfStream
                return nil
            }
            do {
                try file.read(into: buffer)
            } catch {
                inputEnded = true
                status.pointee = .endOfStream
                return nil
            }
            if buffer.frameLength == 0 {
                inputEnded = true
                status.pointee = .endOfStream
                return nil
            }
            status.pointee = .haveData
            return buffer
        }

        while !inputEnded {
            guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: 1 << 20) else { break }
            let result = converter.convert(to: outputBuffer, error: nil) { _, status in
                nextInput(status)
            }
            if let channel = outputBuffer.floatChannelData?[0], outputBuffer.frameLength > 0 {
                pcm.append(contentsOf: UnsafeBufferPointer(start: channel, count: Int(outputBuffer.frameLength)))
            }
            if result == .endOfStream || (outputBuffer.frameLength == 0 && result != .haveData) {
                break
            }
        }
        return pcm
    }
}
