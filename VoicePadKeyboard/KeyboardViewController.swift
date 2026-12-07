import ImageIO
import UIKit
import UniformTypeIdentifiers

final class KeyboardViewController: UIInputViewController {
    private let stack = UIStackView()
    private let keys = UIStackView()
    private let emojiPanel = UIStackView()
    private let emojiRows = UIStackView()
    private let emojiButton = UIButton(type: .system)
    private let historyPanel = UIStackView()
    private let historyRows = UIStackView()
    private let dictationButton = UIButton(type: .system)
    private let clipboardButton = UIButton(type: .system)
    private let status = UILabel()
    private let history = ClipboardHistory()

    private enum Panel { case typing, clipboard, emoji }

    private var panel: Panel = .typing
    private var shiftOverride: Bool?
    private var capsLock = false
    private var lastShift: Date?
    private var keyCapitalization = false
    private var emojiCategory = 0
    private var recentEmoji: [String] {
        get { UserDefaults.standard.stringArray(forKey: "recentEmoji") ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "recentEmoji") }
    }
    private let emojiToneBases: Set<String> = ["👋", "🤚", "✋", "🖖", "👌", "🤌", "🤏", "✌️", "🤞", "🫰", "🤟", "🤘",
                                                "🤙", "👈", "👉", "👆", "👇", "☝️", "👍", "👎", "✊", "👊", "👏", "🙌", "🫶",
                                                "👐", "🙏", "💪", "✍️", "💅", "👂", "👶", "🧑"]
    private let emojiGroups: [(title: String, items: String)] = [
        ("Faces", "😀 😃 😄 😁 😆 😅 😂 🤣 🙂 🙃 😉 😊 😇 🥰 😍 🤩 😘 😗 😚 😋 😜 🤪 🤨 🧐 🤓 😎 🥳 😏 😒 🙄 😬 🤥 😔 😴 😷 🤒 🤯 😳 🥺 🥹 😢 😭 😤 😡 🤭 🤫 🤔 🤗 😶 🫠 🫡 🫣 😱 😮"),
        ("People", "👋 🤚 ✋ 🖖 👌 🤌 🤏 ✌️ 🤞 🫰 🤟 🤘 🤙 👈 👉 👆 👇 ☝️ 👍 👎 ✊ 👊 👏 🙌 🫶 👐 🤝 🙏 💪 ✍️ 💅 👂 👀 🧠 🗣️ 👶 🧑 👨‍💻 👩‍💻 🧑‍🍳 🧑‍🚀 🧑‍🎨"),
        ("Nature", "🐶 🐱 🐭 🐹 🐰 🦊 🐻 🐼 🐨 🐯 🦁 🐮 🐷 🐸 🐵 🐔 🐧 🐦 🦆 🦉 🦋 🐝 🐢 🐬 🐳 🦭 🌱 🌿 🌵 🌴 🌻 🌷 🌹 🌸 🍀 🍁 🍂 🌊 ☀️ 🌙 ⭐ 🌈 ⛅ 🌧️ ❄️ ⚡"),
        ("Food", "🍏 🍎 🍐 🍊 🍋 🍌 🍉 🍇 🍓 🫐 🍒 🍑 🥭 🍍 🥑 🥦 🥕 🌽 🍅 🥐 🥯 🍞 🧀 🍔 🍟 🍕 🌮 🌯 🥗 🍜 🍣 🥟 🍚 🍦 🍰 🧁 🍫 🍿 ☕ 🍵 🧋 🥤 🍺"),
        ("Things", "🎉 🎊 🎈 🎁 🎂 ⚽ 🏀 🏈 ⚾ 🎾 🏆 🎨 🎧 🎵 🎮 📱 💻 ⌚ 📷 🎥 💡 🔦 📚 ✏️ 📝 📎 🔒 🔑 🧳 🚗 🚲 ✈️ 🚀 🏠 🏖️ 🏔️ 🗺️ ⏰"),
        ("Symbols", "❤️ 🧡 💛 💚 💙 💜 🖤 🤍 🤎 💔 ❤️‍🔥 💕 💖 ✨ ⭐ 💯 ✅ ❌ ⚠️ ❗ ❓ ♻️ ▶️ ⏸️ 🔔 🔥 👍 👀 🎯 🆗 🏳️ 🏳️‍🌈 🇮🇳 🇺🇸 🇬🇧 🇨🇦 🇦🇺 🇩🇪 🇫🇷 🇯🇵")
    ]
    private var numbers = false
    private var loadingPaste = false
    private var visibleHistoryCount = 30

    private enum Palette {
        static let paper = adaptive(0xEAE5DA, 0x252420)
        static let key = adaptive(0xFFFDFA, 0x3B3933)
        static let utility = adaptive(0xDDD5C6, 0x4C473D)
        static let ink = adaptive(0x292720, 0xF4EBD9)
        static let amber = adaptive(0x804C1D, 0xF1B97A)

        private static func adaptive(_ light: Int, _ dark: Int) -> UIColor {
            UIColor { traits in
                let rgb = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(red: CGFloat((rgb >> 16) & 255) / 255,
                               green: CGFloat((rgb >> 8) & 255) / 255,
                               blue: CGFloat(rgb & 255) / 255, alpha: 1)
            }
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Palette.paper
        view.tintColor = Palette.ink
        pasteConfiguration = UIPasteConfiguration(acceptableTypeIdentifiers: [
            UTType.text.identifier, UTType.url.identifier, UTType.image.identifier
        ])

        for column in [stack, keys, historyPanel, historyRows, emojiPanel, emojiRows] {
            column.axis = .vertical
            column.spacing = 5
        }
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        let bottom = stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -5)
        bottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 5),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -6),
            bottom
        ])

        let toolbar = UIStackView()
        toolbar.spacing = 8
        toolbar.alignment = .center
        if needsInputModeSwitchKey {
            let globe = control(symbol: "globe", label: "Switch Keyboard")
            globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
            toolbar.addArrangedSubview(globe)
        }
        configure(clipboardButton, image: UIImage(systemName: "clipboard"), label: "Clipboard", utility: true)
        clipboardButton.addAction(UIAction { [weak self] _ in self?.toggleHistory() }, for: .touchUpInside)
        toolbar.addArrangedSubview(clipboardButton)
        configure(emojiButton, image: UIImage(systemName: "face.smiling"), label: "Emoji", utility: true)
        emojiButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            panel = panel == .emoji ? .typing : .emoji
            if panel == .emoji { displayEmoji() }
            refreshToolbar()
        }, for: .touchUpInside)
        toolbar.addArrangedSubview(emojiButton)

        status.font = .preferredFont(forTextStyle: .caption1)
        status.adjustsFontForContentSizeCategory = true
        status.textColor = Palette.ink
        status.numberOfLines = 2
        status.lineBreakMode = .byTruncatingTail
        status.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        toolbar.addArrangedSubview(status)

        dictationButton.addAction(UIAction { [weak self] _ in self?.insertDictation() }, for: .touchUpInside)
        toolbar.addArrangedSubview(dictationButton)
        for button in [clipboardButton, emojiButton, dictationButton] {
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        }
        stack.addArrangedSubview(toolbar)
        stack.addArrangedSubview(keys)
        stack.addArrangedSubview(historyPanel)
        stack.addArrangedSubview(emojiPanel)
        buildHistoryPanel()
        buildEmojiPanel()
        rebuildKeys()
        refreshToolbar()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshToolbar()
        if panel == .clipboard { displayHistory() }
        updateKeyCapitalization()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        guard isViewLoaded else { return }
        updateKeyCapitalization()
        refreshToolbar()
    }

    override func paste(itemProviders: [NSItemProvider]) {
        guard hasFullAccess, !loadingPaste else { return }
        loadingPaste = true
        let documentID = textDocumentProxy.documentIdentifier
        status.text = "Pasting…"
        Task { @MainActor in
            defer { loadingPaste = false }
            var captures: [ClipboardHistory.Capture] = []
            defer {
                for capture in captures {
                    if case .image(let file, _) = capture { try? FileManager.default.removeItem(at: file) }
                }
            }
            var unreadable = 0
            for provider in itemProviders {
                do {
                    if let capture = try await Self.capture(provider) {
                        captures.append(capture)
                    } else {
                        unreadable += 1
                    }
                } catch {
                    unreadable += 1
                }
            }
            guard !captures.isEmpty else {
                status.text = "No supported clipboard items."
                return
            }
            let text = captures.compactMap { capture -> String? in
                switch capture {
                case .text(let value), .link(let value): value
                case .image: nil
                }
            }.joined(separator: "\n")
            let canInsert = !text.isEmpty && view.window != nil && textDocumentProxy.documentIdentifier == documentID
            if canInsert { textDocumentProxy.insertText(text) }
            do {
                try history.save(captures)
                displayHistory()
                if unreadable > 0 {
                    status.text = "Saved supported clipboard items."
                } else {
                    status.text = canInsert ? "Pasted and saved." : "Saved to Clipboard."
                }
            } catch {
                status.text = canInsert ? "Pasted. Clipboard history couldn't be saved." : "Could not save clipboard items."
            }
        }
    }

    private static func capture(_ provider: NSItemProvider) async throws -> ClipboardHistory.Capture? {
        if let type = provider.registeredTypeIdentifiers.first(where: { UTType($0)?.conforms(to: .image) == true }) {
            let file: URL = try await withCheckedThrowingContinuation { continuation in
                _ = provider.loadFileRepresentation(forTypeIdentifier: type) { original, error in
                    guard let original else {
                        continuation.resume(throwing: error ?? CocoaError(.fileReadCorruptFile))
                        return
                    }
                    let staged = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
                    do {
                        try FileManager.default.copyItem(at: original, to: staged)
                        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete],
                                                             ofItemAtPath: staged.path(percentEncoded: false))
                        continuation.resume(returning: staged)
                    } catch {
                        try? FileManager.default.removeItem(at: staged)
                        continuation.resume(throwing: error)
                    }
                }
            }
            if let source = CGImageSourceCreateWithURL(file as CFURL, nil),
               let imageType = CGImageSourceGetType(source) {
                return .image(file, typeIdentifier: imageType as String)
            }
            return .image(file, typeIdentifier: type)
        }
        if provider.canLoadObject(ofClass: NSURL.self) {
            return try await withCheckedThrowingContinuation { continuation in
                _ = provider.loadObject(ofClass: NSURL.self) { url, error in
                    if let url = url as? URL, !url.isFileURL {
                        continuation.resume(returning: .link(url.absoluteString))
                    } else if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: nil)
                    }
                }
            }
        }
        if provider.canLoadObject(ofClass: NSString.self) {
            return try await withCheckedThrowingContinuation { continuation in
                _ = provider.loadObject(ofClass: NSString.self) { value, error in
                    if let text = value as? String { continuation.resume(returning: .text(text)) }
                    else if let error { continuation.resume(throwing: error) }
                    else { continuation.resume(returning: nil) }
                }
            }
        }
        return nil
    }

    private func insertDictation() {
        guard hasFullAccess else {
            status.text = "Allow Full Access to insert dictation."
            return
        }
        guard let text = KeyboardHandoff.read() else {
            status.text = "Use the iOS mic to dictate here, or send a draft from VoicePad."
            return
        }
        textDocumentProxy.insertText(text)
        try? KeyboardHandoff.clear()
        refreshToolbar()
        status.text = "Dictation inserted."
    }

    private func refreshToolbar() {
        let ready = hasFullAccess && KeyboardHandoff.read() != nil
        configure(dictationButton, image: UIImage(systemName: ready ? "waveform.badge.plus" : "mic.fill"),
                  label: ready ? "Insert VoicePad Dictation" : "Dictation Help", utility: false)
        dictationButton.configuration?.baseBackgroundColor = Palette.ink
        dictationButton.configuration?.baseForegroundColor = Palette.key
        status.textColor = ready ? Palette.amber : Palette.ink
        clipboardButton.accessibilityValue = panel == .clipboard ? "Open" : "Closed"
        emojiButton.accessibilityValue = panel == .emoji ? "Open" : "Closed"
        keys.isHidden = panel != .typing
        historyPanel.isHidden = panel != .clipboard
        emojiPanel.isHidden = panel != .emoji
        if !loadingPaste {
            let title = switch panel {
            case .typing: "VoicePad"
            case .emoji: "Emoji"
            case .clipboard: "Clipboard"
            }
            status.text = ready ? "Dictation ready" : title
        }
    }

    private func toggleHistory() {
        panel = panel == .clipboard ? .typing : .clipboard
        refreshToolbar()
        if panel == .clipboard {
            displayHistory()
            if !hasFullAccess { status.text = "Allow Full Access to save clipboard items." }
        }
    }

    private func buildHistoryPanel() {
        let actions = UIStackView()
        actions.spacing = 8
        let configuration = UIPasteControl.Configuration()
        configuration.baseBackgroundColor = Palette.utility
        configuration.baseForegroundColor = Palette.ink
        let paste = UIPasteControl(configuration: configuration)
        paste.target = self
        paste.accessibilityLabel = "Paste and Save to Clipboard"
        actions.addArrangedSubview(paste)
        actions.addArrangedSubview(UIView())

        let clear = control(symbol: "trash", label: "Clear Clipboard History")
        let confirmation = UIAction(title: "Clear History", attributes: .destructive) { [weak self] _ in
            guard let self else { return }
            do {
                try history.clear()
                displayHistory()
                status.text = "Clipboard cleared."
            } catch {
                status.text = "Could not clear clipboard history."
            }
        }
        clear.menu = UIMenu(children: [confirmation])
        clear.showsMenuAsPrimaryAction = true
        actions.addArrangedSubview(clear)
        historyPanel.addArrangedSubview(actions)

        let scroll = UIScrollView()
        scroll.addSubview(historyRows)
        historyRows.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scroll.heightAnchor.constraint(equalToConstant: 130),
            historyRows.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            historyRows.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            historyRows.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            historyRows.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            historyRows.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor)
        ])
        historyPanel.addArrangedSubview(scroll)
    }

    private func displayHistory() {
        for row in historyRows.arrangedSubviews { row.removeFromSuperview() }
        do {
            let items = try history.load()
            if items.isEmpty {
                let empty = UILabel()
                empty.font = .preferredFont(forTextStyle: .footnote)
                empty.textColor = Palette.ink
                empty.numberOfLines = 0
                empty.text = "Paste text or links to insert and save them. Pasted images stay in history."
                historyRows.addArrangedSubview(empty)
            }
            for item in items.prefix(visibleHistoryCount) { historyRows.addArrangedSubview(historyRow(item)) }
            if items.count > visibleHistoryCount {
                historyRows.addArrangedSubview(key("Show Older Items", utility: true) { [weak self] in
                    guard let self else { return }
                    visibleHistoryCount += 30
                    displayHistory()
                })
            }
        } catch {
            status.text = "Could not read clipboard history."
        }
    }

    private func historyRow(_ item: ClipboardHistory.Item) -> UIStackView {
        let row = UIStackView()
        row.spacing = 6
        let symbol = switch item.kind {
        case .text: "text.alignleft"
        case .link: "link"
        case .image: "photo"
        }
        let preview = item.text.map { String($0.prefix(100)) } ?? "Copy image"
        let action = key(preview, symbol: symbol) { [weak self] in
            guard let self else { return }
            if let text = item.text {
                textDocumentProxy.insertText(text)
            } else if let type = item.typeIdentifier {
                guard hasFullAccess else { status.text = "Allow Full Access to copy images."; return }
                do {
                    UIPasteboard.general.setItems([[type: try history.imageData(for: item)]], options: [.localOnly: true])
                    status.text = "Image copied. Paste it in the app."
                } catch { status.text = "Could not copy image." }
            }
        }
        action.contentHorizontalAlignment = .leading
        action.configuration?.titleLineBreakMode = .byTruncatingTail
        action.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        row.addArrangedSubview(action)
        let remove = control(symbol: "xmark", label: "Delete clipboard item")
        remove.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            do {
                try history.delete(item.id)
                displayHistory()
            } catch { status.text = "Could not delete clipboard item." }
        }, for: .touchUpInside)
        row.addArrangedSubview(remove)
        return row
    }

    private func buildEmojiPanel() {
        let categories = UISegmentedControl(items: ["Recent"] + emojiGroups.map(\.title))
        categories.selectedSegmentIndex = 0
        categories.accessibilityLabel = "Emoji Category"
        categories.addAction(UIAction { [weak self, weak categories] _ in
            guard let self, let categories else { return }
            emojiCategory = categories.selectedSegmentIndex
            displayEmoji()
        }, for: .valueChanged)
        emojiPanel.addArrangedSubview(categories)

        let scroll = UIScrollView()
        scroll.addSubview(emojiRows)
        emojiRows.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scroll.heightAnchor.constraint(equalToConstant: 136),
            emojiRows.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            emojiRows.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            emojiRows.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            emojiRows.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            emojiRows.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor)
        ])
        emojiPanel.addArrangedSubview(scroll)
    }

    private func displayEmoji() {
        for row in emojiRows.arrangedSubviews { row.removeFromSuperview() }
        let defaultFaces = emojiGroups[0].items.split(separator: " ").prefix(14).map(String.init)
        let glyphs: [String]
        if emojiCategory == 0 {
            glyphs = recentEmoji.isEmpty ? defaultFaces : recentEmoji
        } else {
            glyphs = emojiGroups[emojiCategory - 1].items.split(separator: " ").map(String.init)
        }
        let columns = 7
        for offset in stride(from: 0, to: glyphs.count, by: columns) {
            let row = UIStackView()
            row.distribution = .fillEqually
            row.spacing = 4
            let slice = glyphs.dropFirst(offset).prefix(columns)
            for glyph in slice {
                let button = key(glyph) { [weak self] in self?.insertEmoji(glyph) }
                if emojiToneBases.contains(glyph) {
                    let base = glyph.replacingOccurrences(of: "\u{FE0F}", with: "")
                    let actions = ["🏻", "🏼", "🏽", "🏾", "🏿"].map { tone in
                        UIAction(title: base + tone) { [weak self] _ in self?.insertEmoji(base + tone) }
                    }
                    button.menu = UIMenu(title: "Skin Tone", children: actions)
                }
                row.addArrangedSubview(button)
            }
            for _ in slice.count..<columns { row.addArrangedSubview(UIView()) }
            emojiRows.addArrangedSubview(row)
        }
    }

    private func insertEmoji(_ glyph: String) {
        type(glyph)
        recentEmoji = Array(([glyph] + recentEmoji.filter { $0 != glyph }).prefix(28))
    }

    private var uppercase: Bool {
        if capsLock { return true }
        if let shiftOverride { return shiftOverride }
        let context = textDocumentProxy.documentContextBeforeInput ?? ""
        switch textDocumentProxy.autocapitalizationType {
        case .allCharacters: return true
        case .words: return context.isEmpty || context.last?.isWhitespace == true
        case .sentences:
            let trimmed = context.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.last?.isNewline == true { return true }
            guard let last = trimmed.last else { return false }
            return context.last?.isWhitespace == true && ".!?".contains(last)
        default: return false
        }
    }

    private func updateKeyCapitalization() {
        if !numbers && keyCapitalization != uppercase { rebuildKeys() }
    }

    private func changeShift() {
        let now = Date.now
        if capsLock {
            capsLock = false
            shiftOverride = false
            lastShift = nil
        } else if let lastShift, now.timeIntervalSince(lastShift) < 0.35 {
            capsLock = true
            shiftOverride = nil
            self.lastShift = nil
        } else {
            shiftOverride = !uppercase
            lastShift = now
        }
        rebuildKeys()
    }

    private func type(_ text: String) {
        shiftOverride = nil
        lastShift = nil
        textDocumentProxy.insertText(text)
        updateKeyCapitalization()
    }

    private func rebuildKeys() {
        keyCapitalization = uppercase
        for row in keys.arrangedSubviews { row.removeFromSuperview() }
        let layout = numbers ? ["1234567890", "-/:;()$&@", ".,?!'\u{0022}"] : ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
        for (index, letters) in layout.enumerated() {
            let row = UIStackView()
            row.distribution = .fillEqually
            row.spacing = 4
            if index == 2 && !numbers {
                row.addArrangedSubview(key("", symbol: capsLock ? "capslock.fill" : uppercase ? "shift.fill" : "shift",
                    label: capsLock ? "Caps Lock On" : "Shift", utility: true) { [weak self] in
                    self?.changeShift()
                })
            }
            for character in letters {
                let letter = uppercase && !numbers ? character.uppercased() : String(character)
                row.addArrangedSubview(key(letter) { [weak self] in self?.type(letter) })
            }
            if index == 2 {
                row.addArrangedSubview(key("", symbol: "delete.left", label: "Delete", utility: true) { [weak self] in
                    self?.textDocumentProxy.deleteBackward()
                    self?.updateKeyCapitalization()
                })
            }
            keys.addArrangedSubview(row)
        }
        let bottom = UIStackView()
        bottom.spacing = 4
        let mode = key(numbers ? "ABC" : "123", utility: true) { [weak self] in
            guard let self else { return }
            numbers.toggle()
            rebuildKeys()
        }
        mode.widthAnchor.constraint(equalToConstant: 52).isActive = true
        bottom.addArrangedSubview(mode)
        bottom.addArrangedSubview(key("space", label: "Space") { [weak self] in self?.type(" ") })
        let enter = key("return", label: "Return", utility: true) { [weak self] in self?.type("\n") }
        enter.widthAnchor.constraint(equalToConstant: 68).isActive = true
        bottom.addArrangedSubview(enter)
        keys.addArrangedSubview(bottom)
    }

    private func control(symbol: String, label: String) -> UIButton {
        let button = key("", symbol: symbol, label: label, utility: true, action: {})
        button.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        return button
    }

    private func key(_ title: String, symbol: String? = nil, label: String? = nil, utility: Bool = false,
                     action: @escaping () -> Void) -> UIButton {
        let button = UIButton(type: .system)
        configure(button, title: title, image: symbol.flatMap { UIImage(systemName: $0) },
                  label: label ?? title, utility: utility)
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 39).isActive = true
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    }

    private func configure(_ button: UIButton, title: String = "", image: UIImage?, label: String, utility: Bool) {
        var configuration = UIButton.Configuration.filled()
        configuration.title = title
        configuration.image = image
        configuration.imagePadding = 6
        configuration.cornerStyle = .medium
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: image == nil ? 2 : 8,
                                                             bottom: 6, trailing: image == nil ? 2 : 8)
        configuration.baseBackgroundColor = utility ? Palette.utility : Palette.key
        configuration.baseForegroundColor = Palette.ink
        button.configuration = configuration
        button.accessibilityLabel = label
    }
}
