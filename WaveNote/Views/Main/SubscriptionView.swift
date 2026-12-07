import StoreKit
import SwiftUI

struct SubscriptionView: View {
    var recordAudio: (() -> Void)? = nil
    var recordLive: (() -> Void)? = nil

    @Environment(\.scenePhase) private var scenePhase
    @State private var showManagement = false
    private let store = SubscriptionStore.shared
    private var canStartFreeRecording: Bool {
        recordLive != nil && !store.hasSubscription && TranscriptionAccess.shared.canStart
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "waveform")
                        .font(.title2.weight(.semibold))
                        .frame(width: 48, height: 48)
                        .background(VoicePadStyle.surface, in: RoundedRectangle(cornerRadius: 16))
                        .accessibilityHidden(true)
                    Text(store.hasSubscription ? "Transcription unlocked" : "Upgrade VoicePad")
                        .font(.system(.largeTitle, design: .serif, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    if !store.hasSubscription {
                        Text(TranscriptionAccess.shared.trialUsed
                             ? "You’ve used your one-time transcription preview."
                             : "Your first transcription includes up to 60 seconds free.")
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 14) {
                    Label("Transcribe saved recordings", systemImage: "doc.text")
                    Label("See live captions while recording", systemImage: "captions.bubble")
                    Label("Dictate into VoicePad", systemImage: "mic")
                }
                .font(.subheadline.weight(.medium))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(VoicePadStyle.surface, in: RoundedRectangle(cornerRadius: 20))

                if let message = store.message {
                    Text(message).font(.footnote).foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Button("Restore Purchases") { Task { await store.restore() } }
                        .disabled(store.isProcessing)
                    Button("Manage Subscription") { showManagement = true }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 16) { legalLinks }
                        VStack(alignment: .leading, spacing: 12) { legalLinks }
                    }
                }
                .font(.footnote.weight(.medium))
            }
            .frame(maxWidth: 500, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { purchaseBar }
        .background(VoicePadStyle.paper)
        .navigationTitle("Subscription")
        .navigationBarTitleDisplayMode(.inline)
        .manageSubscriptionsSheet(isPresented: $showManagement)
        .task {
            await store.loadProduct()
            for await _ in Storefront.updates {
                await store.loadProduct()
            }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await store.refreshEntitlements() }
        }
        .onChange(of: showManagement) { _, presented in
            if !presented { Task { await store.refreshEntitlements() } }
        }
    }

    @ViewBuilder
    private var legalLinks: some View {
        NavigationLink("Privacy Policy") { VoicePadPrivacyView() }
        Link("Terms of Use", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
    }

    private var purchaseBar: some View {
        VStack(spacing: 10) {
            if canStartFreeRecording, let recordLive {
                action("Start Free Recording", perform: recordLive)
            }
            if store.hasSubscription {
                if let recordLive {
                    action("Start Live Recording", perform: recordLive)
                } else {
                    Label("Annual Subscription Active", systemImage: "checkmark.circle")
                        .font(.subheadline.weight(.semibold))
                }
            } else if store.isPending {
                Label("Awaiting App Store Approval", systemImage: "clock")
                    .font(.subheadline)
            } else if let product = store.product {
                Text(product.displayName)
                    .font(.subheadline.weight(.semibold))
                action("Subscribe for \(product.displayPrice) per year",
                       style: canStartFreeRecording ? .secondary : .primary) {
                    Task { await store.purchase(product) }
                }
                .accessibilityIdentifier("annualSubscriptionPrice")
                .disabled(store.isProcessing)
                Text("Charged to your Apple Account. Renews yearly unless canceled at least 24 hours before the current period ends.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if store.isLoading {
                ProgressView("Loading App Store Price")
            } else {
                Button("Check Price Again") { Task { await store.loadProduct() } }
                    .frame(minHeight: 44)
            }

            if let recordAudio {
                Button("Record Audio Only", action: recordAudio)
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 500)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background {
            Rectangle()
                .fill(VoicePadStyle.paper)
                .shadow(color: .black.opacity(0.10), radius: 8, y: -2)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func action(_ title: LocalizedStringKey, style: VoicePadButtonStyle.Kind = .primary,
                        perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Text(title).frame(maxWidth: .infinity)
        }
        .buttonStyle(VoicePadButtonStyle(style))
    }
}

struct VoicePadPrivacyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("VoicePad stores notes and recordings in its local app container. VoicePad excludes its library directory from device backups.")
                Text("Transcription processes audio on your device. Apple Intelligence summaries use the on-device model when available. Dictation follows your iOS keyboard settings.")
                Text("Reminder notifications show a generic message. Sharing and exporting send only the items you select.")
                Text("Apple handles subscription payments. VoicePad uses StoreKit to check subscription status without sending your notes or recordings.")
            }
            .padding()
        }
        .navigationTitle("Privacy")
    }
}
