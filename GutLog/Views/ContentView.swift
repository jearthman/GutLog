import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(BloodJournalStore.self) private var store
    @Environment(ParakeetTranscriptionService.self) private var transcriptionService
    @Environment(TimeOfDayThemeManager.self) private var themeManager

    @State private var activeCaptureCategory: EntryCategory?
    @State private var showingSettings = false

    private var palette: ClayPalette {
        ClayPalette(scheme: colorScheme)
    }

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
            ZStack {
                ClayCanvasBackground()

                VStack(alignment: .leading, spacing: 0) {
                    headerSection
                        .padding(.top, 10)

                    Spacer(minLength: 18)

                    captureButtonsSection

                    Spacer(minLength: 22)

                    journalNavigationButton
                        .padding(.bottom, 18)
                }
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.inkPrimary)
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
                HStack(spacing: 6) {
                    Image(systemName: colorScheme == .dark ? "moon.stars.fill" : "sun.max.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.journalIconInk)

                    Text(Date.now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()).uppercased())
                        .font(.caption.weight(.semibold))
                        .tracking(0.8)
                        .foregroundStyle(palette.inkSecondary)
                }

                Spacer()

                modelStatusPill
            }

            HStack(alignment: .firstTextBaseline) {
                Text("GutLog")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.inkPrimary)

                Spacer()

                if store.todayCount > 0 {
                    Text("\(store.todayCount) today")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(palette.inkSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .clayPill()
                }
            }
        }
    }

    private var captureButtonsSection: some View {
        VStack(spacing: 16) {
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
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(palette.journalBadgeFill)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(palette.topSpecular.opacity(0.75), lineWidth: 1)
                        )
                        .frame(width: 44, height: 44)

                    Image(systemName: "book.pages.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(palette.journalIconInk)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Journal")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(palette.inkPrimary)

                    Text(journalSubtitle)
                        .font(.footnote)
                        .foregroundStyle(palette.inkSecondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(palette.inkTertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .clayCard(fill: palette.journalCardFill, cornerRadius: 24, elevated: true)
        }
        .buttonStyle(ClayPressButtonStyle())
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
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.inkSecondary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .clayPill()
        }
        .buttonStyle(ClayPressButtonStyle())
    }

    private var statusDotColor: Color {
        switch transcriptionService.state {
        case .ready:
            return Color(red: 0.42, green: 0.74, blue: 0.56)
        case .cachedOnDisk:
            return Color(red: 0.45, green: 0.72, blue: 0.70)
        case .downloading, .loading:
            return Color(red: 0.90, green: 0.65, blue: 0.36)
        case .failed:
            return Color(red: 0.88, green: 0.45, blue: 0.45)
        case .idle:
            return palette.inkTertiary
        }
    }
}

private struct CategoryVoiceCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let category: EntryCategory
    let action: () -> Void

    var body: some View {
        let palette = ClayPalette(scheme: colorScheme)
        let accent = category.accentColor(for: colorScheme)

        Button(action: action) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(category.badgeFill(for: colorScheme))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(palette.topSpecular.opacity(0.8), lineWidth: 1.2)
                        )
                        .frame(width: 52, height: 52)

                    Image(systemName: category.systemImage)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(accent)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(category.title)
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .foregroundStyle(palette.inkPrimary)

                    Text(category.subtitle)
                        .font(.footnote)
                        .foregroundStyle(palette.inkSecondary)
                        .lineLimit(1)
                }

                Spacer()

                ClayOrb(color: accent, systemImage: "mic.fill", size: 46)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
            .clayCard(fill: category.cardFill(for: colorScheme), cornerRadius: 26, elevated: true)
        }
        .buttonStyle(ClayPressButtonStyle())
    }
}
