import AVFoundation
import Foundation

@Observable
final class AudioPlayerService: NSObject, AVAudioPlayerDelegate {
    private(set) var isPlaying = false
    private(set) var currentRecording: Recording?
    var errorMessage: String?

    private var audioPlayer: AVAudioPlayer?

    var duration: TimeInterval { audioPlayer?.duration ?? 0 }
    var position: TimeInterval { audioPlayer?.currentTime ?? 0 }
    var speed: Float = 1 {
        didSet { audioPlayer?.rate = speed }
    }

    func seek(to time: TimeInterval) {
        audioPlayer?.currentTime = min(max(time, 0), duration)
    }

    func play(_ recording: Recording, at time: TimeInterval = 0) {
        guard let url = recording.url else { return }
        stop()
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.enableRate = true
            player.rate = speed
            audioPlayer = player
            seek(to: time)
            currentRecording = recording
            resume()
        } catch {
            errorMessage = "Could not open the audio recording. \(error.localizedDescription)"
        }
    }

    func pause() {
        audioPlayer?.pause()
        isPlaying = false
        deactivateSession()
    }

    func resume() {
        guard let audioPlayer else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            guard audioPlayer.play() else {
                deactivateSession()
                errorMessage = "Could not play the audio recording."
                return
            }
            isPlaying = true
        } catch {
            errorMessage = "Could not play the audio recording. \(error.localizedDescription)"
        }
    }

    func stop() {
        guard let audioPlayer else { return }
        audioPlayer.stop()
        self.audioPlayer = nil
        isPlaying = false
        currentRecording = nil
        deactivateSession()
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard audioPlayer === player else { return }
        stop()
        if !flag { errorMessage = "Playback ended before the recording finished." }
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        guard audioPlayer === player else { return }
        stop()
        errorMessage = error?.localizedDescription ?? "Could not decode the audio recording."
    }

    private func deactivateSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
