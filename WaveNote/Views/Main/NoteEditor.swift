import SwiftUI

struct NoteEditor: View {
    let library: RecorderViewModel
    var note: Recording?

    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var notes = ""
    @State private var tags = ""
    @State private var folder = ""
    @State private var showSaveError = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $title)
                Section {
                    TextEditor(text: $notes)
                        .frame(minHeight: 180)
                        .accessibilityLabel("Note Body")
                } header: {
                    Text("Note")
                } footer: {
                    Text("Use the microphone on the iOS keyboard to dictate when available.")
                }
                Section("Organize") {
                    TextField("Folder", text: $folder)
                    if !library.folders.isEmpty {
                        Menu("Choose Existing Folder", systemImage: "folder") {
                            Button("No Folder") { folder = "" }
                            ForEach(library.folders, id: \.self) { name in
                                Button(name) { folder = name }
                            }
                        }
                    }
                    TextField("Tags, separated by commas", text: $tags)
                }
            }
            .scrollContentBackground(.hidden)
            .background(VoicePadStyle.paper)
            .navigationTitle(note == nil ? "New Note" : "Edit Note")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(trimmedTitle.isEmpty && notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                guard let note else { return }
                title = note.title
                notes = note.notes
                tags = note.tags.joined(separator: ", ")
                folder = note.folder
            }
            .alert("Could Not Save Note", isPresented: $showSaveError) {
                Button("OK", role: .cancel) { library.errorMessage = nil }
            } message: {
                Text(library.errorMessage ?? "This note is unavailable.")
            }
        }
    }

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func save() {
        let body = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = trimmedTitle.isEmpty ? String(body.split(whereSeparator: \.isNewline).first?.prefix(60) ?? "Untitled Note") : trimmedTitle
        let folder = folder.trimmingCharacters(in: .whitespacesAndNewlines)
        let saved: Bool
        if let note {
            saved = library.edit(note.id) {
                if $0.notes != body && $0.transcript == nil { $0.summary = nil }
                $0.title = title
                $0.notes = body
                $0.tags = RecorderViewModel.tags(from: tags)
                $0.folder = folder
            }
        } else {
            saved = library.saveTextNote(title: title, body: body, tags: tags, folder: folder)
        }
        if saved { dismiss() } else { showSaveError = true }
    }
}

struct TextRevision: View {
    let title: String
    @Binding var text: String
    let save: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TextEditor(text: $text)
                .padding()
                .accessibilityLabel(title)
                .navigationTitle(title)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
                }
        }
    }
}
