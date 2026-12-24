import SwiftUI

/// Automatically tracks time of day so GutLog switches smoothly between
/// warm cream Light mode (6:00 AM – 6:59 PM) and cozy cocoa Dark mode (7:00 PM – 5:59 AM).
@MainActor
@Observable
final class TimeOfDayThemeManager {
    private(set) var currentHour: Int
    private var refreshTask: Task<Void, Never>?

    init(date: Date = .now) {
        self.currentHour = Calendar.current.component(.hour, from: date)
    }

    var isDaytime: Bool {
        currentHour >= 6 && currentHour < 19
    }

    var automaticColorScheme: ColorScheme {
        isDaytime ? .light : .dark
    }

    var scheduleSummary: String {
        if isDaytime {
            return "Daytime (Light) · Switches to Dark at 7:00 PM"
        } else {
            return "Nighttime (Dark) · Switches to Light at 6:00 AM"
        }
    }

    func effectiveColorScheme(for mode: ThemeMode) -> ColorScheme {
        switch mode {
        case .autoTime: automaticColorScheme
        case .light: .light
        case .dark: .dark
        }
    }

    func refreshNow() {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour != currentHour {
            currentHour = hour
        }
    }

    func startMonitoring() {
        guard refreshTask == nil else { return }
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                self?.refreshNow()
            }
        }
    }
}

/// Pastel Claymorphism palette with warm cream/off-white daytime tones
/// and cozy cocoa-plum nighttime tones.
struct ClayPalette: Sendable {
    let scheme: ColorScheme

    var isDark: Bool { scheme == .dark }

    // Warm cream canvas (day) / deep cozy cocoa clay canvas (night)
    var canvasTop: Color {
        isDark
            ? Color(red: 0.137, green: 0.122, blue: 0.149) // #231F26
            : Color(red: 0.969, green: 0.949, blue: 0.910) // #F7F2E8
    }

    var canvasBottom: Color {
        isDark
            ? Color(red: 0.098, green: 0.086, blue: 0.110) // #19161C
            : Color(red: 0.933, green: 0.902, blue: 0.847) // #EEE6D8
    }

    // Neutral pillowy clay cards
    var surface: Color {
        isDark
            ? Color(red: 0.184, green: 0.165, blue: 0.204) // #2F2A34
            : Color(red: 0.988, green: 0.976, blue: 0.949) // #FCF9F2
    }

    var surfaceHighlight: Color {
        isDark
            ? Color(red: 0.224, green: 0.200, blue: 0.247)
            : Color(red: 1.000, green: 0.992, blue: 0.976)
    }

    var surfaceInset: Color {
        isDark
            ? Color(red: 0.145, green: 0.129, blue: 0.161) // #252129
            : Color(red: 0.945, green: 0.918, blue: 0.871) // #F1EADE
    }

    // Warm cocoa ink (day) / soft oat cream ink (night)
    var inkPrimary: Color {
        isDark
            ? Color(red: 0.961, green: 0.937, blue: 0.902) // #F5EFE6
            : Color(red: 0.239, green: 0.200, blue: 0.176) // #3D332D
    }

    var inkSecondary: Color {
        isDark
            ? Color(red: 0.698, green: 0.659, blue: 0.624) // #B2A89F
            : Color(red: 0.494, green: 0.447, blue: 0.412) // #7E7269
    }

    var inkTertiary: Color {
        isDark
            ? Color(red: 0.502, green: 0.467, blue: 0.443)
            : Color(red: 0.659, green: 0.612, blue: 0.573)
    }

    // Clay lighting: top-left bright rim & bottom-right warm drop shadow
    var topSpecular: Color {
        isDark ? Color.white.opacity(0.11) : Color.white.opacity(0.92)
    }

    var bottomInnerShade: Color {
        isDark ? Color.black.opacity(0.36) : Color(red: 0.69, green: 0.61, blue: 0.52).opacity(0.22)
    }

    var outerDropShadow: Color {
        isDark ? Color.black.opacity(0.42) : Color(red: 0.66, green: 0.58, blue: 0.49).opacity(0.24)
    }

    var outerAmbientLight: Color {
        isDark ? Color.white.opacity(0.03) : Color.white.opacity(0.75)
    }

    // Butter-cream / warm sand accent for the Journal CTA
    var journalCardFill: Color {
        isDark
            ? Color(red: 0.208, green: 0.188, blue: 0.184) // warm cocoa-sand
            : Color(red: 0.988, green: 0.969, blue: 0.925) // warm butter-cream
    }

    var journalBadgeFill: Color {
        isDark
            ? Color(red: 0.286, green: 0.255, blue: 0.239)
            : Color(red: 0.941, green: 0.898, blue: 0.812)
    }

    var journalIconInk: Color {
        isDark
            ? Color(red: 0.925, green: 0.847, blue: 0.725)
            : Color(red: 0.545, green: 0.431, blue: 0.298)
    }

    // Category-specific pastel clay fills
    func cardFill(for category: EntryCategory) -> Color {
        switch (category, isDark) {
        case (.meal, false):
            return Color(red: 0.992, green: 0.953, blue: 0.922) // Pastel peach-cream
        case (.meal, true):
            return Color(red: 0.227, green: 0.176, blue: 0.165) // Warm terracotta-cocoa
        case (.symptom, false):
            return Color(red: 0.933, green: 0.973, blue: 0.949) // Pastel mint-cream
        case (.symptom, true):
            return Color(red: 0.157, green: 0.208, blue: 0.196) // Cozy eucalyptus-clay
        case (.bowelMovement, false):
            return Color(red: 0.953, green: 0.937, blue: 0.984) // Pastel lavender-cream
        case (.bowelMovement, true):
            return Color(red: 0.192, green: 0.173, blue: 0.235) // Twilight plum-clay
        }
    }

    func badgeFill(for category: EntryCategory) -> Color {
        switch (category, isDark) {
        case (.meal, false):
            return Color(red: 0.973, green: 0.855, blue: 0.776) // Soft apricot
        case (.meal, true):
            return Color(red: 0.322, green: 0.235, blue: 0.208)
        case (.symptom, false):
            return Color(red: 0.804, green: 0.918, blue: 0.863) // Soft sage
        case (.symptom, true):
            return Color(red: 0.212, green: 0.298, blue: 0.275)
        case (.bowelMovement, false):
            return Color(red: 0.867, green: 0.827, blue: 0.949) // Soft lilac
        case (.bowelMovement, true):
            return Color(red: 0.267, green: 0.235, blue: 0.341)
        }
    }

    func accent(for category: EntryCategory) -> Color {
        switch (category, isDark) {
        case (.meal, false):
            return Color(red: 0.878, green: 0.533, blue: 0.380) // Warm peach clay
        case (.meal, true):
            return Color(red: 0.914, green: 0.616, blue: 0.486)
        case (.symptom, false):
            return Color(red: 0.388, green: 0.678, blue: 0.580) // Pastel sage clay
        case (.symptom, true):
            return Color(red: 0.514, green: 0.788, blue: 0.694)
        case (.bowelMovement, false):
            return Color(red: 0.588, green: 0.502, blue: 0.776) // Pastel lavender clay
        case (.bowelMovement, true):
            return Color(red: 0.706, green: 0.627, blue: 0.878)
        }
    }
}

struct ClayCanvasBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ClayPalette(scheme: colorScheme)
        LinearGradient(
            colors: [palette.canvasTop, palette.canvasBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

struct ClayCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let fill: Color?
    let cornerRadius: CGFloat
    let elevated: Bool

    func body(content: Content) -> some View {
        let palette = ClayPalette(scheme: colorScheme)
        let baseFill = fill ?? palette.surface

        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                baseFill,
                                baseFill.opacity(palette.isDark ? 0.92 : 0.97)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    // Crisp inner clay highlight (top-left) & subtle bevel (bottom-right)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        palette.topSpecular,
                                        Color.clear,
                                        palette.bottomInnerShade
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.5
                            )
                    )
                    // Multi-layer clay elevation
                    .shadow(
                        color: palette.outerDropShadow,
                        radius: elevated ? 16 : 9,
                        x: 0,
                        y: elevated ? 10 : 5
                    )
                    .shadow(
                        color: palette.outerAmbientLight,
                        radius: elevated ? 6 : 3,
                        x: -2,
                        y: -3
                    )
            }
    }
}

struct ClayInsetModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let palette = ClayPalette(scheme: colorScheme)
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(palette.surfaceInset)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        palette.bottomInnerShade,
                                        Color.clear,
                                        palette.topSpecular.opacity(0.65)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.25
                            )
                    )
            }
    }
}

struct ClayPillModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let fill: Color?
    let accentShadow: Color?

    func body(content: Content) -> some View {
        let palette = ClayPalette(scheme: colorScheme)
        let base = fill ?? palette.surface
        content
            .background {
                Capsule()
                    .fill(base)
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        palette.topSpecular,
                                        Color.clear,
                                        palette.bottomInnerShade
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.2
                            )
                    )
                    .shadow(
                        color: accentShadow ?? palette.outerDropShadow.opacity(0.75),
                        radius: 8,
                        x: 0,
                        y: 4
                    )
            }
    }
}

/// Pillowy 3D clay sphere for primary microphone and action buttons.
struct ClayOrb: View {
    @Environment(\.colorScheme) private var colorScheme
    let color: Color
    let systemImage: String
    var size: CGFloat = 46

    var body: some View {
        let isDark = colorScheme == .dark
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            color.opacity(isDark ? 1.0 : 0.92),
                            color
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(isDark ? 0.35 : 0.65),
                                    Color.clear,
                                    Color.black.opacity(0.18)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.4
                        )
                )
                .shadow(color: color.opacity(isDark ? 0.36 : 0.42), radius: 9, x: 0, y: 5)
                .frame(width: size, height: size)

            Image(systemName: systemImage)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(.white)
        }
    }
}

/// Squishy clay spring press feedback.
struct ClayPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.968 : 1.0)
            .brightness(configuration.isPressed ? -0.015 : 0)
            .animation(.spring(response: 0.24, dampingFraction: 0.68), value: configuration.isPressed)
    }
}

extension View {
    func clayCard(
        fill: Color? = nil,
        cornerRadius: CGFloat = 26,
        elevated: Bool = true
    ) -> some View {
        modifier(ClayCardModifier(fill: fill, cornerRadius: cornerRadius, elevated: elevated))
    }

    func clayInset(cornerRadius: CGFloat = 18) -> some View {
        modifier(ClayInsetModifier(cornerRadius: cornerRadius))
    }

    func clayPill(fill: Color? = nil, accentShadow: Color? = nil) -> some View {
        modifier(ClayPillModifier(fill: fill, accentShadow: accentShadow))
    }
}
