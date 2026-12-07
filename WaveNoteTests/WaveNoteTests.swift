import AVFoundation
import Speech
import Foundation
import Testing
import UIKit
import SwiftUI
@testable import WaveNote

struct WaveNoteTests {
    @MainActor
    @Test func opensRecordingsSavedBeforeFavoritesWereAdded() throws {
        let id = UUID()
        let data = Data("""
            {
                "id": "\(id.uuidString)",
                "title": "Voice note",
                "url": "file:///old-container/Recordings/note.m4a",
                "date": 0,
                "duration": 12
            }
            """.utf8)

        let recording = try JSONDecoder().decode(Recording.self, from: data)
        #expect(recording.id == id)
        #expect(recording.isFavorited == false)
        #expect(recording.transcript == nil)
        #expect(recording.formattedDuration == "0:12")

        let encoded = try JSONEncoder().encode(recording)
        let restored = try JSONDecoder().decode(Recording.self, from: encoded)
        #expect(restored == recording)
    }

    @MainActor
    @Test func roundTripsTextNotesAndMetadata() throws {
        var note = Recording(title: "Planning", url: nil, date: .now, duration: 0)
        note.notes = "Prepare slides"
        note.tags = RecorderViewModel.tags(from: "Work, work, Slides, ,")
        note.folder = "Projects"
        note.reminder = Date(timeIntervalSinceReferenceDate: 1_000)
        let data = try JSONEncoder().encode(note)
        let restored = try JSONDecoder().decode(Recording.self, from: data)
        #expect(restored == note)
        #expect(restored.url == nil)
        #expect(restored.tags == ["Work", "Slides"])
    }

    @MainActor
    @Test func assistantReturnsOnlyMatchingSourcePassages() {
        let matches = LocalInsights.passages(in: "Send the report Friday. Call Alex on Monday.",
                                             matching: "When is the report due?", limit: 2)
        #expect(matches == ["Send the report Friday"])
    }

    @MainActor
    @Test func exportsNotesAndSubtitleTiming() throws {
        var note = Recording(title: "Review", url: nil, date: .now, duration: 8)
        note.notes = "Follow up tomorrow"
        note.segments = [TranscriptSegment(time: 1.25, text: "Thanks everyone", end: 2.5)]
        let subtitle = String(decoding: try NoteExportFormat.srt.data(for: note), as: UTF8.self)
        let webSubtitle = String(decoding: try NoteExportFormat.vtt.data(for: note), as: UTF8.self)
        #expect(subtitle.contains("00:00:01,250 --> 00:00:02,500"))
        #expect(webSubtitle.hasPrefix("WEBVTT"))
        #expect(webSubtitle.contains("00:00:01.250 --> 00:00:02.500"))
        #expect(try NoteExportFormat.pdf.data(for: note).starts(with: Data("%PDF".utf8)))
    }

    @MainActor
    @Test func trimsAudioIntoASeparateFile() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let input = root.appending(path: "input.caf")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 24_000, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 24_000))
        let channel = try #require(buffer.floatChannelData?[0])
        buffer.frameLength = 24_000
        for index in 0..<Int(buffer.frameLength) {
            channel[index] = sin(Float(index) * 0.1) * 0.2
        }
        do {
            let file = try AVAudioFile(forWriting: input, settings: format.settings)
            try file.write(from: buffer)
        }
        let library = RecorderViewModel(storage: FileStorageService(directory: root.appending(path: "Library")))
        await library.importAudio(input)
        let original = try #require(library.recordings.first)
        let originalURL = try #require(original.url)
        #expect(await library.saveTrimmedCopy(original, from: 0.2, to: 0.8))
        let copy = try #require(library.recordings.first)
        #expect(copy.id != original.id)
        #expect(abs(copy.duration - 0.6) < 0.15)
        #expect(FileManager.default.fileExists(atPath: originalURL.path))
    }

    @MainActor
    @Test func keyboardDraftExpiresAfterFifteenMinutes() throws {
        let created = Date(timeIntervalSinceReferenceDate: 1_000)
        let draft = KeyboardHandoff.Draft(text: "A private draft", createdAt: created)
        let data = try JSONEncoder().encode(draft)
        let restored = try JSONDecoder().decode(KeyboardHandoff.Draft.self, from: data)
        #expect(restored.text(at: created.addingTimeInterval(899)) == "A private draft")
        #expect(restored.text(at: created.addingTimeInterval(900)) == nil)
    }

    @MainActor
    @Test func whisperUsesUnescapedPathsForModelAndAudioFiles() {
        let support = URL(fileURLWithPath: "/Example/Application Support/VoicePadModels", isDirectory: true)
        let folder = TranscriptionModel.base.folder(in: support)
        let audio = URL(fileURLWithPath: "/Example/Imported recording #1.m4a")
        #expect(TranscriptionModel.localPath(folder) == "/Example/Application Support/VoicePadModels/models/argmaxinc/whisperkit-coreml/openai_whisper-base/")
        #expect(TranscriptionModel.localPath(audio) == "/Example/Imported recording #1.m4a")
    }

    @MainActor
    @Test func retainsClipboardItemsAcrossStoreInstances() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let image = root.appending(path: "sample-image")
        let imageBytes = Data([1, 2, 3, 4])
        try imageBytes.write(to: image)
        let folder = root.appending(path: "History")
        let store = ClipboardHistory(directory: folder)
        let items = try store.save([
            .text("One"), .link("https://example.com"), .image(image, typeIdentifier: "public.png")
        ])
        let reopened = ClipboardHistory(directory: folder)
        #expect(try reopened.load() == items)
        #expect(items.map(\.kind) == [.text, .link, .image])
        let imageItem = try #require(items.last)
        #expect(try reopened.imageData(for: imageItem) == imageBytes)
        #expect(try reopened.save([.text("One")]).count == 3)
        #expect(try reopened.delete(imageItem.id).count == 2)
        #expect(throws: (any Error).self) { try reopened.imageData(for: imageItem) }
        try reopened.clear()
        #expect(try reopened.load().isEmpty)
    }

    @MainActor
    @Test func publishesAndExpiresAHandedOffDictationDraft() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let start = Date(timeIntervalSinceReferenceDate: 100)
        try KeyboardHandoff.Store(file: file).publish("Dictated text", at: start)
        let keyboard = KeyboardHandoff.Store(file: file)
        #expect(keyboard.read(at: start.addingTimeInterval(899)) == "Dictated text")
        #expect(keyboard.read(at: start.addingTimeInterval(900)) == nil)
        keyboard.clearExpired(at: start.addingTimeInterval(900))
        #expect(!FileManager.default.fileExists(atPath: file.path(percentEncoded: false)))
    }

    @MainActor
    @Test func dictatedDraftReplacesTheLivePhraseWithoutDuplicatingIt() {
        let existing = "Meeting notes:"
        #expect(DictationDraft.compose(draft: existing, spoken: "  ") == existing)
        #expect(DictationDraft.compose(draft: existing, spoken: "Send") == "Meeting notes: Send")
        #expect(DictationDraft.compose(draft: existing, spoken: "Send the recap.") == "Meeting notes: Send the recap.")
        #expect(DictationDraft.compose(draft: "Agenda\n", spoken: "Design review") == "Agenda\nDesign review")
        #expect(DictationDraft.compose(draft: "", spoken: "Hi!") == "Hi!")
    }

    @MainActor
    @Test func captureAndPrimaryButtonsHaveReadableContrastInBothAppearances() throws {
        for appearance in [UIUserInterfaceStyle.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: appearance)
            let accent = try #require(UIColor(named: "AccentColor")).resolvedColor(with: traits)
            let onAccent = try #require(UIColor(named: "VoicePadOnAccent")).resolvedColor(with: traits)
            let surface = try #require(UIColor(named: "VoicePadSurface")).resolvedColor(with: traits)
            #expect(contrast(accent, onAccent) >= 4.5)
            #expect(contrast(accent, surface) >= 4.5)
        }
        #expect(contrast(UIColor(VoicePadStyle.recordingRed), .white) >= 4.5)
    }

    private func contrast(_ first: UIColor, _ second: UIColor) -> Double {
        func luminance(_ color: UIColor) -> Double {
            var red: CGFloat = 0
            var green: CGFloat = 0
            var blue: CGFloat = 0
            color.getRed(&red, green: &green, blue: &blue, alpha: nil)
            func linear(_ value: CGFloat) -> Double {
                let component = Double(value)
                return component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        }
        let firstLuminance = luminance(first)
        let secondLuminance = luminance(second)
        return (max(firstLuminance, secondLuminance) + 0.05) / (min(firstLuminance, secondLuminance) + 0.05)
    }

    @MainActor
    @Test func freeTranscriptionCanBeReservedAndConsumedOnlyOnce() throws {
        var storedUse = false
        let access = TranscriptionAccess(trialUsed: storedUse) { storedUse = true }

        let abandoned = try access.reserve(hasSubscription: false)
        #expect(abandoned.isTrial)
        #expect(throws: TranscriptionAccess.AccessError.self) {
            try access.reserve(hasSubscription: false)
        }

        access.release(abandoned)
        let preview = try access.reserve(hasSubscription: false)
        try access.consume(preview)
        #expect(access.trialUsed)
        #expect(storedUse)
        #expect(TranscriptionAccess.trialDuration == 60)

        let reopened = TranscriptionAccess(trialUsed: storedUse) {}
        #expect(throws: TranscriptionAccess.AccessError.self) {
            try reopened.reserve(hasSubscription: false)
        }
        let paid = try reopened.reserve(hasSubscription: true)
        #expect(!paid.isTrial)
        try reopened.consume(paid)
    }

    @MainActor
    @Test func transcriptionModelNamesPreserveExistingSelections() {
        #expect(TranscriptionModel.allCases.map(\.name) == ["Low", "Medium", "High", "Ultra"])
        #expect(TranscriptionModel(rawValue: "base")?.name == "Medium")
        #expect(TranscriptionModel(rawValue: "medium")?.name == "Ultra")
    }

    @MainActor
    @Test func localPreviewStopsSendingAudioAtItsLimitWhileRecordingContinues() throws {
        let sampleRate = 16_000.0
        let input = SpeechInput(file: nil, sampleRate: sampleRate, frameLimit: 600, onLimit: {})
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 480))
        let channel = try #require(buffer.floatChannelData?[0])
        buffer.frameLength = 480
        for index in 0..<480 { channel[index] = 0.2 }

        input.enableLocalCaptions()
        let time = AVAudioTime(sampleTime: 0, atRate: sampleRate)
        input.tap(buffer, time)
        #expect(!input.reachedLimit)
        #expect(input.takeLocalSamples(flush: false).isEmpty)

        input.tap(buffer, time)
        #expect(input.reachedLimit)
        #expect(input.takeLocalSamples(flush: true).count == 600)

        input.tap(buffer, time)
        #expect(input.takeLocalSamples(flush: true).isEmpty)
        #expect(input.duration == 1440 / sampleRate)
    }

    @MainActor
    @Test func stalledSystemPreviewPreservesAudioForLocalCaptions() throws {
        let sampleRate = 16_000.0
        let input = SpeechInput(file: nil, sampleRate: sampleRate, frameLimit: nil, onLimit: {})
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 16_000))
        buffer.frameLength = 16_000
        let channel = try #require(buffer.floatChannelData?[0])
        for index in 0..<16_000 { channel[index] = 0.2 }

        let request = SFSpeechAudioBufferRecognitionRequest()
        input.retainPreviewAudio()
        input.setRequest(request)
        let time = AVAudioTime(sampleTime: 0, atRate: sampleRate)
        for _ in 0..<4 { input.tap(buffer, time) }
        #expect(!input.isWaitingOnAudibleSpeech)

        input.tap(buffer, time)
        #expect(input.isWaitingOnAudibleSpeech)
        input.enableLocalCaptions()
        request.endAudio()
        #expect(input.takeLocalSamples(flush: false).count == 48_000)
        #expect(input.takeLocalSamples(flush: true).count == 32_000)
    }
}
