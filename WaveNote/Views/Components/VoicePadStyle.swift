import SwiftUI

enum VoicePadStyle {
    static let accent = Color.accentColor
    static let onAccent = Color("VoicePadOnAccent")
    static let recordingRed = Color(red: 0.72, green: 0.13, blue: 0.19)
    static let paper = Color("VoicePadPaper")
    static let surface = Color("VoicePadSurface")
    static let amber = Color("VoicePadAmber")
    static let spacing: CGFloat = 16
    static let corner: CGFloat = 16
}

struct VoicePadButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary }

    let kind: Kind
    @Environment(\.isEnabled) private var isEnabled

    init(_ kind: Kind) { self.kind = kind }

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minHeight: 44)
            .foregroundStyle(kind == .primary ? VoicePadStyle.onAccent : VoicePadStyle.accent)
            .background(kind == .primary ? VoicePadStyle.accent : VoicePadStyle.surface, in: shape)
            .overlay {
                if kind == .secondary {
                    shape.strokeBorder(VoicePadStyle.accent.opacity(0.24))
                }
            }
            .contentShape(shape)
            .opacity(!isEnabled ? 0.48 : configuration.isPressed ? 0.76 : 1)
    }
}

struct RecordingButton: View {
    enum Action { case start, stop }

    let action: Action
    var isBusy = false
    let perform: () -> Void

    var body: some View {
        Button(action: perform) {
            ZStack {
                Circle().fill(VoicePadStyle.recordingRed)
                if isBusy {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: action == .start ? "mic.fill" : "stop.fill")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 58, height: 58)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(action == .start ? "Record with Live Transcript" : "Stop and Save Recording")
        .accessibilityValue(isBusy ? (action == .start ? "Preparing" : "Saving") : "")
    }
}

