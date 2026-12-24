import SwiftUI

struct JournalView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(BloodJournalStore.self) private var store

    @State private var selectedEntry: JournalEntry?

    private var palette: ClayPalette {
        ClayPalette(scheme: colorScheme)
    }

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
        ZStack {
            ClayCanvasBackground()

            VStack(alignment: .leading, spacing: 0) {
                // Rendered directly in-view so the title appears instantaneously with zero
                // NavigationStack .inline -> .large pop-in delay.
                HStack(alignment: .firstTextBaseline) {
                    Text("Journal")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.inkPrimary)

                    Spacer()

                    if store.totalCount > 0 {
                        Text(store.totalCount == 1 ? "1 entry" : "\(store.totalCount) entries")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.inkSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .clayPill()
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 12)

                filterBar
                    .padding(.horizontal, 20)
                    .padding(.bottom, 14)

                if groupedEntries.isEmpty {
                    emptyStateView
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 22) {
                            ForEach(groupedEntries, id: \.date) { group in
                                VStack(alignment: .leading, spacing: 10) {
                                    Text(daySectionTitle(for: group.date))
                                        .font(.caption.weight(.bold))
                                        .tracking(0.7)
                                        .foregroundStyle(palette.inkSecondary)
                                        .padding(.leading, 6)

                                    VStack(spacing: 12) {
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
                        .padding(.bottom, 34)
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if store.totalCount > 0 {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(
                        item: store.exportMarkdown(),
                        subject: Text("GutLog Journal Export")
                    ) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.inkPrimary)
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
            HStack(spacing: 10) {
                JournalFilterChip(
                    title: "All",
                    isSelected: store.selectedFilter == nil,
                    selectedFill: palette.inkPrimary,
                    selectedInk: palette.canvasTop
                ) {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        store.selectedFilter = nil
                    }
                }

                ForEach(EntryCategory.allCases) { category in
                    JournalFilterChip(
                        title: category.shortTitle,
                        isSelected: store.selectedFilter == category,
                        selectedFill: category.accentColor(for: colorScheme),
                        selectedInk: .white
                    ) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                            store.selectedFilter = store.selectedFilter == category ? nil : category
                        }
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Spacer()

            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(palette.journalBadgeFill)
                        .frame(width: 60, height: 60)
                    Image(systemName: "book.closed.fill")
                        .font(.title2)
                        .foregroundStyle(palette.journalIconInk)
                }

                Text(store.selectedFilter == nil ? "No entries yet" : "No \(store.selectedFilter!.shortTitle.lowercased()) logs yet")
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(palette.inkPrimary)

                Text("Head back and tap any of the three cards to record a voice note.")
                    .font(.subheadline)
                    .foregroundStyle(palette.inkSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
            .padding(.horizontal, 24)
            .clayCard(fill: palette.surface, cornerRadius: 28, elevated: false)
            .padding(.horizontal, 24)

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
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let isSelected: Bool
    let selectedFill: Color
    let selectedInk: Color
    let action: () -> Void

    var body: some View {
        let palette = ClayPalette(scheme: colorScheme)
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(isSelected ? selectedInk : palette.inkSecondary)
                .padding(.horizontal, 15)
                .padding(.vertical, 8)
                .clayPill(
                    fill: isSelected ? selectedFill : palette.surface,
                    accentShadow: isSelected ? selectedFill.opacity(0.35) : nil
                )
        }
        .buttonStyle(ClayPressButtonStyle())
    }
}

private struct JournalEntryRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let entry: JournalEntry

    var body: some View {
        let palette = ClayPalette(scheme: colorScheme)
        let accent = entry.category.accentColor(for: colorScheme)
        let badge = entry.category.badgeFill(for: colorScheme)

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: entry.category.systemImage)
                        .font(.caption2.weight(.bold))
                    Text(entry.category.shortTitle)
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(accent)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(badge, in: Capsule())

                if let bristol = entry.bristolScale {
                    Text("Bristol \(bristol)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(badge.opacity(0.75), in: Capsule())
                }

                if let severity = entry.severity {
                    Text("Severity \(severity)/5")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(badge.opacity(0.75), in: Capsule())
                }

                Spacer()

                if entry.usedLocalLLM {
                    Image(systemName: "sparkles")
                        .font(.caption2)
                        .foregroundStyle(palette.inkSecondary)
                        .accessibilityLabel("Polished with on-device LLM")
                }

                Text(entry.createdDate.formatted(date: .omitted, time: .shortened))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(palette.inkSecondary)
            }

            Text(entry.polishedText)
                .font(.body)
                .foregroundStyle(palette.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if !entry.tags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(entry.tags, id: \.self) { tag in
                            Text(tag)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(palette.inkSecondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(palette.surfaceInset, in: Capsule())
                        }
                    }
                }
            }
        }
        .padding(16)
        .clayCard(fill: palette.surface, cornerRadius: 22, elevated: false)
    }
}
