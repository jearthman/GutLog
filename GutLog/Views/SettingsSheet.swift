import SwiftUI

struct SettingsSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(BloodJournalStore.self) private var store
    @Environment(ParakeetTranscriptionService.self) private var transcriptionService
    @Environment(TimeOfDayThemeManager.self) private var themeManager

    @State private var modelActionError: String?

    private let polisher = LocalEntryPolisher()

    private var preferencesBinding: Binding<AppPreferences> {
        Binding(
            get: { store.preferences },
            set: { store.savePreferences($0) }
        )
    }

    var body: some View {
        let palette = ClayPalette(scheme: colorScheme)
        let llmAvailability = polisher.checkAvailability()
        let selectedModel = store.preferences.selectedParakeetModel
        let sageAccent = EntryCategory.symptom.accentColor(for: colorScheme)

        NavigationStack {
            ZStack {
                ClayCanvasBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        // Appearance
                        claySection("APPEARANCE", palette: palette) {
                            VStack(alignment: .leading, spacing: 14) {
                                HStack {
                                    Text("Theme")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(palette.inkPrimary)
                                    Spacer()
                                    Picker("Theme", selection: preferencesBinding.themeMode) {
                                        ForEach(ThemeMode.allCases) { mode in
                                            Text(mode.title).tag(mode)
                                        }
                                    }
                                    .tint(sageAccent)
                                }

                                if store.preferences.themeMode == .autoTime {
                                    HStack(spacing: 10) {
                                        Image(systemName: themeManager.isDaytime ? "sun.max.fill" : "moon.stars.fill")
                                            .foregroundStyle(palette.journalIconInk)
                                        Text(themeManager.scheduleSummary)
                                            .font(.footnote)
                                            .foregroundStyle(palette.inkSecondary)
                                    }
                                }
                            }
                        }

                        // Parakeet Speech Recognition
                        claySection("PARAKEET SPEECH RECOGNITION", palette: palette) {
                            VStack(alignment: .leading, spacing: 14) {
                                HStack {
                                    Text("Model")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(palette.inkPrimary)
                                    Spacer()
                                    Picker("Parakeet Model", selection: preferencesBinding.selectedParakeetModel) {
                                        ForEach(ParakeetModelChoice.allCases) { choice in
                                            Text(choice.displayName).tag(choice)
                                        }
                                    }
                                    .tint(sageAccent)
                                    .onChange(of: store.preferences.selectedParakeetModel) { _, newValue in
                                        transcriptionService.refreshCacheStatus(for: newValue)
                                    }
                                }

                                Text(selectedModel.summary)
                                    .font(.footnote)
                                    .foregroundStyle(palette.inkSecondary)

                                Divider().opacity(0.35)

                                HStack {
                                    Text("Status")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(palette.inkPrimary)
                                    Spacer()
                                    Text(statusDescription)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(palette.inkSecondary)
                                }

                                if case .downloading(_, let progress) = transcriptionService.state {
                                    ProgressView(value: progress)
                                        .tint(sageAccent)
                                } else if !transcriptionService.state.isReady {
                                    Button {
                                        downloadSelectedModel()
                                    } label: {
                                        Label(
                                            transcriptionService.isCached(selectedModel)
                                                ? "Load Model into Memory"
                                                : "Download Model Now",
                                            systemImage: "arrow.down.circle.fill"
                                        )
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 13)
                                        .clayCard(accentColor: sageAccent, scheme: colorScheme, cornerRadius: 18, elevation: .pill)
                                    }
                                    .buttonStyle(ClayPressButtonStyle())
                                }

                                if transcriptionService.isCached(selectedModel) {
                                    Button(role: .destructive) {
                                        clearSelectedModelCache()
                                    } label: {
                                        Label("Remove Downloaded Model", systemImage: "trash")
                                            .font(.footnote.weight(.bold))
                                            .foregroundStyle(palette.destructiveAccent)
                                    }
                                }

                                if let modelActionError {
                                    Text(modelActionError)
                                        .font(.footnote)
                                        .foregroundStyle(palette.destructiveAccent)
                                }
                            }
                        }

                        // On-Device LLM Rewording
                        claySection("ON-DEVICE LLM REWORDING", palette: palette) {
                            VStack(alignment: .leading, spacing: 14) {
                                Toggle(isOn: preferencesBinding.enableLocalLLMPolish) {
                                    Text("Reword Entries Locally")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(palette.inkPrimary)
                                }
                                .tint(sageAccent)

                                if store.preferences.enableLocalLLMPolish {
                                    Divider().opacity(0.35)

                                    HStack {
                                        Text("Style")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(palette.inkPrimary)
                                        Spacer()
                                        Picker("Writing Style", selection: preferencesBinding.polishStyle) {
                                            ForEach(PolishStyle.allCases) { style in
                                                Text(style.title).tag(style)
                                            }
                                        }
                                        .tint(sageAccent)
                                    }

                                    Text(store.preferences.polishStyle.description)
                                        .font(.footnote)
                                        .foregroundStyle(palette.inkSecondary)
                                }

                                Divider().opacity(0.35)

                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: llmAvailability.isAvailable ? "checkmark.circle.fill" : "info.circle")
                                        .foregroundStyle(llmAvailability.isAvailable ? sageAccent : palette.inkSecondary)
                                        .padding(.top, 2)

                                    Text(llmAvailability.statusLabel)
                                        .font(.footnote)
                                        .foregroundStyle(palette.inkSecondary)
                                }
                            }
                        }

                        // Capture Flow
                        claySection("CAPTURE FLOW", palette: palette) {
                            Toggle(isOn: preferencesBinding.autoSaveAfterRecording) {
                                Text("Auto-Save After Speaking")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.inkPrimary)
                            }
                            .tint(sageAccent)
                        }

                        // Export & Privacy
                        claySection("EXPORT & PRIVACY", palette: palette) {
                            VStack(alignment: .leading, spacing: 14) {
                                if store.totalCount > 0 {
                                    ShareLink(
                                        item: store.exportMarkdown(),
                                        subject: Text("GutLog Journal Export")
                                    ) {
                                        Label("Export Journal as Markdown", systemImage: "square.and.arrow.up")
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(sageAccent)
                                    }
                                    Divider().opacity(0.35)
                                }

                                HStack {
                                    Text("Core Engine")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(palette.inkSecondary)
                                    Spacer()
                                    Text(store.engineVersion)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(palette.inkPrimary)
                                }

                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: "lock.shield.fill")
                                        .foregroundStyle(palette.inkSecondary)
                                        .padding(.top, 2)
                                    Text("Domain logic, refinement checks, and atomic JSON storage run locally in Blood. Voice recordings are deleted immediately after Parakeet transcribes them.")
                                        .font(.footnote)
                                        .foregroundStyle(palette.inkSecondary)
                                }
                            }
                        }
                    }
                    .padding(20)
                }
                .scrollClipDisabled()
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(palette.inkPrimary)
                }
            }
        }
    }

    @ViewBuilder
    private func claySection<Content: View>(
        _ title: String,
        palette: ClayPalette,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.caption.weight(.bold))
                .tracking(0.8)
                .foregroundStyle(palette.inkSecondary)
                .padding(.leading, 6)

            content()
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .clayCard(material: palette.neutralMaterial, cornerRadius: 26, elevation: .card)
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
