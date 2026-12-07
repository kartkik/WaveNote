import Foundation

enum TranscriptionModel: String, CaseIterable, Identifiable {
    case tiny, base, small, medium

    var id: String { rawValue }
    var name: String {
        switch self {
        case .tiny: "Low"
        case .base: "Medium"
        case .small: "High"
        case .medium: "Ultra"
        }
    }

    var variant: String { "openai_whisper-" + rawValue }

    func folder(in cache: URL) -> URL {
        cache.appending(path: "models/argmaxinc/whisperkit-coreml/\(variant)", directoryHint: .isDirectory)
    }

    func tokenizerFolder(in cache: URL) -> URL {
        cache.appending(path: "models/openai/whisper-\(rawValue)", directoryHint: .isDirectory)
    }

    static func localPath(_ url: URL) -> String {
        url.path(percentEncoded: false)
    }
}
