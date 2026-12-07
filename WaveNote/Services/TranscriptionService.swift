import AVFoundation
import Foundation
import WhisperKit

protocol LocalTranscribing {
    func transcribe(url: URL, language: String?, allowTrial: Bool) async throws -> (text: String, language: String?, segments: [TranscriptSegment], isTrial: Bool)
}

@Observable
final class TranscriptionService {
    static let shared = TranscriptionService()

    private var pipe: (model: TranscriptionModel, engine: WhisperKit)?
    private var loading: Task<WhisperKit, Error>?
    private var inferenceTail: Task<Void, Never>?
    private var transcriptionUsers: [TranscriptionModel: Int] = [:]
    private var cache: URL { URL.applicationSupportDirectory.appending(path: "VoicePadModels", directoryHint: .isDirectory) }
    private var selectionFile: URL { cache.appending(path: "selected-model") }
    private var legacyMarker: URL { cache.appending(path: "whisper-location") }

    private(set) var selectedModel: TranscriptionModel = .base
    private(set) var activeModel: TranscriptionModel?
    private(set) var installedModels: Set<TranscriptionModel> = []
    private(set) var installingModel: TranscriptionModel?
    private(set) var progress: Double?
    private(set) var preparingFiles = false
    private(set) var errorMessage: String?
    private var installID: UUID?

    var isPrepared: Bool { activeModel != nil }
    var isPreparing: Bool { installingModel != nil }

    private init() {
        installedModels = Set(TranscriptionModel.allCases.filter {
            Self.hasModelFiles($0, in: cache) && Self.hasMarker($0, in: cache)
        })
        if let saved = try? String(contentsOf: selectionFile, encoding: .utf8),
           let model = TranscriptionModel(rawValue: saved) {
            selectedModel = model
            if installedModels.contains(model) { activeModel = model }
        } else if FileManager.default.fileExists(atPath: legacyMarker.path(percentEncoded: false)),
                  Self.hasModelFiles(.base, in: cache) {
            installedModels.insert(.base)
            activeModel = .base
        }
    }

    func prepare(_ requested: TranscriptionModel? = nil, redownload: Bool = false) async throws {
        guard !isPreparing else { return }
        let model = requested ?? selectedModel
        if redownload, transcriptionUsers[model, default: 0] > 0 {
            errorMessage = TranscriptionError.modelInUse.localizedDescription
            throw TranscriptionError.modelInUse
        }
        installingModel = model
        let id = UUID()
        installID = id
        progress = nil
        preparingFiles = false
        errorMessage = nil
        defer {
            installingModel = nil
            installID = nil
            progress = nil
            preparingFiles = false
        }

        do {
            try configureCache()
            if redownload { try discardFiles(for: model) }

            let folder: URL
            if Self.hasModelFiles(model, in: cache) {
                folder = model.folder(in: cache)
            } else {
                folder = try await WhisperKit.download(variant: model.variant, downloadBase: cache) { [weak self] value in
                    let fraction = value.fractionCompleted
                    Task { @MainActor [weak self] in
                        guard self?.installID == id, self?.preparingFiles == false else { return }
                        self?.progress = min(max(fraction, 0), 1)
                    }
                }
            }
            try Task.checkCancellation()
            preparingFiles = true
            let engine: WhisperKit
            if let pipe, pipe.model == model {
                engine = pipe.engine
            } else if model == activeModel, let loading {
                engine = try await loading.value
            } else {
                engine = try await Self.openModel(at: folder, tokenizerCache: cache)
            }
            try Task.checkCancellation()
            try model.rawValue.write(to: marker(for: model), atomically: true, encoding: .utf8)
            try model.rawValue.write(to: selectionFile, atomically: true, encoding: .utf8)
            installedModels.insert(model)
            selectedModel = model
            activeModel = model
            pipe = (model, engine)
        } catch {
            if Task.isCancelled { throw CancellationError() }
            let reason = preparingFiles ? TranscriptionError.modelCouldNotOpen : .modelDownloadFailed
            errorMessage = reason.localizedDescription
            throw reason
        }
    }

    private func model() async throws -> WhisperKit {
        guard let activeModel else { throw TranscriptionError.modelNotLoaded }
        if let pipe, pipe.model == activeModel { return pipe.engine }
        if let loading { return try await loading.value }
        let folder = activeModel.folder(in: cache)
        let tokenizerCache = cache
        let operation = Task {
            try await Self.openModel(at: folder, tokenizerCache: tokenizerCache)
        }
        loading = operation
        defer { loading = nil }
        do {
            let engine = try await operation.value
            if self.activeModel == activeModel { pipe = (activeModel, engine) }
            return engine
        } catch {
            if self.activeModel == activeModel {
                self.activeModel = nil
                installedModels.remove(activeModel)
                try? FileManager.default.removeItem(at: marker(for: activeModel))
                if activeModel == .base { try? FileManager.default.removeItem(at: legacyMarker) }
                errorMessage = TranscriptionError.modelCouldNotOpen.localizedDescription
            }
            if Task.isCancelled { throw CancellationError() }
            throw TranscriptionError.modelCouldNotOpen
        }
    }

    private static func openModel(at folder: URL, tokenizerCache: URL) async throws -> WhisperKit {
        try await WhisperKit(modelFolder: TranscriptionModel.localPath(folder), tokenizerFolder: tokenizerCache,
                             verbose: false, prewarm: false, load: true, download: false)
    }

    private func configureCache() throws {
        var directory = cache
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try directory.setResourceValues(attributes)
    }

    private static func hasModelFiles(_ model: TranscriptionModel, in cache: URL) -> Bool {
        let folder = model.folder(in: cache)
        return ["AudioEncoder", "TextDecoder", "MelSpectrogram"].allSatisfy { name in
            let weights = folder.appending(path: "\(name).mlmodelc/weights/weight.bin")
            return FileManager.default.fileExists(atPath: TranscriptionModel.localPath(weights))
        }
    }

    private static func hasMarker(_ model: TranscriptionModel, in cache: URL) -> Bool {
        FileManager.default.fileExists(atPath: TranscriptionModel.localPath(cache.appending(path: "installed-\(model.rawValue)")))
    }

    private func marker(for model: TranscriptionModel) -> URL {
        cache.appending(path: "installed-\(model.rawValue)")
    }

    func hasDownloadedFiles(for model: TranscriptionModel) -> Bool {
        FileManager.default.fileExists(atPath: TranscriptionModel.localPath(model.folder(in: cache)))
    }

    private func discardFiles(for model: TranscriptionModel) throws {
        if activeModel == model {
            activeModel = nil
            pipe = nil
        }
        installedModels.remove(model)
        for url in [model.folder(in: cache), model.tokenizerFolder(in: cache), marker(for: model), model == .base ? legacyMarker : nil].compactMap({ $0 }) {
            if FileManager.default.fileExists(atPath: TranscriptionModel.localPath(url)) {
                try FileManager.default.removeItem(at: url)
            }
        }
    }
}

extension TranscriptionService: LocalTranscribing {
    func transcribe(url: URL, language: String?, allowTrial: Bool) async throws -> (text: String, language: String?, segments: [TranscriptSegment], isTrial: Bool) {
        await SubscriptionStore.shared.start()
        if !allowTrial && !SubscriptionStore.shared.hasSubscription {
            throw TranscriptionAccess.AccessError.subscriptionRequired
        }
        let access = TranscriptionAccess.shared
        let permit = try access.reserve(hasSubscription: SubscriptionStore.shared.hasSubscription)
        defer { access.release(permit) }

        guard let selected = activeModel else { throw TranscriptionError.modelNotLoaded }
        transcriptionUsers[selected, default: 0] += 1
        defer { transcriptionUsers[selected, default: 0] -= 1 }
        let model = try await model()
        var preview: URL?
        defer {
            if let preview { try? FileManager.default.removeItem(at: preview) }
        }
        if permit.isTrial {
            preview = try await makeTrialPreview(of: url)
        }
        try Task.checkCancellation()
        let options = DecodingOptions(task: .transcribe, language: language, detectLanguage: language == nil,
                                      skipSpecialTokens: true, chunkingStrategy: .vad)
        let results: [TranscriptionResult]
        do {
            let path = TranscriptionModel.localPath(preview ?? url)
            results = try await runInference {
                try await model.transcribe(audioPath: path, decodeOptions: options)
            }
        } catch {
            if Task.isCancelled { throw CancellationError() }
            throw TranscriptionError.couldNotTranscribe
        }
        let text = results.map(\.text).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw TranscriptionError.noSpeech }
        try Task.checkCancellation()
        try access.consume(permit)
        let segments = results.flatMap(\.segments).map {
            TranscriptSegment(time: Double($0.start), text: $0.text.trimmingCharacters(in: .whitespacesAndNewlines), end: Double($0.end))
        }.filter { !$0.text.isEmpty }
        return (text, results.first?.language, segments, permit.isTrial)
    }

    func liveCaption(samples: [Float], sampleRate: Double, language: String?) async throws -> String {
        guard let selected = activeModel else { throw TranscriptionError.modelNotLoaded }
        guard samples.contains(where: { abs($0) > 0.005 }) else { return "" }
        transcriptionUsers[selected, default: 0] += 1
        defer { transcriptionUsers[selected, default: 0] -= 1 }
        let engine = try await model()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { throw TranscriptionError.couldNotTranscribe }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { source in
            if let base = source.baseAddress { channel.update(from: base, count: source.count) }
        }
        guard let resampled = AudioProcessor.resampleAudio(fromBuffer: buffer, toSampleRate: 16_000, channelCount: 1) else {
            throw TranscriptionError.couldNotTranscribe
        }
        let audio = AudioProcessor.convertBufferToArray(buffer: resampled)
        let options = DecodingOptions(task: .transcribe, language: language, detectLanguage: language == nil,
                                      skipSpecialTokens: true)
        let results = try await runInference { try await engine.transcribe(audioArray: audio, decodeOptions: options) }
        return results.map(\.text).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // The live preview and the saved-recording queue share the currently loaded decoder.
    private func runInference<T>(_ operation: @escaping @MainActor () async throws -> T) async throws -> T {
        let previous = inferenceTail
        let next = Task { @MainActor in
            await previous?.value
            try Task.checkCancellation()
            return try await operation()
        }
        inferenceTail = Task { _ = await next.result }
        return try await withTaskCancellationHandler {
            try await next.value
        } onCancel: { next.cancel() }
    }

    private func makeTrialPreview(of url: URL) async throws -> URL? {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0 else { throw CocoaError(.fileReadCorruptFile) }
        guard duration > TranscriptionAccess.trialDuration else { return nil }
        guard let exporter = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let target = URL.temporaryDirectory.appending(path: UUID().uuidString + ".m4a")
        exporter.timeRange = CMTimeRange(start: .zero,
                                         duration: CMTime(seconds: TranscriptionAccess.trialDuration, preferredTimescale: 600))
        do {
            try await exporter.export(to: target, as: .m4a)
            return target
        } catch {
            try? FileManager.default.removeItem(at: target)
            throw error
        }
    }
}

private enum TranscriptionError: LocalizedError {
    case modelNotLoaded, modelInUse, modelDownloadFailed, modelCouldNotOpen, couldNotTranscribe, noSpeech

    var errorDescription: String? {
        switch self {
        case .modelNotLoaded: "Download a transcription model in Settings first."
        case .modelInUse: "Wait for transcription to finish before redownloading this model."
        case .modelDownloadFailed: "Could not download the transcription model. Check your connection and try again."
        case .modelCouldNotOpen: "Could not prepare the transcription model. Try again or redownload it in Settings."
        case .couldNotTranscribe: "Could not process this recording. Try transcribing it again."
        case .noSpeech: "No speech was detected."
        }
    }
}
