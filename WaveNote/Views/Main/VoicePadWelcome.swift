import SwiftUI

struct VoicePadWelcome: View {
    var automaticallySetUpModel = true
    let finish: () -> Void

    private let service = TranscriptionService.shared
    @State private var setupAttempt = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reveal = false

    private let waveform = (0..<60).map { index in
        let peak = abs(sin(Double(index) * 0.23))
        let envelope = sin(Double(index) / 59 * .pi)
        return Float(0.12 + 0.78 * peak * envelope)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 24).fill(VoicePadStyle.surface)
                    FluidWaveformView(samples: waveform,
                                      primaryColor: VoicePadStyle.amber,
                                      secondaryColor: VoicePadStyle.recordingRed,
                                      tertiaryColor: VoicePadStyle.amber,
                                      isAnimating: reveal)
                    Image(systemName: "waveform")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(VoicePadStyle.accent)
                        .padding(20)
                }
                .frame(height: 142)
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .scaleEffect(reveal || reduceMotion ? 1 : 0.96)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Welcome to VoicePad")
                        .font(.system(.largeTitle, design: .serif, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text("Record ideas and see words appear while you speak.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 14) {
                    Label("Read live transcripts alongside your recording.", systemImage: "captions.bubble")
                    Label("Write, dictate, and organize notes on this device.", systemImage: "square.and.pencil")
                }
                .font(.subheadline)

                if automaticallySetUpModel {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Offline Transcription")
                            .font(.headline)
                        if service.isPrepared {
                            Label("Ready", systemImage: "checkmark.circle")
                        } else if let error = service.errorMessage, !service.isPreparing {
                            Text(error).foregroundStyle(.secondary)
                            Button("Retry Download", systemImage: "arrow.clockwise") { setupAttempt += 1 }
                                .buttonStyle(VoicePadButtonStyle(.secondary))
                        } else {
                            TranscriptionSetupProgress(model: service.installingModel ?? .base)
                            Text("VoicePad is setting up the Medium model for saved recordings.")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(VoicePadStyle.spacing)
                    .background(VoicePadStyle.surface, in: RoundedRectangle(cornerRadius: VoicePadStyle.corner))
                }
            }
            .opacity(reveal || reduceMotion ? 1 : 0)
            .offset(y: reveal || reduceMotion ? 0 : 12)
            .frame(maxWidth: 480, alignment: .leading)
            .padding(28)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) {
                Button(action: finish) {
                    Text("Continue").frame(maxWidth: .infinity)
                }
                .buttonStyle(VoicePadButtonStyle(.primary))
                .disabled(automaticallySetUpModel && !service.isPrepared)

                if automaticallySetUpModel && !service.isPrepared {
                    Button("Set Up Later", action: finish)
                        .frame(minHeight: 44)
                }
            }
            .frame(maxWidth: 480)
            .padding(VoicePadStyle.spacing)
            .frame(maxWidth: .infinity)
            .background(VoicePadStyle.paper)
        }
        .background(VoicePadStyle.paper.ignoresSafeArea())
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.38)) { reveal = true }
        }
        .task(id: setupAttempt) {
            guard automaticallySetUpModel, !service.isPrepared else { return }
            try? await service.prepare(.base)
        }
    }
}
