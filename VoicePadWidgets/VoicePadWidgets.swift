import SwiftUI
import WidgetKit

@main
struct VoicePadWidgets: WidgetBundle {
    var body: some Widget {
        VoicePadShortcutWidget<RecordShortcut>()
        VoicePadShortcutWidget<WriteShortcut>()
        VoicePadShortcutWidget<AgendaShortcut>()
    }
}

private enum Shortcut: String {
    case record, write, agenda

    var title: String {
        switch self {
        case .record: "Live Recording"
        case .write: "New Note"
        case .agenda: "Agenda"
        }
    }

    var description: String {
        switch self {
        case .record: "Open VoicePad’s live recording controls."
        case .write: "Open a fresh note for typing or dictation."
        case .agenda: "Open upcoming note reminders."
        }
    }

    var icon: String {
        switch self {
        case .record: "waveform"
        case .write: "square.and.pencil"
        case .agenda: "calendar.badge.clock"
        }
    }

    var url: URL { URL(string: "voicepad://\(rawValue)")! }
}

private struct ShortcutEntry: TimelineEntry {
    let date: Date
}

private struct ShortcutProvider: TimelineProvider {
    func placeholder(in context: Context) -> ShortcutEntry { ShortcutEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (ShortcutEntry) -> Void) {
        completion(placeholder(in: context))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<ShortcutEntry>) -> Void) {
        completion(Timeline(entries: [placeholder(in: context)], policy: .never))
    }
}

private protocol ShortcutKind {
    static var shortcut: Shortcut { get }
}

private enum RecordShortcut: ShortcutKind { static let shortcut = Shortcut.record }
private enum WriteShortcut: ShortcutKind { static let shortcut = Shortcut.write }
private enum AgendaShortcut: ShortcutKind { static let shortcut = Shortcut.agenda }

private struct VoicePadShortcutWidget<Kind: ShortcutKind>: Widget {
    private var shortcut: Shortcut { Kind.shortcut }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "VoicePad.\(shortcut.rawValue)", provider: ShortcutProvider()) { _ in
            ShortcutTile(shortcut: shortcut)
                .widgetURL(shortcut.url)
        }
        .configurationDisplayName(shortcut.title)
        .description(shortcut.description)
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])
    }
}

private struct ShortcutTile: View {
    let shortcut: Shortcut
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                Image(systemName: shortcut.icon).font(.title2).accessibilityLabel(shortcut.title)
            case .accessoryRectangular:
                Label(shortcut.title, systemImage: shortcut.icon).font(.headline)
            default:
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: shortcut.icon).font(.largeTitle).widgetAccentable()
                    Text(shortcut.title).font(.headline)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
        }
        .foregroundStyle(scheme == .dark ? Color(red: 0.95, green: 0.92, blue: 0.85) : Color(red: 0.16, green: 0.15, blue: 0.13))
        .containerBackground(for: .widget) {
            Rectangle().fill(scheme == .dark ? Color(red: 0.15, green: 0.14, blue: 0.12) : Color(red: 0.96, green: 0.93, blue: 0.86))
        }
    }
}
