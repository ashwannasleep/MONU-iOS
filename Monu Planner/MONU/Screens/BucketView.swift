import SwiftUI

struct BucketView: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    var onAdd: () -> Void = {}
    var onEdit: (MONUBucketItem) -> Void = { _ in }
    @State private var filter: BucketFilter = .all

    private enum BucketFilter: Hashable {
        case all
        case category(MONUBucketCategory)

        var title: String {
            switch self {
            case .all: "All"
            case .category(let cat): cat.rawValue
            }
        }
    }

    private var filters: [BucketFilter] {
        [.all] + MONUBucketCategory.allCases.map { .category($0) }
    }

    private var filteredItems: [MONUBucketItem] {
        switch filter {
        case .all: store.bucket
        case .category(let cat): store.bucket.filter { $0.category == cat }
        }
    }

    private var doneCount: Int {
        store.bucket.filter(\.done).count
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.bottom, 16)

                filterChips
                    .padding(.bottom, 18)

                VStack(spacing: 11) {
                    if store.bucket.isEmpty {
                        emptyState
                    }
                    ForEach(filteredItems) { item in
                        bucketRow(item)
                    }
                    addButton
                }
                .animation(.spring(response: 0.4, dampingFraction: 0.85), value: store.bucket.count)
            }
            .monuTopInset()
            .padding(.horizontal, 18)
            .padding(.bottom, MONULayout.bottomScrollInset)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            MONUEyebrow(text: "\(doneCount) of \(store.bucket.count) lived", accentTint: true)
                .foregroundStyle(theme.accentColor)
            Text("Bucket list")
                .font(theme.serif(30, weight: .medium))
                .foregroundStyle(theme.ink)
                .kerning(-0.3)
        }
        .padding(.top, 4)
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(filters, id: \.self) { chip in
                    filterChip(chip)
                }
            }
            .padding(.bottom, 2)
        }
    }

    private func filterChip(_ chip: BucketFilter) -> some View {
        let isSelected = filter == chip
        let tone: Color = {
            if case .category(let cat) = chip { return cat.tone }
            return theme.accentColor
        }()

        return Button {
            filter = chip
        } label: {
            Text(chip.title)
                .font(theme.sans(13.5, weight: .semibold))
                .foregroundStyle(isSelected ? .white : theme.inkSecondary)
                .padding(.horizontal, 15)
                .padding(.vertical, 8)
                .background(isSelected ? tone : theme.surface)
                .clipShape(Capsule())
                .overlay {
                    Capsule().stroke(isSelected ? tone : theme.line, lineWidth: 1)
                }
                .shadow(color: isSelected ? theme.cardShadow : .clear, radius: 5, x: 0, y: 2)
        }
        .buttonStyle(.monuPress)
        .sensoryFeedback(.selection, trigger: isSelected) { _, new in new }
    }

    private func bucketRow(_ item: MONUBucketItem) -> some View {
        MONUCard(padding: 14, onTap: { onEdit(item) }) {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(item.category.tone.opacity(theme.isDark ? 0.2 : 0.13))
                    .frame(width: 46, height: 46)
                    .overlay {
                        MONUIcon(item.category.icon, size: 22)
                            .foregroundStyle(item.category.tone)
                    }

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(theme.sans(16, weight: .semibold))
                        .foregroundStyle(item.done ? theme.inkTertiary : theme.ink)
                        .strikethrough(item.done)
                        .lineLimit(2)

                    HStack(spacing: 7) {
                        Text(item.category.rawValue.uppercased())
                            .font(theme.sans(11.5, weight: .bold))
                            .kerning(0.3)
                            .foregroundStyle(item.category.tone)

                        if let note = item.note {
                            Circle().fill(theme.inkTertiary).frame(width: 3, height: 3)
                            Text(note)
                                .font(theme.sans(12.5))
                                .foregroundStyle(theme.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                MONUCheckButton(done: item.done, color: item.category.tone) {
                    store.toggleBucket(item.id)
                }
            }
        }
        .opacity(item.done ? 0.7 : 1)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(theme.accentSoft)
                    .frame(width: 74, height: 74)
                MONUIcon(.mountain, size: 32)
                    .foregroundStyle(theme.accentText)
            }

            Text("Where do you want life to take you?")
                .font(theme.serif(20, weight: .medium))
                .foregroundStyle(theme.ink)
                .multilineTextAlignment(.center)

            Text("Northern lights, a marathon, grandma's village —\ncatch your somedays before they drift away.")
                .font(theme.sans(13.5))
                .foregroundStyle(theme.inkSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
        .padding(.bottom, 28)
    }

    private var addButton: some View {
        Button(action: onAdd) {
            HStack(spacing: 10) {
                MONUIcon(.plus, size: 18)
                Text("Add to bucket list")
                    .font(theme.sans(15, weight: .semibold))
            }
            .foregroundStyle(theme.inkSecondary)
            .frame(maxWidth: .infinity)
            .padding(15)
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.6, dash: [6, 4]))
                    .foregroundStyle(theme.lineStrong)
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview("Bucket Redesign") {
    struct PreviewWrapper: View {
        @StateObject private var store = MONUStore()
        var body: some View {
            BucketView(store: store)
                .background(store.theme.background)
                .environment(\.monuTheme, store.theme)
        }
    }
    return PreviewWrapper()
}
