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
                // Rendered directly in-view with .inline nav bar so the title slides in
                // smoothly with zero NavigationStack pop-in delay.
                HStack(alignment: .firstTextBaseline) {
                    Text("Journal")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.inkPrimary)

                    Spacer()

                    if store.totalCount > 0 {
                        Text(store.totalCount == 1 ? "1 entry" : "\(store.totalCount) entries")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.inkSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .clayPill()
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 6)

                // Full-bleed horizontal scroll with .scrollClipDisabled() so clay pill shadows
                // never clip on top, bottom, or horizontal edges.
                filterBar
                    .zIndex(1)

                if groupedEntries.isEmpty {
                    emptyStateView
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 24) {
                            ForEach(groupedEntries, id: \.date) { group in
                                VStack(alignment: .leading, spacing: 12) {
                                    Text(daySectionTitle(for: group.date))
                                        .font(.caption.weight(.bold))
                                        .tracking(0.8)
                                        .foregroundStyle(palette.inkSecondary)
                                        .padding(.leading, 6)

                                    VStack(spacing: 16) {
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
                        .padding(.horizontal, 22)
                        .padding(.top, 14)
                        .padding(.bottom, 38)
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
            HStack(spacing: 12) {
                JournalFilterChip(
                    title: "All",
                    isSelected: store.selectedFilter == nil,
                    selectedColor: palette.inkPrimary,
                    selectedInk: palette.canvasTop
                ) {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.74)) {
                        store.selectedFilter = nil
                    }
                }

                ForEach(EntryCategory.allCases) { category in
                    JournalFilterChip(
                        title: category.shortTitle,
                        isSelected: store.selectedFilter == category,
                        selectedColor: category.accentColor(for: colorScheme),
                        selectedInk: .white
                    ) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.74)) {
                            store.selectedFilter = store.selectedFilter == category ? nil : category
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .scrollClipDisabled()
    }

    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Spacer()

            VStack(spacing: 14) {
                ClayIconMedallion(
                    fill: palette.journalBadgeFill,
                    iconColor: palette.journalIconInk,
                    systemImage: "book.closed.fill",
                    size: 62,
                    cornerRadius: 22
                )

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
            .padding(.vertical, 34)
            .padding(.horizontal, 24)
            .clayCard(material: palette.neutralMaterial, cornerRadius: 30, elevation: .card)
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
    let selectedColor: Color
    let selectedInk: Color
    let action: () -> Void

    var body: some View {
        let palette = ClayPalette(scheme: colorScheme)
        let material: ClayMaterial = isSelected
            ? palette.accentMaterial(color: selectedColor)
            : palette.neutralMaterial

        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.bold))
                .foregroundStyle(isSelected ? selectedInk : palette.inkSecondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .clayPill(material: material)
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

        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: entry.category.systemImage)
                        .font(.caption2.weight(.bold))
                    Text(entry.category.shortTitle)
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(badge, in: Capsule())

                if let bristol = entry.bristolScale {
                    Text("Bristol \(bristol)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(badge.opacity(0.75), in: Capsule())
                }

                if let severity = entry.severity {
                    Text("Severity \(severity)/5")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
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
                    .font(.caption.weight(.semibold))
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
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(palette.surfaceInset, in: Capsule())
                        }
                    }
                }
                .scrollClipDisabled()
            }
        }
        .padding(18)
        .clayCard(material: palette.neutralMaterial, cornerRadius: 26, elevation: .card)
    }
}
