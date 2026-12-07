import AVFoundation

enum WaveformReader {
    nonisolated static func samples(at url: URL, count: Int = 48) throws -> [Float] {
        let file = try AVAudioFile(forReading: url)
        guard file.length > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4_096) else { return [] }
        var peaks: [Float] = []
        for index in 0..<count {
            try Task.checkCancellation()
            file.framePosition = file.length * Int64(index) / Int64(count)
            try file.read(into: buffer)
            guard let channel = buffer.floatChannelData?[0] else { return [] }
            var peak: Float = 0
            for sample in 0..<Int(buffer.frameLength) {
                peak = max(peak, abs(channel[sample]))
            }
            peaks.append(peak)
        }
        let maxPeak = max(peaks.max() ?? 0, 0.001)
        return peaks.map { min(1, $0 / maxPeak) }
    }
}
