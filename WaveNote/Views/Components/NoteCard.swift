import SwiftUI

struct NoteRoute: Hashable {
    let id: UUID
    var section: NoteDetail.OpeningSection = .note
}

struct NoteCard: View {
    let note: Recording
    let library: RecorderViewModel
    let player: PlayerViewModel
    let open: (NoteRoute) -> Void
    var showsReminder = false

    private var isPlaying: Bool { player.currentRecording?.id == note.id && player.isPlaying }
    private var preview: String? {
        [note.summary, note.transcript, note.notes]
            .compactMap { $0 }
            .first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private var timestamp: String {
        let date = (showsReminder ? note.reminder : nil) ?? note.date
        let calendar = Calendar.current
        let day: String
        if calendar.isDateInToday(date) {
            day = String(localized: "Today")
        } else if calendar.isDateInYesterday(date) {
            day = String(localized: "Yesterday")
        } else {
            day = date.formatted(date: .abbreviated, time: .omitted)
        }
        return "\(day)  ·  \(date.formatted(date: .omitted, time: .shortened))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                open(NoteRoute(id: note.id))
            } label: {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        if showsReminder { Image(systemName: "bell") }
                        Text(timestamp)
                        if note.isPinned {
                            Image(systemName: "pin.fill").accessibilityLabel("Pinned")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    Text(note.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(2)

                    if library.transcribingIDs.contains(note.id) {
                        ProgressView("Transcribing…")
                            .font(.subheadline)
                            .controlSize(.small)
                    } else if let preview {
                        Text(preview)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    } 
                    else if note.url != nil {
                        Text("No transcript yet")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if !note.folder.isEmpty || !note.tags.isEmpty {
                        HStack {
                            if !note.folder.isEmpty { Label(note.folder, systemImage: "folder") }
                            if !note.tags.isEmpty { Text(note.tags.map { "#" + $0 }.joined(separator: " ")) }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.borderless)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    if note.url != nil { playButton }
                    Spacer(minLength: 4)
                    quickActions
                }
                VStack(alignment: .leading, spacing: 8) {
                    if note.url != nil { playButton }
                    quickActions
                }
            }
            .buttonStyle(.borderless)
        }
        .padding(14)
        .background(VoicePadStyle.surface, in: RoundedRectangle(cornerRadius: VoicePadStyle.corner))
        .contextMenu { organizationActions }
    }

    private var playButton: some View {
        Button {
            if player.currentRecording?.id == note.id {
                player.togglePlayPause()
            } else {
                player.play(note)
            }
        } label: {
            Label {
                Text(Duration.seconds(note.duration).formatted(.time(pattern: .minuteSecond(padMinuteToLength: 2))))
                    .monospacedDigit()
            } icon: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.caption.weight(.semibold))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.primary)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(VoicePadStyle.paper, in: Capsule())
            .contentShape(.capsule)
        }
        .accessibilityLabel(isPlaying ? "Pause Recording" : "Play Recording")
        .accessibilityValue(note.formattedDuration)
    }

    private var quickActions: some View {
        HStack(spacing: 6) {
            Button {
                open(NoteRoute(id: note.id, section: .summary))
            } label: {
                actionIcon("text.bubble", title: String(localized: "Open Summary for \(note.title)"))
            }

            Button {
                library.toggleFavorite(note)
            } label: {
                actionIcon(note.isFavorited ? "heart.fill" : "heart",
                           title: note.isFavorited ? "Remove Favorite" : "Add Favorite")
            }

            if let url = note.url {
                ShareLink(item: url) { actionIcon("square.and.arrow.up", title: "Share Audio") }
            } else {
                ShareLink(item: note.notes.isEmpty ? note.title : note.notes) {
                    actionIcon("square.and.arrow.up", title: "Share Note")
                }
            }

            Menu {
                organizationActions
            } label: {
                actionIcon("ellipsis", title: "Note Options")
            }
        }
    }

    private func actionIcon(_ symbol: String, title: String) -> some View {
        Image(systemName: symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.primary)
            .frame(width: 44, height: 44)
            .background(VoicePadStyle.paper, in: Circle())
            .contentShape(.circle)
            .accessibilityLabel(title)
    }

    @ViewBuilder
    private var organizationActions: some View {
        Button(note.isPinned ? "Unpin" : "Pin", systemImage: "pin") {
            library.edit(note.id) { $0.isPinned.toggle() }
        }
        Button(note.isArchived ? "Restore" : "Archive", systemImage: "archivebox") {
            library.edit(note.id) { $0.isArchived.toggle() }
        }
    }
}

extension View {
    func noteCardDestination(selection: Binding<NoteRoute?>, library: RecorderViewModel, player: PlayerViewModel) -> some View {
        navigationDestination(item: selection) { route in
            NoteDetail(id: route.id, library: library, player: player, opening: route.section)
                .id(route)
        }
    }

    func noteCardRow() -> some View {
        listRowBackground(VoicePadStyle.paper)
            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
            .listRowSeparator(.hidden)
    }
}
