import SwiftUI

struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(BloodJournalStore.self) private var store
    @Environment(ParakeetTranscriptionService.self) private var transcriptionService

    @State private var modelActionError: String?

    private let polisher = LocalEntryPolisher()

    private var preferencesBinding: Binding<AppPreferences> {
        Binding(
            get: { store.preferences },
            set: { store.savePreferences($0) }
        )
    }

    var body: some View {
        let llmAvailability = polisher.checkAvailability()
        let selectedModel = store.preferences.selectedParakeetModel

        NavigationStack {
            Form {
                Section {
                    Picker("Parakeet Model", selection: preferencesBinding.selectedParakeetModel) {
                        ForEach(ParakeetModelChoice.allCases) { choice in
                            Text(choice.displayName).tag(choice)
                        }
                    }
                    .onChange(of: store.preferences.selectedParakeetModel) { _, newValue in
                        transcriptionService.refreshCacheStatus(for: newValue)
                    }

                    Text(selectedModel.summary)
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    modelStatusRow

                    if case .downloading(_, let progress) = transcriptionService.state {
                        ProgressView(value: progress)
                    } else if !transcriptionService.state.isReady {
                        Button {
                            downloadSelectedModel()
                        } label: {
                            Label(
                                transcriptionService.isCached(selectedModel)
                                    ? "Load Model into Memory"
                                    : "Download Model Now",
                                systemImage: "arrow.down.circle"
                            )
                        }
                    }

                    if transcriptionService.isCached(selectedModel) {
                        Button(role: .destructive) {
                            clearSelectedModelCache()
                        } label: {
                            Label("Remove Downloaded Model", systemImage: "trash")
                        }
                    }

                    if let modelActionError {
                        Text(modelActionError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Text("Parakeet Speech Recognition")
                } footer: {
                    Text("Powered by NVIDIA Parakeet CoreML models via FluidAudio running on the Apple Neural Engine.")
                }

                Section {
                    Toggle("Reword Entries Locally", isOn: preferencesBinding.enableLocalLLMPolish)

                    if store.preferences.enableLocalLLMPolish {
                        Picker("Writing Style", selection: preferencesBinding.polishStyle) {
                            ForEach(PolishStyle.allCases) { style in
                                Text(style.title).tag(style)
                            }
                        }

                        Text(store.preferences.polishStyle.description)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: llmAvailability.isAvailable ? "checkmark.circle.fill" : "info.circle")
                            .foregroundStyle(llmAvailability.isAvailable ? .green : .secondary)
                            .padding(.top, 2)

                        Text(llmAvailability.statusLabel)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("On-Device LLM Rewording")
                } footer: {
                    Text("Uses Apple's built-in Foundation Models framework on iOS 26+ when available, and delegates offline cleanup to Blood's pure polisher otherwise.")
                }

                Section("Capture Flow") {
                    Toggle("Auto-Save After Speaking", isOn: preferencesBinding.autoSaveAfterRecording)
                }

                Section("Export & Privacy") {
                    if store.totalCount > 0 {
                        ShareLink(
                            item: store.exportMarkdown(),
                            subject: Text("GutLog Journal Export")
                        ) {
                            Label("Export Journal as Markdown", systemImage: "square.and.arrow.up")
                        }
                    }

                    LabeledContent("Core Engine", value: store.engineVersion)
                        .font(.footnote)

                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "lock.shield")
                            .foregroundStyle(.secondary)
                            .padding(.top, 2)
                        Text("Domain logic, refinement checks, and atomic JSON storage run locally in Blood. Voice recordings are deleted immediately after Parakeet transcribes them.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var modelStatusRow: some View {
        HStack {
            Text("Status")
            Spacer()
            Text(statusDescription)
                .foregroundStyle(.secondary)
        }
    }

    private var statusDescription: String {
        switch transcriptionService.state {
        case .idle:
            return "Not Downloaded"
        case .cachedOnDisk:
            return "Downloaded"
        case .downloading(_, let progress):
            return "Downloading \(Int(progress * 100))%"
        case .loading:
            return "Loading…"
        case .ready:
            return "Ready"
        case .failed:
            return "Error"
        }
    }

    private func downloadSelectedModel() {
        modelActionError = nil
        let choice = store.preferences.selectedParakeetModel
        Task {
            do {
                try await transcriptionService.prepareModel(choice)
            } catch {
                modelActionError = error.localizedDescription
            }
        }
    }

    private func clearSelectedModelCache() {
        modelActionError = nil
        let choice = store.preferences.selectedParakeetModel
        Task {
            do {
                try await transcriptionService.clearCache(for: choice)
            } catch {
                modelActionError = error.localizedDescription
            }
        }
    }
}
