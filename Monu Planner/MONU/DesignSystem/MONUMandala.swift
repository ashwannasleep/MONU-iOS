import SwiftUI

/// One cell of a Mandalart grid.
struct MONUMandalaCell: Identifiable {
    let id: String
    let title: String
    var subtitle: String?
    /// nil hides the marker; true/false shows a filled or empty dot.
    var done: Bool?
}

/// 曼陀羅思考法: the 3×3 Mandalart sheet. One square, thin rules, nine equal
/// cells: the intention in the middle, up to eight supports around it,
/// filled in reading order.
struct MONUMandalaView: View {
    @Environment(\.monuTheme) private var theme
    let centerTitle: String
    var centerSubtitle: String?
    let cells: [MONUMandalaCell]
    var onCenterTap: () -> Void = {}
    var onCellTap: (MONUMandalaCell) -> Void = { _ in }
    var onCellEdit: ((MONUMandalaCell) -> Void)?
    var onEmptyTap: () -> Void = {}

    private var ring: [MONUMandalaCell?] {
        (0..<8).map { $0 < cells.count ? cells[$0] : nil }
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { row in
                if row > 0 { rule.frame(height: 1) }
                HStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { col in
                        if col > 0 { rule.frame(width: 1) }
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay { cell(at: row * 3 + col) }
                    }
                }
            }
        }
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.lineStrong, lineWidth: 1)
        }
    }

    private var rule: some View { theme.line }

    @ViewBuilder
    private func cell(at index: Int) -> some View {
        if index == 4 {
            centerCell
        } else if let item = ring[index > 4 ? index - 1 : index] {
            ringCell(item)
        } else {
            emptyCell
        }
    }

    private var centerCell: some View {
        Button(action: onCenterTap) {
            VStack(spacing: 4) {
                Text(centerTitle)
                    .font(theme.serif(16, weight: .semibold))
                    .foregroundStyle(theme.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                if let centerSubtitle {
                    Text(centerSubtitle)
                        .font(theme.sans(11))
                        .foregroundStyle(theme.inkSecondary)
                        .lineLimit(1)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.accentSoft)
        }
        .buttonStyle(MONUGridCellStyle())
    }

    private func ringCell(_ item: MONUMandalaCell) -> some View {
        Button { onCellTap(item) } label: {
            VStack(spacing: 6) {
                Text(item.title)
                    .font(theme.sans(13.5, weight: .medium))
                    .foregroundStyle(theme.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                if let subtitle = item.subtitle {
                    Text(subtitle)
                        .font(theme.sans(11))
                        .foregroundStyle(theme.inkTertiary)
                        .lineLimit(1)
                }
                if let done = item.done {
                    Circle()
                        .fill(done ? theme.accentText : .clear)
                        .overlay {
                            if !done { Circle().stroke(theme.lineStrong, lineWidth: 1) }
                        }
                        .frame(width: 9, height: 9)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(MONUGridCellStyle())
        .sensoryFeedback(.selection, trigger: item.done ?? false)
        .contextMenu {
            if let onCellEdit {
                Button { onCellEdit(item) } label: { Label("Edit", systemImage: "pencil") }
            }
        }
    }

    private var emptyCell: some View {
        Button(action: onEmptyTap) {
            MONUIcon(.plus, size: 14)
                .foregroundStyle(theme.inkTertiary.opacity(0.6))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(MONUGridCellStyle())
        .accessibilityLabel("Add")
    }
}

/// Press feedback that stays inside the cell: a faint shade instead of a
/// scale, so the grid lines never move.
private struct MONUGridCellStyle: ButtonStyle {
    @Environment(\.monuTheme) private var theme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .overlay {
                theme.ink.opacity(configuration.isPressed ? 0.05 : 0)
            }
    }
}

#Preview("MONU Mandala") {
    MONUMandalaView(
        centerTitle: "Run a half marathon",
        centerSubtitle: "By October",
        cells: [
            MONUMandalaCell(id: "1", title: "Run 3× a week", done: true),
            MONUMandalaCell(id: "2", title: "Stretch after runs", done: false),
            MONUMandalaCell(id: "3", title: "Sleep by 10:30", done: true),
        ]
    )
    .padding()
    .background(Color(hex: 0xF6F2E9))
    .environment(\.monuTheme, MONUTheme(isDark: false, accentName: .blue))
}
