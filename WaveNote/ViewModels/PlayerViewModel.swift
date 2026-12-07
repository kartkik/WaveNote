import Foundation

@Observable
final class PlayerViewModel {
    private let player = AudioPlayerService()

    var isPlaying: Bool { player.isPlaying }
    var currentRecording: Recording? { player.currentRecording }
    var errorMessage: String? {
        get { player.errorMessage }
        set { player.errorMessage = newValue }
    }

    var position: TimeInterval { player.position }
    var duration: TimeInterval { player.duration }
    var speed: Float {
        get { player.speed }
        set { player.speed = newValue }
    }

    func play(_ recording: Recording, at time: TimeInterval = 0) {
        player.play(recording, at: time)
    }

    func seek(_ recording: Recording, to time: TimeInterval) {
        if currentRecording?.id == recording.id {
            player.seek(to: time)
        } else {
            play(recording, at: time)
        }
    }

    func togglePlayPause() {
        if isPlaying {
            player.pause()
        } else {
            player.resume()
        }
    }

    func handleInterruption() {
        if isPlaying { player.pause() }
    }

    func stop() {
        player.stop()
    }
}
