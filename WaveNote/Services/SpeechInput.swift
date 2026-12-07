import AVFoundation
import os
import Speech

nonisolated final class SpeechInput: Sendable {
    private struct State {
        let file: AVAudioFile?
        var request: SFSpeechAudioBufferRecognitionRequest?
        var frames: AVAudioFramePosition = 0
        var speechFrames: AVAudioFramePosition = 0
        var reachedLimit = false
        var collectsLocalAudio = false
        var retainsPreviewAudio = false
        var audibleFrames: AVAudioFramePosition = 0
        var localSamples: [Float] = []
        var level: Float = 0
        var writeFailed = false
    }

    private let state: OSAllocatedUnfairLock<State>
    let sampleRate: Double
    private let frameLimit: AVAudioFramePosition?
    private let onLimit: @Sendable () -> Void

    init(file: AVAudioFile?, sampleRate: Double, frameLimit: AVAudioFramePosition?, onLimit: @escaping @Sendable () -> Void) {
        self.state = OSAllocatedUnfairLock(uncheckedState: State(file: file))
        self.sampleRate = sampleRate
        self.frameLimit = frameLimit
        self.onLimit = onLimit
    }

    var duration: TimeInterval { state.withLockUnchecked { Double($0.frames) / sampleRate } }
    var level: Float { state.withLockUnchecked { $0.level } }
    var writeFailed: Bool { state.withLockUnchecked { $0.writeFailed } }
    var reachedLimit: Bool { state.withLockUnchecked { $0.reachedLimit } }

    var isWaitingOnAudibleSpeech: Bool {
        state.withLockUnchecked {
            Double($0.speechFrames) >= sampleRate * 5 && Double($0.audibleFrames) >= sampleRate
        }
    }

    func retainPreviewAudio() {
        state.withLockUnchecked { $0.retainsPreviewAudio = true }
    }

    func discardPreviewAudio() {
        state.withLockUnchecked {
            guard $0.retainsPreviewAudio else { return }
            $0.retainsPreviewAudio = false
            $0.localSamples.removeAll()
        }
    }

    func setRequest(_ request: SFSpeechAudioBufferRecognitionRequest?) {
        state.withLockUnchecked { $0.request = request }
    }

    func enableLocalCaptions() {
        state.withLockUnchecked {
            $0.request = nil
            $0.retainsPreviewAudio = false
            $0.collectsLocalAudio = true
        }
    }

    func disableLocalCaptions() {
        state.withLockUnchecked {
            $0.collectsLocalAudio = false
            $0.localSamples.removeAll()
        }
    }

    func takeLocalSamples(flush: Bool) -> [Float] {
        state.withLockUnchecked { state in
            let block = Int(sampleRate * 3)
            guard state.localSamples.count >= block || flush else { return [] }
            let count = min(state.localSamples.count, block)
            let result = Array(state.localSamples.prefix(count))
            state.localSamples.removeFirst(count)
            return result
        }
    }

    var tap: AVAudioNodeTapBlock { { [self] buffer, _ in append(buffer) } }

    private func append(_ buffer: AVAudioPCMBuffer) {
        let hitLimit = state.withLockUnchecked { state in
            if !state.writeFailed {
                do {
                    try state.file?.write(from: buffer)
                    state.frames += AVAudioFramePosition(buffer.frameLength)
                } catch {
                    state.writeFailed = true
                }
            }
            var hitLimit = false
            if (state.request != nil || state.collectsLocalAudio) && !state.reachedLimit {
                let count = AVAudioFramePosition(buffer.frameLength)
                let remaining = frameLimit.map { max(0, $0 - state.speechFrames) } ?? count
                let allowed = min(count, remaining)
                if state.collectsLocalAudio, let channel = buffer.floatChannelData?[0] {
                    // Keep buffering bounded if the decoder is slower than the microphone.
                    let capacity = max(0, Int(sampleRate * 30) - state.localSamples.count)
                    let accepted = min(Int(allowed), capacity)
                    for index in 0..<accepted { state.localSamples.append(channel[index * buffer.stride]) }
                    state.speechFrames += allowed
                } else if let request = state.request, allowed == count {
                    request.append(buffer)
                    state.speechFrames += count
                    if state.retainsPreviewAudio, let channel = buffer.floatChannelData?[0] {
                        let frames = Int(count)
                        let capacity = Int(sampleRate * 6)
                        let excess = max(0, state.localSamples.count + frames - capacity)
                        state.localSamples.removeFirst(min(excess, state.localSamples.count))
                        for index in 0..<frames { state.localSamples.append(channel[index * buffer.stride]) }
                    }
                }

                if frameLimit != nil && remaining <= count {
                    state.reachedLimit = true
                    state.request?.endAudio()
                    state.request = nil
                    hitLimit = true
                }
            }
            if let channel = buffer.floatChannelData?[0], buffer.frameLength > 0 {
                let count = Int(buffer.frameLength)
                let stride = buffer.stride
                let power = (0..<count).reduce(Float.zero) { power, index in
                    let sample = channel[index * stride]
                    return power + sample * sample
                } / Float(count)
                if state.retainsPreviewAudio && power > 0.0001 {
                    state.audibleFrames += AVAudioFramePosition(count)
                }
                state.level = max(0, (10 * log10(max(power, 0.000_001)) + 60) / 60)
            }
            return hitLimit
        }
        if hitLimit { onLimit() }
    }
}
