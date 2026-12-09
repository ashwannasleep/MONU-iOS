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
    /// When set, the field is single-line and Return calls this instead of
    /// inserting a newline.
    var onSubmit: (() -> Void)?

    var body: some View {
        Group {
            if let onSubmit {
                TextField(placeholder, text: $text)
                    .submitLabel(.done)
                    .onSubmit(onSubmit)
                    .focusedIfPresent(focused)
            } else {
                TextField(placeholder, text: $text, axis: .vertical)
                    .focusedIfPresent(focused)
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
            MONUSheetTitle(eyebrow: "Quick capture", title: "Inbox")

            MONUField(placeholder: "Write it down", text: $text, focused: $focused, onSubmit: save)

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
    case editTask(MONUTask)
    case dream
    case bucket(editing: MONUBucketItem?)
    case habit(dreamID: String?)
    case editHabit(MONUHabit)
    case editDream(MONUDream)

    var id: String {
        switch self {
        case .task: "task"
        case .editTask(let task): "edit-task-\(task.id)"
        case .dream: "dream"
        case .bucket(let item): "bucket-\(item?.id ?? "new")"
        case .habit(let dreamID): "habit-\(dreamID ?? "solo")"
        case .editHabit(let habit): "edit-habit-\(habit.id)"
        case .editDream(let dream): "edit-dream-\(dream.id)"
        }
    }
}

/// Shared shell for every add/edit form: Cancel and the primary action sit
/// in a top bar (so the keyboard can never cover them), and the sheet is
/// only as tall as its content.
struct MONUFormSheet<Content: View>: View {
    @Environment(\.monuTheme) private var theme
    let title: String
    let confirmTitle: String
    let canConfirm: Bool
    let onCancel: () -> Void
    let onConfirm: () -> Void
    @ViewBuilder let content: Content

    @State private var contentHeight: CGFloat = 320
    private let barHeight: CGFloat = 58

    var body: some View {
        VStack(spacing: 0) {
            topBar

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    content
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 24)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(theme.background)
        .presentationDetents([.height(min(barHeight + contentHeight + 8, 720)), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
        .presentationBackground(theme.background)
    }

    private var topBar: some View {
        ZStack {
            Text(title)
                .font(theme.sans(15.5, weight: .semibold))
                .foregroundStyle(theme.ink)

            HStack {
                Button("Cancel", action: onCancel)
                    .font(theme.sans(16))
                    .foregroundStyle(theme.inkSecondary)
                    .buttonStyle(.plain)

                Spacer()

                Button(action: onConfirm) {
                    Text(confirmTitle)
                        .font(theme.sans(15, weight: .bold))
                        .foregroundStyle(canConfirm ? theme.accentInk : theme.inkTertiary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(canConfirm ? theme.accentColor : theme.line)
                        .clipShape(Capsule())
                        .animation(.easeOut(duration: 0.2), value: canConfirm)
                }
                .buttonStyle(.monuPress)
                .disabled(!canConfirm)
            }
        }
        .padding(.horizontal, 20)
        .frame(height: barHeight)
        .padding(.top, 8)
    }
}

/// The item's name — the hero of the form. Large serif, no box; Return
/// confirms instead of adding a line break.
private struct MONUTitleField: View {
    @Environment(\.monuTheme) private var theme
    let placeholder: String
    @Binding var text: String
    var focused: FocusState<Bool>.Binding
    var size: CGFloat = 26
    var italic = false
    var onSubmit: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField(text: $text, axis: .vertical) {
                Text(placeholder)
                    .foregroundStyle(theme.inkTertiary.opacity(0.8))
            }
            .font(italic ? theme.serif(size, weight: .medium).italic() : theme.serif(size, weight: .medium))
            .foregroundStyle(theme.ink)
            .tint(theme.accentText)
            .lineLimit(1...6)
            .focused(focused)
            .submitLabel(onSubmit == nil ? .return : .done)
            .onChange(of: text) { _, new in
                // Vertical fields insert "\n" on Return — treat it as submit.
                guard let onSubmit, new.contains("\n") else { return }
                text = new.replacingOccurrences(of: "\n", with: "")
                onSubmit()
            }

            Rectangle()
                .fill(focused.wrappedValue ? theme.accentColor : theme.lineStrong)
                .frame(height: focused.wrappedValue ? 2 : 1)
                .animation(.easeOut(duration: 0.2), value: focused.wrappedValue)
        }
    }
}

/// Grouped options card with hairline separators, like an iOS inset list.
private struct MONUFormCard<Content: View>: View {
    @Environment(\.monuTheme) private var theme
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.line, lineWidth: 1)
        }
    }
}

private struct MONUFormRow<Trailing: View>: View {
    @Environment(\.monuTheme) private var theme
    let icon: MONUIconName
    let label: String
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            MONUIcon(icon, size: 19)
                .foregroundStyle(theme.accentText)
                .frame(width: 30, height: 30)
                .background(theme.accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

            Text(label)
                .font(theme.sans(15.5, weight: .medium))
                .foregroundStyle(theme.ink)
                .fixedSize()

            Spacer(minLength: 8)

            trailing
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 54)
    }
}

private struct MONUFormDivider: View {
    @Environment(\.monuTheme) private var theme
    var body: some View {
        Rectangle().fill(theme.line).frame(height: 1).padding(.leading, 56)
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
    @State private var confirmDelete = false
    @FocusState private var focused: Bool

    var body: some View {
        MONUFormSheet(
            title: sheetTitle,
            confirmTitle: isEditing ? "Save" : "Add",
            canConfirm: !text.isBlank,
            onCancel: onClose,
            onConfirm: save
        ) {
            if let hint = eyebrow {
                MONUEyebrow(text: hint, accentTint: true)
                    .padding(.top, 4)
                    .padding(.bottom, -8)
            }

            MONUTitleField(placeholder: placeholder, text: $text, focused: $focused, onSubmit: save)

            options

            if isEditing {
                Button {
                    confirmDelete = true
                } label: {
                    Text(deleteTitle)
                        .font(theme.sans(15, weight: .semibold))
                        .foregroundStyle(Color(hex: 0xC25B4A))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
        .confirmationDialog(deleteTitle + "?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(deleteTitle, role: .destructive) {
                deleteCurrent()
                onClose()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This can't be undone.")
        }
        .onAppear(perform: prefill)
    }

    // MARK: Per-kind content

    @ViewBuilder
    private var options: some View {
        switch sheet {
        case .task, .editTask:
            MONUFormCard {
                MONUFormRow(icon: .flag, label: "Priority") {
                    priorityPicker
                }
                MONUFormDivider()
                timeRow
            }
        case .dream:
            MONUFormCard {
                timeframeRow
            }
        case .editDream:
            MONUFormCard {
                timeframeRow
            }
            whyCard
        case .bucket:
            MONUFormCard {
                categoryChips
                MONUFormDivider()
                MONUFormRow(icon: .note, label: "Note") {
                    TextField("Optional", text: $note)
                        .font(theme.sans(15))
                        .foregroundStyle(theme.ink)
                        .multilineTextAlignment(.trailing)
                        .submitLabel(.done)
                }
            }
        case .habit, .editHabit:
            Text("Keep it small enough to do on a busy day.")
                .font(theme.sans(13.5))
                .foregroundStyle(theme.inkSecondary)
                .lineSpacing(3)
        }
    }

    private var priorityPicker: some View {
        HStack(spacing: 4) {
            ForEach([MONUTaskPriority.low, .med, .high], id: \.self) { value in
                let on = priority == value
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { priority = value }
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(priorityTone(value))
                            .frame(width: 7, height: 7)
                        Text(priorityLabel(value))
                            .font(theme.sans(13, weight: .semibold))
                    }
                    .foregroundStyle(on ? theme.ink : theme.inkSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background {
                        if on {
                            Capsule().fill(theme.surface)
                                .overlay { Capsule().stroke(theme.lineStrong, lineWidth: 1) }
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(theme.surfaceSecondary)
        .clipShape(Capsule())
        .sensoryFeedback(.selection, trigger: priority)
    }

    private var timeRow: some View {
        MONUFormRow(icon: .clock, label: "Time") {
            if hasTime {
                HStack(spacing: 6) {
                    DatePicker("", selection: $timeDate, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .tint(theme.accentText)
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { hasTime = false }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(theme.inkTertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove time")
                }
            } else {
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { hasTime = true }
                } label: {
                    Text("Anytime")
                        .font(theme.sans(15))
                        .foregroundStyle(theme.inkTertiary)
                    MONUIcon(.chevR, size: 14)
                        .foregroundStyle(theme.inkTertiary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var timeframeRow: some View {
        MONUFormRow(icon: .compass, label: "Timeframe") {
            TextField("Someday", text: $timeframe)
                .font(theme.sans(15))
                .foregroundStyle(theme.ink)
                .multilineTextAlignment(.trailing)
                .submitLabel(.done)
        }
    }

    private var whyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            MONUEyebrow(text: "Why this matters")
                .padding(.leading, 4)
            TextField("Why it matters to you", text: $whyText, axis: .vertical)
                .font(theme.serif(16.5).italic())
                .foregroundStyle(theme.ink)
                .lineLimit(2...6)
                .padding(14)
                .background(theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(theme.line, lineWidth: 1)
                }
        }
    }

    private var categoryChips: some View {
        VStack(alignment: .leading, spacing: 10) {
            MONUEyebrow(text: "Category")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(MONUBucketCategory.allCases) { cat in
                        let on = category == cat
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { category = cat }
                        } label: {
                            HStack(spacing: 6) {
                                MONUIcon(cat.icon, size: 15)
                                Text(cat.rawValue)
                                    .font(theme.sans(13.5, weight: .semibold))
                            }
                            .foregroundStyle(on ? .white : theme.inkSecondary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(on ? cat.tone : theme.surfaceSecondary)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: category)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
    }

    // MARK: Copy

    private var sheetTitle: String {
        switch sheet {
        case .task: "New task"
        case .editTask: "Edit task"
        case .dream: "New dream"
        case .bucket(let item): item == nil ? "Bucket list" : "Edit item"
        case .habit: "New habit"
        case .editHabit: "Edit habit"
        case .editDream: "Edit dream"
        }
    }

    private var eyebrow: String? {
        switch sheet {
        default: nil
        }
    }

    private var placeholder: String {
        switch sheet {
        case .task, .editTask: "Draft the proposal"
        case .dream, .editDream: "Run a half marathon"
        case .bucket: "See the northern lights"
        case .habit, .editHabit: "Walk 10 minutes"
        }
    }

    private var deleteTitle: String {
        switch sheet {
        case .bucket: "Delete item"
        case .editTask: "Delete task"
        case .editHabit: "Delete habit"
        case .editDream: "Delete dream"
        default: "Delete"
        }
    }

    private func priorityLabel(_ p: MONUTaskPriority) -> String {
        switch p {
        case .low: "Low"
        case .med: "Med"
        case .high: "High"
        }
    }

    private func priorityTone(_ p: MONUTaskPriority) -> Color {
        switch p {
        case .low: Color(hex: 0x9AA59A)
        case .med: Color(hex: 0xC99A4C)
        case .high: Color(hex: 0xC25B4A)
        }
    }

    // MARK: Actions

    private var isEditing: Bool {
        switch sheet {
        case .bucket(let item): item != nil
        case .editTask, .editHabit, .editDream: true
        default: false
        }
    }

    private func prefill() {
        switch sheet {
        case .bucket(let editing?):
            text = editing.title
            category = editing.category
            note = editing.note ?? ""
        case .editTask(let task):
            text = task.title
            priority = task.priority
            if let time = task.time, let parsed = MONUStore.parseTaskTime(time),
               let date = Calendar.current.date(bySettingHour: parsed.hour, minute: parsed.minute, second: 0, of: Date()) {
                hasTime = true
                timeDate = date
            }
        case .editHabit(let habit):
            text = habit.title
        case .editDream(let dream):
            text = dream.title
            timeframe = dream.timeframe
            whyText = dream.why
        default:
            break
        }
        // Editing opens calm (no keyboard covering the options); adding
        // goes straight to typing.
        if !isEditing { focused = true }
    }

    private func deleteCurrent() {
        switch sheet {
        case .editTask(let task): store.deleteTask(task.id)
        case .bucket(let item?): store.deleteBucket(item.id)
        case .editHabit(let habit): store.deleteHabit(habit.id)
        case .editDream(let dream): store.deleteDream(dream.id)
        default: break
        }
    }

    /// Fixed-locale "h:mm a" — see `MONUStore.storedTimeFormatter`.
    static var timeFormatter: DateFormatter { MONUStore.storedTimeFormatter }

    private func save() {
        guard !text.isBlank else { return }
        switch sheet {
        case .task:
            store.addTask(
                text.trimmed,
                priority: priority,
                time: hasTime ? Self.timeFormatter.string(from: timeDate) : nil
            )
        case .editTask(let task):
            store.updateTask(
                task.id,
                title: text.trimmed,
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
    let onClose: () -> Void

    /// The day on the open page; the arrows and a sideways swipe turn it.
    @State private var date: Date
    @State private var pageTurn = MONUPageTurnState()

    init(store: MONUStore, date: Date, onClose: @escaping () -> Void) {
        self.store = store
        self.onClose = onClose
        _date = State(initialValue: date)
    }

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
            HStack(alignment: .top, spacing: 0) {
                MONUSheetTitle(
                    eyebrow: dateLabel,
                    title: Calendar.current.isDateInToday(date) ? "Today" : "Plan this day"
                )
                dayArrow(.chevL, label: "Previous day") { turnDay(by: -1) }
                dayArrow(.chevR, label: "Next day") { turnDay(by: 1) }
            }
            .transaction { $0.animation = nil }
            .sensoryFeedback(.selection, trigger: date)

            HStack(spacing: 10) {
                MONUField(placeholder: "Add a task for this day…", text: $newTask, focused: $focused, onSubmit: save)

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

            MONUPageStack(key: Calendar.current.startOfDay(for: date), state: pageTurn) {
                dayPage
            }
            .contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { value in
                        guard abs(value.translation.width) > abs(value.translation.height) * 1.5,
                              abs(value.translation.width) > 60 else { return }
                        turnDay(by: value.translation.width < 0 ? 1 : -1)
                    }
            )
        }
    }

    private func dayArrow(_ icon: MONUIconName, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            MONUIcon(icon, size: 17)
                .foregroundStyle(theme.inkSecondary)
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func turnDay(by delta: Int) {
        guard let next = Calendar.current.date(byAdding: .day, value: delta, to: date) else { return }
        MONUPageTurnState.turn($pageTurn, forward: delta > 0) { date = next }
    }

    /// The day's calendar events and tasks — the part that turns.
    @ViewBuilder
    private var dayPage: some View {
        VStack(spacing: 0) {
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
                                .frame(width: 64, alignment: .leading)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)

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
                    Text("Nothing planned.")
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
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .top)
        .background(theme.background)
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
        focused = true  // keep the keyboard up for the next task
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
        MONUFormSheet(
            title: "Future vision",
            confirmTitle: "Save",
            canConfirm: !text.isBlank,
            onCancel: onClose,
            onConfirm: save
        ) {
            MONUEyebrow(text: "Vision statement", accentTint: true)
                .padding(.top, 4)
                .padding(.bottom, -8)

            MONUTitleField(
                placeholder: "A calm, healthy life with time for the people I love.",
                text: $text,
                focused: $focused,
                size: 22,
                italic: true
            )

            Text("Present tense works well, as if it is already true.")
                .font(theme.sans(13.5))
                .foregroundStyle(theme.inkSecondary)
        }
        .onAppear {
            text = store.visionStatement
            focused = true
        }
    }

    private func save() {
        guard !text.isBlank else { return }
        store.visionStatement = text.trimmed
        onClose()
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
            theme.background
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
                            Text(store.focusIsComplete ? "session complete" : (store.focusIsRunning ? "focusing" : "paused"))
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
                            store.toggleFocus()
                        } label: {
                            MONUIcon(store.focusIsRunning ? .timer : (store.focusIsComplete ? .repeatIcon : .play), size: 26)
                                .foregroundStyle(theme.accentInk)
                                .frame(width: 64, height: 64)
                                .background(theme.accentColor)
                                .clipShape(Circle())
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
                .sensoryFeedback(.success, trigger: store.focusIsComplete) { _, done in done }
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
    }
}

private extension View {
    @ViewBuilder
    func focusedIfPresent(_ binding: FocusState<Bool>.Binding?) -> some View {
        if let binding { focused(binding) } else { self }
    }
}

// MARK: - Small string helpers

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var isBlank: Bool { trimmed.isEmpty }
}

/// A count with its noun in the right number: "1 habit", "3 habits".
func counted(_ count: Int, _ singular: String, plural: String? = nil) -> String {
    "\(count) \(count == 1 ? singular : (plural ?? singular + "s"))"
}
