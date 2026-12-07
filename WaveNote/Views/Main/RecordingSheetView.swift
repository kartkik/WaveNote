import SwiftUI

struct RecordingSheetView: View {
    @Bindable var recorder: RecorderViewModel
    @State private var discard = false
    @State private var showSubscription = false
    @State private var showModels = false

    private var title: String {
        if recorder.isFinishingCapture { return "Saving Recording" }
        return recorder.isPaused ? "Paused" : "Recording"
    }

    private var elapsedTime: String {
        Duration.seconds(recorder.recordingDuration).formatted(.time(pattern: .minuteSecond))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 0) {
                        Text(elapsedTime)
                            .font(.system(.largeTitle, design: .monospaced, weight: .semibold))
                            .padding(.top, VoicePadStyle.spacing)
                            .accessibilityLabel("Elapsed time")
                            .accessibilityValue(elapsedTime)
                        FluidWaveformView(samples: recorder.waveformSamples,
                                          primaryColor: VoicePadStyle.amber,
                                          secondaryColor: VoicePadStyle.recordingRed,
                                          tertiaryColor: VoicePadStyle.recordingRed,
                                          isAnimating: !recorder.isPaused && !recorder.isFinishingCapture)
                            .frame(height: 98)
                            .accessibilityHidden(true)
                    }
                    .background(VoicePadStyle.surface, in: RoundedRectangle(cornerRadius: VoicePadStyle.corner))
                    .clipShape(RoundedRectangle(cornerRadius: VoicePadStyle.corner))

                    if recorder.isLiveCapture || recorder.captureTranscriptionNotice != nil {
                        liveTranscript
                    }

                    VStack(spacing: 12) {
                        TextField("Notes", text: $recorder.captureNotes, axis: .vertical)
                        Divider()
                        TextField("Folder", text: $recorder.captureFolder)
                        Divider()
                        TextField("Tags, separated by commas", text: $recorder.captureTags)
                    }
                    .padding(VoicePadStyle.spacing)
                    .background(VoicePadStyle.surface, in: RoundedRectangle(cornerRadius: VoicePadStyle.corner))
                    .disabled(recorder.isFinishingCapture)
                }
                .frame(maxWidth: 620)
                .padding(VoicePadStyle.spacing)
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom) { controls }
            .background(VoicePadStyle.paper)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Discard", role: .destructive) { discard = true }
                        .disabled(recorder.isFinishingCapture)
                }
            }
            .sheet(isPresented: $showSubscription) {
                NavigationStack { SubscriptionView() }
                    .privacyShield()
            }
            .sheet(isPresented: $showModels) {
                NavigationStack {
                    Form { TranscriptionModelControls() }
                        .navigationTitle("Transcription Model")
                }
                .privacyShield()
            }
            .confirmationDialog("Discard this recording?", isPresented: $discard, titleVisibility: .visible) {
                Button("Discard Recording", role: .destructive) { recorder.cancelCapture() }
            }
            .alert("Recording Error", isPresented: Binding(
                get: { recorder.isRecording && recorder.errorMessage != nil },
                set: { if !$0 { recorder.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(recorder.errorMessage ?? "")
            }
        }
    }

    private var liveTranscript: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Live Transcript", systemImage: "captions.bubble").font(.headline)
            if let notice = recorder.captureTranscriptionNotice {
                Text("Recording audio only. \(notice)").foregroundStyle(.secondary)
                if !TranscriptionAccess.shared.canStart {
                    Button("View Subscription", systemImage: "lock") { showSubscription = true }
                } else if !TranscriptionService.shared.isPrepared {
                    Button("Set Up Offline Model", systemImage: "arrow.down.circle") { showModels = true }
                }
            } else {
                if recorder.liveSpeech.trialLimitReached {
                    Text("Free preview ended. Audio recording continues.").foregroundStyle(.secondary)
                } else if recorder.liveSpeech.isTrialCapture {
                    Text("Free preview · up to 60 seconds").font(.footnote).foregroundStyle(.secondary)
                }
                if recorder.liveSpeech.text.isEmpty {
                    Text(recorder.liveSpeech.trialLimitReached ? "No speech was detected."
                         : recorder.isPaused ? "Paused"
                         : recorder.liveSpeech.isUsingLocalCaptions ? "Transcribing on device…" : "Listening for speech…")
                        .foregroundStyle(.secondary)
                } else {
                    Text(recorder.liveSpeech.text).textSelection(.enabled)
                }
                if let status = recorder.liveSpeech.status {
                    Text(status).foregroundStyle(.secondary)
                }
            }
        }
        .padding(VoicePadStyle.spacing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VoicePadStyle.surface, in: RoundedRectangle(cornerRadius: VoicePadStyle.corner))
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button(recorder.isPaused ? "Resume" : "Pause",
                   systemImage: recorder.isPaused ? "play.fill" : "pause.fill") {
                recorder.togglePauseResume()
            }
            .labelStyle(.iconOnly)
            .buttonStyle(VoicePadButtonStyle(.secondary))
            .disabled(recorder.isFinishingCapture)
            RecordingButton(action: .stop, isBusy: recorder.isFinishingCapture) {
                recorder.toggleRecording()
            }
            .disabled(recorder.isFinishingCapture)
            Button("Bookmark (\(recorder.captureBookmarks.count))", systemImage: "bookmark") {
                recorder.markCapture()
            }
            .labelStyle(.iconOnly)
            .buttonStyle(VoicePadButtonStyle(.secondary))
            .disabled(recorder.isFinishingCapture)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, VoicePadStyle.spacing)
        .padding(.vertical, 8)
        .background(VoicePadStyle.paper)
    }
}
