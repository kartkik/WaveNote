import SwiftUI

struct TranscriptionModelControls: View {
    var onReady: () -> Void = {}

    @State private var requested = TranscriptionService.shared.selectedModel
    @State private var confirmDownload = false
    @State private var confirmRepair = false

    private let service = TranscriptionService.shared

    var body: some View {
        Group {
            Picker("Transcription Model", selection: $requested) {
                ForEach(TranscriptionModel.allCases) { model in
                    Text(model.name).tag(model)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("transcriptionModelPicker")
            .disabled(service.isPreparing)

            LabeledContent("Active Model", value: service.activeModel?.name ?? "None")

            if let model = service.installingModel {
                TranscriptionSetupProgress(model: model)
            } else if requested == service.activeModel {
                Label("Ready for Offline Transcription", systemImage: "checkmark.circle")
                    .accessibilityIdentifier("transcriptionModelReady")
            } else if service.installedModels.contains(requested) {
                Button("Use \(requested.name)", systemImage: "checkmark.circle") { prepare() }
            } else {
                Button("Download \(requested.name)", systemImage: "arrow.down.circle") {
                    confirmDownload = true
                }
            }

            if let error = service.errorMessage {
                Label(error, systemImage: "exclamationmark.circle")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            if !service.isPreparing && service.hasDownloadedFiles(for: requested) {
                Button("Redownload \(requested.name)", systemImage: "arrow.clockwise") {
                    confirmRepair = true
                }
                .confirmationDialog("Replace this model download?", isPresented: $confirmRepair, titleVisibility: .visible) {
                    Button("Redownload", role: .destructive) { prepare(redownload: true) }
                } message: {
                    Text("VoicePad will replace the local model files and keep your recordings and transcripts.")
                }
            }
        }
        .confirmationDialog("Download \(requested.name)?", isPresented: $confirmDownload, titleVisibility: .visible) {
            Button("Download") { prepare() }
        } message: {
            Text("This download enables offline transcription of saved recordings.")
        }
    }

    private func prepare(redownload: Bool = false) {
        let model = requested
        Task {
            do {
                try await service.prepare(model, redownload: redownload)
                onReady()
            } catch {
                // Setup errors are shown beside the model controls.
            }
        }
    }
}

struct TranscriptionSetupProgress: View {
    let model: TranscriptionModel
    private let service = TranscriptionService.shared

    var body: some View {
        if service.preparingFiles {
            ProgressView("Preparing \(model.name)")
        } else if let progress = service.progress {
            ProgressView(value: progress) {
                Text("Downloading \(model.name)")
            } currentValueLabel: {
                Text(progress.formatted(.percent.precision(.fractionLength(0))))
            }
        } else {
            ProgressView("Connecting for \(model.name)")
        }
    }
}
