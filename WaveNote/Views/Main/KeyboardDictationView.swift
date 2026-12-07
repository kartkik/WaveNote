import AVFoundation
import SwiftUI

struct KeyboardDictationView: View {
    @State private var speech = LiveSpeechService()
    @State private var draft = ""
    @State private var liveDraft = ""
    @State private var status: String?
    @State private var preparing = false
    @State private var pendingCapture = false
    @State private var finishing = false
    @State private var visible = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VoicePadStyle.spacing) {
                    TextEditor(text: speech.isRunning ? $liveDraft : $draft)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 160)
                        .padding(8)
                        .background(VoicePadStyle.surface, in: RoundedRectangle(cornerRadius: VoicePadStyle.corner))
                        .disabled(speech.isRunning)
                        .accessibilityLabel("Dictation Draft")

                    if speech.isRunning {
                        Label(speech.status ?? (finishing ? "Finishing Dictation" : speech.isUsingLocalCaptions ? "Transcribing on device…" : "Listening…"), systemImage: "waveform")
                            .font(.subheadline)
                            .foregroundStyle(VoicePadStyle.amber)
                        if speech.isTrialCapture {
                            Text("Free preview · up to 60 seconds").font(.footnote).foregroundStyle(.secondary)
                        }
                        Button("Stop and Review", systemImage: "stop.fill") { finish(send: false) }
                            .buttonStyle(VoicePadButtonStyle(.primary))
                            .disabled(finishing)
                        if KeyboardHandoff.isAvailable {
                            Button("Stop and Send to Keyboard", systemImage: "keyboard") { finish(send: true) }
                                .buttonStyle(VoicePadButtonStyle(.secondary))
                                .disabled(finishing)
                        }
                    } else {
                        if !SubscriptionStore.shared.hasSubscription && TranscriptionAccess.shared.canStart {
                            Text("You have one free transcription preview of up to 60 seconds.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        ViewThatFits(in: .horizontal) {
                            HStack { draftActions }
                            VStack(alignment: .leading) { draftActions }
                        }
                        Button("Copy Dictation", systemImage: "document.on.document", action: copy)
                            .disabled(draftIsEmpty)
                        if KeyboardHandoff.isAvailable {
                            Button("Clear Shared Dictation", role: .destructive) {
                                do {
                                    try KeyboardHandoff.clear()
                                    status = "Shared dictation cleared."
                                } catch { status = error.localizedDescription }
                            }
                        }
                    }
                    if let status { Text(status).foregroundStyle(.secondary) }
                    Text(KeyboardHandoff.isAvailable
                         ? "Enable Full Access for the VoicePad keyboard in iOS Settings. After sending, switch back to the other app and tap the waveform button. Drafts expire after 15 minutes."
                         : "Dictate here, copy the draft, then paste it into another app.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: 640, alignment: .leading)
                .padding(VoicePadStyle.spacing)
                .frame(maxWidth: .infinity)
            }
            .background(VoicePadStyle.paper)
            .navigationTitle("Keyboard Dictation")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && pendingCapture { beginPreparedCapture() }
            if phase == .background {
                pendingCapture = false
                if speech.isRunning { stop() }
            }
        }
        .onChange(of: speech.text) { _, caption in
            if speech.isRunning { liveDraft = DictationDraft.compose(draft: draft, spoken: caption) }
        }
        .onChange(of: speech.trialLimitReached) { _, reached in
            if reached && speech.isRunning && !finishing {
                finish(send: false)
                status = "Your free dictation preview has ended."
            }
        }
        .onAppear {
            visible = true
            KeyboardHandoff.clearExpired()
        }
        .onDisappear {
            visible = false
            pendingCapture = false
            if speech.isRunning { stop() }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { notification in
            if speech.isRunning, notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt ==
                AVAudioSession.InterruptionType.began.rawValue { stop() }
        }
    }

    private var draftIsEmpty: Bool { draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    @ViewBuilder
    private var draftActions: some View {
        if TranscriptionAccess.shared.canStart {
            Button("Start Dictation", systemImage: "mic.fill", action: start)
                .buttonStyle(VoicePadButtonStyle(.primary))
                .disabled(preparing || pendingCapture)
        } else {
            NavigationLink {
                SubscriptionView()
            } label: {
                Label("Subscribe to Dictate", systemImage: "lock")
            }
        }
        if KeyboardHandoff.isAvailable {
            Button("Send to Keyboard", systemImage: "keyboard", action: publish)
                .buttonStyle(VoicePadButtonStyle(.secondary))
                .disabled(draftIsEmpty)
        }
    }

    private func copy() {
        UIPasteboard.general.setItems([["public.utf8-plain-text": draft]], options: [
            .localOnly: true, .expirationDate: Date().addingTimeInterval(15 * 60)
        ])
        status = "Copied. Paste your draft in the other app."
    }

    private func finish(send: Bool) {
        finishing = true
        Task {
            await speech.finishTranscribing()
            if speech.isRunning {
                stop()
                if send { publish() }
            }
            finishing = false
        }
    }

    private func start() {
        preparing = true
        status = nil
        Task {
            defer { preparing = false }
            guard await AVAudioApplication.requestRecordPermission() else {
                status = "Allow microphone access in iOS Settings to dictate."
                return
            }
            do {
                try await speech.prepare()
                guard visible, scenePhase != .background else { return }
                if scenePhase == .active {
                    beginPreparedCapture()
                } else {
                    pendingCapture = true
                }
            } catch { status = error.localizedDescription }
        }
    }

    private func beginPreparedCapture() {
        pendingCapture = false
        guard visible, !speech.isRunning else { return }
        liveDraft = draft
        do { try speech.start() }
        catch { status = error.localizedDescription }
    }

    private func stop() {
        draft = DictationDraft.compose(draft: draft, spoken: speech.text)
        speech.stop()
    }

    private func publish() {
        guard !draftIsEmpty else {
            status = "There’s no dictated text to send yet."
            return
        }
        do {
            try KeyboardHandoff.publish(draft.trimmingCharacters(in: .whitespacesAndNewlines))
            status = "Ready to insert from the VoicePad keyboard."
        } catch {
            status = "Could not share with the keyboard. Check the App Group signing configuration."
        }
    }
}
