import SwiftUI

/// MONU's visual signature: a slowly drifting pastel mesh behind every
/// screen, tinted by the accent color and the time of day — warmer in the
/// morning, blush at dusk. Calm, but unmistakably alive.
struct MONUBackdrop: View {
    @Environment(\.monuTheme) private var theme

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let drift = SIMD2<Float>(
                Float(0.5 + 0.24 * sin(t / 8)),
                Float(0.48 + 0.22 * cos(t / 11)
                )
            )
            let edge = Float(0.55 + 0.18 * cos(t / 13))

            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], drift, [1, edge],
                    [0, 1], [0.5, 1], [1, 1],
                ],
                colors: meshColors
            )
        }
        .ignoresSafeArea()
    }

    /// Corner tint that follows the sun.
    private var timeTint: Color {
        let hour = Calendar.current.component(.hour, from: Date())
        if theme.isDark { return theme.accentColor.opacity(0.12) }
        switch hour {
        case 5..<11: return MONUAccentName.yellow.soft      // sunrise
        case 11..<17: return theme.accentSoft               // daylight
        case 17..<22: return MONUAccentName.pink.soft       // dusk
        default: return MONUAccentName.purple.soft          // night
        }
    }

    private var meshColors: [Color] {
        if theme.isDark {
            return [
                theme.background, theme.backgroundSecondary, theme.background,
                theme.backgroundSecondary, theme.accentColor.opacity(0.10), timeTint,
                theme.background, theme.backgroundSecondary, theme.background,
            ]
        }
        return [
            theme.background, timeTint, theme.background,
            theme.accentSoft, theme.background, theme.accentSoft.opacity(0.7),
            theme.background, theme.backgroundSecondary, timeTint,
        ]
    }
}

#Preview("MONU Backdrop") {
    MONUBackdrop()
        .environment(\.monuTheme, MONUTheme(isDark: false, accentName: .blue))
}
