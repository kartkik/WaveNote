import LocalAuthentication
import SwiftUI

struct VoicePadSettings: View {
    let library: RecorderViewModel
    let player: PlayerViewModel
    @AppStorage("autoTranscribe") private var autoTranscribe = true
    @AppStorage("transcriptLanguage") private var language = ""
    @AppStorage("lockLibrary") private var lockLibrary = false
    @AppStorage("appearance") private var appearance = "System"
    @AppStorage("recordingQuality") private var recordingQuality = "High"
    @State private var showWelcome = false
    @State private var confirmDelete = false
    @State private var authenticating = false

    var body: some View {
        Form {
            Section {
                NavigationLink {
                    SubscriptionView()
                } label: {
                    Label("Subscription", systemImage: "creditcard")
                }
            }

            ReminderNotificationSettings()

            Section("Appearance") {
                Picker("Theme", selection: $appearance) {
                    ForEach(["System", "Light", "Dark"], id: \.self) { Text($0).tag($0) }
                }
            }

            Section("Audio") {
                Picker("Recording Quality", selection: $recordingQuality) {
                    ForEach(["Standard", "High"], id: \.self) { Text($0).tag($0) }
                }
            }

            Section {
                Toggle("Automatically Transcribe New Recordings", isOn: $autoTranscribe)
                Picker("Language", selection: $language) {
                    Text("Detect Automatically").tag("")
                    ForEach(["en", "hi", "ml", "ta", "te", "kn", "es", "fr", "de"], id: \.self) { code in
                        Text(Locale.current.localizedString(forLanguageCode: code) ?? code).tag(code)
                    }
                }
                LabeledContent("Summaries", value: LocalInsights.supportsGenerativeSummary ? "Apple Intelligence" : "Basic excerpts")
            } header: {
                Text("On-Device Intelligence")
            } footer: {
                Text("Automatic transcription is included with the annual subscription. The free preview starts only when you choose to transcribe.")
            }

            Section {
                NavigationLink {
                    Form {
                        Section {
                            TranscriptionModelControls(onReady: library.resumeTranscriptions)
                        }
                    }
                    .navigationTitle("Transcription Model")
                } label: {
                    LabeledContent("Transcription Model", value: TranscriptionService.shared.activeModel?.name ?? "Set Up")
                }
                .accessibilityIdentifier("transcriptionModelSettings")
            }

            Section("Privacy") {
                Toggle("Lock with Face ID or Passcode", isOn: Binding(get: { lockLibrary }, set: authenticate))
                    .disabled(authenticating)
                NavigationLink("Privacy & Offline Use") {
                    VoicePadPrivacyView()
                }
            }

            Section("Library") {
                LabeledContent("Saved Notes", value: library.recordings.count.formatted())
                Button("Delete All Notes", role: .destructive) { confirmDelete = true }
                    .disabled(library.recordings.isEmpty)
            }
            Section {
                Button("Show Welcome Screen", systemImage: "waveform") { showWelcome = true }
            }
        }
        .scrollContentBackground(.hidden)
        .background(VoicePadStyle.paper)
        .navigationTitle("Settings")
        .sheet(isPresented: $showWelcome) {
            VoicePadWelcome(automaticallySetUpModel: false) { showWelcome = false }.privacyShield()
        }
        .confirmationDialog("Permanently delete all saved notes?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete All Notes", role: .destructive) {
                player.stop()
                library.deleteAll()
            }
        }
    }

    private func authenticate(_ enabled: Bool) {
        authenticating = true
        Task {
            defer { authenticating = false }
            do {
                if try await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Change VoicePad library lock") {
                    lockLibrary = enabled
                }
            } catch {
                library.errorMessage = error.localizedDescription
            }
        }
    }
}
