import CoreText
import Foundation
import UIKit
import SwiftUI
import UniformTypeIdentifiers

enum NoteExportFormat: String, CaseIterable {
    case text = "Plain Text"
    case markdown = "Markdown"
    case json = "JSON"
    case pdf = "PDF"
    case srt = "SRT Subtitles"
    case vtt = "WebVTT Subtitles"

    var contentType: UTType {
        switch self {
        case .text: .plainText
        case .markdown: UTType(filenameExtension: "md") ?? .plainText
        case .json: .json
        case .pdf: .pdf
        case .srt: UTType(filenameExtension: "srt") ?? .plainText
        case .vtt: UTType(filenameExtension: "vtt") ?? .plainText
        }
    }

    func data(for note: Recording) throws -> Data {
        switch self {
        case .text:
            return Data([note.title, note.transcript, note.summary, note.notes]
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n\n").utf8)
        case .markdown:
            var sections = ["# " + note.title]
            for (heading, value) in [("Transcript", note.transcript), ("Summary", note.summary), ("Notes", note.notes)] {
                if let value, !value.isEmpty { sections.append("## " + heading + "\n\n" + value) }
            }
            return Data(sections.joined(separator: "\n\n").utf8)
        case .pdf:
            return makePDF(note: note)
        case .json:
            var exported = note
            exported.url = nil
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            return try encoder.encode(exported)
        case .srt, .vtt:
            let content = note.segments.enumerated().compactMap { index, segment -> String? in
                guard let end = segment.end, end > segment.time else { return nil }
                return "\(index + 1)\n\(timestamp(segment.time)) --> \(timestamp(end))\n\(segment.text)"
            }.joined(separator: "\n\n")
            return Data(((self == .vtt ? "WEBVTT\n\n" : "") + content + "\n").utf8)
        }
    }

    private func makePDF(note: Recording) -> Data {
        let text = [note.title, note.transcript, note.summary, note.notes]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n\n")
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.black
        ]
        let formatted = NSAttributedString(string: text, attributes: attributes)
        let framesetter = CTFramesetterCreateWithAttributedString(formatted)
        let bounds = CGRect(x: 0, y: 0, width: 612, height: 792)
        let path = CGPath(rect: bounds.insetBy(dx: 48, dy: 48), transform: nil)
        return UIGraphicsPDFRenderer(bounds: bounds).pdfData { renderer in
            var offset = 0
            repeat {
                renderer.beginPage()
                let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: offset, length: 0), path, nil)
                let context = renderer.cgContext
                context.saveGState()
                context.textMatrix = .identity
                context.translateBy(x: 0, y: bounds.height)
                context.scaleBy(x: 1, y: -1)
                CTFrameDraw(frame, context)
                context.restoreGState()
                let drawn = CTFrameGetVisibleStringRange(frame).length
                guard drawn > 0 else { break }
                offset += drawn
            } while offset < formatted.length
        }
    }

    private func timestamp(_ time: TimeInterval) -> String {
        let ms = Int(max(0, time) * 1_000)
        let separator = self == .srt ? "," : "."
        return String(format: "%02d:%02d:%02d%@%03d", ms / 3_600_000, ms / 60_000 % 60, ms / 1_000 % 60, separator, ms % 1_000)
    }
}

struct ExportedNote: FileDocument {
    static let readableContentTypes: [UTType] = [.data]
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        data = contents
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
