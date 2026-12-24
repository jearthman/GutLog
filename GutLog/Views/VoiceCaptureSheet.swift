import SwiftUI
import UIKit

struct VoiceCaptureSheet: View {
    let category: EntryCategory

    @Environment(\.colorScheme) private var colorScheme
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

    private var palette: ClayPalette {
        ClayPalette(scheme: colorScheme)
    }

    private var accentColor: Color {
        category.accentColor(for: colorScheme)
    }

    private var badgeFill: Color {
        category.badgeFill(for: colorScheme)
    }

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
            ZStack {
                ClayCanvasBackground()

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
            }
            .navigationTitle(category.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        recorder.cancelRecording()
                        dismiss()
                    }
                    .foregroundStyle(palette.inkPrimary)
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

            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(badgeFill.opacity(0.65))
                        .frame(width: 124, height: 124)
                        .scaleEffect(1.0 + CGFloat(recorder.audioLevel) * 0.22)
                        .animation(.easeOut(duration: 0.08), value: recorder.audioLevel)

                    ClayOrb(color: accentColor, systemImage: category.systemImage, size: 88)
                }

                Text(formattedDuration(recorder.elapsedTime))
                    .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(palette.inkPrimary)

                Text(category.recordingPrompt)
                    .font(.subheadline)
                    .foregroundStyle(palette.inkSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }

            WaveformView(levels: recorder.levelHistory, accentColor: accentColor)
                .frame(height: 56)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .clayInset(cornerRadius: 24)
                .padding(.horizontal, 24)

            Spacer()

            VStack(spacing: 14) {
                Button {
                    finishRecordingAndProcess()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "stop.fill")
                            .font(.subheadline.weight(.bold))
                        Text("Done Speaking")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .clayCard(accentColor: accentColor, scheme: colorScheme, cornerRadius: 24, elevation: .hero)
                }
                .buttonStyle(ClayPressButtonStyle())
                .disabled(phase != .recording)

                Button {
                    recorder.cancelRecording()
                    phase = .manualInput
                } label: {
                    Label("Type instead", systemImage: "keyboard")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .clayPill()
                }
                .buttonStyle(ClayPressButtonStyle())
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private var processingView: some View {
        VStack(spacing: 20) {
            Spacer()

            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)
                    .tint(accentColor)

                VStack(spacing: 8) {
                    Text(processingHeadline)
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(palette.inkPrimary)

                    Text(processingSubtext)
                        .font(.footnote)
                        .foregroundStyle(palette.inkSecondary)
                        .multilineTextAlignment(.center)
                }

                if case .downloading(_, let progress) = transcriptionService.state {
                    VStack(spacing: 6) {
                        ProgressView(value: progress)
                            .tint(accentColor)
                            .frame(maxWidth: 220)
                        Text("\(Int(progress * 100))% downloaded")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(palette.inkSecondary)
                    }
                    .padding(.top, 4)
                }
            }
            .padding(28)
            .frame(maxWidth: .infinity)
            .clayCard(material: palette.neutralMaterial, cornerRadius: 30, elevation: .hero)
            .padding(.horizontal, 24)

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
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 8) {
                    Image(systemName: usedLocalLLM ? "sparkles" : "waveform")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(accentColor)

                    Text(usedLocalLLM ? "Reworded by Apple On-Device LLM" : "Polished locally by Blood core")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.inkSecondary)

                    Spacer()

                    if audioDuration > 0 {
                        Text(formattedDuration(audioDuration))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(palette.inkSecondary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .clayPill()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Journal Entry")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.inkSecondary)

                    TextEditor(text: $draftText)
                        .foregroundStyle(palette.inkPrimary)
                        .frame(minHeight: 112)
                        .scrollContentBackground(.hidden)
                        .padding(14)
                        .clayInset(cornerRadius: 22)
                }

                if category == .symptom {
                    SeveritySelector(severity: $severity, accentColor: accentColor)
                }

                if category == .bowelMovement {
                    BristolScaleSelector(bristolScale: $bristolScale, accentColor: accentColor)
                }

                tagsEditor

                HStack {
                    Text("Time")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.inkSecondary)
                    Spacer()
                    DatePicker("", selection: $entryDate, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                        .tint(accentColor)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .clayCard(material: palette.neutralMaterial, cornerRadius: 22, elevation: .card)

                if !rawTranscript.isEmpty && rawTranscript != draftText {
                    DisclosureGroup("Original Parakeet transcript", isExpanded: $showRawTranscript) {
                        Text(rawTranscript)
                            .font(.footnote)
                            .foregroundStyle(palette.inkSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 8)
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(palette.inkSecondary)
                    .padding(16)
                    .clayCard(material: palette.neutralMaterial, cornerRadius: 22, elevation: .card)
                }

                VStack(spacing: 14) {
                    Button {
                        saveEntry()
                    } label: {
                        Text("Save to Journal")
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 17)
                            .clayCard(accentColor: accentColor, scheme: colorScheme, cornerRadius: 24, elevation: .hero)
                    }
                    .buttonStyle(ClayPressButtonStyle())
                    .disabled(draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Button {
                        Task { await beginRecording() }
                    } label: {
                        Label("Re-record", systemImage: "mic.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.inkSecondary)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 9)
                            .clayPill()
                    }
                    .buttonStyle(ClayPressButtonStyle())
                }
                .padding(.top, 6)
            }
            .padding(20)
        }
        .scrollClipDisabled()
    }

    private var tagsEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Tags")
                .font(.caption.weight(.bold))
                .foregroundStyle(palette.inkSecondary)

            if !tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(tags, id: \.self) { tag in
                            HStack(spacing: 6) {
                                Text(tag)
                                    .font(.caption.weight(.bold))
                                Button {
                                    tags.removeAll { $0 == tag }
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .bold))
                                }
                            }
                            .foregroundStyle(accentColor)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .clayPill(
                                material: ClayMaterial(
                                    fill: badgeFill,
                                    innerLight: Color.white.opacity(colorScheme == .dark ? 0.16 : 0.75),
                                    innerShade: Color.black.opacity(colorScheme == .dark ? 0.38 : 0.12),
                                    ambientShadow: accentColor.opacity(0.18),
                                    contactShadow: Color.black.opacity(0.08)
                                )
                            )
                        }
                    }
                    .padding(.vertical, 6)
                }
                .scrollClipDisabled()
            }

            HStack(spacing: 8) {
                TextField("Add tag (e.g. dairy, coffee, mild)", text: $newTagText)
                    .textInputAutocapitalization(.never)
                    .font(.subheadline)
                    .foregroundStyle(palette.inkPrimary)
                    .onSubmit(addTag)

                Button("Add", action: addTag)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(accentColor)
                    .disabled(newTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .clayInset(cornerRadius: 18)
        }
    }

    private var manualInputView: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(category.recordingPrompt)
                .font(.subheadline)
                .foregroundStyle(palette.inkSecondary)

            TextEditor(text: $manualNoteText)
                .foregroundStyle(palette.inkPrimary)
                .frame(minHeight: 150)
                .scrollContentBackground(.hidden)
                .padding(14)
                .clayInset(cornerRadius: 24)

            Spacer()

            Button {
                processTypedNote()
            } label: {
                Text(store.preferences.enableLocalLLMPolish ? "Polish & Continue" : "Continue")
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
                    .clayCard(accentColor: accentColor, scheme: colorScheme, cornerRadius: 24, elevation: .hero)
            }
            .buttonStyle(ClayPressButtonStyle())
            .disabled(manualNoteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(20)
    }

    private var errorView: some View {
        VStack(spacing: 18) {
            Spacer()

            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(Color(red: 0.90, green: 0.62, blue: 0.34))

                Text("Couldn't Process Recording")
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(palette.inkPrimary)

                Text(errorMessage)
                    .font(.subheadline)
                    .foregroundStyle(palette.inkSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(26)
            .frame(maxWidth: .infinity)
            .clayCard(material: palette.neutralMaterial, cornerRadius: 28, elevation: .card)
            .padding(.horizontal, 24)

            Spacer()

            VStack(spacing: 12) {
                Button {
                    Task { await beginRecording() }
                } label: {
                    Label("Try Recording Again", systemImage: "mic.fill")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 17)
                        .clayCard(accentColor: accentColor, scheme: colorScheme, cornerRadius: 24, elevation: .hero)
                }
                .buttonStyle(ClayPressButtonStyle())

                Button {
                    phase = .manualInput
                } label: {
                    Text("Type Entry Instead")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .clayPill()
                }
                .buttonStyle(ClayPressButtonStyle())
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
                    .frame(height: max(6, CGFloat(level) * 50))
                    .animation(.easeOut(duration: 0.08), value: level)
            }
        }
    }
}

struct SeveritySelector: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var severity: Int?
    let accentColor: Color

    var body: some View {
        let palette = ClayPalette(scheme: colorScheme)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Symptom Intensity")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.inkSecondary)
                Spacer()
                if let severity {
                    Text("\(severity)/5")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(accentColor)
                } else {
                    Text("Optional")
                        .font(.caption)
                        .foregroundStyle(palette.inkTertiary)
                }
            }

            HStack(spacing: 10) {
                ForEach(1...5, id: \.self) { level in
                    let active = severity == level
                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                            severity = active ? nil : level
                        }
                    } label: {
                        Text("\(level)")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .foregroundStyle(active ? .white : palette.inkPrimary)
                            .clayCard(
                                material: active ? palette.accentMaterial(color: accentColor) : palette.neutralMaterial,
                                cornerRadius: 16,
                                elevation: .pill
                            )
                    }
                    .buttonStyle(ClayPressButtonStyle())
                }
            }
        }
    }
}

struct BristolScaleSelector: View {
    @Environment(\.colorScheme) private var colorScheme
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
        let palette = ClayPalette(scheme: colorScheme)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Bristol Stool Scale")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.inkSecondary)
                Spacer()
                if let bristolScale, let desc = descriptions[bristolScale] {
                    Text("Type \(bristolScale) · \(desc)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accentColor)
                } else {
                    Text("Optional")
                        .font(.caption)
                        .foregroundStyle(palette.inkTertiary)
                }
            }

            HStack(spacing: 7) {
                ForEach(1...7, id: \.self) { type in
                    let active = bristolScale == type
                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                            bristolScale = active ? nil : type
                        }
                    } label: {
                        Text("\(type)")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .foregroundStyle(active ? .white : palette.inkPrimary)
                            .clayCard(
                                material: active ? palette.accentMaterial(color: accentColor) : palette.neutralMaterial,
                                cornerRadius: 14,
                                elevation: .pill
                            )
                    }
                    .buttonStyle(ClayPressButtonStyle())
                }
            }
        }
    }
}
