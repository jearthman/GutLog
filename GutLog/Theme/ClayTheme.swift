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

/// Optical parameters for a single matte pastel clay body:
/// flat matte base + dual native inner shadows (top-left light, bottom-right curvature)
/// + dual floating drop shadows (hue-tinted ambient float + tight contact lift).
struct ClayMaterial: Sendable {
    let fill: Color
    let innerLight: Color
    let innerShade: Color
    let ambientShadow: Color
    let contactShadow: Color
}

enum ClayElevation: Sendable {
    /// Hero voice capture cards & primary CTAs: pronounced 3D puffiness and float.
    case hero
    /// Journal entry cards, Settings cards, bottom Journal button.
    case card
    /// Filter chips, status pills, small tags & selector tiles.
    case pill

    var innerLightRadius: CGFloat {
        switch self {
        case .hero: 10
        case .card: 8
        case .pill: 5
        }
    }

    var innerLightOffset: CGSize {
        switch self {
        case .hero: CGSize(width: 4, height: 5)
        case .card: CGSize(width: 3, height: 4)
        case .pill: CGSize(width: 2, height: 2.5)
        }
    }

    var innerShadeRadius: CGFloat {
        switch self {
        case .hero: 12
        case .card: 9
        case .pill: 6
        }
    }

    var innerShadeOffset: CGSize {
        switch self {
        case .hero: CGSize(width: -5, height: -6)
        case .card: CGSize(width: -4, height: -5)
        case .pill: CGSize(width: -2.5, height: -3)
        }
    }

    var ambientRadius: CGFloat {
        switch self {
        case .hero: 18
        case .card: 13
        case .pill: 8
        }
    }

    var ambientY: CGFloat {
        switch self {
        case .hero: 12
        case .card: 8
        case .pill: 5
        }
    }

    var contactRadius: CGFloat {
        switch self {
        case .hero: 4
        case .card: 3
        case .pill: 2
        }
    }

    var contactY: CGFloat {
        switch self {
        case .hero: 3
        case .card: 2
        case .pill: 1.5
        }
    }
}

/// Pastel Claymorphism palette with warm cream/linen daytime tones
/// and rich, desaturated cocoa-plum nighttime tones (never pure `#000000`).
struct ClayPalette: Sendable {
    let scheme: ColorScheme

    var isDark: Bool { scheme == .dark }

    // Warm cream/oatmeal canvas (day) / deep velvety cocoa-plum canvas (night)
    var canvasTop: Color {
        isDark
            ? Color(red: 0.141, green: 0.125, blue: 0.157) // #242028
            : Color(red: 0.961, green: 0.937, blue: 0.894) // #F5EFE4
    }

    var canvasBottom: Color {
        isDark
            ? Color(red: 0.106, green: 0.094, blue: 0.122) // #1B181F
            : Color(red: 0.929, green: 0.894, blue: 0.835) // #EDE4D5
    }

    // Neutral cream clay (day) / muted velvet plum-charcoal clay (night)
    var surface: Color {
        isDark
            ? Color(red: 0.196, green: 0.176, blue: 0.220) // #322D38
            : Color(red: 0.992, green: 0.980, blue: 0.953) // #FDFAF3
    }

    var surfaceInset: Color {
        isDark
            ? Color(red: 0.145, green: 0.129, blue: 0.165) // #25212A
            : Color(red: 0.933, green: 0.902, blue: 0.851) // #EEE6D9
    }

    // Warm cocoa ink (day) / luminous cream ink (night) — high WCAG contrast
    var inkPrimary: Color {
        isDark
            ? Color(red: 0.965, green: 0.941, blue: 0.906) // #F6F0E7
            : Color(red: 0.231, green: 0.192, blue: 0.169) // #3B312B
    }

    var inkSecondary: Color {
        isDark
            ? Color(red: 0.722, green: 0.682, blue: 0.647) // #B8AEA5
            : Color(red: 0.478, green: 0.431, blue: 0.396) // #7A6E65
    }

    var inkTertiary: Color {
        isDark
            ? Color(red: 0.525, green: 0.490, blue: 0.467)
            : Color(red: 0.635, green: 0.588, blue: 0.549)
    }

    var journalBadgeFill: Color {
        isDark
            ? Color(red: 0.294, green: 0.259, blue: 0.239)
            : Color(red: 0.945, green: 0.894, blue: 0.792) // Warm butter-sand
    }

    var journalIconInk: Color {
        isDark
            ? Color(red: 0.937, green: 0.855, blue: 0.718)
            : Color(red: 0.557, green: 0.431, blue: 0.282)
    }

    var destructiveAccent: Color {
        isDark
            ? Color(red: 0.922, green: 0.494, blue: 0.494)
            : Color(red: 0.824, green: 0.365, blue: 0.365)
    }

    // MARK: - Semantic Clay Materials

    var neutralMaterial: ClayMaterial {
        if isDark {
            return ClayMaterial(
                fill: surface,
                innerLight: Color.white.opacity(0.14),
                innerShade: Color.black.opacity(0.52),
                ambientShadow: Color.black.opacity(0.42),
                contactShadow: Color.black.opacity(0.26)
            )
        } else {
            return ClayMaterial(
                fill: surface,
                innerLight: Color.white.opacity(0.95),
                innerShade: Color(red: 0.72, green: 0.64, blue: 0.55).opacity(0.32),
                ambientShadow: Color(red: 0.62, green: 0.54, blue: 0.45).opacity(0.22),
                contactShadow: Color(red: 0.58, green: 0.50, blue: 0.42).opacity(0.14)
            )
        }
    }

    var journalMaterial: ClayMaterial {
        if isDark {
            return ClayMaterial(
                fill: Color(red: 0.220, green: 0.196, blue: 0.188),
                innerLight: Color(red: 1.0, green: 0.95, blue: 0.88).opacity(0.13),
                innerShade: Color.black.opacity(0.54),
                ambientShadow: Color.black.opacity(0.44),
                contactShadow: Color.black.opacity(0.26)
            )
        } else {
            return ClayMaterial(
                fill: Color(red: 0.992, green: 0.969, blue: 0.918), // Butter-cream clay
                innerLight: Color.white.opacity(0.95),
                innerShade: Color(red: 0.78, green: 0.67, blue: 0.50).opacity(0.34),
                ambientShadow: Color(red: 0.69, green: 0.58, blue: 0.42).opacity(0.24),
                contactShadow: Color(red: 0.62, green: 0.52, blue: 0.38).opacity(0.14)
            )
        }
    }

    /// Rich pastel clay material for each voice-logging category card.
    func cardMaterial(for category: EntryCategory) -> ClayMaterial {
        switch (category, isDark) {
        case (.meal, false):
            return ClayMaterial(
                fill: Color(red: 0.992, green: 0.941, blue: 0.902), // Soft peach-cream
                innerLight: Color.white.opacity(0.96),
                innerShade: Color(red: 0.87, green: 0.60, blue: 0.45).opacity(0.34),
                ambientShadow: Color(red: 0.82, green: 0.52, blue: 0.38).opacity(0.24),
                contactShadow: Color(red: 0.76, green: 0.48, blue: 0.35).opacity(0.14)
            )
        case (.meal, true):
            return ClayMaterial(
                fill: Color(red: 0.247, green: 0.188, blue: 0.176), // Warm terracotta-cocoa
                innerLight: Color(red: 1.0, green: 0.86, blue: 0.78).opacity(0.16),
                innerShade: Color(red: 0.08, green: 0.04, blue: 0.03).opacity(0.62),
                ambientShadow: Color.black.opacity(0.46),
                contactShadow: Color.black.opacity(0.28)
            )
        case (.symptom, false):
            return ClayMaterial(
                fill: Color(red: 0.918, green: 0.969, blue: 0.941), // Soft mint-cream
                innerLight: Color.white.opacity(0.96),
                innerShade: Color(red: 0.45, green: 0.73, blue: 0.62).opacity(0.34),
                ambientShadow: Color(red: 0.36, green: 0.65, blue: 0.54).opacity(0.23),
                contactShadow: Color(red: 0.32, green: 0.58, blue: 0.48).opacity(0.14)
            )
        case (.symptom, true):
            return ClayMaterial(
                fill: Color(red: 0.165, green: 0.227, blue: 0.212), // Cozy eucalyptus clay
                innerLight: Color(red: 0.80, green: 1.0, blue: 0.92).opacity(0.16),
                innerShade: Color(red: 0.03, green: 0.08, blue: 0.07).opacity(0.62),
                ambientShadow: Color.black.opacity(0.46),
                contactShadow: Color.black.opacity(0.28)
            )
        case (.bowelMovement, false):
            return ClayMaterial(
                fill: Color(red: 0.945, green: 0.925, blue: 0.984), // Soft lavender-cream
                innerLight: Color.white.opacity(0.96),
                innerShade: Color(red: 0.60, green: 0.51, blue: 0.79).opacity(0.34),
                ambientShadow: Color(red: 0.52, green: 0.44, blue: 0.73).opacity(0.23),
                contactShadow: Color(red: 0.48, green: 0.40, blue: 0.68).opacity(0.14)
            )
        case (.bowelMovement, true):
            return ClayMaterial(
                fill: Color(red: 0.208, green: 0.184, blue: 0.259), // Twilight lavender clay
                innerLight: Color(red: 0.90, green: 0.85, blue: 1.0).opacity(0.16),
                innerShade: Color(red: 0.05, green: 0.03, blue: 0.09).opacity(0.62),
                ambientShadow: Color.black.opacity(0.46),
                contactShadow: Color.black.opacity(0.28)
            )
        }
    }

    /// Saturated matte pastel clay material for active pills, CTA buttons, and orbs.
    func accentMaterial(color: Color) -> ClayMaterial {
        ClayMaterial(
            fill: color,
            innerLight: Color.white.opacity(isDark ? 0.34 : 0.55),
            innerShade: Color.black.opacity(isDark ? 0.36 : 0.24),
            ambientShadow: color.opacity(isDark ? 0.36 : 0.38),
            contactShadow: Color.black.opacity(isDark ? 0.26 : 0.12)
        )
    }

    func badgeFill(for category: EntryCategory) -> Color {
        switch (category, isDark) {
        case (.meal, false):
            return Color(red: 0.976, green: 0.851, blue: 0.769)
        case (.meal, true):
            return Color(red: 0.345, green: 0.251, blue: 0.220)
        case (.symptom, false):
            return Color(red: 0.796, green: 0.918, blue: 0.859)
        case (.symptom, true):
            return Color(red: 0.220, green: 0.322, blue: 0.294)
        case (.bowelMovement, false):
            return Color(red: 0.863, green: 0.820, blue: 0.953)
        case (.bowelMovement, true):
            return Color(red: 0.286, green: 0.251, blue: 0.373)
        }
    }

    func accent(for category: EntryCategory) -> Color {
        switch (category, isDark) {
        case (.meal, false):
            return Color(red: 0.886, green: 0.525, blue: 0.373) // Warm peach clay
        case (.meal, true):
            return Color(red: 0.918, green: 0.612, blue: 0.482)
        case (.symptom, false):
            return Color(red: 0.373, green: 0.678, blue: 0.576) // Pastel sage clay
        case (.symptom, true):
            return Color(red: 0.506, green: 0.792, blue: 0.698)
        case (.bowelMovement, false):
            return Color(red: 0.580, green: 0.494, blue: 0.780) // Pastel lavender clay
        case (.bowelMovement, true):
            return Color(red: 0.710, green: 0.627, blue: 0.886)
        }
    }
}

// MARK: - Clay Surfaces & Primitives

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

/// Renders a true matte 3D clay shape using SwiftUI's native chained `.shadow(.inner(...))`
/// for inflated volume plus dual outer shadows for soft floating elevation.
struct ClayShapeSurface<S: InsettableShape>: View {
    let shape: S
    let material: ClayMaterial
    let elevation: ClayElevation

    var body: some View {
        shape
            .fill(
                material.fill
                    // Top-left inner light: mimics overhead illumination hitting the curved upper lip
                    .shadow(
                        .inner(
                            color: material.innerLight,
                            radius: elevation.innerLightRadius,
                            x: elevation.innerLightOffset.width,
                            y: elevation.innerLightOffset.height
                        )
                    )
                    // Bottom-right inner shade: creates rounded matte 3D volume
                    .shadow(
                        .inner(
                            color: material.innerShade,
                            radius: elevation.innerShadeRadius,
                            x: elevation.innerShadeOffset.width,
                            y: elevation.innerShadeOffset.height
                        )
                    )
            )
            // Ambient diffused outer float shadow
            .shadow(
                color: material.ambientShadow,
                radius: elevation.ambientRadius,
                x: 0,
                y: elevation.ambientY
            )
            // Tight grounding shadow
            .shadow(
                color: material.contactShadow,
                radius: elevation.contactRadius,
                x: 0,
                y: elevation.contactY
            )
    }
}

struct ClayCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let material: ClayMaterial?
    let cornerRadius: CGFloat
    let elevation: ClayElevation

    func body(content: Content) -> some View {
        let palette = ClayPalette(scheme: colorScheme)
        let resolved = material ?? palette.neutralMaterial
        content.background {
            ClayShapeSurface(
                shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous),
                material: resolved,
                elevation: elevation
            )
        }
    }
}

struct ClayPillModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let material: ClayMaterial?

    func body(content: Content) -> some View {
        let palette = ClayPalette(scheme: colorScheme)
        let resolved = material ?? palette.neutralMaterial
        content.background {
            ClayShapeSurface(
                shape: Capsule(),
                material: resolved,
                elevation: .pill
            )
        }
    }
}

/// Recessed matte clay well for text inputs, tag fields, and audio waveform troughs.
/// Inverted inner-shadow polarity: dark shadow along top-left rim, catch-light along bottom-right.
struct ClayInsetModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let palette = ClayPalette(scheme: colorScheme)
        let topRimShadow = palette.isDark
            ? Color.black.opacity(0.62)
            : Color(red: 0.64, green: 0.56, blue: 0.47).opacity(0.34)
        let bottomCatchLight = palette.isDark
            ? Color.white.opacity(0.10)
            : Color.white.opacity(0.88)

        content.background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    palette.surfaceInset
                        .shadow(.inner(color: topRimShadow, radius: 7, x: 3, y: 4))
                        .shadow(.inner(color: bottomCatchLight, radius: 6, x: -3, y: -4))
                )
        }
    }
}

/// Pillowy 3D clay squircle medallion for category icons.
struct ClayIconMedallion: View {
    @Environment(\.colorScheme) private var colorScheme
    let fill: Color
    let iconColor: Color
    let systemImage: String
    var size: CGFloat = 52
    var cornerRadius: CGFloat = 18

    var body: some View {
        let isDark = colorScheme == .dark
        let mat = ClayMaterial(
            fill: fill,
            innerLight: Color.white.opacity(isDark ? 0.18 : 0.78),
            innerShade: Color.black.opacity(isDark ? 0.44 : 0.14),
            ambientShadow: Color.black.opacity(isDark ? 0.25 : 0.08),
            contactShadow: Color.black.opacity(isDark ? 0.18 : 0.05)
        )

        ZStack {
            ClayShapeSurface(
                shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous),
                material: mat,
                elevation: .pill
            )
            .frame(width: size, height: size)

            Image(systemName: systemImage)
                .font(.system(size: size * 0.40, weight: .semibold))
                .foregroundStyle(iconColor)
        }
    }
}

/// Sculpted 3D matte clay orb for microphone buttons and voice capture hero medallion.
struct ClayOrb: View {
    @Environment(\.colorScheme) private var colorScheme
    let color: Color
    let systemImage: String
    var size: CGFloat = 48

    var body: some View {
        let palette = ClayPalette(scheme: colorScheme)
        let mat = palette.accentMaterial(color: color)

        ZStack {
            ClayShapeSurface(
                shape: Circle(),
                material: mat,
                elevation: size >= 70 ? .hero : .pill
            )
            .frame(width: size, height: size)

            Image(systemName: systemImage)
                .font(.system(size: size * 0.36, weight: .bold))
                .foregroundStyle(.white)
                .shadow(color: Color.black.opacity(0.16), radius: 2, x: 0, y: 1)
        }
    }
}

/// Tactile squishy clay press physics.
struct ClayPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.962 : 1.0)
            .offset(y: configuration.isPressed ? 2 : 0)
            .animation(.spring(response: 0.24, dampingFraction: 0.64), value: configuration.isPressed)
    }
}

extension View {
    func clayCard(
        material: ClayMaterial? = nil,
        cornerRadius: CGFloat = 28,
        elevation: ClayElevation = .card
    ) -> some View {
        modifier(ClayCardModifier(material: material, cornerRadius: cornerRadius, elevation: elevation))
    }

    func clayCard(
        accentColor: Color,
        scheme: ColorScheme,
        cornerRadius: CGFloat = 24,
        elevation: ClayElevation = .hero
    ) -> some View {
        let mat = ClayPalette(scheme: scheme).accentMaterial(color: accentColor)
        return modifier(ClayCardModifier(material: mat, cornerRadius: cornerRadius, elevation: elevation))
    }

    func clayPill(material: ClayMaterial? = nil) -> some View {
        modifier(ClayPillModifier(material: material))
    }

    func clayInset(cornerRadius: CGFloat = 20) -> some View {
        modifier(ClayInsetModifier(cornerRadius: cornerRadius))
    }
}

/// Wrapping flow layout so tags break neatly onto multiple rows inside cards
/// without overflowing or requiring horizontal scrolling.
struct FlowLayout: Layout {
    var horizontalSpacing: CGFloat = 6
    var verticalSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            usedWidth = max(usedWidth, currentX + size.width)
            currentX += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: min(maxWidth, usedWidth), height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height)
            )
            currentX += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
