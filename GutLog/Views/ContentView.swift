import SwiftUI
import UIKit

struct ContentView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(BloodJournalStore.self) private var store
    @Environment(ParakeetTranscriptionService.self) private var transcriptionService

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

                    Spacer(minLength: 16)

                    captureButtonsSection

                    Spacer(minLength: 20)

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
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                HStack(spacing: 6) {
                    Image(systemName: colorScheme == .dark ? "moon.stars.fill" : "sun.max.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(palette.journalIconInk)

                    Text(Date.now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()).uppercased())
                        .font(.caption.weight(.bold))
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
                        .padding(.horizontal, 13)
                        .padding(.vertical, 6)
                        .clayPill()
                }
            }
        }
    }

    private var captureButtonsSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 6) {
                Image(systemName: "waveform")
                    .font(.caption.weight(.semibold))
                Text("Tap to speak")
                    .font(.caption.weight(.semibold))
                    .tracking(0.4)
            }
            .foregroundStyle(palette.inkTertiary)
            .padding(.leading, 8)
            .padding(.bottom, -6)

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
                ClayIconMedallion(
                    fill: palette.journalBadgeFill,
                    iconColor: palette.journalIconInk,
                    systemImage: "book.pages.fill",
                    size: 46,
                    cornerRadius: 15
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("Journal")
                        .font(.system(.headline, design: .rounded, weight: .bold))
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
            .clayCard(material: palette.journalMaterial, cornerRadius: 26, elevation: .card)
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
            .padding(.horizontal, 12)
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
            HStack(spacing: 18) {
                ClayIconMedallion(
                    fill: category.badgeFill(for: colorScheme),
                    iconColor: accent,
                    systemImage: category.systemImage,
                    size: 54,
                    cornerRadius: 18
                )

                Text(category.title)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(palette.inkPrimary)

                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)
            .clayCard(
                material: palette.cardMaterial(for: category),
                cornerRadius: 30,
                elevation: .hero
            )
        }
        .buttonStyle(ClayPressButtonStyle())
    }
}
