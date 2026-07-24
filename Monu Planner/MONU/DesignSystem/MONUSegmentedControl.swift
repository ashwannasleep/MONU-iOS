import SwiftUI

enum MONUTodayScope: String, CaseIterable, Identifiable {
    case day = "Day"
    case week = "Week"
    case month = "Month"

    var id: String { rawValue }
}

struct MONUSegmentedControl: View {
    @Environment(\.monuTheme) private var theme
    @Binding var selection: MONUTodayScope
    @Namespace private var thumb

    var body: some View {
        HStack(spacing: 4) {
            ForEach(MONUTodayScope.allCases) { scope in
                let isSelected = selection == scope
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                        selection = scope
                    }
                } label: {
                    Text(scope.rawValue)
                        .font(theme.sans(14, weight: isSelected ? .bold : .semibold))
                        .foregroundStyle(isSelected ? theme.accentInk : theme.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(theme.accentColor)
                                    .shadow(color: theme.cardShadow, radius: 5, x: 0, y: 2)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(theme.isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.04))
        )
        .overlay {
            Capsule().stroke(theme.line, lineWidth: 1)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

#Preview("MONU Segmented Control") {
    struct PreviewWrapper: View {
        @State private var scope: MONUTodayScope = .day
        var body: some View {
            MONUSegmentedControl(selection: $scope)
                .padding()
                .background(Color(hex: 0xF6F2E9))
                .environment(\.monuTheme, MONUTheme(isDark: false, accentName: .blue))
        }
    }
    return PreviewWrapper()
}
