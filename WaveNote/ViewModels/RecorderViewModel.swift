import Foundation
import AVFoundation

@Observable
final class RecorderViewModel {
    private(set) var recordings: [Recording] = []
    private(set) var isRecording = false
    private(set) var isRequestingPermission = false
    private(set) var recordingDuration: TimeInterval = 0
    private(set) var waveformSamples: [Float] = Array(repeating: 0, count: 60)
    private(set) var captureBookmarks: [AudioBookmark] = []
    private(set) var summarizingIDs: Set<UUID> = []
    var captureNotes = ""
    var captureTags = ""
    var captureFolder = ""
    private(set) var pendingRecording: Recording?
    private(set) var transcribingIDs: Set<UUID> = []
    var showPermissionAlert = false
    var errorMessage: String?

    private let recorder = AudioRecorderService()
    private let storage: FileStorageService
    private let reminders = ReminderService.shared
    private let summaryEngine: any NoteSummarizing = LocalInsights()
    private let transcriptionEngine: any LocalTranscribing = TranscriptionService.shared
    private var meteringTimer: Timer?
    private var transcriptionQueue: [(recording: Recording, allowTrial: Bool)] = []
    private var transcriptionTask: Task<Void, Never>?
    private var activeTranscription: (id: UUID, task: Task<Void, Never>)?
    private var canSave = true

    private var emptyFolders: Set<String> = []

    let liveSpeech = LiveSpeechService()
    private(set) var isLiveCapture = false
    private(set) var captureTranscriptionNotice: String?
    private(set) var isFinishingCapture = false
    private var livePaused = false
    var isPaused: Bool { isLiveCapture ? livePaused : recorder.isPaused }
    private var captureDuration: TimeInterval { isLiveCapture ? liveSpeech.duration : recorder.duration }
    private var captureLevel: Float { isLiveCapture ? liveSpeech.level : recorder.meteringLevel }
    var folders: [String] {
        emptyFolders.union(recordings.map(\.folder)).filter { !$0.isEmpty }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    func updateFolder(_ original: String?, to name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if name == original { return }
        guard name.isEmpty || !folders.contains(where: { $0.localizedCaseInsensitiveCompare(name) == .orderedSame && $0 != original }) else {
            errorMessage = "A folder with that name already exists."
            return
        }
        if let original {
            let updated = recordings.map { note in
                guard note.folder == original else { return note }
                var note = note
                note.folder = name
                return note
            }
            guard save(updated) else { return }
        }
        var updatedFolders = emptyFolders
        if let original { updatedFolders.remove(original) }
        if !name.isEmpty { updatedFolders.insert(name) }
        saveFolders(updatedFolders)
    }

    init(storage: FileStorageService = .shared) {
        self.storage = storage
        do {
            recordings = try storage.load()
        } catch {
            canSave = false
            errorMessage = "Could not open the recording library. \(error.localizedDescription)"
        }

        do {
            emptyFolders = try storage.loadFolders()
        } catch {
            if errorMessage == nil { errorMessage = "Could not open folders. \(error.localizedDescription)" }
        }
        resumeTranscriptions()
        recorder.onFailure = { [weak self] error in
            self?.resetRecordingState()
            self?.errorMessage = error.localizedDescription
        }
    }

    func matchingRecordings(_ query: String) -> [Recording] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return recordings }
        return recordings.filter {
            ([$0.title, $0.transcript ?? "", $0.notes, $0.summary ?? "", $0.folder] + $0.actionItems.map(\.text))
                .contains { $0.localizedStandardContains(query) } ||
                $0.tags.contains { $0.localizedStandardContains(query) }
        }
    }

    func toggleRecording(live: Bool = false) {
        if isRecording {
            guard !isFinishingCapture else { return }
            if isLiveCapture {
                isFinishingCapture = true
                stopMetering()
                Task {
                    await liveSpeech.finishTranscribing()
                    finishRecording()
                    isFinishingCapture = false
                }
            } else {
                finishRecording()
            }
            return
        }
        guard !isRequestingPermission, pendingRecording == nil, canSave else {
            if !canSave { errorMessage = "The recording library is unavailable." }
            return
        }
        isRequestingPermission = true
        Task { @MainActor [weak self] in
            let granted = await AVAudioApplication.requestRecordPermission()
            guard let self else { return }
            defer { self.isRequestingPermission = false }
            guard granted else {
                self.showPermissionAlert = true
                return
            }
            if live {
                do { try await self.liveSpeech.prepare() }
                catch {
                    self.beginRecording(live: false, transcriptionNotice: error.localizedDescription)
                    return
                }
            }
            self.beginRecording(live: live)
        }
    }

    func togglePauseResume() {
        guard isRecording, !isFinishingCapture else { return }
        if isPaused {
            do {
                if isLiveCapture {
                    try liveSpeech.resume()
                    livePaused = false
                } else {
                    try recorder.resumeRecording()
                }
                startMetering()
            } catch {
                errorMessage = error.localizedDescription
            }
        } else {
            pauseCapture()
        }
    }

    func handleInterruption() {
        guard isRecording, !isPaused, !isFinishingCapture else { return }
        pauseCapture()
    }

    private func pauseCapture() {
        recordingDuration = max(recordingDuration, captureDuration)
        if isLiveCapture {
            liveSpeech.pause()
            livePaused = true
        } else {
            recorder.pauseRecording()
        }
        stopMetering()
    }

    private func beginRecording(live: Bool, transcriptionNotice: String? = nil) {
        do {
            if live {
                try liveSpeech.start(savingTo: storage.newRecordingURL(fileExtension: "caf"))
            } else {
                try recorder.startRecording(to: storage.newRecordingURL())
            }
            isLiveCapture = live
            captureTranscriptionNotice = transcriptionNotice
            livePaused = false
            captureBookmarks = []
            captureNotes = ""
            captureFolder = ""
            captureTags = ""
            recordingDuration = 0
            isRecording = true
            startMetering()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func finishRecording() {
        let duration = max(recordingDuration, captureDuration)
        let transcript = isLiveCapture ? liveSpeech.text.trimmingCharacters(in: .whitespacesAndNewlines) : ""
        let trialTranscript = isLiveCapture && liveSpeech.isTrialCapture
        let writeFailed = isLiveCapture && liveSpeech.writeFailed
        let url = isLiveCapture ? liveSpeech.stop() : recorder.stopRecording()
        resetRecordingState()
        if writeFailed { errorMessage = "Some audio could not be written. The available clip was retained." }
        guard let url else {
            errorMessage = "The recording could not be saved."
            return
        }

        var number = recordings.count + 1
        let titles = Set(recordings.map(\.title))
        while titles.contains("Recording \(number)") { number += 1 }
        var recording = Recording(title: "Recording \(number)", url: url, date: Date(), duration: duration)
        recording.transcript = transcript.isEmpty ? nil : transcript
        recording.isTrialTranscript = recording.transcript != nil && trialTranscript
        recording.bookmarks = captureBookmarks
        recording.notes = captureNotes
        recording.folder = captureFolder.trimmingCharacters(in: .whitespacesAndNewlines)
        recording.tags = Self.tags(from: captureTags)
        pendingRecording = recording
        retrySavingRecording()
    }

    func retrySavingRecording() {
        guard let recording = pendingRecording, save([recording] + recordings) else { return }
        pendingRecording = nil
        if SubscriptionStore.shared.hasSubscription && recording.transcript == nil && TranscriptionService.shared.isPrepared && UserDefaults.standard.object(forKey: "autoTranscribe") as? Bool != false {
            transcribe(recording, allowTrial: false)
        }
    }

    func markCapture() {
        guard isRecording else { return }
        captureBookmarks.append(AudioBookmark(time: max(recordingDuration, captureDuration)))
    }

    func cancelCapture() {
        guard isRecording, !isFinishingCapture, let url = isLiveCapture ? liveSpeech.stop() : recorder.stopRecording() else { return }
        resetRecordingState()
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func resetRecordingState() {
        stopMetering()
        isRecording = false
        isLiveCapture = false
        captureTranscriptionNotice = nil
        livePaused = false
        waveformSamples = Array(repeating: 0, count: 60)
    }

    private func startMetering() {
        stopMetering()
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            self.waveformSamples.removeFirst()
            self.waveformSamples.append(self.captureLevel)
            self.recordingDuration = self.captureDuration
        }
        meteringTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopMetering() {
        meteringTimer?.invalidate()
        meteringTimer = nil
    }

    func resumeTranscriptions() {
        guard TranscriptionService.shared.isPrepared, SubscriptionStore.shared.hasSubscription else { return }
        for recording in recordings where recording.queuedForTranscription {
            transcribe(recording, allowTrial: false)
        }
    }

    func transcribe(_ recording: Recording, allowTrial: Bool = true) {
        guard recording.url != nil, !transcribingIDs.contains(recording.id),
              let latest = recordings.first(where: { $0.id == recording.id }) else { return }
        guard latest.queuedForTranscription || edit(recording.id, change: { $0.queuedForTranscription = true }) else { return }
        transcribingIDs.insert(recording.id)
        transcriptionQueue.append((latest, allowTrial))
        guard transcriptionTask == nil else { return }
        transcriptionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            while !self.transcriptionQueue.isEmpty {
                let next = self.transcriptionQueue.removeFirst()
                let task = Task { @MainActor in await self.transcribeNext(next.recording, allowTrial: next.allowTrial) }
                self.activeTranscription = (next.recording.id, task)
                await task.value
                self.activeTranscription = nil
                self.transcribingIDs.remove(next.recording.id)
            }
            self.transcriptionTask = nil
        }
    }

    func cancelTranscription(_ id: UUID) {
        guard edit(id, change: { $0.queuedForTranscription = false }) else { return }
        removeTranscription(id)
    }

    private func removeTranscription(_ id: UUID) {
        transcriptionQueue.removeAll { $0.recording.id == id }
        if activeTranscription?.id == id {
            activeTranscription?.task.cancel()
        } else {
            transcribingIDs.remove(id)
        }
    }

    private func transcribeNext(_ recording: Recording, allowTrial: Bool) async {
        guard let url = recording.url, !Task.isCancelled else { return }
        do {
            let language = UserDefaults.standard.string(forKey: "transcriptLanguage")
            let result = try await transcriptionEngine.transcribe(url: url, language: language?.isEmpty == false ? language : nil, allowTrial: allowTrial)
            try Task.checkCancellation()
            edit(recording.id) {
                $0.queuedForTranscription = false
                if $0.transcript == recording.transcript {
                    $0.transcript = result.text
                    $0.isTrialTranscript = result.isTrial
                    $0.segments = result.segments
                    $0.summary = nil
                    $0.transcriptLang = result.language
                }
            }
        } catch {
            if !Task.isCancelled && edit(recording.id, change: { $0.queuedForTranscription = false }) {
                errorMessage = "Transcription failed. \(error.localizedDescription)"
            }
        }
    }

    func delete(_ recording: Recording) {
        if save(recordings.filter { $0.id != recording.id }) {
            removeTranscription(recording.id)
            reminders.cancel(id: recording.id)
            do {
                try storage.delete(recording)
            } catch {
                errorMessage = "The recording was removed from the library, but its audio file could not be deleted. \(error.localizedDescription)"
            }
        }
    }

    func deleteAll() {
        let previous = recordings
        guard save([]) else { return }
        saveFolders([])
        for note in previous {
            removeTranscription(note.id)
            reminders.cancel(id: note.id)
            do {
                try storage.delete(note)
            } catch {
                errorMessage = "Some audio files could not be deleted. \(error.localizedDescription)"
            }
        }
    }

    func rename(_ recording: Recording, to newTitle: String) {
        let title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, let index = recordings.firstIndex(where: { $0.id == recording.id }) else { return }
        var updated = recordings
        updated[index].title = title
        save(updated)
    }

    func toggleFavorite(_ recording: Recording) {
        guard let index = recordings.firstIndex(where: { $0.id == recording.id }) else { return }
        var updated = recordings
        updated[index].isFavorited.toggle()
        save(updated)
    }

    static func tags(from input: String) -> [String] {
        var seen: Set<String> = []
        return input.split(separator: ",").map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    @discardableResult
    func edit(_ id: UUID, change: (inout Recording) -> Void) -> Bool {
        guard let index = recordings.firstIndex(where: { $0.id == id }) else { return false }
        var updated = recordings
        change(&updated[index])
        return save(updated)
    }

    func saveTextNote(title: String, body: String, tags: String, folder: String) -> Bool {
        var note = Recording(title: title, url: nil, date: .now, duration: 0)
        note.notes = body
        note.tags = Self.tags(from: tags)
        note.folder = folder
        return save([note] + recordings)
    }

    func setReminder(_ date: Date?, for id: UUID) async throws -> Bool {
        guard let note = recordings.first(where: { $0.id == id }) else { return false }
        if let date {
            try await reminders.schedule(id: id, date: date)
            if edit(id, change: { $0.reminder = date }) { return true }
            reminders.cancel(id: id)
            if let old = note.reminder, old > .now {
                try? await reminders.schedule(id: id, date: old)
            }
            return false
        }

        guard edit(id, change: { $0.reminder = nil }) else { return false }
        reminders.cancel(id: id)
        return true
    }

    func summarize(_ note: Recording) async {
        let source = note.transcript ?? note.notes
        guard !source.isEmpty, summarizingIDs.insert(note.id).inserted else { return }
        defer { summarizingIDs.remove(note.id) }
        do {
            let result = try await summaryEngine.summarize(source)
            edit(note.id) {
                if ($0.transcript ?? $0.notes) == source { $0.summary = result }
            }
        } catch {
            errorMessage = "Could not summarize this note. \(error.localizedDescription)"
        }
    }

    func saveTrimmedCopy(_ note: Recording, from start: TimeInterval, to end: TimeInterval) async -> Bool {
        guard let source = note.url, start >= 0, end <= note.duration, end - start >= 0.1 else { return false }
        var output: URL?
        do {
            let target = try storage.newRecordingURL()
            output = target
            let asset = AVURLAsset(url: source)
            guard let exporter = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
                throw CocoaError(.fileWriteUnknown)
            }
            exporter.timeRange = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                                            duration: CMTime(seconds: end - start, preferredTimescale: 600))
            try await exporter.export(to: target, as: .m4a)
            let actualDuration = try await AVURLAsset(url: target).load(.duration).seconds
            guard actualDuration.isFinite && actualDuration > 0 else { throw CocoaError(.fileReadCorruptFile) }
            var copy = Recording(title: note.title + " (Trimmed)", url: target, date: .now, duration: actualDuration)
            copy.folder = note.folder
            copy.tags = note.tags
            copy.bookmarks = note.bookmarks.filter { $0.time >= start && $0.time < end }
                .map { AudioBookmark(time: $0.time - start) }
            if save([copy] + recordings) { return true }
        } catch {
            errorMessage = "Could not trim audio. \(error.localizedDescription)"
        }
        if let output { try? FileManager.default.removeItem(at: output) }
        return false
    }

    func duplicate(_ note: Recording) {
        var url: URL?
        do {
            if let source = note.url {
                let target = try storage.newRecordingURL().deletingPathExtension().appendingPathExtension(source.pathExtension)
                try FileManager.default.copyItem(at: source, to: target)
                url = target
            }
            var copy = Recording(title: note.title + " (Copy)", url: url, date: .now, duration: note.duration)
            copy.notes = note.notes
            copy.tags = note.tags
            copy.folder = note.folder
            copy.bookmarks = note.bookmarks
            copy.summary = note.summary
            copy.transcript = note.transcript
            copy.isTrialTranscript = note.isTrialTranscript
            copy.transcriptLang = note.transcriptLang
            copy.segments = note.segments
            copy.actionItems = note.actionItems
            if save([copy] + recordings) { return }
        } catch {
            errorMessage = "Could not duplicate the note. \(error.localizedDescription)"
        }
        if let url { try? FileManager.default.removeItem(at: url) }
    }

    func importAudio(_ source: URL) async {
        let accessed = source.startAccessingSecurityScopedResource()
        defer { if accessed { source.stopAccessingSecurityScopedResource() } }
        do {
            let asset = AVURLAsset(url: source)
            guard try await !asset.loadTracks(withMediaType: .audio).isEmpty else { throw CocoaError(.fileReadCorruptFile) }
            let duration = try await asset.load(.duration).seconds
            guard duration.isFinite && duration > 0 else { throw CocoaError(.fileReadCorruptFile) }
            let target = try storage.newRecordingURL().deletingPathExtension().appendingPathExtension(source.pathExtension)
            try FileManager.default.copyItem(at: source, to: target)
            let entry = Recording(title: source.deletingPathExtension().lastPathComponent, url: target, date: .now, duration: duration)
            if save([entry] + recordings) {
                if SubscriptionStore.shared.hasSubscription && TranscriptionService.shared.isPrepared && UserDefaults.standard.object(forKey: "autoTranscribe") as? Bool != false {
                    transcribe(entry, allowTrial: false)
                }
            } else {
                try? FileManager.default.removeItem(at: target)
            }
        } catch {
            errorMessage = "Could not import audio. \(error.localizedDescription)"
        }
    }

    private func saveFolders(_ folders: Set<String>) {
        do {
            try storage.saveFolders(folders)
            emptyFolders = folders
        } catch {
            errorMessage = "Could not save folders. \(error.localizedDescription)"
        }
    }

    @discardableResult
    private func save(_ updated: [Recording]) -> Bool {
        guard canSave else {
            errorMessage = "The library could not be opened."
            return false
        }
        do {
            try storage.save(updated)
            recordings = updated
            return true
        } catch {
            errorMessage = "Could not save the recording library. \(error.localizedDescription)"
            return false
        }
    }
}
