import SwiftUI
import UIKit

struct VoiceCaptureSheet: View {
    let category: EntryCategory

    @Environment(\.dismiss) private var dismiss
    @Environment(BloodJournalStore.self) private var store
    @Environment(ParakeetTranscriptionService.self) private var transcriptionService

    @State private var recorder = AudioRecorderService()
    @State private var phase: CapturePhase = .preparing
    @State private var draftText = ""
    @State private var rawTranscript = ""
    @State private var tags: [String] = []
    @State private var newTagText = ""
    @State private var severity: Int?
    @State private var bristolScale: Int?
    @State private var entryDate = Date()
    @State private var audioDuration: TimeInterval = 0
    @State private var usedLocalLLM = false
    @State private var asrModelName = ""
    @State private var showRawTranscript = false
    @State private var manualNoteText = ""
    @State private var processingMessage = "Transcribing with Parakeet…"
    @State private var errorMessage = ""

    private let polisher = LocalEntryPolisher()

    enum CapturePhase: Equatable {
        case preparing
        case recording
        case processing
        case review
        case manualInput
        case failed
    }

    var body: some View {
        NavigationStack {
            Group {
                switch phase {
                case .preparing, .recording:
                    recordingView
                case .processing:
                    processingView
                case .review:
                    reviewView
                case .manualInput:
                    manualInputView
                case .failed:
                    errorView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(category.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        recorder.cancelRecording()
                        dismiss()
                    }
                }
            }
        }
        .interactiveDismissDisabled(phase == .recording || phase == .processing)
        .task {
            await beginRecording()
        }
        .onDisappear {
            if recorder.isRecording {
                recorder.cancelRecording()
            }
        }
    }

    private var recordingView: some View {
        VStack(spacing: 28) {
            Spacer()

            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(category.accentColor.opacity(0.14 + Double(recorder.audioLevel) * 0.2))
                        .frame(width: 96, height: 96)
                        .scaleEffect(1.0 + CGFloat(recorder.audioLevel) * 0.18)
                        .animation(.easeOut(duration: 0.08), value: recorder.audioLevel)

                    Image(systemName: category.systemImage)
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(category.accentColor)
                }

                Text(formattedDuration(recorder.elapsedTime))
                    .font(.system(size: 32, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.primary)

                Text(category.recordingPrompt)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }

            WaveformView(levels: recorder.levelHistory, accentColor: category.accentColor)
                .frame(height: 56)
                .padding(.horizontal, 28)

            Spacer()

            VStack(spacing: 14) {
                Button {
                    finishRecordingAndProcess()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "stop.fill")
                            .font(.subheadline.weight(.bold))
                        Text("Done Speaking")
                            .font(.headline)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
                    .background(category.accentColor, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .disabled(phase != .recording)

                Button {
                    recorder.cancelRecording()
                    phase = .manualInput
                } label: {
                    Label("Type instead", systemImage: "keyboard")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private var processingView: some View {
        VStack(spacing: 20) {
            Spacer()

            ProgressView()
                .controlSize(.large)
                .tint(category.accentColor)

            VStack(spacing: 8) {
                Text(processingHeadline)
                    .font(.headline)

                Text(processingSubtext)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            if case .downloading(_, let progress) = transcriptionService.state {
                VStack(spacing: 6) {
                    ProgressView(value: progress)
                        .tint(category.accentColor)
                        .frame(maxWidth: 240)
                    Text("\(Int(progress * 100))% downloaded")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 4)
            }

            Spacer()
        }
    }

    private var processingHeadline: String {
        switch transcriptionService.state {
        case .downloading(let choice, _):
            return "Downloading \(choice.displayName)…"
        case .loading:
            return "Loading Parakeet on Neural Engine…"
        default:
            return processingMessage
        }
    }

    private var processingSubtext: String {
        switch transcriptionService.state {
        case .downloading:
            return "First-time download only. Everything runs locally on your iPhone."
        case .loading:
            return "Compiling CoreML model for fast local transcription."
        default:
            return "100% on-device — your audio stays private."
        }
    }

    private var reviewView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 8) {
                    Image(systemName: usedLocalLLM ? "sparkles" : "waveform")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(category.accentColor)

                    Text(usedLocalLLM ? "Reworded by Apple On-Device LLM" : "Polished locally by Blood core")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Spacer()

                    if audioDuration > 0 {
                        Text(formattedDuration(audioDuration))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Journal Entry")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    TextEditor(text: $draftText)
                        .frame(minHeight: 110)
                        .scrollContentBackground(.hidden)
                        .padding(12)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                if category == .symptom {
                    SeveritySelector(severity: $severity, accentColor: category.accentColor)
                }

                if category == .bowelMovement {
                    BristolScaleSelector(bristolScale: $bristolScale, accentColor: category.accentColor)
                }

                tagsEditor

                HStack {
                    Text("Time")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    DatePicker("", selection: $entryDate, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                if !rawTranscript.isEmpty && rawTranscript != draftText {
                    DisclosureGroup("Original Parakeet transcript", isExpanded: $showRawTranscript) {
                        Text(rawTranscript)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 6)
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(14)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                VStack(spacing: 10) {
                    Button {
                        saveEntry()
                    } label: {
                        Text("Save to Journal")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(category.accentColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .disabled(draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Button {
                        Task { await beginRecording() }
                    } label: {
                        Label("Re-record", systemImage: "mic.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                .padding(.top, 6)
            }
            .padding(20)
        }
    }

    private var tagsEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tags")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            if !tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(tags, id: \.self) { tag in
                            HStack(spacing: 5) {
                                Text(tag)
                                    .font(.caption.weight(.medium))
                                Button {
                                    tags.removeAll { $0 == tag }
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .bold))
                                }
                            }
                            .foregroundStyle(category.accentColor)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(category.softBackground, in: Capsule())
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("Add tag (e.g. dairy, coffee, mild)", text: $newTagText)
                    .textInputAutocapitalization(.never)
                    .font(.subheadline)
                    .onSubmit(addTag)

                Button("Add", action: addTag)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(category.accentColor)
                    .disabled(newTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var manualInputView: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(category.recordingPrompt)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            TextEditor(text: $manualNoteText)
                .frame(minHeight: 150)
                .scrollContentBackground(.hidden)
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            Spacer()

            Button {
                processTypedNote()
            } label: {
                Text(store.preferences.enableLocalLLMPolish ? "Polish & Continue" : "Continue")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(category.accentColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .disabled(manualNoteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(20)
    }

    private var errorView: some View {
        VStack(spacing: 18) {
            Spacer()

            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 38))
                .foregroundStyle(.orange)

            Text("Couldn't Process Recording")
                .font(.headline)

            Text(errorMessage)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            Spacer()

            VStack(spacing: 10) {
                Button {
                    Task { await beginRecording() }
                } label: {
                    Label("Try Recording Again", systemImage: "mic.fill")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(category.accentColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                Button {
                    phase = .manualInput
                } label: {
                    Text("Type Entry Instead")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private func beginRecording() async {
        phase = .preparing
        errorMessage = ""
        do {
            try await recorder.startRecording()
            phase = .recording
        } catch {
            errorMessage = error.localizedDescription
            phase = .failed
        }
    }

    private func finishRecordingAndProcess() {
        let recorded: RecordedAudio
        do {
            recorded = try recorder.stopRecording()
        } catch {
            errorMessage = error.localizedDescription
            phase = .failed
            return
        }

        let feedback = UIImpactFeedbackGenerator(style: .light)
        feedback.impactOccurred()

        audioDuration = recorded.duration
        phase = .processing
        processingMessage = "Transcribing with Parakeet…"

        Task {
            defer {
                try? FileManager.default.removeItem(at: recorded.url)
            }

            do {
                let prefs = store.preferences
                let transcription = try await transcriptionService.transcribe(
                    audioURL: recorded.url,
                    modelChoice: prefs.selectedParakeetModel
                )
                rawTranscript = transcription.text
                asrModelName = transcription.modelName

                processingMessage = prefs.enableLocalLLMPolish
                    ? "Rewording nicely on-device…"
                    : "Polishing in Blood core…"

                let polished = await polisher.polish(
                    transcript: transcription.text,
                    category: category,
                    style: prefs.polishStyle,
                    allowLocalLLM: prefs.enableLocalLLMPolish,
                    bloodStore: store
                )

                draftText = polished.polishedText
                tags = polished.tags
                severity = polished.severity
                bristolScale = polished.bristolScale
                usedLocalLLM = polished.usedLocalLLM
                entryDate = Date()

                if prefs.autoSaveAfterRecording {
                    saveEntry()
                } else {
                    phase = .review
                }
            } catch {
                errorMessage = error.localizedDescription
                phase = .failed
            }
        }
    }

    private func processTypedNote() {
        let trimmed = manualNoteText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        rawTranscript = trimmed
        asrModelName = "Typed"
        audioDuration = 0
        phase = .processing
        let prefs = store.preferences
        processingMessage = prefs.enableLocalLLMPolish
            ? "Rewording nicely on-device…"
            : "Polishing in Blood core…"

        Task {
            let polished = await polisher.polish(
                transcript: trimmed,
                category: category,
                style: prefs.polishStyle,
                allowLocalLLM: prefs.enableLocalLLMPolish,
                bloodStore: store
            )
            draftText = polished.polishedText
            tags = polished.tags
            severity = polished.severity
            bristolScale = polished.bristolScale
            usedLocalLLM = polished.usedLocalLLM
            entryDate = Date()
            phase = .review
        }
    }

    private func addTag() {
        let cleaned = newTagText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleaned.isEmpty, !tags.contains(cleaned) else {
            newTagText = ""
            return
        }
        tags.append(cleaned)
        newTagText = ""
    }

    private func saveEntry() {
        let cleaned = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        let entry = JournalEntry(
            id: UUID().uuidString,
            createdAt: Int64(entryDate.timeIntervalSince1970.rounded()),
            category: category,
            polishedText: cleaned,
            rawTranscript: rawTranscript.isEmpty ? cleaned : rawTranscript,
            tags: tags,
            severity: severity,
            bristolScale: bristolScale,
            audioDuration: audioDuration,
            usedLocalLLM: usedLocalLLM,
            asrModelName: asrModelName.isEmpty ? store.preferences.selectedParakeetModel.displayName : asrModelName
        )

        store.addEntry(entry)

        let feedback = UINotificationFeedbackGenerator()
        feedback.notificationOccurred(.success)
        dismiss()
    }

    private func formattedDuration(_ duration: TimeInterval) -> String {
        let total = max(0, Int(duration.rounded(.down)))
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

struct WaveformView: View {
    let levels: [Float]
    let accentColor: Color

    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            ForEach(Array(levels.enumerated()), id: \.offset) { _, level in
                Capsule()
                    .fill(accentColor.opacity(0.35 + Double(level) * 0.65))
                    .frame(maxWidth: .infinity)
                    .frame(height: max(6, CGFloat(level) * 52))
                    .animation(.easeOut(duration: 0.08), value: level)
            }
        }
    }
}

struct SeveritySelector: View {
    @Binding var severity: Int?
    let accentColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Symptom Intensity")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if let severity {
                    Text("\(severity)/5")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accentColor)
                } else {
                    Text("Optional")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }

            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { level in
                    Button {
                        severity = severity == level ? nil : level
                    } label: {
                        Text("\(level)")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .foregroundStyle(severity == level ? .white : .primary)
                            .background(
                                severity == level ? accentColor : Color(.secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct BristolScaleSelector: View {
    @Binding var bristolScale: Int?
    let accentColor: Color

    private let descriptions: [Int: String] = [
        1: "Separate hard lumps",
        2: "Lumpy & sausage-like",
        3: "Cracked surface",
        4: "Smooth & soft (ideal)",
        5: "Soft blobs",
        6: "Mushy consistency",
        7: "Watery / liquid"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Bristol Stool Scale")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if let bristolScale, let desc = descriptions[bristolScale] {
                    Text("Type \(bristolScale) · \(desc)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(accentColor)
                } else {
                    Text("Optional")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }

            HStack(spacing: 6) {
                ForEach(1...7, id: \.self) { type in
                    Button {
                        bristolScale = bristolScale == type ? nil : type
                    } label: {
                        Text("\(type)")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .foregroundStyle(bristolScale == type ? .white : .primary)
                            .background(
                                bristolScale == type ? accentColor : Color(.secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
