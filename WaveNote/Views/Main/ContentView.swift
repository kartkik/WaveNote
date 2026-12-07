import LocalAuthentication
import SwiftUI

struct ContentView: View {
    @AppStorage("lockLibrary") private var lockLibrary = false
    @AppStorage("completedWelcome") private var completedWelcome = false
    @AppStorage("appearance") private var appearance = "System"
    @Environment(\.scenePhase) private var scenePhase
    @State private var shortcut: VoicePadShortcut?
    @State private var authenticated = false
    @State private var authenticating = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if completedWelcome {
                HomeView(shortcut: $shortcut, canUseShortcut: !isLocked && scenePhase == .active)
            } else {
                VoicePadWelcome { completedWelcome = true }
            }
        }
            .tint(VoicePadStyle.accent)
            .privacyShield()
            .environment(\.voicePadPrivacy, VoicePadPrivacy(
                covered: isLocked || (lockLibrary && scenePhase != .active),
                canUnlock: isLocked && !authenticating && scenePhase == .active,
                unlock: unlock
            ))
            .preferredColorScheme(appearance == "Light" ? .light : appearance == "Dark" ? .dark : nil)
            .onOpenURL { url in
                guard url.scheme == "voicepad", let host = url.host else { return }
                shortcut = VoicePadShortcut(rawValue: host)
            }
            .onChange(of: lockLibrary) { _, enabled in authenticated = enabled }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background && lockLibrary { authenticated = false }
            }
            .alert("Could Not Unlock", isPresented: Binding(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
    }

    private var isLocked: Bool { lockLibrary && !authenticated }

    private func unlock() {
        authenticating = true
        Task {
            defer { authenticating = false }
            do {
                authenticated = try await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock your VoicePad library")
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}


enum VoicePadShortcut: String {
    case record, write, agenda
}

struct VoicePadPrivacy {
    var covered = false
    var canUnlock = false
    var unlock: () -> Void = {}
}

private extension EnvironmentValues {
    @Entry var voicePadPrivacy = VoicePadPrivacy()
}

private struct PrivacyShield: ViewModifier {
    @Environment(\.voicePadPrivacy) private var privacy

    func body(content: Content) -> some View {
        content
            .disabled(privacy.covered)
            .accessibilityHidden(privacy.covered)
            .overlay {
                if privacy.covered {
                    Rectangle().fill(.background).ignoresSafeArea()
                        .overlay {
                            ContentUnavailableView {
                                Label("VoicePad Locked", systemImage: "lock.fill")
                            } actions: {
                                Button("Unlock", action: privacy.unlock)
                                    .buttonStyle(VoicePadButtonStyle(.primary))
                                    .disabled(!privacy.canUnlock)
                            }
                        }
                }
            }
    }
}

extension View {
    func privacyShield() -> some View {
        modifier(PrivacyShield())
    }
}
