import Foundation

struct ClipboardHistory {
    struct Item: Codable, Identifiable, Equatable {
        enum Kind: String, Codable { case text, link, image }

        let id: UUID
        let kind: Kind
        let text: String?
        let typeIdentifier: String?
    }

    enum Capture {
        case text(String)
        case link(String)
        case image(URL, typeIdentifier: String)
    }

    private let directory: URL
    private var index: URL { directory.appending(path: "history.json") }

    init(directory: URL = URL.applicationSupportDirectory.appending(path: "ClipboardHistory", directoryHint: .isDirectory)) {
        self.directory = directory
    }

    func load() throws -> [Item] {
        guard FileManager.default.fileExists(atPath: index.path(percentEncoded: false)) else { return [] }
        return try JSONDecoder().decode([Item].self, from: Data(contentsOf: index))
    }

    @discardableResult
    func save(_ captures: [Capture]) throws -> [Item] {
        var items = try load()
        var newImages: [URL] = []
        do {
            try prepareDirectory()
            // Prepending in reverse retains the original order of a multi-item paste.
            for capture in captures.reversed() {
                switch capture {
                case .text(let value):
                    insert(value, type: .text, into: &items)
                case .link(let value):
                    insert(value, type: .link, into: &items)
                case .image(let source, let typeIdentifier):
                    let id = UUID()
                    let url = imageURL(id)
                    try FileManager.default.copyItem(at: source, to: url)
                    newImages.append(url)
                    try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete],
                                                         ofItemAtPath: url.path(percentEncoded: false))
                    items.insert(Item(id: id, kind: .image, text: nil, typeIdentifier: typeIdentifier), at: 0)
                }
            }
            try persist(items)
            return items
        } catch {
            for url in newImages { try? FileManager.default.removeItem(at: url) }
            throw error
        }
    }

    func imageData(for item: Item) throws -> Data {
        try Data(contentsOf: imageURL(item.id), options: .mappedIfSafe)
    }

    @discardableResult
    func delete(_ id: UUID) throws -> [Item] {
        let items = try load()
        let remaining = items.filter { $0.id != id }
        try persist(remaining)
        if items.contains(where: { $0.id == id && $0.kind == .image }) {
            try FileManager.default.removeItem(at: imageURL(id))
        }
        return remaining
    }

    func clear() throws {
        if FileManager.default.fileExists(atPath: directory.path(percentEncoded: false)) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    private func insert(_ value: String, type: Item.Kind, into items: inout [Item]) {
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let existing = items.first(where: { $0.kind == type && $0.text == value })
        items.removeAll { $0.id == existing?.id }
        items.insert(existing ?? Item(id: UUID(), kind: type, text: value, typeIdentifier: nil), at: 0)
    }

    private func imageURL(_ id: UUID) -> URL { directory.appending(path: id.uuidString) }

    private func persist(_ items: [Item]) throws {
        try JSONEncoder().encode(items).write(to: index, options: [.atomic, .completeFileProtection])
    }

    private func prepareDirectory() throws {
        var folder = directory
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [
            .protectionKey: FileProtectionType.complete
        ])
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try folder.setResourceValues(attributes)
    }
}
