import SwiftUI

/// One cell of a Mandalart grid.
struct MONUMandalaCell: Identifiable {
    let id: String
    let title: String
    var subtitle: String?
    var progress: Double = 0
    var done: Bool = false
}

/// 曼陀羅思考法 — the 3×3 Mandalart grid (Ohtani-style): one intention in
/// the center, up to eight supports around it. Tap a filled cell to drill
/// in or toggle; tap an empty cell to add.
struct MONUMandalaView: View {
    @Environment(\.monuTheme) private var theme
    let centerTitle: String
    var centerSubtitle: String?
    let cells: [MONUMandalaCell]
    var onCenterTap: () -> Void = {}
    var onCellTap: (MONUMandalaCell) -> Void = { _ in }
    var onEmptyTap: () -> Void = {}

    /// Mandalart order fills the ring clockwise from top-left; index 4 is
    /// the center.
    private var ringSlots: [MONUMandalaCell?] {
        var slots: [MONUMandalaCell?] = Array(repeating: nil, count: 8)
        for (i, cell) in cells.prefix(8).enumerated() { slots[i] = cell }
        return slots
    }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: 3), spacing: 7) {
            ForEach(0..<9, id: \.self) { index in
                if index == 4 {
                    centerCell
                } else {
                    let ringIndex = index > 4 ? index - 1 : index
                    if let cell = ringSlots[ringIndex] {
                        satelliteCell(cell)
                    } else {
                        emptyCell
                    }
                }
            }
        }
    }

    /// Fixed, roomy cell height so long titles stay readable instead of
    /// being crushed into tiny squares.
    private let cellHeight: CGFloat = 108

    private var centerCell: some View {
        Button(action: onCenterTap) {
            VStack(spacing: 4) {
                Text(centerTitle)
                    .font(theme.serif(15, weight: .semibold))
                    .foregroundStyle(theme.accentInk)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)

                if let centerSubtitle {
                    Text(centerSubtitle)
                        .font(theme.sans(10, weight: .semibold))
                        .foregroundStyle(theme.accentInk.opacity(0.75))
                        .lineLimit(1)
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity)
            .frame(height: cellHeight)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(theme.accentColor)
                    .shadow(color: theme.accentColor.opacity(0.45), radius: 10, x: 0, y: 5)
            }
        }
        .buttonStyle(.monuPress)
    }

    private func satelliteCell(_ cell: MONUMandalaCell) -> some View {
        Button {
            onCellTap(cell)
        } label: {
            VStack(spacing: 5) {
                Text(cell.title)
                    .font(theme.sans(13, weight: .semibold))
                    .foregroundStyle(cell.done ? theme.inkTertiary : theme.ink)
                    .strikethrough(cell.done)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)

                if let subtitle = cell.subtitle {
                    Text(subtitle)
                        .font(theme.sans(10, weight: .bold))
                        .foregroundStyle(theme.accentText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(9)
            .frame(maxWidth: .infinity)
            .frame(height: cellHeight)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(cell.done || cell.progress >= 1 ? theme.accentSoft : theme.surface)
            }
            .overlay(alignment: .bottom) {
                if cell.progress > 0, cell.progress < 1 {
                    GeometryReader { geo in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(theme.accentColor)
                            .frame(width: geo.size.width * 0.6 * cell.progress, height: 3)
                            .offset(x: geo.size.width * 0.2, y: geo.size.height - 8)
                    }
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(cell.done ? theme.accentColor.opacity(0.4) : theme.line, lineWidth: 1)
            }
            .shadow(color: theme.cardShadow, radius: 4, x: 0, y: 2)
        }
        .buttonStyle(.monuPress)
    }

    private var emptyCell: some View {
        Button(action: onEmptyTap) {
            MONUIcon(.plus, size: 18)
                .foregroundStyle(theme.inkTertiary)
                .frame(maxWidth: .infinity)
                .frame(height: cellHeight)
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.4, dash: [4, 4]))
                        .foregroundStyle(theme.lineStrong)
                }
        }
        .buttonStyle(.monuPress)
    }
}

#Preview("MONU Mandala") {
    MONUMandalaView(
        centerTitle: "Run a half marathon",
        centerSubtitle: "By October",
        cells: [
            MONUMandalaCell(id: "1", title: "Run 3× a week", subtitle: "🔥 9", done: true),
            MONUMandalaCell(id: "2", title: "Stretch after runs", subtitle: "🔥 7"),
            MONUMandalaCell(id: "3", title: "Sleep by 10:30", subtitle: "🔥 4", done: true),
        ]
    )
    .padding()
    .background(Color(hex: 0xF6F2E9))
    .environment(\.monuTheme, MONUTheme(isDark: false, accentName: .blue))
}
