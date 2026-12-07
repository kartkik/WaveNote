import Foundation

enum KeyboardHandoff {
    private static let group = "group.ai.wavenote.app"
    private static let lifetime: TimeInterval = 15 * 60

    struct Draft: Codable {
        let text: String
        let expires: Date

        init(text: String, createdAt: Date = .now) {
            self.text = text
            expires = createdAt.addingTimeInterval(KeyboardHandoff.lifetime)
        }

        func text(at date: Date) -> String? { date < expires ? text : nil }
    }

    struct Store {
        let file: URL

        func publish(_ text: String, at date: Date = .now) throws {
            var protectedFile = file
            let draft = Draft(text: text, createdAt: date)
            try JSONEncoder().encode(draft).write(to: protectedFile, options: [.atomic, .completeFileProtection])
            do {
                var attributes = URLResourceValues()
                attributes.isExcludedFromBackup = true
                try protectedFile.setResourceValues(attributes)
            } catch {
                try? FileManager.default.removeItem(at: protectedFile)
                throw error
            }
        }

        func read(at date: Date = .now) -> String? { savedDraft()?.text(at: date) }

        func clearExpired(at date: Date = .now) {
            if let draft = savedDraft(), draft.text(at: date) == nil { try? clear() }
        }

        func clear() throws {
            if FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) {
                try FileManager.default.removeItem(at: file)
            }
        }

        private func savedDraft() -> Draft? {
            guard let data = try? Data(contentsOf: file) else { return nil }
            return try? JSONDecoder().decode(Draft.self, from: data)
        }
    }

    private static var store: Store? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
            .map { Store(file: $0.appending(path: "keyboard-draft.json")) }
    }

    static var isAvailable: Bool { store != nil }

    static func publish(_ text: String) throws {
        guard let store else { throw CocoaError(.fileWriteNoPermission) }
        try store.publish(text)
    }

    static func read() -> String? { store?.read() }
    static func clearExpired() { store?.clearExpired() }
    static func clear() throws { try store?.clear() }
}
