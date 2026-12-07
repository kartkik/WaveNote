import AVFoundation
import Foundation

@Observable
final class AudioRecorderService: NSObject, AVAudioRecorderDelegate {
    private var audioRecorder: AVAudioRecorder?
    private(set) var isPaused = false
    var onFailure: ((Error) -> Void)?

    var duration: TimeInterval { audioRecorder?.currentTime ?? 0 }

    var meteringLevel: Float {
        guard let audioRecorder, audioRecorder.isRecording else { return 0 }
        audioRecorder.updateMeters()
        return max(0, (audioRecorder.averagePower(forChannel: 0) + 60) / 60)
    }

    func startRecording(to url: URL) throws {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
            try session.setActive(true)
            let standardQuality = UserDefaults.standard.string(forKey: "recordingQuality") == "Standard"
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: standardQuality ? 24000.0 : 44100.0,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: (standardQuality ? AVAudioQuality.medium : AVAudioQuality.high).rawValue
            ]
            let recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder.delegate = self
            recorder.isMeteringEnabled = true
            guard recorder.record() else { throw CaptureError.couldNotRecord }
            audioRecorder = recorder
        } catch {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }

    func stopRecording() -> URL? {
        guard let recorder = audioRecorder else { return nil }
        audioRecorder = nil
        isPaused = false
        recorder.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        return recorder.url
    }

    func pauseRecording() {
        audioRecorder?.pause()
        isPaused = true
    }

    func resumeRecording() throws {
        try AVAudioSession.sharedInstance().setActive(true)
        guard audioRecorder?.record() == true else { throw CaptureError.couldNotRecord }
        isPaused = false
    }

    func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
        fail(recorder, error: error ?? CaptureError.couldNotRecord)
    }

    func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        guard !flag else { return }
        fail(recorder, error: CaptureError.couldNotRecord)
    }

    private func fail(_ recorder: AVAudioRecorder, error: Error) {
        guard audioRecorder === recorder else { return }
        _ = stopRecording()
        onFailure?(error)
    }

    private enum CaptureError: LocalizedError {
        case couldNotRecord

        var errorDescription: String? { "The audio recorder could not record." }
    }
}
