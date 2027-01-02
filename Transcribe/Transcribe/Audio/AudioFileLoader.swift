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
    case conversionFailed(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedFile(let detail): return "Could not load audio: \(detail)"
        case .conversionFailed(let detail): return "Could not convert audio: \(detail)"
        }
    }
}

enum AudioFileLoader {
    nonisolated static func loadMono16k(url: URL) throws -> [Float] {
        let file = try AVAudioFile(forReading: url)
        let targetFormat = try mono16kFormat(for: file, url: url)

        guard let converter = AVAudioConverter(from: file.processingFormat, to: targetFormat) else {
            throw AudioFileLoaderError.unsupportedFile(url.lastPathComponent)
        }

        let ratio = 16000.0 / file.processingFormat.sampleRate
        let source = PCMReader(file: file)
        let pcm = try convert(
            using: converter,
            targetFormat: targetFormat,
            source: source,
            capacityHint: Int(Double(file.length) * ratio) + 1024,
            url: url
        )
        return pcm
    }

    private nonisolated static func mono16kFormat(
        for file: AVAudioFile,
        url: URL
    ) throws -> AVAudioFormat {
        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16000,
            channels: 1,
            interleaved: false
        ) else {
            throw AudioFileLoaderError.unsupportedFile(url.lastPathComponent)
        }
        return format
    }

    /// Pulls input through the converter until end-of-stream. A read failure
    /// must not look like end-of-stream: that would return a prefix of the
    /// recording and transcribe it as if it were complete.
    private nonisolated static func convert(
        using converter: AVAudioConverter,
        targetFormat: AVAudioFormat,
        source: PCMReader,
        capacityHint: Int,
        url: URL
    ) throws -> [Float] {
        var pcm: [Float] = []
        pcm.reserveCapacity(capacityHint)
        var done = false
        while !done {
            guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: 1 << 20) else {
                throw AudioFileLoaderError.conversionFailed(url.lastPathComponent)
            }
            var conversionError: NSError?
            let result: AVAudioConverterOutputStatus = converter.convert(
                to: outputBuffer,
                error: &conversionError
            ) { _, status in
                source.next(status)
            }
            if let conversionError {
                throw conversionError
            }
            if let channel = outputBuffer.floatChannelData?[0], outputBuffer.frameLength > 0 {
                pcm.append(contentsOf: UnsafeBufferPointer(start: channel, count: Int(outputBuffer.frameLength)))
            }
            done = result == .endOfStream || (outputBuffer.frameLength == 0 && result != .haveData)
        }
        if let readError = source.error {
            throw readError
        }
        return pcm
    }
}

/// Successive buffers read from a file, remembering why reading stopped.
private final class PCMReader {
    private let file: AVAudioFile
    private(set) var error: Error?

    init(file: AVAudioFile) {
        self.file = file
    }

    func next(_ status: UnsafeMutablePointer<AVAudioConverterInputStatus>) -> AVAudioBuffer? {
        // AVAudioFile.read throws eofErr (-39) at end of file, so stop on
        // position rather than treating that as a read failure.
        guard file.framePosition < file.length else {
            status.pointee = .endOfStream
            return nil
        }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 8192) else {
            status.pointee = .endOfStream
            return nil
        }
        do {
            try file.read(into: buffer)
        } catch {
            self.error = error
            status.pointee = .endOfStream
            return nil
        }
        guard buffer.frameLength > 0 else {
            status.pointee = .endOfStream
            return nil
        }
        status.pointee = .haveData
        return buffer
    }
}
