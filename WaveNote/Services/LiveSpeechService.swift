import AVFoundation
import Foundation
import Speech

@Observable
final class LiveSpeechService {
    private(set) var text = ""
    private(set) var status: String?
    private(set) var isRunning = false
    private(set) var isTrialCapture = false
    private(set) var trialLimitReached = false
    private(set) var isUsingLocalCaptions = false

    private let engine = AVAudioEngine()
    private var input: SpeechInput?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var captionTask: Task<Void, Never>?
    private var localCaptionsFinished = false
    private var previewWatchdog: Task<Void, Never>?
    private var unusedPermit: TranscriptionAccess.Permit?
    private var preferredLanguage: String?
    private var localModelSelected = false
    private var recognizer: SFSpeechRecognizer?
    private var captureID = UUID()
    private var sessionID = UUID()
    private var hasTap = false
    private var isFinishing = false
    private var gotFinalResult = false
    private var accumulated = ""
    private(set) var url: URL?
    var duration: TimeInterval { input?.duration ?? 0 }
    var level: Float { input?.level ?? 0 }
    var writeFailed: Bool { input?.writeFailed ?? false }

    func prepare() async throws {
        await SubscriptionStore.shared.start()
        guard TranscriptionAccess.shared.canStart else {
            throw TranscriptionAccess.AccessError.subscriptionRequired
        }
        recognizer = nil
        localModelSelected = false
        let language = UserDefaults.standard.string(forKey: "transcriptLanguage")
        preferredLanguage = language?.isEmpty == false ? language : nil
        let preferred = preferredLanguage.map { Locale(identifier: $0) } ?? .current
        let code = preferred.language.languageCode
        let alternatives = SFSpeechRecognizer.supportedLocales()
            .filter { $0.identifier != preferred.identifier && $0.language.languageCode == code }
            .sorted {
                let currentRegion = Locale.current.region
                let leftIsCurrent = $0.region == currentRegion
                let rightIsCurrent = $1.region == currentRegion
                return leftIsCurrent == rightIsCurrent ? $0.identifier < $1.identifier : leftIsCurrent
            }

        let onDevice = ([preferred] + alternatives).lazy
            .compactMap { SFSpeechRecognizer(locale: $0) }
            .first(where: { $0.supportsOnDeviceRecognition })
        if let onDevice {
            let permission = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { @Sendable status in continuation.resume(returning: status) }
            }
            if permission == .authorized, onDevice.isAvailable {
                recognizer = onDevice
                return
            }
            if permission != .authorized && !TranscriptionService.shared.isPrepared {
                throw LiveError.speechPermission
            }
        }

        guard TranscriptionService.shared.isPrepared else { throw LiveError.offlineUnavailable }
        localModelSelected = true
    }

    func start(savingTo url: URL? = nil) throws {
        guard recognizer != nil || localModelSelected else { throw LiveError.offlineUnavailable }
        let access = TranscriptionAccess.shared
        let permit = try access.reserve(hasSubscription: SubscriptionStore.shared.hasSubscription)
        unusedPermit = permit
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
            try session.setActive(true)
            let node = engine.inputNode
            let format = node.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else { throw LiveError.noInput }
            let file = try url.map { try AVAudioFile(forWriting: $0, settings: format.settings,
                                                     commonFormat: format.commonFormat, interleaved: format.isInterleaved) }
            let currentSessionID = UUID()
            sessionID = currentSessionID
            let frameLimit = permit.isTrial
                ? AVAudioFramePosition(TranscriptionAccess.trialDuration * format.sampleRate)
                : nil
            let input = SpeechInput(file: file, sampleRate: format.sampleRate, frameLimit: frameLimit) { [weak self] in
                Task { @MainActor [weak self] in
                    guard let self, self.sessionID == currentSessionID else { return }
                    self.trialLimitReached = true
                }
            }
            self.input = input
            self.url = url
            text = ""
            accumulated = ""
            status = nil
            isFinishing = false
            gotFinalResult = false
            isTrialCapture = permit.isTrial
            trialLimitReached = false
            node.installTap(onBus: 0, bufferSize: 1_024, format: format, block: input.tap)
            hasTap = true
            try engine.start()
            isRunning = true
            if let recognizer {
                if TranscriptionService.shared.isPrepared {
                    input.retainPreviewAudio()
                    watchForMissingPreview(input: input, session: currentSessionID)
                }
                beginRecognition(with: recognizer)
            } else {
                startLocalCaptions(input: input, session: currentSessionID)
            }
        } catch {
            _ = stop()
            if let url { try? FileManager.default.removeItem(at: url) }
            throw error
        }
    }

    func pause() {
        engine.pause()
    }

    func resume() throws {
        try AVAudioSession.sharedInstance().setActive(true)
        try engine.start()
    }

    func finishTranscribing() async {
        guard isRunning, !isFinishing else { return }
        isFinishing = true
        previewWatchdog?.cancel()
        engine.pause()
        if let captionTask {
            for _ in 0..<80 where !localCaptionsFinished && !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
            }
            if !localCaptionsFinished {
                captionTask.cancel()
                status = "Some audio was still being transcribed when the preview closed."
            }
            return
        }
        input?.setRequest(nil)
        if input?.reachedLimit != true { request?.endAudio() }
        for _ in 0..<12 where !gotFinalResult && status == nil && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    @discardableResult
    func stop() -> URL? {
        captureID = UUID()
        sessionID = UUID()
        if hasTap {
            engine.inputNode.removeTap(onBus: 0)
            hasTap = false
        }
        engine.stop()
        if input?.reachedLimit != true { request?.endAudio() }
        task?.cancel()
        captionTask?.cancel()
        captionTask = nil
        previewWatchdog?.cancel()
        previewWatchdog = nil
        isUsingLocalCaptions = false
        if let unusedPermit {
            TranscriptionAccess.shared.release(unusedPermit)
            self.unusedPermit = nil
        }
        request = nil
        task = nil
        input = nil
        isRunning = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        defer { url = nil }
        return url
    }

    private func beginRecognition(with recognizer: SFSpeechRecognizer) {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        let id = UUID()
        captureID = id
        self.request = request
        input?.setRequest(request)
        task = recognizer.recognitionTask(with: request) { @Sendable [weak self] result, error in
            let partial = result?.bestTranscription.formattedString
            let final = result?.isFinal == true
            let failed = error != nil
            Task { @MainActor [weak self] in
                guard let self, self.captureID == id else { return }
                if let partial {
                    self.publish([self.accumulated, partial].filter { !$0.isEmpty }.joined(separator: " "))
                }
                if failed {
                    self.input?.setRequest(nil)
                    if !self.isFinishing, let input = self.input, !input.reachedLimit, TranscriptionService.shared.isPrepared {
                        self.startLocalCaptions(input: input, session: self.sessionID)
                    } else {
                        self.status = "Speech recognition stopped. Your audio is still available if you are recording."
                    }
                } else if final {
                    if self.isFinishing || self.input?.reachedLimit == true {
                        self.gotFinalResult = true
                    } else if let recognizer = self.recognizer {
                        self.accumulated = self.text
                        self.beginRecognition(with: recognizer)
                    }
                }
            }
        }
    }

    private func watchForMissingPreview(input: SpeechInput, session: UUID) {
        previewWatchdog = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard let self, !Task.isCancelled, self.sessionID == session,
                      !self.isFinishing, self.text.isEmpty, !input.reachedLimit else { return }
                if input.isWaitingOnAudibleSpeech {
                    self.startLocalCaptions(input: input, session: session)
                    return
                }
            }
        }
    }

    private func startLocalCaptions(input: SpeechInput, session: UUID) {
        guard captionTask == nil else { return }
        previewWatchdog?.cancel()
        previewWatchdog = nil
        captureID = UUID()
        task?.cancel()
        task = nil
        request = nil
        input.enableLocalCaptions()
        isUsingLocalCaptions = true
        localCaptionsFinished = false
        status = nil
        let language = preferredLanguage
        captionTask = Task { @MainActor [weak self] in
            defer {
                if let self, self.sessionID == session { self.localCaptionsFinished = true }
            }
            while !Task.isCancelled, let self, self.sessionID == session {
                let drain = self.isFinishing || input.reachedLimit
                let samples = input.takeLocalSamples(flush: drain)
                if samples.isEmpty {
                    if drain { return }
                    try? await Task.sleep(for: .milliseconds(150))
                    continue
                }
                do {
                    let phrase = try await TranscriptionService.shared.liveCaption(
                        samples: samples, sampleRate: input.sampleRate, language: language
                    )
                    guard self.sessionID == session, !Task.isCancelled else { return }
                    if !phrase.isEmpty {
                        self.publish([self.text, phrase].filter { !$0.isEmpty }.joined(separator: " "))
                    }
                } catch {
                    if !Task.isCancelled, self.sessionID == session {
                        self.status = "Could not continue live transcription. Check the transcription model in Settings."
                        input.disableLocalCaptions()
                    }
                    return
                }
            }
        }
    }

    private func publish(_ caption: String) {
        guard !caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if let permit = unusedPermit {
            do {
                try TranscriptionAccess.shared.consume(permit)
                unusedPermit = nil
            } catch {
                status = error.localizedDescription
                input?.setRequest(nil)
                input?.disableLocalCaptions()
                captionTask?.cancel()
                captureID = UUID()
                return
            }
        }
        input?.discardPreviewAudio()
        text = caption
    }

    private enum LiveError: LocalizedError {
        case speechPermission, offlineUnavailable, noInput

        var errorDescription: String? {
            switch self {
            case .speechPermission: "Allow Speech Recognition in iOS Settings to use live transcription."
            case .offlineUnavailable: "Live speech recognition is unavailable. Download a transcription model in Settings to use offline captions."
            case .noInput: "The microphone input is unavailable."
            }
        }
    }
}
