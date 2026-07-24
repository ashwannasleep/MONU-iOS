import SwiftUI

/// The seven MONU pastels. Raw values match the legacy `ThemeColor` cases so a
/// user's saved accent (`UserDefaults` key "selectedThemeColor") carries over.
enum MONUAccentName: String, CaseIterable, Identifiable {
    case yellow = "pastelYellow"
    case orange = "pastelOrange"
    case pink = "pastelPink"
    case purple = "pastelPurple"
    case blue = "pastelBlue"
    case mint = "mint"
    case silver = "silver"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .yellow: "Yellow"
        case .orange: "Orange"
        case .pink: "Pink"
        case .purple: "Purple"
        case .blue: "Blue"
        case .mint: "Mint"
        case .silver: "Silver"
        }
    }

    /// The pastel fill — identical values to the legacy `ThemeColor.color`.
    var hex: Color {
        switch self {
        case .yellow: Color(hex: 0xE6D999)
        case .orange: Color(hex: 0xE6BF8C)
        case .pink: Color(hex: 0xE6BFCC)
        case .purple: Color(hex: 0xCCBFD9)
        case .blue: Color(hex: 0xBFCCE6)
        case .mint: Color(hex: 0xBFD9CC)
        case .silver: Color(hex: 0xCCCCCC)
        }
    }

    /// Readable darker sibling for thin strokes and text accents.
    var text: Color {
        switch self {
        case .yellow: Color(hex: 0x8F7E2A)
        case .orange: Color(hex: 0xA6752E)
        case .pink: Color(hex: 0xB4718B)
        case .purple: Color(hex: 0x8674A3)
        case .blue: Color(hex: 0x6B7FA8)
        case .mint: Color(hex: 0x5F8A72)
        case .silver: Color(hex: 0x7E7E7E)
        }
    }

    /// Light wash used for soft backgrounds.
    var soft: Color {
        switch self {
        case .yellow: Color(hex: 0xF5F1DC)
        case .orange: Color(hex: 0xF7EDDD)
        case .pink: Color(hex: 0xF8EAEF)
        case .purple: Color(hex: 0xEFEAF5)
        case .blue: Color(hex: 0xEAEEF6)
        case .mint: Color(hex: 0xEAF3EE)
        case .silver: Color(hex: 0xEFEFEF)
        }
    }

    /// Text color when drawn on top of the pastel fill.
    var ink: Color {
        switch self {
        case .yellow: Color(hex: 0x33300F)
        case .orange: Color(hex: 0x33260F)
        case .pink: Color(hex: 0x3C2028)
        case .purple: Color(hex: 0x2A2135)
        case .blue: Color(hex: 0x1F2837)
        case .mint: Color(hex: 0x1E2F26)
        case .silver: Color(hex: 0x262626)
        }
    }
}

enum MONULayout {
    static let topInset: CGFloat = 8
    /// Clearance for the floating tab bar at the bottom of every scroll view.
    static let bottomScrollInset: CGFloat = 130
}

extension View {
    func monuTopInset() -> some View {
        padding(.top, MONULayout.topInset)
    }
}

struct MONUTheme {
    let isDark: Bool
    let accentName: MONUAccentName

    private var accent: MONUAccentName { accentName }

    var background: Color {
        isDark ? Color(hex: 0x1A1712) : Color(hex: 0xF6F2E9)
    }

    var backgroundSecondary: Color {
        isDark ? Color(hex: 0x221E18) : Color(hex: 0xEFE9DC)
    }

    var surface: Color {
        isDark ? Color(hex: 0x26221B) : .white
    }

    var surfaceSecondary: Color {
        isDark ? Color(hex: 0x2F2A22) : Color(hex: 0xF4EFE4)
    }

    var ink: Color {
        isDark ? Color(hex: 0xF2ECDF) : Color(hex: 0x241F18)
    }

    var inkSecondary: Color {
        isDark ? Color(hex: 0xB6AC98) : Color(hex: 0x74695A)
    }

    var inkTertiary: Color {
        isDark ? Color(hex: 0x7E7565) : Color(hex: 0xA99E8E)
    }

    var line: Color {
        isDark ? Color.white.opacity(0.09) : Color(hex: 0x241F18).opacity(0.08)
    }

    var lineStrong: Color {
        isDark ? Color.white.opacity(0.16) : Color(hex: 0x241F18).opacity(0.15)
    }

    var accentColor: Color { accent.hex }

    var accentText: Color {
        isDark ? accent.hex : accent.text
    }

    var accentSoft: Color {
        isDark ? Color.white.opacity(0.07) : accent.soft
    }

    var accentInk: Color { accent.ink }

    var sage: Color {
        isDark ? Color(hex: 0x86A06F) : Color(hex: 0x6E885A)
    }

    var cardShadow: Color {
        Color(red: 74 / 255, green: 60 / 255, blue: 40 / 255).opacity(isDark ? 0.35 : 0.07)
    }

    var tabBarBackground: Color {
        isDark ? Color(hex: 0x28241C).opacity(0.82) : Color(hex: 0xFCF8F1).opacity(0.86)
    }

    func serif(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    func sans(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

private struct MONUThemeKey: EnvironmentKey {
    static let defaultValue = MONUTheme(isDark: false, accentName: .blue)
}

extension EnvironmentValues {
    var monuTheme: MONUTheme {
        get { self[MONUThemeKey.self] }
        set { self[MONUThemeKey.self] = newValue }
    }
}

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

struct MONUEyebrow: View {
    @Environment(\.monuTheme) private var theme
    let text: String
    var accentTint: Bool = false

    var body: some View {
        Text(text.uppercased())
            .font(theme.sans(11.5, weight: .bold))
            .kerning(1.4)
            .foregroundStyle(accentTint ? theme.accentText : theme.inkTertiary)
    }
}

struct MONURowHead: View {
    @Environment(\.monuTheme) private var theme
    let title: String
    var hint: String?
    var hintIcon: MONUIconName?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(theme.serif(19, weight: .semibold))
                .foregroundStyle(theme.ink)

            Spacer()

            if let hint {
                HStack(spacing: 4) {
                    if let hintIcon {
                        MONUIcon(hintIcon, size: 13)
                    }
                    Text(hint)
                        .font(theme.sans(12.5, weight: .semibold))
                }
                .foregroundStyle(theme.inkTertiary)
            }
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 9)
        .padding(.top, 2)
    }
}

struct MONUIconChip: View {
    @Environment(\.monuTheme) private var theme
    let icon: MONUIconName
    var tone: Color?
    var size: CGFloat = 38
    var iconSize: CGFloat = 19

    var body: some View {
        let color = tone ?? theme.accentColor
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(theme.isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.035))
            .frame(width: size, height: size)
            .overlay {
                MONUIcon(icon, size: iconSize)
                    .foregroundStyle(color)
            }
    }
}

enum MONUIconName: String {
    case today, vision, bucket, settings
    case plus, check, chevR, chevD, sun, moon, flame, timer, spark, bell, link
    case pencil, mountain, heart, seed, compass, bag, leaf, clock, calLink, play, note
    case bulb, x, repeatIcon, arrowR, trash, person, doorOut
    case grid, listIcon, chevL
}

struct MONUIcon: View {
    let name: MONUIconName
    var size: CGFloat
    var stroke: CGFloat

    init(_ name: MONUIconName, size: CGFloat = 22, stroke: CGFloat = 1.7) {
        self.name = name
        self.size = size
        self.stroke = stroke
    }

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.78, weight: iconWeight))
            .frame(width: size, height: size)
    }

    private var iconWeight: Font.Weight {
        switch name {
        case .plus, .check, .flame: .semibold
        default: .regular
        }
    }

    private var systemName: String {
        switch name {
        case .today: "calendar"
        case .vision: "scope"
        case .bucket: "basket"
        case .settings: "gearshape"
        case .plus: "plus"
        case .check: "checkmark"
        case .chevR: "chevron.right"
        case .chevD: "chevron.down"
        case .sun: "sun.max"
        case .moon: "moon"
        case .flame: "flame.fill"
        case .timer: "timer"
        case .spark: "sparkles"
        case .bell: "bell"
        case .link: "link"
        case .pencil: "pencil"
        case .mountain: "mountain.2"
        case .heart: "heart"
        case .seed: "leaf"
        case .compass: "safari"
        case .bag: "bag"
        case .leaf: "leaf"
        case .clock: "clock"
        case .calLink: "calendar.badge.plus"
        case .play: "play.fill"
        case .note: "note.text"
        case .bulb: "lightbulb"
        case .x: "xmark"
        case .repeatIcon: "arrow.counterclockwise"
        case .arrowR: "arrow.right"
        case .trash: "trash"
        case .person: "person"
        case .doorOut: "rectangle.portrait.and.arrow.right"
        case .grid: "square.grid.3x3"
        case .listIcon: "list.bullet"
        case .chevL: "chevron.left"
        }
    }
}

#Preview("MONU Theme Tokens") {
    let theme = MONUTheme(isDark: false, accentName: .blue)
    VStack(alignment: .leading, spacing: 12) {
        MONUEyebrow(text: "Today's intention", accentTint: true)
        Text("Move with calm")
            .font(theme.serif(19, weight: .medium))
            .foregroundStyle(theme.ink)
    }
    .padding()
    .background(theme.background)
    .environment(\.monuTheme, theme)
}
