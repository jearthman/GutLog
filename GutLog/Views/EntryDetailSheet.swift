import SwiftUI

struct EntryDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(BloodJournalStore.self) private var store

    @State private var draft: JournalEntry
    @State private var newTag = ""
    @State private var confirmDelete = false

    init(entry: JournalEntry) {
        _draft = State(initialValue: entry)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: draft.category.systemImage)
                            .foregroundStyle(draft.category.accentColor)
                        Text(draft.category.title)
                            .font(.headline)
                        Spacer()
                        if draft.usedLocalLLM {
                            Label("Local LLM", systemImage: "sparkles")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                    }

                    DatePicker(
                        "Logged at",
                        selection: Binding(
                            get: { draft.createdDate },
                            set: { draft.createdDate = $0 }
                        )
                    )
                }

                Section("Journal Note") {
                    TextEditor(text: $draft.polishedText)
                        .frame(minHeight: 100)
                }

                if draft.category == .symptom {
                    Section {
                        SeveritySelector(severity: $draft.severity, accentColor: draft.category.accentColor)
                            .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                    }
                }

                if draft.category == .bowelMovement {
                    Section {
                        BristolScaleSelector(bristolScale: $draft.bristolScale, accentColor: draft.category.accentColor)
                            .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                    }
                }

                Section("Tags") {
                    if !draft.tags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(draft.tags, id: \.self) { tag in
                                    HStack(spacing: 5) {
                                        Text(tag)
                                            .font(.caption.weight(.medium))
                                        Button {
                                            draft.tags.removeAll { $0 == tag }
                                        } label: {
                                            Image(systemName: "xmark")
                                                .font(.system(size: 9, weight: .bold))
                                        }
                                    }
                                    .foregroundStyle(draft.category.accentColor)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(draft.category.softBackground, in: Capsule())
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
                            .disabled(newTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                if !draft.rawTranscript.isEmpty {
                    Section("Original Parakeet Transcript") {
                        Text(draft.rawTranscript)
                            .font(.footnote)
                            .foregroundStyle(.secondary)

                        LabeledContent("Speech Model", value: draft.asrModelName)
                            .font(.footnote)
                    }
                }

                Section {
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Delete Entry", systemImage: "trash")
                    }
                }
            }
            .navigationTitle("Entry Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        store.updateEntry(draft)
                        dismiss()
                    }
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
