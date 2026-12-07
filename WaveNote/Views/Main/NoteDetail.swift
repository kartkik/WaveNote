import SwiftUI

struct NoteDetail: View {
    let id: UUID
    let library: RecorderViewModel
    let player: PlayerViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var section: String
    @State private var editing = false
    @State private var trimming = false
    @State private var editingTranscript = false
    @State private var editingSummary = false
    @State private var deleting = false
    @State private var scheduling = false
    @State private var reminderError: String?
    @State private var updatingReminder = false
    @State private var reminderDate = Date().addingTimeInterval(3600)
    @State private var draft = ""
    @State private var transcriptQuery = ""
    @State private var actionDraft = ""
    @State private var exporting = false
    @State private var exportFormat: NoteExportFormat = .text
    @State private var export: ExportedNote?

    enum OpeningSection: Hashable {
        case note, summary
    }

    init(id: UUID, library: RecorderViewModel, player: PlayerViewModel, opening: OpeningSection = .note) {
        self.id = id
        self.library = library
        self.player = player
        let hasAudio = library.recordings.first(where: { $0.id == id })?.url != nil
        _section = State(initialValue: opening == .summary ? "Summary" : hasAudio ? "Audio" : "Notes")
    }

    var body: some View {
        if let note = library.recordings.first(where: { $0.id == id }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(note.title).font(.system(.largeTitle, design: .serif, weight: .semibold))
                    Text(note.date.formatted(date: .long, time: .shortened)).foregroundStyle(.secondary)
                    if !note.folder.isEmpty { Label(note.folder, systemImage: "folder") }
                    if !note.tags.isEmpty {
                        Text(note.tags.map { "#" + $0 }.joined(separator: "  ")).foregroundStyle(VoicePadStyle.accent)
                    }
                    if let reminder = note.reminder { Label(reminder.formatted(), systemImage: "bell") }

                    Picker("Note Section", selection: $section) {
                        if note.url != nil {
                            Text("Audio").tag("Audio")
                            Text("Transcript").tag("Transcript")
                        }
                        Text("Summary").tag("Summary")
                        Text("Notes").tag("Notes")
                    }
                    .pickerStyle(.segmented)

                    switch section {
                    case "Audio": AudioControls(note: note, library: library, player: player)
                    case "Transcript": transcript(note)
                    case "Summary": summary(note)
                    default:
                        if note.notes.isEmpty {
                            Button("Add Notes", systemImage: "square.and.pencil") { editing = true }
                        } else {
                            Text(note.notes).textSelection(.enabled)
                        }
                    }
                }
                .frame(maxWidth: 680, alignment: .leading)
                .padding(VoicePadStyle.spacing)
                .frame(maxWidth: .infinity)
            }
            .background(VoicePadStyle.surface)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu("Note Actions", systemImage: "ellipsis.circle") {
                        Button("Edit Note", systemImage: "square.and.pencil") { editing = true }
                        Button(note.isFavorited ? "Remove Favorite" : "Favorite", systemImage: "heart") {
                            library.toggleFavorite(note)
                        }
                        Button(note.isPinned ? "Unpin" : "Pin", systemImage: "pin") {
                            library.edit(id) { $0.isPinned.toggle() }
                        }
                        Button(note.isArchived ? "Restore" : "Archive", systemImage: "archivebox") {
                            library.edit(id) { $0.isArchived.toggle() }
                        }
                        Button("Set Reminder", systemImage: "bell") {
                            reminderDate = max(note.reminder ?? .now, .now.addingTimeInterval(60))
                            reminderError = nil
                            scheduling = true
                        }
                        .disabled(updatingReminder)
                        if note.reminder != nil {
                            Button("Remove Reminder", systemImage: "bell.slash") { updateReminder(nil) }
                                .disabled(updatingReminder)
                        }
                        Button("Duplicate", systemImage: "plus.square.on.square") { library.duplicate(note) }
                        if let url = note.url {
                            if note.duration >= 0.1 {
                                Button("Trim a Copy", systemImage: "scissors") { trimming = true }
                            }
                            ShareLink(item: url) { Label("Share Audio", systemImage: "square.and.arrow.up") }
                        }
                        if !note.notes.isEmpty {
                            ShareLink(item: note.notes) { Label("Share Note", systemImage: "square.and.arrow.up") }
                        }
                        Menu("Export Note", systemImage: "square.and.arrow.up.on.square") {
                            ForEach(NoteExportFormat.allCases, id: \.self) { format in
                                if (format != .srt && format != .vtt) || note.segments.contains(where: { $0.end != nil }) {
                                    Button(format.rawValue) {
                                        do {
                                            export = ExportedNote(data: try format.data(for: note))
                                            exportFormat = format
                                            exporting = true
                                        } catch {
                                            library.errorMessage = error.localizedDescription
                                        }
                                    }
                                }
                            }
                        }
                        Button("Delete Note", systemImage: "trash", role: .destructive) { deleting = true }
                    }
                }
            }
            .fileExporter(isPresented: $exporting, document: export, contentType: exportFormat.contentType,
                          defaultFilename: note.title.replacingOccurrences(of: "/", with: "-")) { result in
                export = nil
                if case .failure(let error) = result { library.errorMessage = error.localizedDescription }
            }
            .sheet(isPresented: $trimming) { TrimAudioSheet(note: note, library: library).privacyShield() }
            .sheet(isPresented: $editing) { NoteEditor(library: library, note: note).privacyShield() }
            .sheet(isPresented: $editingTranscript) {
                TextRevision(title: "Edit Transcript", text: $draft) {
                    if library.edit(id, change: {
                        $0.transcript = draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : draft
                        $0.segments = []
                        $0.summary = nil
                    }) { editingTranscript = false }
                }.privacyShield()
            }
            .sheet(isPresented: $editingSummary) {
                TextRevision(title: "Edit Summary", text: $draft) {
                    if library.edit(id, change: { $0.summary = draft.isEmpty ? nil : draft }) { editingSummary = false }
                }.privacyShield()
            }
            .sheet(isPresented: $scheduling) {
                NavigationStack {
                    Form {
                        DatePicker("Remind Me", selection: $reminderDate, in: Date.now...)
                            .disabled(updatingReminder)
                        if let reminderError {
                            Text(reminderError).font(.footnote).foregroundStyle(.secondary)
                        }
                        ReminderNotificationSettings(allowsRequest: false)
                    }
                    .navigationTitle("Reminder")
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Cancel") { scheduling = false }.disabled(updatingReminder)
                            }
                            ToolbarItem(placement: .confirmationAction) {
                                Button(updatingReminder ? "Saving…" : "Save") { updateReminder(reminderDate) }
                                    .disabled(updatingReminder)
                            }
                        }
                }
                .privacyShield()
                .interactiveDismissDisabled(updatingReminder)
                .presentationDetents([.medium, .large])
            }
            .confirmationDialog("Delete this note?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete Note", role: .destructive) {
                    if player.currentRecording?.id == id { player.stop() }
                    library.delete(note)
                    if !library.recordings.contains(where: { $0.id == id }) { dismiss() }
                }
            }
        }
    }

    private func addAction() {
        let text = actionDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if library.edit(id, change: { $0.actionItems.append(NoteActionItem(text: text)) }) {
            actionDraft = ""
        }
    }

    private func updateReminder(_ date: Date?) {
        updatingReminder = true
        reminderError = nil
        Task {
            defer { updatingReminder = false }
            do {
                if try await library.setReminder(date, for: id) {
                    if date != nil { scheduling = false }
                } else if date != nil {
                    reminderError = library.errorMessage ?? "Could not save the reminder."
                    library.errorMessage = nil
                }
            } catch {
                if date != nil { reminderError = error.localizedDescription }
                else { library.errorMessage = error.localizedDescription }
            }
        }
    }

    private func transcript(_ note: Recording) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if library.transcribingIDs.contains(id) {
                ProgressView("Transcription in progress")
                Button("Cancel Transcription", role: .cancel) { library.cancelTranscription(id) }
            }
            if note.isTrialTranscript {
                Label("Free preview · up to 60 seconds", systemImage: "clock")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let text = note.transcript {
                HStack {
                    Button("Edit", systemImage: "pencil") {
                        draft = text
                        editingTranscript = true
                    }
                    Button("Copy", systemImage: "document.on.document") { UIPasteboard.general.string = text }
                    ShareLink(item: text) { Label("Share", systemImage: "square.and.arrow.up") }
                }
                .buttonStyle(VoicePadButtonStyle(.secondary))
                if note.segments.isEmpty {
                    Text(text).textSelection(.enabled)
                } else {
                    TextField("Find in Transcript", text: $transcriptQuery).textFieldStyle(.roundedBorder)
                    ForEach(note.segments.filter { transcriptQuery.isEmpty || $0.text.localizedStandardContains(transcriptQuery) }) { segment in
                        Button {
                            player.seek(note, to: segment.time)
                        } label: {
                            HStack(alignment: .top) {
                                Text(Duration.seconds(segment.time).formatted(.time(pattern: .minuteSecond)))
                                    .font(.caption.monospacedDigit()).foregroundStyle(VoicePadStyle.accent)
                                Text(segment.text).foregroundStyle(.primary).frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if !library.transcribingIDs.contains(id) {
                if !TranscriptionAccess.shared.canStart {
                    NavigationLink {
                        SubscriptionView()
                    } label: {
                        Label("Subscribe to Transcribe", systemImage: "lock")
                    }
                } else if TranscriptionService.shared.isPrepared {
                    let title = SubscriptionStore.shared.hasSubscription
                        ? (note.transcript == nil ? "Transcribe" : "Transcribe Again")
                        : "Transcribe Free Preview (Up to 60 Seconds)"
                    Button(title, systemImage: "waveform") {
                        library.transcribe(note)
                    }
                } else {
                    Text("Download the transcription model in Settings to transcribe audio on this device.")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func summary(_ note: Recording) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if let summary = note.summary {
                Text(summary).textSelection(.enabled)
                HStack {
                    Button("Edit", systemImage: "pencil") {
                        draft = summary
                        editingSummary = true
                    }
                    ShareLink(item: summary) { Label("Share", systemImage: "square.and.arrow.up") }
                }.buttonStyle(VoicePadButtonStyle(.secondary))
            }
            if library.summarizingIDs.contains(id) {
                ProgressView("Generating Summary")
            } else if !(note.transcript ?? note.notes).isEmpty {
                Button(note.summary == nil ? "Generate Summary" : "Regenerate", systemImage: "sparkles") {
                    Task { await library.summarize(note) }
                }
                if !LocalInsights.supportsGenerativeSummary {
                    Text("Basic summary uses excerpts from your note. Generative summaries require Apple Intelligence.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            } else {
                Text("Add notes or transcribe this recording to generate a summary.").foregroundStyle(.secondary)
            }
            Divider()
            Text("Action Items").font(.headline)
            ForEach(note.actionItems) { item in
                HStack {
                    Button {
                        library.edit(id) { updated in
                            if let index = updated.actionItems.firstIndex(where: { $0.id == item.id }) {
                                updated.actionItems[index].completed.toggle()
                            }
                        }
                    } label: {
                        Label(item.text, systemImage: item.completed ? "checkmark.circle.fill" : "circle")
                            .strikethrough(item.completed)
                    }
                    .accessibilityAddTraits(item.completed ? [.isSelected] : [])
                    Spacer()
                    Button("Remove Action Item", systemImage: "xmark") {
                        library.edit(id) { $0.actionItems.removeAll { $0.id == item.id } }
                    }.labelStyle(.iconOnly)
                }
            }
            HStack {
                TextField("New Action Item", text: $actionDraft)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(addAction)
                Button("Add", action: addAction)
                    .disabled(actionDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}

struct AudioControls: View {
    let note: Recording
    let library: RecorderViewModel
    let player: PlayerViewModel

    @State private var waveform: [Float] = []

    private var selected: Bool { player.currentRecording?.id == note.id }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !waveform.isEmpty {
                WaveformView(samples: waveform, barColor: VoicePadStyle.accent)
                    .frame(height: 48)
                    .accessibilityHidden(true)
            }
            TimelineView(.periodic(from: .now, by: 0.2)) { _ in
                let time = selected ? player.position : 0
                VStack {
                    Slider(value: Binding(get: { time }, set: { player.seek(note, to: $0) }),
                           in: 0...max(note.duration, 0.01))
                    .accessibilityLabel("Playback Position")
                    HStack {
                        Text(Duration.seconds(time).formatted(.time(pattern: .minuteSecond)))
                        Spacer()
                        Text(note.formattedDuration)
                    }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            HStack {
                Button("Back 10 Seconds", systemImage: "gobackward.10") {
                    player.seek(note, to: max(0, (selected ? player.position : 0) - 10))
                }.labelStyle(.iconOnly)
                Button(selected && player.isPlaying ? "Pause" : "Play",
                       systemImage: selected && player.isPlaying ? "pause.fill" : "play.fill") {
                    if selected { player.togglePlayPause() } else { player.play(note) }
                }.buttonStyle(VoicePadButtonStyle(.primary))
                Button("Forward 10 Seconds", systemImage: "goforward.10") {
                    player.seek(note, to: (selected ? player.position : 0) + 10)
                }.labelStyle(.iconOnly)
                Spacer()
                Menu("Speed", systemImage: "speedometer") {
                    Picker("Speed", selection: Binding(get: { player.speed }, set: { player.speed = $0 })) {
                        ForEach([Float(0.5), 0.75, 1, 1.25, 1.5, 2], id: \.self) {
                            Text("\($0.formatted())×").tag($0)
                        }
                    }
                }
            }
            Button("Add Bookmark", systemImage: "bookmark") {
                let time = selected ? player.position : 0
                library.edit(note.id) { $0.bookmarks.append(AudioBookmark(time: time)) }
            }
            .disabled(!selected)
            ForEach(note.bookmarks.sorted { $0.time < $1.time }) { bookmark in
                HStack {
                    Button {
                        player.seek(note, to: bookmark.time)
                    } label: {
                        Label(bookmark.time.formattedAsPlaybackTime, systemImage: "bookmark.fill")
                    }
                    Spacer()
                    Button("Remove Bookmark", systemImage: "xmark") {
                        library.edit(note.id) { $0.bookmarks.removeAll { $0.id == bookmark.id } }
                    }.labelStyle(.iconOnly)
                }
            }
        }
        .task(id: note.url) {
            guard let url = note.url else { return }
            let reader = Task.detached(priority: .utility) { try WaveformReader.samples(at: url) }
            let samples = await withTaskCancellationHandler {
                (try? await reader.value) ?? []
            } onCancel: {
                reader.cancel()
            }
            if !Task.isCancelled { waveform = samples }
        }
    }
}

struct TrimAudioSheet: View {
    let note: Recording
    let library: RecorderViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var start: TimeInterval = 0
    @State private var end: TimeInterval = 0
    @State private var saving = false
    @State private var failed = false

    var body: some View {
        NavigationStack {
            Form {
                LabeledContent("Start", value: start.formattedAsPlaybackTime)
                Slider(value: $start, in: 0...note.duration)
                    .accessibilityLabel("Trim Start")
                    .onChange(of: start) { _, value in if value > end { end = value } }
                LabeledContent("End", value: end.formattedAsPlaybackTime)
                Slider(value: $end, in: 0...note.duration)
                    .accessibilityLabel("Trim End")
                    .onChange(of: end) { _, value in if value < start { start = value } }
                if saving { ProgressView("Saving Trimmed Copy") }
            }
            .disabled(saving)
            .navigationTitle("Trim Audio")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(saving)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(saving) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save Copy") {
                        saving = true
                        Task {
                            let saved = await library.saveTrimmedCopy(note, from: start, to: end)
                            saving = false
                            if saved { dismiss() } else { failed = true }
                        }
                    }.disabled(saving || end - start < 0.1)
                }
            }
            .onAppear { end = note.duration }
            .alert("Could Not Save Copy", isPresented: $failed) {
                Button("OK", role: .cancel) { library.errorMessage = nil }
            } message: {
                Text(library.errorMessage ?? "Choose a valid range and try again.")
            }
        }
    }
}

private extension TimeInterval {
    var formattedAsPlaybackTime: String {
        Duration.seconds(self).formatted(.time(pattern: .minuteSecond))
    }
}
