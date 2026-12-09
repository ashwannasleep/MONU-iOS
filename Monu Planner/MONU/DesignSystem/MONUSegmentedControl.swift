import SwiftUI

enum MONUTodayScope: String, CaseIterable, Identifiable {
    case day = "Day"
    case week = "Week"
    case month = "Month"

    var id: String { rawValue }
}

/// Day / Week / Month as plain words on a ruled line, the current one
/// underlined, like the index tabs of a planner.
struct MONUSegmentedControl: View {
    @Environment(\.monuTheme) private var theme
    @Binding var selection: MONUTodayScope
    @Namespace private var underline

    var body: some View {
        HStack(spacing: 24) {
            ForEach(MONUTodayScope.allCases) { scope in
                let isSelected = selection == scope
                Button {
                    withAnimation(.easeOut(duration: 0.22)) {
                        selection = scope
                    }
                } label: {
                    Text(scope.rawValue)
                        .font(theme.sans(16, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? theme.ink : theme.inkTertiary)
                        .padding(.vertical, 10)
                        .overlay(alignment: .bottom) {
                            if isSelected {
                                Rectangle()
                                    .fill(theme.ink)
                                    .frame(height: 1.5)
                                    .matchedGeometryEffect(id: "underline", in: underline)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
        .background(alignment: .bottom) {
            theme.line.frame(height: 1)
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
