import SwiftData
import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences
    @Environment(ParakeetTranscriptionService.self) private var transcriptionService

    @Query(sort: \JournalEntry.createdAt, order: .reverse)
    private var entries: [JournalEntry]

    @State private var activeCaptureCategory: EntryCategory?
    @State private var selectedEntry: JournalEntry?
    @State private var selectedFilter: EntryCategory?
    @State private var showingSettings = false

    private var filteredEntries: [JournalEntry] {
        guard let selectedFilter else { return entries }
        return entries.filter { $0.category == selectedFilter }
    }

    private var groupedEntries: [(date: Date, items: [JournalEntry])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: filteredEntries) { entry in
            calendar.startOfDay(for: entry.createdAt)
        }
        return grouped
            .map { (date: $0.key, items: $0.value) }
            .sorted { $0.date > $1.date }
    }

    private var todayCount: Int {
        entries.filter { Calendar.current.isDateInToday($0.createdAt) }.count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    headerSection
                    captureButtonsSection
                    timelineSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 36)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.primary)
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .sheet(item: $activeCaptureCategory) { category in
                VoiceCaptureSheet(category: category)
            }
            .sheet(item: $selectedEntry) { entry in
                EntryDetailSheet(entry: entry)
            }
            .sheet(isPresented: $showingSettings) {
                SettingsSheet(entries: entries)
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center) {
                Text(Date.now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()).uppercased())
                    .font(.caption.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)

                Spacer()

                modelStatusPill
            }

            HStack(alignment: .firstTextBaseline) {
                Text("GutLog")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                Spacer()

                if todayCount > 0 {
                    Text("\(todayCount) today")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(.secondarySystemGroupedBackground), in: Capsule())
                }
            }
        }
    }

    private var captureButtonsSection: some View {
        VStack(spacing: 12) {
            ForEach(EntryCategory.allCases) { category in
                CategoryVoiceCard(category: category) {
                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.impactOccurred()
                    activeCaptureCategory = category
                }
            }
        }
    }

    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Journal")
                    .font(.headline.weight(.semibold))
                Spacer()
            }

            filterBar

            if groupedEntries.isEmpty {
                emptyStateCard
            } else {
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
                                                delete(entry)
                                            } label: {
                                                Label("Delete Entry", systemImage: "trash")
                                            }
                                        }
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(.top, 4)
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(
                    title: "All",
                    isSelected: selectedFilter == nil,
                    accent: .primary
                ) {
                    withAnimation(.snappy(duration: 0.2)) {
                        selectedFilter = nil
                    }
                }

                ForEach(EntryCategory.allCases) { category in
                    FilterChip(
                        title: category.shortTitle,
                        isSelected: selectedFilter == category,
                        accent: category.accentColor
                    ) {
                        withAnimation(.snappy(duration: 0.2)) {
                            selectedFilter = selectedFilter == category ? nil : category
                        }
                    }
                }
            }
        }
    }

    private var emptyStateCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "waveform.and.mic")
                .font(.title2)
                .foregroundStyle(.secondary)

            Text(selectedFilter == nil ? "Your journal is empty" : "No \(selectedFilter!.shortTitle.lowercased()) logs yet")
                .font(.subheadline.weight(.semibold))

            Text("Tap any card above and speak naturally. Parakeet transcribes privately on your iPhone.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 20)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var modelStatusPill: some View {
        Button {
            showingSettings = true
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(statusDotColor)
                    .frame(width: 7, height: 7)
                Text(transcriptionService.state.statusPillText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color(.secondarySystemGroupedBackground), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var statusDotColor: Color {
        switch transcriptionService.state {
        case .ready:
            return .green
        case .cachedOnDisk:
            return .teal
        case .downloading, .loading:
            return .orange
        case .failed:
            return .red
        case .idle:
            return .secondary.opacity(0.6)
        }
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

    private func delete(_ entry: JournalEntry) {
        withAnimation {
            modelContext.delete(entry)
        }
    }
}

private struct CategoryVoiceCard: View {
    let category: EntryCategory
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(category.softBackground)
                        .frame(width: 50, height: 50)

                    Image(systemName: category.systemImage)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(category.accentColor)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(category.title)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)

                    Text(category.subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                ZStack {
                    Circle()
                        .fill(category.accentColor)
                        .frame(width: 42, height: 42)

                    Image(systemName: "mic.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .background(
                Color(.secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(category.accentColor.opacity(0.14), lineWidth: 1)
            )
        }
        .buttonStyle(CardPressButtonStyle())
    }
}

private struct CardPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

private struct FilterChip: View {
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

                Text(entry.createdAt.formatted(date: .omitted, time: .shortened))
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
