import SwiftUI

struct EntryDetailSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(BloodJournalStore.self) private var store

    @State private var draft: JournalEntry
    @State private var newTag = ""
    @State private var confirmDelete = false

    init(entry: JournalEntry) {
        _draft = State(initialValue: entry)
    }

    var body: some View {
        let palette = ClayPalette(scheme: colorScheme)
        let accent = draft.category.accentColor(for: colorScheme)
        let badge = draft.category.badgeFill(for: colorScheme)

        NavigationStack {
            ZStack {
                ClayCanvasBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        // Header card
                        VStack(spacing: 14) {
                            HStack(spacing: 12) {
                                ClayIconMedallion(
                                    fill: badge,
                                    iconColor: accent,
                                    systemImage: draft.category.systemImage,
                                    size: 46,
                                    cornerRadius: 15
                                )

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(draft.category.title)
                                        .font(.system(.headline, design: .rounded, weight: .bold))
                                        .foregroundStyle(palette.inkPrimary)

                                    if draft.usedLocalLLM {
                                        Label("Reworded by Apple On-Device LLM", systemImage: "sparkles")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(palette.inkSecondary)
                                    } else {
                                        Text("Polished locally by Blood core")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(palette.inkSecondary)
                                    }
                                }

                                Spacer()
                            }

                            Divider().opacity(0.4)

                            HStack {
                                Text("Logged at")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.inkSecondary)
                                Spacer()
                                DatePicker(
                                    "",
                                    selection: Binding(
                                        get: { draft.createdDate },
                                        set: { draft.createdDate = $0 }
                                    )
                                )
                                .labelsHidden()
                                .tint(accent)
                            }
                        }
                        .padding(18)
                        .clayCard(material: palette.cardMaterial(for: draft.category), cornerRadius: 26, elevation: .card)

                        // Editable note
                        VStack(alignment: .leading, spacing: 8) {
                            Text("JOURNAL NOTE")
                                .font(.caption.weight(.bold))
                                .tracking(0.7)
                                .foregroundStyle(palette.inkSecondary)
                                .padding(.leading, 4)

                            TextEditor(text: $draft.polishedText)
                                .foregroundStyle(palette.inkPrimary)
                                .frame(minHeight: 112)
                                .scrollContentBackground(.hidden)
                                .padding(14)
                                .clayInset(cornerRadius: 22)
                        }

                        if draft.category == .symptom {
                            SeveritySelector(severity: $draft.severity, accentColor: accent)
                        }

                        if draft.category == .bowelMovement {
                            BristolScaleSelector(bristolScale: $draft.bristolScale, accentColor: accent)
                        }

                        // Tags
                        VStack(alignment: .leading, spacing: 10) {
                            Text("TAGS")
                                .font(.caption.weight(.bold))
                                .tracking(0.7)
                                .foregroundStyle(palette.inkSecondary)
                                .padding(.leading, 4)

                            if !draft.tags.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(draft.tags, id: \.self) { tag in
                                            HStack(spacing: 5) {
                                                Text(tag)
                                                    .font(.caption.weight(.bold))
                                                Button {
                                                    draft.tags.removeAll { $0 == tag }
                                                } label: {
                                                    Image(systemName: "xmark")
                                                        .font(.system(size: 9, weight: .bold))
                                                }
                                            }
                                            .foregroundStyle(accent)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(badge, in: Capsule())
                                        }
                                    }
                                    .padding(.vertical, 2)
                                }
                                .scrollClipDisabled()
                            }

                            HStack(spacing: 8) {
                                TextField("Add tag", text: $newTag)
                                    .textInputAutocapitalization(.never)
                                    .font(.subheadline)
                                    .foregroundStyle(palette.inkPrimary)
                                    .onSubmit(addTag)
                                Button("Add", action: addTag)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(accent)
                                    .disabled(newTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .clayInset(cornerRadius: 18)
                        }

                        if !draft.rawTranscript.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("ORIGINAL PARAKEET TRANSCRIPT")
                                    .font(.caption.weight(.bold))
                                    .tracking(0.7)
                                    .foregroundStyle(palette.inkSecondary)
                                    .padding(.leading, 4)

                                VStack(alignment: .leading, spacing: 10) {
                                    Text(draft.rawTranscript)
                                        .font(.footnote)
                                        .foregroundStyle(palette.inkSecondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    Divider().opacity(0.35)

                                    HStack {
                                        Text("Speech Model")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(palette.inkTertiary)
                                        Spacer()
                                        Text(draft.asrModelName)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(palette.inkSecondary)
                                    }
                                }
                                .padding(16)
                                .clayCard(material: palette.neutralMaterial, cornerRadius: 22, elevation: .card)
                            }
                        }

                        Button(role: .destructive) {
                            confirmDelete = true
                        } label: {
                            Label("Delete Entry", systemImage: "trash")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(palette.destructiveAccent)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                                .clayCard(material: palette.neutralMaterial, cornerRadius: 22, elevation: .card)
                        }
                        .buttonStyle(ClayPressButtonStyle())
                        .padding(.top, 4)
                    }
                    .padding(20)
                }
                .scrollClipDisabled()
            }
            .navigationTitle("Entry Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        store.updateEntry(draft)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(accent)
                }
            }
            .confirmationDialog("Delete this journal entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    store.deleteEntry(id: draft.id)
                    dismiss()
                }
            }
        }
    }

    private func addTag() {
        let cleaned = newTag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleaned.isEmpty, !draft.tags.contains(cleaned) else {
            newTag = ""
            return
        }
        draft.tags.append(cleaned)
        newTag = ""
    }
}
