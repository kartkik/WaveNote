import SwiftUI

struct FolderLibrary: View {
    let library: RecorderViewModel
    let player: PlayerViewModel
    @State private var query = ""
    @State private var draft = ""
    @State private var selected: String?
    @State private var selectedNote: NoteRoute?
    @State private var editing = false
    @State private var deleting = false

    var body: some View {
        List {
            ForEach(library.folders.filter { query.isEmpty || $0.localizedStandardContains(query) }, id: \.self) { folder in
                NavigationLink {
                    List(library.recordings.filter { $0.folder == folder }) { note in
                        NoteCard(note: note, library: library, player: player, open: { selectedNote = $0 })
                            .noteCardRow()
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .background(VoicePadStyle.paper)
                    .navigationTitle(folder)
                    .noteCardDestination(selection: $selectedNote, library: library, player: player)
                } label: {
                    Label {
                        LabeledContent(folder, value: library.recordings.filter { $0.folder == folder }.count.formatted())
                    } icon: {
                        Image(systemName: "folder.fill").foregroundStyle(VoicePadStyle.accent)
                    }
                }
                .contextMenu {
                    Button("Rename Folder", systemImage: "pencil") {
                        selected = folder
                        draft = folder
                        editing = true
                    }
                    Button("Delete Folder", systemImage: "trash", role: .destructive) {
                        selected = folder
                        deleting = true
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(VoicePadStyle.paper)
        .navigationTitle("Folders")
        .searchable(text: $query, prompt: "Find folders")
        .overlay {
            if library.folders.isEmpty { ContentUnavailableView("No Folders", systemImage: "folder") }
        }
        .toolbar {
            Button("New Folder", systemImage: "folder.badge.plus") {
                selected = nil
                draft = ""
                editing = true
            }
        }
        .alert(selected == nil ? "New Folder" : "Rename Folder", isPresented: $editing) {
            TextField("Folder Name", text: $draft)
            Button("Save") { library.updateFolder(selected, to: draft) }
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete this folder?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete Folder", role: .destructive) {
                if let selected { library.updateFolder(selected, to: "") }
            }
        } message: {
            Text("Its notes will stay in the library without a folder.")
        }
    }
}
