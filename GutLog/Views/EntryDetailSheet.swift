import SwiftData
import SwiftUI

struct EntryDetailSheet: View {
    @Bindable var entry: JournalEntry

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var newTag = ""
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: entry.category.systemImage)
                            .foregroundStyle(entry.category.accentColor)
                        Text(entry.category.title)
                            .font(.headline)
                        Spacer()
                        if entry.usedLocalLLM {
                            Label("Local LLM", systemImage: "sparkles")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                    }

                    DatePicker("Logged at", selection: $entry.createdAt)
                }

                Section("Journal Note") {
                    TextEditor(text: $entry.polishedText)
                        .frame(minHeight: 100)
                }

                if entry.category == .symptom {
                    Section {
                        SeveritySelector(severity: $entry.severity, accentColor: entry.category.accentColor)
                            .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                    }
                }

                if entry.category == .bowelMovement {
                    Section {
                        BristolScaleSelector(bristolScale: $entry.bristolScale, accentColor: entry.category.accentColor)
                            .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
                    }
                }

                Section("Tags") {
                    if !entry.tags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(entry.tags, id: \.self) { tag in
                                    HStack(spacing: 5) {
                                        Text(tag)
                                            .font(.caption.weight(.medium))
                                        Button {
                                            entry.tags.removeAll { $0 == tag }
                                        } label: {
                                            Image(systemName: "xmark")
                                                .font(.system(size: 9, weight: .bold))
                                        }
                                    }
                                    .foregroundStyle(entry.category.accentColor)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(entry.category.softBackground, in: Capsule())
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

                if !entry.rawTranscript.isEmpty {
                    Section("Original Parakeet Transcript") {
                        Text(entry.rawTranscript)
                            .font(.footnote)
                            .foregroundStyle(.secondary)

                        LabeledContent("Speech Model", value: entry.asrModelName)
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
                        try? modelContext.save()
                        dismiss()
                    }
                }
            }
            .confirmationDialog("Delete this journal entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    modelContext.delete(entry)
                    try? modelContext.save()
                    dismiss()
                }
            }
        }
    }

    private func addTag() {
        let cleaned = newTag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleaned.isEmpty, !entry.tags.contains(cleaned) else {
            newTag = ""
            return
        }
        entry.tags.append(cleaned)
        newTag = ""
    }
}
