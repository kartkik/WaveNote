import AVFoundation
import SwiftUI

struct HomeView: View {
    private enum UpgradeSource: String, Identifiable {
        case home, recording
        var id: String { rawValue }
    }

    private enum CaptureMode { case audio, live }

    @Binding var shortcut: VoicePadShortcut?
    let canUseShortcut: Bool
    @State private var selectedTab = "notes"
    @State private var selectedNote: NoteRoute?
    @State private var selectedFavorite: NoteRoute?
    @State private var selectedReminder: NoteRoute?
    @State private var keyboardDictation = false
    @State private var confirmLiveCapture = false
    @State private var upgradeSource: UpgradeSource?
    @State private var recordingAfterUpgrade: CaptureMode?
    @State private var library = RecorderViewModel()
    @State private var player = PlayerViewModel()
    @State private var search = ""
    @State private var folder = ""
    @State private var tag = ""
    @State private var archived = false
    @State private var oldestFirst = false
    @State private var composing = false
    @State private var importing = false

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                feed(title: "VoicePad", items: notes, empty: "No Notes", selection: $selectedNote,
                     showUpcoming: search.isEmpty && !archived)
                    .searchable(text: $search, prompt: "Search notes, transcripts and tags")
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            NavigationLink {
                                AskVoicePad(library: library, player: player)
                            } label: {
                                Label("Ask VoicePad", systemImage: "sparkle.magnifyingglass")
                            }
                        }
                        if !SubscriptionStore.shared.hasSubscription {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button { upgradeSource = .home } label: {
                                    Label("Upgrade", systemImage: "sparkles")
                                        .labelStyle(.titleAndIcon)
                                        .font(.subheadline.weight(.semibold))
                                }
                                .tint(VoicePadStyle.accent)
                            }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Menu("Filters", systemImage: "line.3.horizontal.decrease") {
                                Toggle("Archived", isOn: $archived)
                                Toggle("Oldest First", isOn: $oldestFirst)
                                if !library.folders.isEmpty { Picker("Folder", selection: $folder) {
                                    Text("All Folders").tag("")
                                    ForEach(library.folders, id: \.self) { Text($0).tag($0) }
                                } }
                                if !tags.isEmpty { Picker("Tag", selection: $tag) {
                                    Text("All Tags").tag("")
                                    ForEach(tags, id: \.self) { Text($0).tag($0) }
                                } }
                                Button("Import Audio", systemImage: "square.and.arrow.down") { importing = true }
                            }
                        }
                    }
                    .safeAreaInset(edge: .bottom, spacing: 0) { captureBar }
            }
            .tabItem { Label("Notes", systemImage: "note.text") }
            .tag("notes")

            NavigationStack {
                feed(title: "Favorites", items: library.recordings.filter { $0.isFavorited && !$0.isArchived },
                     empty: "No Favorites", selection: $selectedFavorite)
            }
            .tabItem { Label("Favorites", systemImage: "heart") }
            .tag("favorites")

            NavigationStack {
                feed(title: "Agenda", items: upcoming, empty: "No Upcoming Reminders", selection: $selectedReminder,
                     chronological: true)
            }
            .tabItem { Label("Agenda", systemImage: "calendar") }
            .tag("agenda")

            NavigationStack {
                FolderLibrary(library: library, player: player)
            }
            .tabItem { Label("Folders", systemImage: "folder") }
            .tag("folders")

            NavigationStack {
                VoicePadSettings(library: library, player: player)
            }
            .tabItem { Label("Settings", systemImage: "gearshape") }
            .tag("settings")
        }
        .tint(VoicePadStyle.accent)
        .onChange(of: SubscriptionStore.shared.hasSubscription, initial: true) { _, subscribed in
            if subscribed { library.resumeTranscriptions() }
        }
        .onChange(of: shortcut, initial: true) { _, _ in openShortcut() }
        .onChange(of: canUseShortcut) { _, _ in openShortcut() }
        .sheet(isPresented: $keyboardDictation) { KeyboardDictationView().privacyShield() }
        .sheet(item: $upgradeSource, onDismiss: resumeCaptureAfterUpgrade) { source in
            NavigationStack {
                SubscriptionView(
                    recordAudio: source == .recording ? { closeUpgrade(toRecord: .audio) } : nil,
                    recordLive: source == .recording ? { closeUpgrade(toRecord: .live) } : nil
                )
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Close Upgrade", systemImage: "xmark") { upgradeSource = nil }
                            .labelStyle(.iconOnly)
                    }
                }
            }
            .presentationDetents([.fraction(0.85), .large])
            .presentationDragIndicator(.visible)
            .privacyShield()
        }
        .confirmationDialog("Start a live recording?", isPresented: $confirmLiveCapture, titleVisibility: .visible) {
            Button("Start Live Recording") { startRecording(.live) }
            Button("Record Audio Only") { startRecording(.audio) }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { notification in
            guard notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                    == AVAudioSession.InterruptionType.began.rawValue else { return }
            library.handleInterruption()
            player.handleInterruption()
        }
        .sheet(isPresented: $composing) { NoteEditor(library: library).privacyShield() }
        .sheet(isPresented: Binding(get: { library.isRecording }, set: { _ in })) {
            RecordingSheetView(recorder: library)
                .privacyShield()
                .presentationDetents([.large])
                .interactiveDismissDisabled()
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url): Task { await library.importAudio(url) }
            case .failure(let error): library.errorMessage = error.localizedDescription
            }
        }
        .alert("Microphone Access Needed", isPresented: $library.showPermissionAlert) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow microphone access in Settings to record audio.")
        }
        .alert("VoicePad", isPresented: Binding(
            get: { !library.isRecording && (library.errorMessage != nil || player.errorMessage != nil) },
            set: { if !$0 { library.errorMessage = nil; player.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(library.errorMessage ?? player.errorMessage ?? "")
        }
    }

    private var tags: [String] { Set(library.recordings.flatMap(\.tags)).sorted() }
    private func openDictation() {
        guard !library.isRecording && !library.isRequestingPermission else { return }
        player.stop()
        keyboardDictation = true
    }

    private func requestLiveRecording(confirmStart: Bool = false) {
        guard !library.isRecording, !library.isRequestingPermission, library.pendingRecording == nil,
              upgradeSource == nil else { return }
        if !SubscriptionStore.shared.hasSubscription {
            upgradeSource = .recording
        } else if confirmStart {
            confirmLiveCapture = true
        } else {
            startRecording(.live)
        }
    }

    private func startRecording(_ mode: CaptureMode) {
        guard !library.isRecording, !library.isRequestingPermission, library.pendingRecording == nil else { return }
        player.stop()
        library.toggleRecording(live: mode == .live)
    }

    private func closeUpgrade(toRecord mode: CaptureMode) {
        recordingAfterUpgrade = mode
        upgradeSource = nil
    }

    private func resumeCaptureAfterUpgrade() {
        guard let mode = recordingAfterUpgrade else { return }
        recordingAfterUpgrade = nil
        if mode == .live && !TranscriptionAccess.shared.canStart {
            requestLiveRecording()
        } else {
            startRecording(mode)
        }
    }

    private func openShortcut() {
        guard canUseShortcut, let shortcut else { return }
        self.shortcut = nil
        switch shortcut {
        case .agenda:
            selectedTab = "agenda"
        case .write:
            selectedTab = "notes"
            if !library.isRecording && !keyboardDictation { composing = true }
        case .record:
            selectedTab = "notes"
            if !keyboardDictation && !composing {
                requestLiveRecording(confirmStart: true)
            }
        }
    }

    private var upcoming: [Recording] {
        library.recordings.filter { ($0.reminder ?? .distantPast) > .now }
            .sorted { ($0.reminder ?? .distantFuture) < ($1.reminder ?? .distantFuture) }
    }

    private var notes: [Recording] {
        let filtered = library.matchingRecordings(search).filter {
            $0.isArchived == archived && (folder.isEmpty || !library.folders.contains(folder) || $0.folder == folder) &&
                (tag.isEmpty || $0.tags.contains(tag))
        }
        return filtered.sorted {
            if $0.isPinned != $1.isPinned { return $0.isPinned }
            return oldestFirst ? $0.date < $1.date : $0.date > $1.date
        }
    }

    private var captureBar: some View {
        VStack(spacing: 10) {
            if let active = player.currentRecording {
                HStack {
                    Button { player.togglePlayPause() } label: {
                        Label(player.isPlaying ? "Pause" : "Play", systemImage: player.isPlaying ? "pause.fill" : "play.fill")
                            .labelStyle(.iconOnly)
                    }
                    Text(active.title).font(.subheadline).lineLimit(1)
                    Spacer()
                    Button("Close Player", systemImage: "xmark") { player.stop() }.labelStyle(.iconOnly)
                }
            }
            if library.pendingRecording != nil {
                Button("Retry Saving Recording", action: library.retrySavingRecording)
            }
            HStack(spacing: 8) {
                Menu {
                    Button("Record Audio Only", systemImage: "mic") { startRecording(.audio) }
                } label: {
                    captureIcon("ellipsis", title: "More Capture Options")
                }
                .disabled(library.isRecording || library.isRequestingPermission || library.pendingRecording != nil)
                Button(action: openDictation) {
                    captureIcon("waveform", title: "Keyboard Dictation")
                }
                .disabled(library.isRecording || library.isRequestingPermission)
                Button { composing = true } label: {
                    Label("Write", systemImage: "square.and.pencil").frame(maxWidth: .infinity)
                }
                .buttonStyle(VoicePadButtonStyle(.secondary))
                RecordingButton(action: .start, isBusy: library.isRequestingPermission) { requestLiveRecording() }
                    .disabled(library.isRecording || library.isRequestingPermission || library.pendingRecording != nil)
            }
            .padding(6)
            .background(VoicePadStyle.surface, in: RoundedRectangle(cornerRadius: 32))
            .overlay {
                RoundedRectangle(cornerRadius: 32)
                    .strokeBorder(VoicePadStyle.accent.opacity(0.12))
                    .allowsHitTesting(false)
            }
        }
        .padding(.horizontal, VoicePadStyle.spacing)
        .padding(.vertical, 10)
        .background(VoicePadStyle.paper)
    }

    private func captureIcon(_ symbol: String, title: LocalizedStringKey) -> some View {
        Image(systemName: symbol)
            .font(.body.weight(.semibold))
            .frame(width: 44, height: 44)
            .contentShape(.rect)
            .accessibilityLabel(Text(title))
    }

    private func feed(title: String, items: [Recording], empty: String, selection: Binding<NoteRoute?>, chronological: Bool = false,
                      showUpcoming: Bool = false) -> some View {
        List {
            if showUpcoming && !upcoming.isEmpty {
                Section {
                    ForEach(upcoming.prefix(2)) { note in
                        noteCard(note, selection: selection, showReminder: true)
                    }
                } header: {
                    HStack {
                        Text("Coming Up")
                        Spacer()
                        Button("View Agenda") { selectedTab = "agenda" }
                            .textCase(nil)
                    }
                }
            }
            if items.isEmpty {
                ContentUnavailableView(empty, systemImage: chronological ? "calendar" : "waveform",
                    description: title == "VoicePad" && library.recordings.isEmpty
                        ? Text("Record an idea or write a note.") : nil)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(groups(for: items, reminders: chronological)) { group in
                    Section {
                        ForEach(group.notes) { note in noteCard(note, selection: selection, showReminder: chronological) }
                    } header: {
                        Text(group.title).font(.caption.weight(.semibold))
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(VoicePadStyle.paper)
        .navigationTitle(title)
        .noteCardDestination(selection: selection, library: library, player: player)
    }

    private func noteCard(_ note: Recording, selection: Binding<NoteRoute?>, showReminder: Bool) -> some View {
        NoteCard(note: note, library: library, player: player, open: { selection.wrappedValue = $0 }, showsReminder: showReminder)
            .noteCardRow()
            .swipeActions(edge: .leading) {
                Button {
                    library.toggleFavorite(note)
                } label: {
                    Label(note.isFavorited ? "Unfavorite" : "Favorite", systemImage: "heart")
                }
                .tint(VoicePadStyle.amber)
            }
    }

    private func groups(for items: [Recording], reminders: Bool) -> [FeedGroup] {
        let calendar = Calendar.current
        var groups: [FeedGroup] = []
        var positions: [String: Int] = [:]
        for note in items {
            let date = (reminders ? note.reminder : nil) ?? note.date
            let day = calendar.startOfDay(for: date)
            let pinned = !reminders && note.isPinned
            let id = pinned ? "pinned" : String(day.timeIntervalSinceReferenceDate)
            if let index = positions[id] {
                groups[index].notes.append(note)
            } else {
                let title: String
                if pinned {
                    title = "Pinned"
                } else if calendar.isDateInToday(date) {
                    title = "Today"
                } else if calendar.isDateInYesterday(date) {
                    title = "Yesterday"
                } else {
                    title = date.formatted(date: .abbreviated, time: .omitted)
                }
                positions[id] = groups.count
                groups.append(FeedGroup(id: id, title: title, notes: [note]))
            }
        }
        return groups
    }

    private struct FeedGroup: Identifiable {
        let id: String
        let title: String
        var notes: [Recording]
    }
}
