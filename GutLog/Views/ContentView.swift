import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(BloodJournalStore.self) private var store
    @Environment(ParakeetTranscriptionService.self) private var transcriptionService

    @State private var activeCaptureCategory: EntryCategory?
    @State private var showingSettings = false

    private var journalSubtitle: String {
        if store.totalCount == 0 {
            return "View your logged entries"
        }
        let totalLabel = store.totalCount == 1 ? "1 entry" : "\(store.totalCount) entries"
        if store.todayCount > 0 {
            return "\(totalLabel) · \(store.todayCount) today"
        }
        return totalLabel
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                headerSection
                    .padding(.top, 12)

                Spacer(minLength: 20)

                captureButtonsSection

                Spacer(minLength: 24)

                journalNavigationButton
                    .padding(.bottom, 16)
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
            .sheet(isPresented: $showingSettings) {
                SettingsSheet()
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
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                Spacer()

                if store.todayCount > 0 {
                    Text("\(store.todayCount) today")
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
        VStack(spacing: 14) {
            ForEach(EntryCategory.allCases) { category in
                CategoryVoiceCard(category: category) {
                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.impactOccurred()
                    activeCaptureCategory = category
                }
            }
        }
    }

    private var journalNavigationButton: some View {
        NavigationLink {
            JournalView()
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.tertiarySystemGroupedBackground))
                        .frame(width: 42, height: 42)

                    Image(systemName: "book.pages")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Journal")
                        .font(.headline)
                        .foregroundStyle(.primary)

                    Text(journalSubtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                Color(.secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
        }
        .buttonStyle(CardPressButtonStyle())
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
                        .frame(width: 52, height: 52)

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
                        .frame(width: 44, height: 44)

                    Image(systemName: "mic.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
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
