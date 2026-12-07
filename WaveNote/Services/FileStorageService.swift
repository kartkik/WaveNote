import Foundation

final class FileStorageService {
    static let shared = FileStorageService()

    private let directory: URL

    init(directory: URL = URL.documentsDirectory.appending(path: "Recordings", directoryHint: .isDirectory)) {
        self.directory = directory
    }
    private var metadataURL: URL { directory.appending(path: "recordings.json") }

    func newRecordingURL(fileExtension: String = "m4a") throws -> URL {
        try prepareDirectory()
        return directory.appending(path: "recording_\(UUID().uuidString).\(fileExtension)")
    }

    func save(_ recordings: [Recording]) throws {
        try prepareDirectory()
        try JSONEncoder().encode(recordings).write(to: metadataURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func load() throws -> [Recording] {
        guard FileManager.default.fileExists(atPath: metadataURL.path) else { return [] }
        try prepareDirectory()
        let recordings = try JSONDecoder().decode([Recording].self, from: Data(contentsOf: metadataURL))
        return recordings.map { recording in
            var recording = recording
            // iOS can move the app's data container while retaining its contents.
            if let url = recording.url {
                recording.url = directory.appending(path: url.lastPathComponent)
            }
            return recording
        }
    }

    func loadFolders() throws -> Set<String> {
        let url = directory.appending(path: "folders.json")
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        return try JSONDecoder().decode(Set<String>.self, from: Data(contentsOf: url))
    }

    func saveFolders(_ folders: Set<String>) throws {
        try prepareDirectory()
        try JSONEncoder().encode(folders.sorted()).write(to: directory.appending(path: "folders.json"),
            options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func delete(_ recording: Recording) throws {
        if let url = recording.url, FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    private func prepareDirectory() throws {
        var folder = directory
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [
            .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication
        ])
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try folder.setResourceValues(attributes)
    }
}
