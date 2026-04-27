import AVFoundation
import Foundation

// Ring buffer holding 30 s of mono PCM audio at 16 kHz.
// On anomaly: dumps the buffer to a WAV, base64-encodes it.
@Observable
class AudioBuffer {
    private(set) var isRunning = false

    private let engine = AVAudioEngine()
    private var ringBuffer: [Float] = []
    private var writeIndex = 0

    private let sampleRate = AudioConfig.sampleRate
    private let channelCount = Int(AudioConfig.channels)
    private var capacity: Int { Int(AudioConfig.sampleRate * SessionTiming.audioBufferSeconds) }

    // MARK: - Lifecycle

    func start() {
        guard !isRunning else { return }
        ringBuffer = Array(repeating: 0, count: capacity)

        let inputNode = engine.inputNode
        let recordingFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: UInt32(channelCount),
            interleaved: false
        )!

        inputNode.installTap(onBus: 0, bufferSize: 4096, format: recordingFormat) { [weak self] buffer, _ in
            self?.consume(buffer)
        }

        do {
            try engine.start()
            isRunning = true
        } catch {
            engine.inputNode.removeTap(onBus: 0)
        }
    }

    func stop() {
        guard isRunning else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        ringBuffer.removeAll()
        writeIndex = 0
        isRunning = false
    }

    // MARK: - Read

    func captureLastNSeconds(_ seconds: TimeInterval) async -> String? {
        let sampleCount = Int(min(seconds, SessionTiming.audioBufferSeconds) * sampleRate)
        let samples = orderedSamples(count: sampleCount)
        return await encodeToBase64WAV(samples: samples, sampleRate: sampleRate)
    }

    // MARK: - Internal write

    private func consume(_ buffer: AVAudioPCMBuffer) {
        guard let channel = buffer.floatChannelData?[0] else { return }
        let frameCount = Int(buffer.frameLength)
        for i in 0..<frameCount {
            ringBuffer[writeIndex % capacity] = channel[i]
            writeIndex += 1
        }
    }

    private func orderedSamples(count: Int) -> [Float] {
        let filled = min(writeIndex, capacity)
        if filled < capacity {
            return Array(ringBuffer[max(0, filled - count)..<filled])
        }
        let start = writeIndex % capacity
        var ordered: [Float] = []
        ordered.reserveCapacity(capacity)
        ordered.append(contentsOf: ringBuffer[start...])
        ordered.append(contentsOf: ringBuffer[..<start])
        let trim = max(0, ordered.count - count)
        return Array(ordered[trim...])
    }

    // MARK: - WAV encoding

    private func encodeToBase64WAV(samples: [Float], sampleRate: Double) async -> String? {
        guard !samples.isEmpty else { return nil }

        let pcm16 = samples.map { sample -> Int16 in
            let clamped = max(-1.0, min(1.0, sample))
            return Int16(clamped * 32767)
        }

        var data = Data()
        let dataSize = UInt32(pcm16.count * 2)
        let sampleRateU = UInt32(sampleRate)
        let byteRate = sampleRateU * 2
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 16

        func append<T: FixedWidthInteger>(_ value: T) {
            var le = value.littleEndian
            data.append(contentsOf: withUnsafeBytes(of: &le) { Array($0) })
        }

        // RIFF header
        data.append(contentsOf: "RIFF".utf8)
        append(UInt32(36 + dataSize))
        data.append(contentsOf: "WAVE".utf8)
        // fmt chunk
        data.append(contentsOf: "fmt ".utf8)
        append(UInt32(16))
        append(UInt16(1)) // PCM
        append(numChannels)
        append(sampleRateU)
        append(byteRate)
        append(UInt16(numChannels * bitsPerSample / 8))
        append(bitsPerSample)
        // data chunk
        data.append(contentsOf: "data".utf8)
        append(dataSize)
        pcm16.forEach { append($0) }

        return data.base64EncodedString()
    }
}
