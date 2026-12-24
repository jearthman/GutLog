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

                Form {
                    Section {
                        HStack(spacing: 10) {
                            Image(systemName: draft.category.systemImage)
                                .foregroundStyle(accent)
                            Text(draft.category.title)
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(palette.inkPrimary)
                            Spacer()
                            if draft.usedLocalLLM {
                                Label("Local LLM", systemImage: "sparkles")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(palette.inkSecondary)
                            }
                        }

                        DatePicker(
                            "Logged at",
                            selection: Binding(
                                get: { draft.createdDate },
                                set: { draft.createdDate = $0 }
                            )
                        )
                        .tint(accent)
                    }
                    .listRowBackground(palette.surface)

                    Section("Journal Note") {
                        TextEditor(text: $draft.polishedText)
                            .foregroundStyle(palette.inkPrimary)
                            .frame(minHeight: 100)
                    }
                    .listRowBackground(palette.surface)

                    if draft.category == .symptom {
                        Section {
                            SeveritySelector(severity: $draft.severity, accentColor: accent)
                                .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                        }
                        .listRowBackground(palette.surface)
                    }

                    if draft.category == .bowelMovement {
                        Section {
                            BristolScaleSelector(bristolScale: $draft.bristolScale, accentColor: accent)
                                .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                        }
                        .listRowBackground(palette.surface)
                    }

                    Section("Tags") {
                        if !draft.tags.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(draft.tags, id: \.self) { tag in
                                        HStack(spacing: 5) {
                                            Text(tag)
                                                .font(.caption.weight(.semibold))
                                            Button {
                                                draft.tags.removeAll { $0 == tag }
                                            } label: {
                                                Image(systemName: "xmark")
                                                    .font(.system(size: 9, weight: .bold))
                                            }
                                        }
                                        .foregroundStyle(accent)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(badge, in: Capsule())
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }

                        HStack {
                            TextField("Add tag", text: $newTag)
                                .textInputAutocapitalization(.never)
                                .onSubmit(addTag)
                            Button("Add", action: addTag)
                                .foregroundStyle(accent)
                                .disabled(newTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                    .listRowBackground(palette.surface)

                    if !draft.rawTranscript.isEmpty {
                        Section("Original Parakeet Transcript") {
                            Text(draft.rawTranscript)
                                .font(.footnote)
                                .foregroundStyle(palette.inkSecondary)

                            LabeledContent("Speech Model", value: draft.asrModelName)
                                .font(.footnote)
                        }
                        .listRowBackground(palette.surface)
                    }

                    Section {
                        Button(role: .destructive) {
                            confirmDelete = true
                        } label: {
                            Label("Delete Entry", systemImage: "trash")
                        }
                    }
                    .listRowBackground(palette.surface)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Entry Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        store.updateEntry(draft)
                        dismiss()
                    }
                    .fontWeight(.semibold)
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
