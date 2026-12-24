import SwiftUI

struct JournalView: View {
    @Environment(BloodJournalStore.self) private var store

    @State private var selectedEntry: JournalEntry?

    private var groupedEntries: [(date: Date, items: [JournalEntry])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: store.entries) { entry in
            calendar.startOfDay(for: entry.createdDate)
        }
        return grouped
            .map { (date: $0.key, items: $0.value) }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        VStack(spacing: 0) {
            filterBar
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 12)

            if groupedEntries.isEmpty {
                emptyStateView
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        ForEach(groupedEntries, id: \.date) { group in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(daySectionTitle(for: group.date))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.leading, 4)

                                VStack(spacing: 8) {
                                    ForEach(group.items) { entry in
                                        JournalEntryRow(entry: entry)
                                            .contentShape(Rectangle())
                                            .onTapGesture {
                                                selectedEntry = entry
                                            }
                                            .contextMenu {
                                                Button(role: .destructive) {
                                                    withAnimation {
                                                        _ = store.deleteEntry(id: entry.id)
                                                    }
                                                } label: {
                                                    Label("Delete Entry", systemImage: "trash")
                                                }
                                            }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 32)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Journal")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if store.totalCount > 0 {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(
                        item: store.exportMarkdown(),
                        subject: Text("GutLog Journal Export")
                    ) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.subheadline.weight(.medium))
                    }
                    .accessibilityLabel("Export Journal")
                }
            }
        }
        .sheet(item: $selectedEntry) { entry in
            EntryDetailSheet(entry: entry)
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                JournalFilterChip(
                    title: "All",
                    isSelected: store.selectedFilter == nil,
                    accent: .primary
                ) {
                    withAnimation(.snappy(duration: 0.2)) {
                        store.selectedFilter = nil
                    }
                }

                ForEach(EntryCategory.allCases) { category in
                    JournalFilterChip(
                        title: category.shortTitle,
                        isSelected: store.selectedFilter == category,
                        accent: category.accentColor
                    ) {
                        withAnimation(.snappy(duration: 0.2)) {
                            store.selectedFilter = store.selectedFilter == category ? nil : category
                        }
                    }
                }
            }
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 10) {
            Spacer()

            Image(systemName: "book.closed")
                .font(.title)
                .foregroundStyle(.secondary)

            Text(store.selectedFilter == nil ? "No entries yet" : "No \(store.selectedFilter!.shortTitle.lowercased()) logs yet")
                .font(.headline)

            Text("Go back and tap any of the three cards to record a voice note.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func daySectionTitle(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "TODAY"
        }
        if calendar.isDateInYesterday(date) {
            return "YESTERDAY"
        }
        return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()).uppercased()
    }
}

private struct JournalFilterChip: View {
    let title: String
    let isSelected: Bool
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.medium))
                .foregroundStyle(isSelected ? Color(.systemBackground) : .secondary)
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(
                    isSelected ? accent : Color(.secondarySystemGroupedBackground),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }
}

private struct JournalEntryRow: View {
    let entry: JournalEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: entry.category.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(entry.category.accentColor)

                Text(entry.category.shortTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(entry.category.accentColor)

                if let bristol = entry.bristolScale {
                    Text("Bristol \(bristol)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(entry.category.accentColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(entry.category.softBackground, in: Capsule())
                }

                if let severity = entry.severity {
                    Text("Severity \(severity)/5")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(entry.category.accentColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(entry.category.softBackground, in: Capsule())
                }

                Spacer()

                if entry.usedLocalLLM {
                    Image(systemName: "sparkles")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Polished with on-device LLM")
                }

                Text(entry.createdDate.formatted(date: .omitted, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(entry.polishedText)
                .font(.body)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            if !entry.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(entry.tags, id: \.self) { tag in
                            Text(tag)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color(.tertiarySystemGroupedBackground), in: Capsule())
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
    }
}
