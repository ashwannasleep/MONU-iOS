import SwiftUI

struct TodayView: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    @Binding var scope: MONUTodayScope
    var onAddTask: () -> Void = {}
    var onAddHabit: () -> Void = {}
    var onStartPomodoro: (MONUTask) -> Void = { _ in }
    var onStartFocus: () -> Void = {}
    var onSelectDay: (Date) -> Void = { _ in }
    var onEditHabit: (MONUHabit) -> Void = { _ in }
    var onRhythm: (MONURhythmPrompt) -> Void = { _ in }
    var onEditMonthGoals: () -> Void = {}

    /// Today shows the three most important open tasks; the rest wait
    /// behind "Show all" so the day stays about today.
    @State private var showAllTasks = false
    private let focusTaskLimit = 3

    /// Resolves a day number in the displayed month to a concrete Date.
    private func dateInCurrentMonth(day: Int) -> Date? {
        var comps = Calendar.current.dateComponents([.year, .month], from: store.displayedMonth)
        comps.day = day
        return Calendar.current.date(from: comps)
    }

    private func dateInCurrentWeek(dayOfMonth: Int) -> Date? {
        guard let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start else { return nil }
        return (0..<7)
            .compactMap { Calendar.current.date(byAdding: .day, value: $0, to: weekStart) }
            .first { Calendar.current.component(.day, from: $0) == dayOfMonth }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.bottom, 16)

                MONUSegmentedControl(selection: $scope)
                    .padding(.bottom, 18)

                Group {
                    switch scope {
                    case .day: dayView
                    case .week: weekView
                    case .month: monthView
                    }
                }
                .id(scope)
                .transition(.opacity)
                .animation(.easeOut(duration: 0.4), value: scope)
            }
            .monuTopInset()
            .padding(.horizontal, 18)
            .padding(.bottom, MONULayout.bottomScrollInset)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            MONUEyebrow(text: store.dateLabel, accentTint: true)
            if store.name.isEmpty {
                Text(store.greeting)
            } else {
                Text("\(store.greeting), ") + Text(store.name).italic()
            }
        }
        .font(theme.serif(30, weight: .medium))
        .foregroundStyle(theme.ink)
        .kerning(-0.3)
        .padding(.top, 4)
    }

    private var dayView: some View {
        let doneTasks = store.tasks.filter(\.done).count
        let totalTasks = store.tasks.count
        let taskProgress = totalTasks > 0 ? Double(doneTasks) / Double(totalTasks) : 0
        let habitsDone = store.habits.filter(\.done).count

        return VStack(spacing: 16) {
            if let prompt = store.rhythmPrompt {
                MONURhythmPromptCard(store: store, prompt: prompt) { onRhythm(prompt) }
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            heroCard {
                VStack(spacing: 0) {
                    HStack(spacing: 16) {
                        MONUProgressRing(
                            value: taskProgress,
                            size: 72,
                            stroke: 7,
                            color: theme.accentText,
                            track: theme.isDark ? Color.white.opacity(0.1) : Color.black.opacity(0.07),
                            glow: false
                        ) {
                            if totalTasks == 0 {
                                Text("–")
                                    .font(theme.serif(22, weight: .semibold))
                                    .foregroundStyle(theme.inkTertiary)
                            } else {
                                Text("\(Int(taskProgress * 100))")
                                    .font(theme.serif(22, weight: .semibold))
                                    .foregroundStyle(theme.ink)
                                    .contentTransition(.numericText())
                                    .animation(.spring(response: 0.5, dampingFraction: 0.8), value: taskProgress)
                            }
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            MONUEyebrow(text: store.todayIntention.label)
                            Text(store.todayIntention.text)
                                .font(theme.serif(19, weight: .medium))
                                .foregroundStyle(theme.ink)
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Rectangle()
                        .fill(theme.line)
                        .frame(height: 1)
                        .padding(.top, 14)

                    HStack(spacing: 18) {
                        statBlock(value: "\(doneTasks)/\(totalTasks)", label: "Tasks")
                        statBlock(value: "\(habitsDone)/\(store.habits.count)", label: "Habits")
                        statBlock(value: "\(store.streak)", label: "Day streak", icon: .flame)
                    }
                    .padding(.top, 14)
                }
            }

            tasksSection(doneTasks: doneTasks)
            habitsSection(habitsDone: habitsDone)
            MONUMonthGoalsCard(store: store, onEdit: onEditMonthGoals)
            scheduleSection

            if store.pomoOn {
                Button(action: onStartFocus) {
                    HStack(spacing: 9) {
                        MONUIcon(.timer, size: 17)
                        Text("Focus timer · \(store.focusTotal / 60) min")
                            .font(theme.sans(14.5, weight: .bold))
                    }
                    .foregroundStyle(theme.accentText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(theme.accentSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(theme.accentColor.opacity(0.35), lineWidth: 1)
                    }
                }
                .buttonStyle(.monuPress)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: store.tasks.count)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: store.habits.count)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: store.rhythm)
    }

    /// Open tasks first (most important on top), finished ones after.
    private var focusOrderedTasks: [MONUTask] {
        let rank: (MONUTaskPriority) -> Int = { $0 == .high ? 0 : $0 == .med ? 1 : 2 }
        let open = store.tasks.filter { !$0.done }
        let ordered = open.enumerated().sorted {
            (rank($0.element.priority), $0.offset) < (rank($1.element.priority), $1.offset)
        }.map(\.element)
        return ordered + store.tasks.filter(\.done)
    }

    /// The day's summary card: same paper card as the rest, set apart
    /// only by its position at the top.
    private func heroCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.lineStrong, lineWidth: 1)
        }
    }

    private func statBlock(value: String, label: String, icon: MONUIconName? = nil) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
                if let icon {
                    MONUIcon(icon, size: 15)
                        .foregroundStyle(theme.accentText)
                }
                Text(value)
                    .font(theme.serif(22, weight: .semibold))
                    .foregroundStyle(theme.ink)
                    .contentTransition(.numericText())
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: value)
            }
            Text(label)
                .font(theme.sans(12))
                .foregroundStyle(theme.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            MONURowHead(
                title: "Schedule",
                hint: store.calLinked ? "Synced" : "Not linked",
                hintIcon: store.calLinked ? .link : nil
            )

            if store.calLinked, store.events.isEmpty {
                MONUCard {
                    Text("No events today.")
                        .font(theme.sans(14))
                        .foregroundStyle(theme.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else if store.calLinked {
                MONUCard(padding: 6) {
                    ForEach(Array(store.events.enumerated()), id: \.element.id) { index, event in
                        HStack(spacing: 12) {
                            Text(event.time)
                                .font(theme.sans(12.5, weight: .semibold))
                                .foregroundStyle(theme.inkSecondary)
                                .frame(width: 64, alignment: .leading)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)

                            RoundedRectangle(cornerRadius: 3)
                                .fill(event.color)
                                .frame(width: 3, height: 30)

                            Text(event.title)
                                .font(theme.sans(15, weight: .medium))
                                .foregroundStyle(theme.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Text(event.source)
                                .font(theme.sans(11))
                                .foregroundStyle(theme.inkTertiary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 10)

                        if index < store.events.count - 1 {
                            Divider().overlay(theme.line)
                        }
                    }
                }
            } else {
                MONUCard(onTap: { store.toggleApple() }) {
                    HStack(spacing: 12) {
                        MONUIconChip(icon: .calLink)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Link your calendar")
                                .font(theme.sans(15, weight: .semibold))
                                .foregroundStyle(theme.ink)
                            Text("Show Apple or Google Calendar events")
                                .font(theme.sans(13))
                                .foregroundStyle(theme.inkSecondary)
                        }
                        Spacer()
                        MONUIcon(.chevR, size: 18)
                            .foregroundStyle(theme.inkTertiary)
                    }
                }
            }
        }
    }

    private func habitsSection(habitsDone: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            MONURowHead(title: "Habits", hint: store.habits.isEmpty ? nil : "\(habitsDone) of \(store.habits.count) today")
            MONUHabitTracker(
                habits: store.habits,
                onToggle: { store.toggleHabit($0.id) },
                onEdit: onEditHabit,
                onDelete: { store.deleteHabit($0.id) },
                onAdd: onAddHabit
            )
        }
    }

    private func tasksSection(doneTasks: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            MONURowHead(title: "Tasks", hint: "\(store.tasks.count - doneTasks) left")

            let ordered = focusOrderedTasks
            let visible = showAllTasks ? ordered : Array(ordered.prefix(focusTaskLimit))
            MONUCard(padding: 8) {
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, task in
                    taskRow(task)

                    if index < visible.count - 1 {
                        Rectangle()
                            .fill(theme.line)
                            .frame(height: 1)
                            .padding(.leading, 39)
                    }
                }

                Button(action: onAddTask) {
                    HStack(spacing: 11) {
                        Circle()
                            .strokeBorder(style: StrokeStyle(lineWidth: 1.6, dash: [4, 3]))
                            .foregroundStyle(theme.lineStrong)
                            .frame(width: 26, height: 26)
                            .overlay { MONUIcon(.plus, size: 15) }

                        Text("Add a task")
                            .font(theme.sans(15, weight: .medium))
                            .foregroundStyle(theme.inkTertiary)
                        Spacer()
                        if ordered.count > focusTaskLimit {
                            Button {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { showAllTasks.toggle() }
                            } label: {
                                Text(showAllTasks ? "Show less" : "Show all \(ordered.count)")
                                    .font(theme.sans(13, weight: .semibold))
                                    .foregroundStyle(theme.accentText)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 12)
                    .padding(.bottom, 6)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func taskRow(_ task: MONUTask) -> some View {
        HStack(spacing: 13) {
            MONUCheckButton(done: task.done) {
                store.toggleTask(task.id)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(task.title)
                    .font(theme.sans(16, weight: .medium))
                    .kerning(-0.1)
                    .foregroundStyle(task.done ? theme.inkTertiary : theme.ink)
                    .strikethrough(task.done)
                    .lineLimit(1)
                    .animation(.easeOut(duration: 0.3), value: task.done)

                if let time = task.time {
                    Text(time)
                        .font(theme.sans(13))
                        .foregroundStyle(theme.inkTertiary)
                        .padding(.top, 1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if task.pomo && store.pomoOn {
                Button {
                    onStartPomodoro(task)
                } label: {
                    MONUIcon(.play, size: 15)
                        .foregroundStyle(theme.accentText)
                        .frame(width: 30, height: 30)
                        .background(theme.isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.03))
                        .clipShape(Circle())
                        .overlay { Circle().stroke(theme.line, lineWidth: 1) }
                }
                .buttonStyle(.plain)
            }

            Circle()
                .fill(priorityColor(for: task.priority))
                .frame(width: 7, height: 7)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 11)
    }

    private var weekView: some View {
        VStack(spacing: 16) {
            MONUCard(padding: 16) {
                MONUEyebrow(text: "Tasks this week")
                    .padding(.bottom, 14)

                HStack {
                    ForEach(store.week) { day in
                        Button {
                            if let date = dateInCurrentWeek(dayOfMonth: day.date) {
                                onSelectDay(date)
                            }
                        } label: {
                            VStack(spacing: 7) {
                                Text(day.weekday)
                                    .font(theme.sans(12, weight: .semibold))
                                    .foregroundStyle(day.isToday ? theme.accentText : theme.inkTertiary)

                                MONUProgressRing(
                                    value: day.progress,
                                    size: 34,
                                    stroke: 3.5,
                                    color: day.isToday ? theme.accentText : theme.sage,
                                    track: theme.isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.06)
                                ) {
                                    Text("\(day.date)")
                                        .font(theme.sans(11, weight: .bold))
                                        .foregroundStyle(theme.inkSecondary)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.monuPress)
                    }
                }
            }

            if !store.habits.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    MONURowHead(title: "Habits", hint: "this week")
                    MONUHabitTracker(habits: store.habits)
                }
            }

            if !store.weekSchedule.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                MONURowHead(title: "Schedule", hint: "this week")
                MONUCard(padding: 6) {
                    ForEach(Array(store.weekSchedule.enumerated()), id: \.element.id) { index, day in
                        if index > 0 {
                            Divider().overlay(theme.line)
                        }
                        HStack(alignment: .top, spacing: 12) {
                            Text(day.label)
                                .font(theme.sans(12.5, weight: .bold))
                                .foregroundStyle(theme.inkSecondary)
                                .frame(width: 52, alignment: .leading)
                                .padding(.top, 1)

                            VStack(alignment: .leading, spacing: 7) {
                                ForEach(day.events) { event in
                                    HStack(spacing: 8) {
                                        RoundedRectangle(cornerRadius: 2)
                                            .fill(event.color)
                                            .frame(width: 3, height: 15)
                                        Text(event.title)
                                            .font(theme.sans(14, weight: .medium))
                                            .foregroundStyle(theme.ink)
                                            .lineLimit(1)
                                        Spacer(minLength: 4)
                                        Text(event.time)
                                            .font(theme.sans(11.5))
                                            .foregroundStyle(theme.inkTertiary)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                    }
                }
            }
            }

            if !store.weekPriorities.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                MONURowHead(title: "Priorities", hint: "\(store.weekPriorities.count)")
                MONUCard(padding: 8) {
                    ForEach(Array(store.weekPriorities.enumerated()), id: \.offset) { index, priority in
                        if index > 0 {
                            Divider().overlay(theme.line)
                        }
                        HStack(spacing: 12) {
                            Text("\(index + 1)")
                                .font(theme.serif(18, weight: .semibold))
                                .foregroundStyle(theme.accentText)
                                .frame(width: 18)

                            Text(priority)
                                .font(theme.sans(15.5, weight: .medium))
                                .foregroundStyle(theme.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 11)
                    }
                }
            }
            }

            let weekTasks = store.weekTasks
            if !weekTasks.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                let done = weekTasks.filter(\.done).count
                MONURowHead(title: "This week's to-dos", hint: "\(done)/\(weekTasks.count) done")

                MONUCard(padding: 8) {
                    ForEach(Array(weekTasks.enumerated()), id: \.element.id) { index, task in
                        if index > 0 {
                            Rectangle()
                                .fill(theme.line)
                                .frame(height: 1)
                                .padding(.leading, 56)
                        }
                        HStack(spacing: 12) {
                            Text(task.dayLabel)
                                .font(theme.sans(12, weight: .bold))
                                .foregroundStyle(theme.inkSecondary)
                                .frame(width: 40, alignment: .leading)

                            MONUCheckButton(done: task.done, size: 22) {
                                store.toggleTask(task.id)
                            }

                            Text(task.title)
                                .font(theme.sans(14.5, weight: .medium))
                                .foregroundStyle(task.done ? theme.inkTertiary : theme.ink)
                                .strikethrough(task.done)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Circle()
                                .fill(task.priority == .low ? theme.line : task.priority.color)
                                .frame(width: 7, height: 7)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 9)
                    }
                }
            }
            }
        }
    }

    private var monthView: some View {
        VStack(spacing: 16) {
            VStack(spacing: 12) {
                monthHeader
                monthGrid
            }

            let monthTasks = store.monthTasks
            if !monthTasks.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                let done = monthTasks.filter(\.done).count
                MONURowHead(title: "This month's to-dos", hint: "\(done)/\(monthTasks.count) done")

                MONUCard(padding: 8) {
                    ForEach(Array(monthTasks.enumerated()), id: \.element.id) { index, task in
                        if index > 0 {
                            Rectangle()
                                .fill(theme.line)
                                .frame(height: 1)
                                .padding(.leading, 60)
                        }
                        HStack(spacing: 12) {
                            Text(task.dayLabel)
                                .font(theme.sans(12, weight: .bold))
                                .foregroundStyle(theme.inkSecondary)
                                .frame(width: 48, alignment: .leading)

                            MONUCheckButton(done: task.done, size: 22) {
                                store.toggleTask(task.id)
                            }

                            Text(task.title)
                                .font(theme.sans(14.5, weight: .medium))
                                .foregroundStyle(task.done ? theme.inkTertiary : theme.ink)
                                .strikethrough(task.done)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Circle()
                                .fill(task.priority == .low ? theme.line : task.priority.color)
                                .frame(width: 7, height: 7)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 9)
                    }
                }
            }
            }
        }
    }

    private func priorityColor(for priority: MONUTaskPriority) -> Color {
        switch priority {
        case .low: theme.line
        case .high, .med: priority.color
        }
    }

    private var monthHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(store.monthName)
                .font(theme.serif(26, weight: .semibold))
                .foregroundStyle(theme.ink)
            Text(String(store.monthYear))
                .font(theme.sans(14))
                .foregroundStyle(theme.inkTertiary)

            Spacer()

            if !store.isShowingCurrentMonth {
                Button("Today") {
                    withAnimation(.easeOut(duration: 0.2)) { store.showCurrentMonth() }
                }
                .font(theme.sans(14, weight: .medium))
                .foregroundStyle(theme.accentText)
                .padding(.trailing, 6)
            }

            monthArrow(.chevL, label: "Previous month") { store.changeMonth(by: -1) }
            monthArrow(.chevR, label: "Next month") { store.changeMonth(by: 1) }
        }
        .padding(.horizontal, 4)
        .sensoryFeedback(.selection, trigger: store.monthYear * 100 + Calendar.current.component(.month, from: store.displayedMonth))
    }

    private func monthArrow(_ icon: MONUIconName, label: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.2)) { action() }
        } label: {
            MONUIcon(icon, size: 17)
                .foregroundStyle(theme.inkSecondary)
                .frame(width: 34, height: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// A paper month page: a ruled 7-column table, every week a full row,
    /// the date in the corner of each box.
    private var monthGrid: some View {
        let cells = store.monthCells
        let blank = MONUMonthCell(day: nil, isToday: false, progress: 0, hasDot: false)
        let padded = cells + Array(repeating: blank, count: (7 - cells.count % 7) % 7)
        let weeks = stride(from: 0, to: padded.count, by: 7).map { Array(padded[$0..<min($0 + 7, padded.count)]) }
        let weekdays = ["S", "M", "T", "W", "T", "F", "S"]

        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(weekdays.indices, id: \.self) { i in
                    if i > 0 { Color.clear.frame(width: 1) }
                    Text(weekdays[i])
                        .font(theme.sans(11, weight: .semibold))
                        .foregroundStyle(theme.inkTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 9)

            ForEach(weeks.indices, id: \.self) { w in
                theme.line.frame(height: 1)
                HStack(spacing: 0) {
                    ForEach(weeks[w].indices, id: \.self) { d in
                        if d > 0 { theme.line.frame(width: 1) }
                        monthCell(weeks[w][d])
                    }
                }
                .frame(height: 58)
            }
        }
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.lineStrong, lineWidth: 1)
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height),
                          abs(value.translation.width) > 50 else { return }
                    withAnimation(.easeOut(duration: 0.2)) {
                        store.changeMonth(by: value.translation.width < 0 ? 1 : -1)
                    }
                }
        )
    }

    @ViewBuilder
    private func monthCell(_ cell: MONUMonthCell) -> some View {
        if let day = cell.day {
            Button {
                if let date = dateInCurrentMonth(day: day) {
                    onSelectDay(date)
                }
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(day)")
                        .font(theme.sans(12.5, weight: cell.isToday ? .semibold : .regular))
                        .foregroundStyle(cell.isToday ? theme.surface : theme.ink)
                        .frame(width: 22, height: 22)
                        .background {
                            if cell.isToday { Circle().fill(theme.accentText) }
                        }

                    Spacer(minLength: 0)

                    HStack(spacing: 3) {
                        ForEach(0..<min(cell.tasks, 3), id: \.self) { i in
                            let done = i < cell.tasksDone
                            Circle()
                                .fill(done ? theme.accentText : .clear)
                                .overlay { if !done { Circle().stroke(theme.inkTertiary, lineWidth: 1) } }
                                .frame(width: 5, height: 5)
                        }
                        if cell.hasEvent {
                            Capsule()
                                .fill(theme.inkTertiary)
                                .frame(width: 9, height: 2)
                        }
                    }
                    .frame(height: 5)
                    .padding(.leading, 5)
                }
                .padding(.leading, 3)
                .padding(.top, 4)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .contentShape(Rectangle())
            }
            .buttonStyle(MONUMonthCellStyle())
            .accessibilityLabel(monthCellLabel(day: day, cell: cell))
        } else {
            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func monthCellLabel(day: Int, cell: MONUMonthCell) -> String {
        var parts = ["\(store.monthName) \(day)"]
        if cell.isToday { parts.append("today") }
        if cell.tasks > 0 { parts.append("\(cell.tasksDone) of \(cell.tasks) tasks done") }
        if cell.hasEvent { parts.append("has events") }
        return parts.joined(separator: ", ")
    }
}

/// Press feedback that stays inside a ruled cell, so the lines never move.
private struct MONUMonthCellStyle: ButtonStyle {
    @Environment(\.monuTheme) private var theme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(theme.ink.opacity(configuration.isPressed ? 0.05 : 0))
    }
}

#Preview("Today Redesign") {
    struct PreviewWrapper: View {
        @StateObject private var store = MONUStore()
        @State private var scope: MONUTodayScope = .day
        var body: some View {
            TodayView(store: store, scope: $scope)
                .background(store.theme.background)
                .environment(\.monuTheme, store.theme)
        }
    }
    return PreviewWrapper()
}
