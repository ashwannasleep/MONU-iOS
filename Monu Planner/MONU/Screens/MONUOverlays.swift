import SwiftUI

// MARK: - Bottom sheet container

struct MONUSheet<Content: View>: View {
    @Environment(\.monuTheme) private var theme
    let onClose: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(theme.lineStrong)
                .frame(width: 40, height: 5)
                .padding(.top, 10)
                .padding(.bottom, 18)

            ScrollView(showsIndicators: false) {
                content
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(theme.background)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(28)
    }
}

private struct MONUSheetTitle: View {
    @Environment(\.monuTheme) private var theme
    let eyebrow: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            MONUEyebrow(text: eyebrow, accentTint: true)
            Text(title)
                .font(theme.serif(25, weight: .medium))
                .foregroundStyle(theme.ink)
                .kerning(-0.3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 16)
    }
}

private struct MONUField: View {
    @Environment(\.monuTheme) private var theme
    let placeholder: String
    @Binding var text: String
    var focused: FocusState<Bool>.Binding?

    var body: some View {
        Group {
            if let focused {
                TextField(placeholder, text: $text, axis: .vertical)
                    .focused(focused)
            } else {
                TextField(placeholder, text: $text, axis: .vertical)
            }
        }
        .font(theme.sans(16.5))
        .foregroundStyle(theme.ink)
        .padding(.horizontal, 15)
        .padding(.vertical, 14)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(theme.line, lineWidth: 1)
        }
    }
}

private struct MONUPrimaryButton: View {
    @Environment(\.monuTheme) private var theme
    let title: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(theme.sans(16, weight: .bold))
                .foregroundStyle(enabled ? theme.accentInk : theme.inkTertiary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(enabled ? theme.accentColor : theme.line.opacity(0.5))
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

// MARK: - Quick capture

struct MONUCaptureSheet: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    let onClose: () -> Void

    @State private var text = ""
    @State private var kind: MONUCaptureKind = .idea
    @FocusState private var focused: Bool

    var body: some View {
        MONUSheet(onClose: onClose) {
            MONUSheetTitle(eyebrow: "Quick capture", title: "What's on your mind?")

            MONUField(placeholder: "Jot it down before it floats away…", text: $text, focused: $focused)

            HStack(spacing: 8) {
                ForEach(MONUCaptureKind.allCases, id: \.self) { k in
                    kindChip(k)
                }

                Spacer()

                Button {
                    save()
                } label: {
                    MONUIcon(.arrowR, size: 20)
                        .foregroundStyle(text.isBlank ? theme.inkTertiary : theme.accentInk)
                        .frame(width: 44, height: 40)
                        .background(text.isBlank ? theme.line.opacity(0.5) : theme.accentColor)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(text.isBlank)
            }
            .padding(.top, 14)
            .padding(.bottom, 18)

            if !store.captures.isEmpty {
                MONUEyebrow(text: "Inbox · \(store.captures.count)")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 10)

                VStack(spacing: 8) {
                    ForEach(store.captures) { capture in
                        HStack(spacing: 12) {
                            MONUIcon(capture.kind.icon, size: 17)
                                .foregroundStyle(theme.accentText)

                            Text(capture.text)
                                .font(theme.sans(14.5))
                                .foregroundStyle(theme.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Button {
                                store.deleteCapture(capture.id)
                            } label: {
                                MONUIcon(.x, size: 15)
                                    .foregroundStyle(theme.inkTertiary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(theme.line, lineWidth: 1)
                        }
                    }
                }
            }
        }
        .onAppear { focused = true }
    }

    private func kindChip(_ k: MONUCaptureKind) -> some View {
        let on = kind == k
        return Button {
            kind = k
        } label: {
            HStack(spacing: 6) {
                MONUIcon(k.icon, size: 15)
                Text(k.rawValue)
                    .font(theme.sans(13.5, weight: .semibold))
            }
            .foregroundStyle(on ? theme.accentInk : theme.inkSecondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(on ? theme.accentColor : theme.surface)
            .clipShape(Capsule())
            .overlay { Capsule().stroke(on ? theme.accentColor : theme.line, lineWidth: 1) }
        }
        .buttonStyle(.plain)
    }

    private func save() {
        guard !text.isBlank else { return }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            store.addCapture(text.trimmed, kind: kind)
        }
        text = ""
    }
}

// MARK: - Add / edit sheet

enum MONUAddSheetKind: Identifiable {
    case task
    case dream
    case bucket(editing: MONUBucketItem?)
    case habit(dreamID: String?)
    case editHabit(MONUHabit)
    case editDream(MONUDream)

    var id: String {
        switch self {
        case .task: "task"
        case .dream: "dream"
        case .bucket(let item): "bucket-\(item?.id ?? "new")"
        case .habit(let dreamID): "habit-\(dreamID ?? "solo")"
        case .editHabit(let habit): "edit-habit-\(habit.id)"
        case .editDream(let dream): "edit-dream-\(dream.id)"
        }
    }
}

struct MONUAddSheet: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    let sheet: MONUAddSheetKind
    let onClose: () -> Void

    @State private var text = ""
    @State private var note = ""
    @State private var timeframe = ""
    @State private var whyText = ""
    @State private var priority: MONUTaskPriority = .med
    @State private var category: MONUBucketCategory = .want
    @State private var hasTime = false
    @State private var timeDate = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
    @FocusState private var focused: Bool

    var body: some View {
        MONUSheet(onClose: onClose) {
            switch sheet {
            case .task:
                MONUSheetTitle(eyebrow: "New task", title: "What needs doing?")
                MONUField(placeholder: "e.g. Draft the proposal", text: $text, focused: $focused)
                prioritySection
                timeSection
            case .dream:
                MONUSheetTitle(eyebrow: "New dream", title: "What do you dream of?")
                MONUField(placeholder: "e.g. Run a half marathon", text: $text, focused: $focused)
                timeframeSection
            case .bucket(let editing):
                MONUSheetTitle(
                    eyebrow: editing == nil ? "Bucket list" : "Edit item",
                    title: editing == nil ? "A someday to chase" : "Refine your someday"
                )
                MONUField(placeholder: "e.g. See the northern lights", text: $text, focused: $focused)
                categorySection
            case .habit:
                MONUSheetTitle(eyebrow: "Doable habit", title: "A small, keepable habit")
                MONUField(placeholder: "e.g. Walk 10 minutes", text: $text, focused: $focused)
            case .editHabit:
                MONUSheetTitle(eyebrow: "Edit habit", title: "Rename or remove")
                MONUField(placeholder: "Habit name", text: $text, focused: $focused)
            case .editDream(let dream):
                MONUSheetTitle(eyebrow: "Edit dream", title: dream.title)
                MONUField(placeholder: "Dream title", text: $text, focused: $focused)
                VStack(alignment: .leading, spacing: 9) {
                    MONUEyebrow(text: "Timeframe")
                    MONUField(placeholder: "e.g. By October", text: $timeframe)
                    MONUEyebrow(text: "Why this matters")
                        .padding(.top, 12)
                    MONUField(placeholder: "Your reason — future you will read this", text: $whyText)
                }
                .padding(.top, 16)
            }

            HStack(spacing: 10) {
                if isEditing {
                    Button {
                        deleteCurrent()
                        onClose()
                    } label: {
                        MONUIcon(.trash, size: 20)
                            .foregroundStyle(Color(hex: 0xC25B4A))
                            .frame(width: 54, height: 52)
                            .background(theme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .stroke(theme.line, lineWidth: 1)
                            }
                    }
                    .buttonStyle(.plain)
                }

                MONUPrimaryButton(title: isEditing ? "Save changes" : "Add", enabled: !text.isBlank) {
                    save()
                }
            }
            .padding(.top, 22)
        }
        .onAppear {
            switch sheet {
            case .bucket(let editing?):
                text = editing.title
                category = editing.category
                note = editing.note ?? ""
            case .editHabit(let habit):
                text = habit.title
            case .editDream(let dream):
                text = dream.title
                timeframe = dream.timeframe
                whyText = dream.why
            default:
                break
            }
            focused = true
        }
    }

    private var isEditing: Bool {
        switch sheet {
        case .bucket(let item): item != nil
        case .editHabit, .editDream: true
        default: false
        }
    }

    private func deleteCurrent() {
        switch sheet {
        case .bucket(let item?): store.deleteBucket(item.id)
        case .editHabit(let habit): store.deleteHabit(habit.id)
        case .editDream(let dream): store.deleteDream(dream.id)
        default: break
        }
    }

    private var prioritySection: some View {
        VStack(alignment: .leading, spacing: 9) {
            MONUEyebrow(text: "Priority")
            HStack(spacing: 8) {
                priorityChip(.low, "Low", Color(hex: 0x9AA59A))
                priorityChip(.med, "Medium", Color(hex: 0xC99A4C))
                priorityChip(.high, "High", Color(hex: 0xC25B4A))
            }
        }
        .padding(.top, 16)
    }

    private func priorityChip(_ value: MONUTaskPriority, _ label: String, _ tone: Color) -> some View {
        let on = priority == value
        return Button {
            priority = value
        } label: {
            Text(label)
                .font(theme.sans(14, weight: .semibold))
                .foregroundStyle(on ? .white : theme.inkSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(on ? tone : theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(on ? tone : theme.line, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
    }

    private var timeSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                MONUEyebrow(text: "Time (optional)")
                Spacer()
                if hasTime {
                    DatePicker("", selection: $timeDate, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .tint(theme.accentText)
                }

                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        hasTime.toggle()
                    }
                } label: {
                    HStack(spacing: 5) {
                        MONUIcon(hasTime ? .x : .clock, size: 14)
                        Text(hasTime ? "Remove" : "Add time")
                            .font(theme.sans(12.5, weight: .bold))
                    }
                    .foregroundStyle(hasTime ? theme.inkSecondary : theme.accentText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(hasTime ? theme.surface : theme.accentSoft)
                    .clipShape(Capsule())
                    .overlay { Capsule().stroke(hasTime ? theme.line : theme.accentColor.opacity(0.35), lineWidth: 1) }
                }
                .buttonStyle(.monuPress)
            }
        }
        .padding(.top, 16)
    }

    static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f
    }()

    private var timeframeSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            MONUEyebrow(text: "Timeframe (optional)")
            MONUField(placeholder: "e.g. By October", text: $timeframe)
        }
        .padding(.top, 16)
    }

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 9) {
            MONUEyebrow(text: "Category")
            HStack(spacing: 8) {
                ForEach(MONUBucketCategory.allCases) { cat in
                    categoryChip(cat)
                }
            }

            MONUEyebrow(text: "Note (optional)")
                .padding(.top, 16)
            MONUField(placeholder: "e.g. Iceland, next winter", text: $note)
        }
        .padding(.top, 16)
    }

    private func categoryChip(_ cat: MONUBucketCategory) -> some View {
        let on = category == cat
        return Button {
            category = cat
        } label: {
            HStack(spacing: 5) {
                MONUIcon(cat.icon, size: 14)
                Text(cat.rawValue)
                    .font(theme.sans(12.5, weight: .semibold))
            }
            .foregroundStyle(on ? .white : theme.inkSecondary)
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(on ? cat.tone : theme.surface)
            .clipShape(Capsule())
            .overlay { Capsule().stroke(on ? cat.tone : theme.line, lineWidth: 1) }
        }
        .buttonStyle(.plain)
    }

    private func save() {
        guard !text.isBlank else { return }
        switch sheet {
        case .task:
            store.addTask(
                text.trimmed,
                priority: priority,
                time: hasTime ? Self.timeFormatter.string(from: timeDate) : nil
            )
        case .dream:
            store.addDream(text.trimmed, timeframe: timeframe.trimmed)
        case .bucket(let editing):
            if let editing {
                store.updateBucket(editing.id, title: text.trimmed, category: category, note: note.trimmed)
            } else {
                store.addBucket(text.trimmed, category: category, note: note.trimmed)
            }
        case .habit(let dreamID):
            store.addHabit(text.trimmed, dreamID: dreamID)
        case .editHabit(let habit):
            store.updateHabit(habit.id, title: text.trimmed)
        case .editDream(let dream):
            store.updateDream(dream.id, title: text.trimmed, timeframe: timeframe.trimmed, why: whyText.trimmed)
        }
        onClose()
    }
}

// MARK: - Day detail (tap a date in week/month view)

struct MONUDaySheet: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    let date: Date
    let onClose: () -> Void

    @State private var newTask = ""
    @State private var hasTime = false
    @State private var timeDate = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
    @FocusState private var focused: Bool

    private var dayTasks: [MONUTask] {
        store.tasks(on: date)
    }

    private var dateLabel: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMMM d"
        return formatter.string(from: date)
    }

    var body: some View {
        MONUSheet(onClose: onClose) {
            MONUSheetTitle(
                eyebrow: Calendar.current.isDateInToday(date) ? "Today" : dateLabel,
                title: Calendar.current.isDateInToday(date) ? "What matters today?" : "Plan this day"
            )

            HStack(spacing: 10) {
                MONUField(placeholder: "Add a task for this day…", text: $newTask, focused: $focused)

                Button {
                    save()
                } label: {
                    MONUIcon(.arrowR, size: 20)
                        .foregroundStyle(newTask.isBlank ? theme.inkTertiary : theme.accentInk)
                        .frame(width: 48, height: 48)
                        .background(newTask.isBlank ? theme.line.opacity(0.5) : theme.accentColor)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(newTask.isBlank)
            }
            .padding(.bottom, 10)

            HStack {
                if hasTime {
                    DatePicker("", selection: $timeDate, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .tint(theme.accentText)
                }
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        hasTime.toggle()
                    }
                } label: {
                    HStack(spacing: 5) {
                        MONUIcon(hasTime ? .x : .clock, size: 14)
                        Text(hasTime ? "No time" : "Add time")
                            .font(theme.sans(12.5, weight: .bold))
                    }
                    .foregroundStyle(hasTime ? theme.inkSecondary : theme.accentText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(hasTime ? theme.surface : theme.accentSoft)
                    .clipShape(Capsule())
                    .overlay { Capsule().stroke(hasTime ? theme.line : theme.accentColor.opacity(0.35), lineWidth: 1) }
                }
                .buttonStyle(.monuPress)
            }
            .padding(.bottom, 18)

            let dayEvents = store.events(on: date)
            if !dayEvents.isEmpty {
                MONUEyebrow(text: "On your calendar")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 8)

                VStack(spacing: 6) {
                    ForEach(dayEvents) { event in
                        HStack(spacing: 10) {
                            Text(event.time)
                                .font(theme.sans(12, weight: .semibold))
                                .foregroundStyle(theme.inkSecondary)
                                .frame(width: 50, alignment: .leading)

                            RoundedRectangle(cornerRadius: 2)
                                .fill(event.color)
                                .frame(width: 3, height: 22)

                            Text(event.title)
                                .font(theme.sans(14, weight: .medium))
                                .foregroundStyle(theme.ink)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Text(event.source)
                                .font(theme.sans(10.5))
                                .foregroundStyle(theme.inkTertiary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(theme.surfaceSecondary.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                .padding(.bottom, 16)
            }

            if dayTasks.isEmpty {
                if dayEvents.isEmpty {
                    Text("Nothing planned yet — this day is a blank page.")
                        .font(theme.serif(16))
                        .italic()
                        .foregroundStyle(theme.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 24)
                }
            } else {
                VStack(spacing: 8) {
                    ForEach(dayTasks) { task in
                        HStack(spacing: 12) {
                            MONUCheckButton(done: task.done, size: 24) {
                                store.toggleTask(task.id)
                            }

                            VStack(alignment: .leading, spacing: 1) {
                                Text(task.title)
                                    .font(theme.sans(15, weight: .medium))
                                    .foregroundStyle(task.done ? theme.inkTertiary : theme.ink)
                                    .strikethrough(task.done)

                                if let time = task.time {
                                    Text(time)
                                        .font(theme.sans(12))
                                        .foregroundStyle(theme.inkTertiary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Circle()
                                .fill(task.priority == .low ? theme.line : task.priority.color)
                                .frame(width: 7, height: 7)

                            Button {
                                store.deleteTask(task.id)
                            } label: {
                                MONUIcon(.x, size: 14)
                                    .foregroundStyle(theme.inkTertiary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(theme.line, lineWidth: 1)
                        }
                    }
                }
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: dayTasks.count)
            }
        }
    }

    private func save() {
        guard !newTask.isBlank else { return }
        store.addTask(
            newTask.trimmed,
            priority: .med,
            on: date,
            time: hasTime ? MONUAddSheet.timeFormatter.string(from: timeDate) : nil
        )
        newTask = ""
    }
}

// MARK: - Vision statement editor

struct MONUVisionSheet: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    let onClose: () -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        MONUSheet(onClose: onClose) {
            MONUSheetTitle(eyebrow: "Future vision", title: "Who are you becoming?")

            MONUField(placeholder: "I live with intention — calm in body, clear in mind…", text: $text, focused: $focused)
                .frame(minHeight: 90, alignment: .top)

            MONUPrimaryButton(title: "Save vision", enabled: !text.isBlank) {
                store.visionStatement = text.trimmed
                onClose()
            }
            .padding(.top, 22)
        }
        .onAppear {
            text = store.visionStatement
            focused = true
        }
    }
}

// MARK: - Pomodoro focus overlay

struct MONUPomodoroOverlay: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    /// Minimizes the overlay — the session keeps running in the store.
    let onMinimize: () -> Void

    private static let durations = [15, 25, 45, 60]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: theme.isDark
                    ? [Color(hex: 0x1F1B15), Color(hex: 0x171410)]
                    : [Color(hex: 0xF6EFE2), Color(hex: 0xEBE2D1)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let remaining = store.focusRemaining
                let total = max(store.focusTotal, 1)

                VStack(spacing: 0) {
                    MONUEyebrow(text: "Focus session", accentTint: true)

                    Text(store.focusTitle ?? "Deep focus")
                        .font(theme.serif(22, weight: .medium))
                        .italic()
                        .foregroundStyle(theme.ink)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .padding(.horizontal, 30)
                        .padding(.top, 8)
                        .padding(.bottom, 30)

                    MONUProgressRing(
                        value: 1 - Double(remaining) / Double(total),
                        size: 228,
                        stroke: 9,
                        color: theme.accentText,
                        track: theme.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)
                    ) {
                        VStack(spacing: 6) {
                            Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                                .font(theme.serif(58, weight: .medium))
                                .foregroundStyle(theme.ink)
                                .kerning(1)
                                .monospacedDigit()
                                .contentTransition(.numericText())
                            Text(remaining == 0 ? "session complete ✨" : (store.focusIsRunning ? "breathe & focus" : "paused"))
                                .font(theme.sans(13))
                                .foregroundStyle(theme.inkSecondary)
                        }
                    }

                    // Session length — switching restarts the countdown.
                    HStack(spacing: 8) {
                        ForEach(Self.durations, id: \.self) { minutes in
                            let selected = store.focusTotal == minutes * 60
                            Button {
                                store.setFocusMinutes(minutes)
                            } label: {
                                Text("\(minutes)m")
                                    .font(theme.sans(13, weight: .bold))
                                    .foregroundStyle(selected ? theme.accentInk : theme.inkSecondary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 7)
                                    .background(selected ? theme.accentColor : theme.surface)
                                    .clipShape(Capsule())
                                    .overlay { Capsule().stroke(selected ? theme.accentColor : theme.line, lineWidth: 1) }
                            }
                            .buttonStyle(.monuPress)
                        }
                    }
                    .padding(.top, 26)

                    HStack(spacing: 16) {
                        Button {
                            store.focusIsRunning ? store.pauseFocus() : store.resumeFocus()
                        } label: {
                            MONUIcon(store.focusIsRunning ? .timer : .play, size: 26)
                                .foregroundStyle(theme.accentInk)
                                .frame(width: 64, height: 64)
                                .background(theme.accentColor)
                                .clipShape(Circle())
                                .shadow(color: theme.cardShadow, radius: 10, x: 0, y: 6)
                        }
                        .buttonStyle(.plain)

                        Button {
                            store.resetFocus()
                        } label: {
                            MONUIcon(.repeatIcon, size: 24)
                                .foregroundStyle(theme.inkSecondary)
                                .frame(width: 64, height: 64)
                                .background(theme.surface)
                                .clipShape(Circle())
                                .overlay { Circle().stroke(theme.line, lineWidth: 1) }
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 30)

                    Button {
                        store.endFocus()
                        onMinimize()
                    } label: {
                        Text("End session")
                            .font(theme.sans(14, weight: .semibold))
                            .foregroundStyle(theme.inkTertiary)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 26)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            // Minimize, don't kill: the resume chip takes over.
            Button(action: onMinimize) {
                MONUIcon(.chevD, size: 20)
                    .foregroundStyle(theme.inkSecondary)
                    .frame(width: 40, height: 40)
                    .background(theme.surface)
                    .clipShape(Circle())
                    .overlay { Circle().stroke(theme.line, lineWidth: 1) }
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
            .padding(.trailing, 22)
        }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: store.focusIsRunning)
        .sensoryFeedback(.success, trigger: store.focusRemaining == 0) { _, done in done }
    }
}

// MARK: - Small string helpers

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var isBlank: Bool { trimmed.isEmpty }
}
