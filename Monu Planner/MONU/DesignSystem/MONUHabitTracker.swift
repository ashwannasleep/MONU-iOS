import SwiftUI

/// A paper-planner habit tracker: one row per habit, one column per day of
/// the current week. Every cell is the same size, so rows always line up.
/// Only today's column can be checked; the rest is the week so far.
struct MONUHabitTracker: View {
    @Environment(\.monuTheme) private var theme
    let habits: [MONUHabit]
    var onToggle: ((MONUHabit) -> Void)?
    var onEdit: ((MONUHabit) -> Void)?
    var onDelete: ((MONUHabit) -> Void)?
    var onAdd: (() -> Void)?

    private let cell: CGFloat = 30
    private let calendar = Calendar.current

    /// Weekday initials starting from the locale's first weekday — the same
    /// week `MONUHabit.weekDots` is built on.
    private var dayLabels: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return (0..<7).map { symbols[(first + $0) % 7] }
    }

    private var todayIndex: Int {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return 0 }
        let days = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: Date())).day ?? 0
        return min(max(days, 0), 6)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.bottom, 6)

            ForEach(habits) { habit in
                Rectangle().fill(theme.line).frame(height: 1)
                row(habit)
            }

            if let onAdd {
                Rectangle().fill(theme.line).frame(height: 1)
                Button(action: onAdd) {
                    HStack(spacing: 8) {
                        MONUIcon(.plus, size: 15)
                        Text(habits.isEmpty ? "Add a habit" : "Add")
                            .font(theme.sans(14.5, weight: .medium))
                        Spacer()
                    }
                    .foregroundStyle(theme.inkTertiary)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, onAdd == nil ? 6 : 0)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.line, lineWidth: 1)
        }
    }

    private var header: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            ForEach(0..<7, id: \.self) { i in
                Text(dayLabels[i])
                    .font(theme.sans(11.5, weight: i == todayIndex ? .bold : .medium))
                    .foregroundStyle(i == todayIndex ? theme.accentText : theme.inkTertiary)
                    .frame(width: cell)
            }
        }
    }

    private func row(_ habit: MONUHabit) -> some View {
        HStack(spacing: 0) {
            Text(habit.title)
                .font(theme.sans(15, weight: .medium))
                .foregroundStyle(theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 8)

            ForEach(0..<7, id: \.self) { i in
                dayCell(done: habit.weekDots.indices.contains(i) && habit.weekDots[i], index: i)
                    .frame(width: cell, height: cell)
            }
        }
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture {
            guard let onToggle else { return }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { onToggle(habit) }
        }
        .sensoryFeedback(.selection, trigger: habit.done)
        .contextMenu {
            if let onEdit {
                Button { onEdit(habit) } label: { Label("Edit habit", systemImage: "pencil") }
            }
            if let onDelete {
                Button(role: .destructive) { onDelete(habit) } label: { Label("Delete habit", systemImage: "trash") }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(habit.title)
        .accessibilityValue(habit.done ? "Done today" : "Not done today")
        .accessibilityAddTraits(onToggle == nil ? [] : .isButton)
    }

    /// Two states only: a filled dot for done, a thin ring for not yet.
    private func dayCell(done: Bool, index: Int) -> some View {
        Circle()
            .fill(done ? theme.accentText : .clear)
            .overlay {
                if !done {
                    Circle().stroke(index == todayIndex ? theme.accentText : theme.lineStrong,
                                    lineWidth: index == todayIndex ? 1.4 : 1)
                }
            }
            .frame(width: 16, height: 16)
    }
}
