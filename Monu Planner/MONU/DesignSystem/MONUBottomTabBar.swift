import SwiftUI

enum MONURedesignTab: String, CaseIterable, Identifiable {
    case today = "Today"
    case vision = "Vision"
    case bucket = "Bucket"
    case settings = "Settings"

    var id: String { rawValue }

    var icon: MONUIconName {
        switch self {
        case .today: .today
        case .vision: .vision
        case .bucket: .bucket
        case .settings: .settings
        }
    }
}

struct MONUBottomTabBar: View {
    @Environment(\.monuTheme) private var theme
    @Binding var selectedTab: MONURedesignTab
    var onCapture: () -> Void

    private let leadingTabs: [MONURedesignTab] = [.today, .vision]
    private let trailingTabs: [MONURedesignTab] = [.bucket, .settings]

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [.clear, theme.background.opacity(0.95)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 28)

            HStack {
                ForEach(leadingTabs) { tab in
                    tabButton(tab)
                }

                captureButton

                ForEach(trailingTabs) { tab in
                    tabButton(tab)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background {
                Capsule()
                    .fill(theme.tabBarBackground)
                    .background {
                        Capsule()
                            .fill(.thinMaterial)
                    }
            }
            .overlay {
                Capsule().stroke(theme.line, lineWidth: 1)
            }
            .shadow(color: theme.cardShadow, radius: 15, x: 0, y: 10)
            .padding(.horizontal, 18)
            .padding(.bottom, 26)
        }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: selectedTab)
    }

    private func tabButton(_ tab: MONURedesignTab) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            withAnimation(.easeOut(duration: 0.4)) {
                selectedTab = tab
            }
        } label: {
            VStack(spacing: 3) {
                MONUIcon(tab.icon, size: 23, stroke: isSelected ? 2 : 1.7)
                    .symbolEffect(.bounce, options: .speed(1.4), value: isSelected)
                Text(tab.rawValue)
                    .font(theme.sans(10.5, weight: isSelected ? .bold : .semibold))
                    .kerning(0.2)
            }
            .foregroundStyle(isSelected ? theme.accentText : theme.inkTertiary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private var captureButton: some View {
        Button(action: onCapture) {
            MONUIcon(.plus, size: 26, stroke: 2.2)
                .foregroundStyle(theme.accentInk)
                .frame(width: 52, height: 52)
                .background {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    theme.accentColor.opacity(0.95),
                                    theme.accentColor,
                                    theme.accentColor.opacity(0.85),
                                ],
                                center: UnitPoint(x: 0.5, y: 0.18),
                                startRadius: 0,
                                endRadius: 36
                            )
                        )
                        .overlay {
                            Circle()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(0.5),
                                            Color.white.opacity(0.12),
                                            Color.clear,
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 1.5
                                )
                                .padding(1)
                        }
                }
                .shadow(color: theme.accentColor.opacity(0.44), radius: 9, x: 0, y: 6)
                .offset(y: -2)
        }
        .buttonStyle(MONUPressButtonStyle(scale: 0.9))
        .accessibilityLabel("Quick capture")
    }
}

#Preview("MONU Bottom Tab Bar") {
    struct PreviewWrapper: View {
        @State private var tab: MONURedesignTab = .today
        var body: some View {
            ZStack(alignment: .bottom) {
                Color(hex: 0xF6F2E9).ignoresSafeArea()
                MONUBottomTabBar(selectedTab: $tab, onCapture: {})
            }
            .environment(\.monuTheme, MONUTheme(isDark: false, accentName: .blue))
        }
    }
    return PreviewWrapper()
}
