import SwiftUI

struct AskVoicePad: View {
    let library: RecorderViewModel
    let player: PlayerViewModel
    @State private var query = ""
    @State private var submitted = ""
    @State private var noteID: UUID?
    @State private var answer: String?
    @State private var isThinking = false

    private var sources: [Recording] {
        library.recordings.filter { !$0.isArchived && (noteID == nil || $0.id == noteID) }
    }

    private var matches: [Match] {
        guard !submitted.isEmpty else { return [] }
        return sources.flatMap { note in
            let passages = note.segments.isEmpty
                ? [TranscriptSegment(time: 0, text: [note.transcript ?? "", note.notes].joined(separator: "\n"))]
                : note.segments
            return passages.flatMap { segment in
                LocalInsights.passages(in: segment.text, matching: submitted, limit: 2)
                    .map { Match(noteID: note.id, title: note.title, time: note.segments.isEmpty ? nil : segment.time, text: $0) }
            }
        }.prefix(8).map { $0 }
    }

    var body: some View {
        List {
            Section {
                Picker("Search In", selection: $noteID) {
                    Text("All Notes").tag(nil as UUID?)
                    ForEach(library.recordings.filter { !$0.isArchived }) { Text($0.title).tag(Optional($0.id)) }
                }
                TextField("Ask about your notes", text: $query).submitLabel(.search).onSubmit(run)
                Button("Ask VoicePad", systemImage: "sparkle.magnifyingglass", action: run)
                    .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isThinking)
            }

            if isThinking { ProgressView("Reviewing matching notes") }
            if let answer { Section("Answer") { Text(answer).textSelection(.enabled) } }
            if !submitted.isEmpty && matches.isEmpty {
                ContentUnavailableView("No Matching Passages", systemImage: "magnifyingglass")
            } else if !matches.isEmpty {
                Section("Sources") {
                    ForEach(Array(matches.enumerated()), id: \.offset) { _, match in
                        NavigationLink {
                            NoteDetail(id: match.noteID, library: library, player: player)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(match.title).font(.headline)
                                Text(match.text).font(.subheadline).foregroundStyle(.secondary)
                                if let time = match.time {
                                    Text(Duration.seconds(time).formatted(.time(pattern: .minuteSecond)))
                                        .font(.caption.monospacedDigit()).foregroundStyle(VoicePadStyle.accent)
                                }
                            }
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(VoicePadStyle.paper)
        .navigationTitle("Ask VoicePad")
        .onChange(of: noteID) { _, _ in
            submitted = ""
            answer = nil
        }
    }

    private func run() {
        guard !isThinking else { return }
        let question = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }
        submitted = question
        answer = nil
        let evidence = matches.enumerated().map { "[\($0.offset + 1)] \($0.element.text)" }.joined(separator: "\n")
        guard !evidence.isEmpty, LocalInsights.supportsGenerativeSummary else { return }
        isThinking = true
        Task {
            defer { isThinking = false }
            let response = try? await LocalInsights.answer(question, evidence: evidence)
            if submitted == question { answer = response }
        }
    }

    private struct Match {
        let noteID: UUID
        let title: String
        let time: TimeInterval?
        let text: String
    }
}
