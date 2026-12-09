import SwiftUI

// MARK: - Today: the "what now" card

/// Sits at the top of Today and names the one rhythm step due right now.
struct MONURhythmPromptCard: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    let prompt: MONURhythmPrompt
    let onOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                MONUIcon(icon, size: 16)
                MONUEyebrow(text: eyebrow, accentTint: true)
            }
            .foregroundStyle(theme.accentText)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(theme.serif(21, weight: .semibold))
                    .foregroundStyle(theme.ink)
                Text(subtitle)
                    .font(theme.sans(14))
                    .foregroundStyle(theme.inkSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                Button(action: onOpen) {
                    HStack(spacing: 6) {
                        Text(action)
                            .font(theme.sans(14.5, weight: .bold))
                        MONUIcon(.arrowR, size: 15)
                    }
                    .foregroundStyle(theme.accentInk)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(theme.accentColor)
                    .clipShape(Capsule())
                }
                .buttonStyle(.monuPress)

                if prompt != .setup {
                    Button("Later") {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { store.snooze(prompt) }
                    }
                    .font(theme.sans(14.5, weight: .semibold))
                    .foregroundStyle(theme.inkSecondary)
                    .padding(.horizontal, 8)
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 2)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.accentSoft)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(theme.accentColor.opacity(0.45), lineWidth: 1)
        }
    }

    private var icon: MONUIconName {
        switch prompt {
        case .setup: .compass
        case .yearRecap: .spark
        case .monthGoals: .today
        case .weeklyReview: .repeatIcon
        }
    }

    private var eyebrow: String {
        switch prompt {
        case .setup: "Start here"
        case .yearRecap(let year): "\(String(year)) in review"
        case .monthGoals: "New month"
        case .weeklyReview: "End of the week"
        }
    }

    private var title: String {
        switch prompt {
        case .setup: "Set up your year"
        case .yearRecap: "Look back on your year"
        case .monthGoals: "Three goals for \(MONURhythm.monthName(Date()))"
        case .weeklyReview: "Your weekly review"
        }
    }

    private var subtitle: String {
        switch prompt {
        case .setup: "Four small steps: a vision, your dreams, one tiny habit and this month's goals. About three minutes."
        case .yearRecap: "Every month, every win — on one page. Then three questions to close the year."
        case .monthGoals: "What would make this month count? Pick three. They'll lead your Today screen."
        case .weeklyReview: "Five minutes: what went well, what to change, and one focus for next week."
        }
    }

    private var action: String {
        switch prompt {
        case .setup: "Begin"
        case .yearRecap: "Open recap"
        case .monthGoals: "Set goals"
        case .weeklyReview: "Start review"
        }
    }
}

// MARK: - Month goals card

struct MONUMonthGoalsCard: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    let onEdit: () -> Void

    var body: some View {
        let goals = store.currentMonthGoals
        VStack(alignment: .leading, spacing: 0) {
            MONURowHead(
                title: "\(MONURhythm.monthName(Date())) goals",
                hint: goals.isEmpty ? nil : "\(goals.filter(\.done).count) of \(goals.count)"
            )

            MONUCard(padding: 8) {
                if goals.isEmpty {
                    Button(action: onEdit) {
                        HStack(spacing: 11) {
                            Circle()
                                .strokeBorder(style: StrokeStyle(lineWidth: 1.6, dash: [4, 3]))
                                .foregroundStyle(theme.lineStrong)
                                .frame(width: 26, height: 26)
                                .overlay { MONUIcon(.plus, size: 15) }
                            Text("Set three goals for this month")
                                .font(theme.sans(15, weight: .medium))
                                .foregroundStyle(theme.inkTertiary)
                            Spacer()
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                } else {
                    ForEach(Array(goals.enumerated()), id: \.element.id) { index, goal in
                        HStack(spacing: 13) {
                            MONUCheckButton(done: goal.done) {
                                store.toggleMonthGoal(goal.id)
                            }
                            Text(goal.title)
                                .font(theme.sans(15.5, weight: .medium))
                                .foregroundStyle(goal.done ? theme.inkTertiary : theme.ink)
                                .strikethrough(goal.done)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(index + 1)")
                                .font(theme.serif(15, weight: .semibold).italic())
                                .foregroundStyle(theme.inkTertiary)
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 10)

                        if index < goals.count - 1 {
                            Rectangle().fill(theme.line).frame(height: 1).padding(.leading, 39)
                        }
                    }
                    Button(action: onEdit) {
                        Text("Edit goals")
                            .font(theme.sans(13, weight: .semibold))
                            .foregroundStyle(theme.accentText)
                            .padding(.horizontal, 4)
                            .padding(.top, 6)
                            .padding(.bottom, 4)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Shared form pieces

/// A numbered or prompted line the user writes on, like a planner page.
private struct MONUPageLine: View {
    @Environment(\.monuTheme) private var theme
    var number: Int?
    let placeholder: String
    @Binding var text: String
    var serif = false

    var body: some View {
        // Top-aligned: an empty vertical TextField reports no baseline,
        // which would push the number above the line.
        HStack(alignment: .top, spacing: 12) {
            if let number {
                Text("\(number)")
                    .font(theme.serif(18, weight: .semibold).italic())
                    .foregroundStyle(theme.accentText)
                    .frame(width: 16)
            }
            VStack(spacing: 8) {
                TextField(text: $text, axis: .vertical) {
                    Text(placeholder).foregroundStyle(theme.inkTertiary.opacity(0.8))
                }
                .font(serif ? theme.serif(18, weight: .medium) : theme.sans(16))
                .foregroundStyle(theme.ink)
                .tint(theme.accentText)
                .lineLimit(1...4)
                Rectangle().fill(theme.lineStrong).frame(height: 1)
            }
        }
    }
}

private struct MONUPromptBlock: View {
    @Environment(\.monuTheme) private var theme
    let question: String
    let placeholder: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(question)
                .font(theme.serif(18, weight: .semibold))
                .foregroundStyle(theme.ink)
            TextField(text: $text, axis: .vertical) {
                Text(placeholder).foregroundStyle(theme.inkTertiary.opacity(0.8))
            }
            .font(theme.sans(15.5))
            .foregroundStyle(theme.ink)
            .tint(theme.accentText)
            .lineLimit(2...6)
            .padding(14)
            .background(theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(theme.line, lineWidth: 1)
            }
        }
    }
}

// MARK: - Month goals sheet

struct MONUMonthGoalsSheet: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    let onClose: () -> Void
    @State private var goals = ["", "", ""]

    var body: some View {
        MONUFormSheet(
            title: "\(MONURhythm.monthName(Date())) goals",
            confirmTitle: "Save",
            canConfirm: true,
            onCancel: onClose,
            onConfirm: {
                store.setMonthGoals(goals)
                onClose()
            }
        ) {
            VStack(alignment: .leading, spacing: 6) {
                MONUEyebrow(text: "Monthly goals", accentTint: true)
                Text("What would make this month count?")
                    .font(theme.serif(24, weight: .medium))
                    .foregroundStyle(theme.ink)
            }
            .padding(.top, 4)

            VStack(spacing: 18) {
                ForEach(0..<3, id: \.self) { i in
                    MONUPageLine(number: i + 1, placeholder: placeholders[i], text: $goals[i], serif: true)
                }
            }

            Text("Three is enough. Small and specific beats big and vague — you can tick them off from Today.")
                .font(theme.sans(13))
                .foregroundStyle(theme.inkSecondary)
                .lineSpacing(3)
        }
        .onAppear {
            let current = store.currentMonthGoals.map(\.title)
            for (i, title) in current.prefix(3).enumerated() { goals[i] = title }
        }
    }

    private let placeholders = ["Run three times a week", "Finish the first draft", "One phone-free evening weekly"]
}

// MARK: - Weekly review

struct MONUWeeklyReviewSheet: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    let onClose: () -> Void

    @State private var review = MONUWeekReview()
    private let weekStart = MONURhythm.reviewWeekStart()

    var body: some View {
        let stats = store.weekStats(from: weekStart)
        MONUFormSheet(
            title: "Weekly review",
            confirmTitle: "Save",
            canConfirm: true,
            onCancel: onClose,
            onConfirm: {
                review.savedAt = Date()
                store.saveWeekReview(review, weekStart: weekStart)
                onClose()
            }
        ) {
            VStack(alignment: .leading, spacing: 6) {
                MONUEyebrow(text: MONURhythm.weekRangeLabel(weekStart), accentTint: true)
                Text("How did this week go?")
                    .font(theme.serif(24, weight: .medium))
                    .foregroundStyle(theme.ink)
            }
            .padding(.top, 4)

            HStack(spacing: 0) {
                stat("\(stats.tasksDone)/\(stats.tasksTotal)", "Tasks done")
                divider
                stat("\(stats.habitChecks)", "Habit check-ins")
                divider
                stat("\(stats.activeDays)/7", "Active days")
            }
            .padding(.vertical, 14)
            .background(theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(theme.line, lineWidth: 1)
            }

            if !store.currentMonthGoals.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Month goals — any progress?")
                        .font(theme.serif(18, weight: .semibold))
                        .foregroundStyle(theme.ink)
                    ForEach(store.currentMonthGoals) { goal in
                        Button {
                            store.toggleMonthGoal(goal.id)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: goal.done ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 20))
                                    .foregroundStyle(goal.done ? theme.accentText : theme.lineStrong)
                                Text(goal.title)
                                    .font(theme.sans(15))
                                    .foregroundStyle(theme.ink)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            MONUPromptBlock(question: "What went well?", placeholder: "A win, however small", text: $review.wins)
            MONUPromptBlock(question: "What would you change?", placeholder: "One thing to do differently", text: $review.change)
            MONUPromptBlock(
                question: "Next week's one focus",
                placeholder: "e.g. Protect the mornings for deep work",
                text: $review.nextFocus
            )
            Text("Your focus will lead the Today screen all next week.")
                .font(theme.sans(13))
                .foregroundStyle(theme.inkSecondary)
                .padding(.top, -8)
        }
        .onAppear {
            if let saved = store.rhythm.weekReviews[MONURhythm.weekKey(weekStart)] { review = saved }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(theme.serif(22, weight: .semibold))
                .foregroundStyle(theme.ink)
            Text(label)
                .font(theme.sans(11.5))
                .foregroundStyle(theme.inkSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var divider: some View {
        Rectangle().fill(theme.line).frame(width: 1, height: 34)
    }
}

// MARK: - First-run setup

struct MONUSetupFlow: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    let onClose: () -> Void

    @State private var step = 0
    @State private var vision = ""
    @State private var dreams = ["", "", ""]
    @State private var habit = ""
    @State private var goals = ["", "", ""]
    @State private var reminders = true

    private let stepCount = 6

    var body: some View {
        VStack(spacing: 0) {
            topBar

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    page
                }
                .padding(.horizontal, 24)
                .padding(.top, 18)
                .padding(.bottom, 30)
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(step)
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            }
            .scrollDismissesKeyboard(.interactively)

            bottomBar
        }
        .background(MONUBackdrop())
        .onAppear {
            vision = store.visionStatement
            for (i, dream) in store.dreams.prefix(3).enumerated() { dreams[i] = dream.title }
            for (i, goal) in store.currentMonthGoals.prefix(3).enumerated() { goals[i] = goal.title }
        }
    }

    private var topBar: some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(0..<stepCount, id: \.self) { i in
                    Capsule()
                        .fill(i <= step ? theme.accentText : theme.lineStrong)
                        .frame(width: i == step ? 22 : 7, height: 7)
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: step)
            Spacer()
            Button("Not now") {
                store.rhythm.setupDeferred = true
                onClose()
            }
            .font(theme.sans(15))
            .foregroundStyle(theme.inkSecondary)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.top, 14)
    }

    @ViewBuilder
    private var page: some View {
        switch step {
        case 0:
            header("Welcome to MONU", "A planner that walks with you")
            Text("Paper planners work because the pages set the pace — a year spread in January, a goals page each month, a weekly spread every Sunday.")
                .font(theme.sans(16)).foregroundStyle(theme.inkSecondary).lineSpacing(4)
            Text("MONU keeps that same rhythm, and only asks for one small thing at a time:")
                .font(theme.sans(16)).foregroundStyle(theme.inkSecondary).lineSpacing(4)
            VStack(spacing: 0) {
                rhythmRow(.compass, "Once", "Your vision and dreams")
                rhythmRow(.today, "Each month", "Three goals")
                rhythmRow(.repeatIcon, "Each Sunday", "A five-minute review")
                rhythmRow(.sun, "Each day", "Just today — nothing else")
                rhythmRow(.spark, "Each December", "Your year, on one page", last: true)
            }
            .background(theme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(theme.line, lineWidth: 1) }
        case 1:
            header("Step 1 · Vision", "Who are you becoming?")
            Text("Write it in the present tense, as if it's already true. One or two sentences.")
                .font(theme.sans(15)).foregroundStyle(theme.inkSecondary)
            MONUPageLine(
                placeholder: "I live with intention — calm in body, clear in mind…",
                text: $vision,
                serif: true
            )
        case 2:
            header("Step 2 · Dreams", "What do you want this year to hold?")
            Text("Start with up to three. Each becomes a cell around your vision in the Mandalart grid — you can add more later.")
                .font(theme.sans(15)).foregroundStyle(theme.inkSecondary).lineSpacing(3)
            VStack(spacing: 18) {
                ForEach(0..<3, id: \.self) { i in
                    MONUPageLine(number: i + 1, placeholder: ["Run a half marathon", "Write my first book", "Learn to surf"][i], text: $dreams[i], serif: true)
                }
            }
        case 3:
            header("Step 3 · One tiny habit", firstDream.isEmpty ? "What will you do every day?" : "What's one daily step toward “\(firstDream)”?")
            Text("Make it so small you could do it on your worst day. Consistency beats intensity.")
                .font(theme.sans(15)).foregroundStyle(theme.inkSecondary).lineSpacing(3)
            MONUPageLine(placeholder: "Walk 10 minutes", text: $habit, serif: true)
        case 4:
            header("Step 4 · \(MONURhythm.monthName(Date()))", "Three goals for this month")
            Text("What would make this month count? These lead your Today screen.")
                .font(theme.sans(15)).foregroundStyle(theme.inkSecondary)
            VStack(spacing: 18) {
                ForEach(0..<3, id: \.self) { i in
                    MONUPageLine(number: i + 1, placeholder: ["Run three times a week", "Finish the first draft", "One phone-free evening"][i], text: $goals[i], serif: true)
                }
            }
        default:
            header("You're set", "From here, MONU leads the way")
            Text("Each day, open Today — it shows only today, led by your focus. When it's time for the next step, a card at the top will tell you.")
                .font(theme.sans(16)).foregroundStyle(theme.inkSecondary).lineSpacing(4)
            Button {
                reminders.toggle()
            } label: {
                HStack(spacing: 12) {
                    MONUIconChip(icon: .bell, tone: theme.accentText)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Remind me")
                            .font(theme.sans(15.5, weight: .semibold))
                            .foregroundStyle(theme.ink)
                        Text("Sundays at 7 PM and the 1st of each month")
                            .font(theme.sans(13))
                            .foregroundStyle(theme.inkSecondary)
                    }
                    Spacer()
                    Image(systemName: reminders ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 24))
                        .foregroundStyle(reminders ? theme.accentText : theme.lineStrong)
                }
                .padding(14)
                .background(theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(theme.line, lineWidth: 1) }
            }
            .buttonStyle(.plain)
        }
    }

    private var firstDream: String { dreams.first { !$0.isBlank }?.trimmed ?? "" }

    private func header(_ eyebrow: String, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            MONUEyebrow(text: eyebrow, accentTint: true)
            Text(title)
                .font(theme.serif(30, weight: .medium))
                .foregroundStyle(theme.ink)
                .kerning(-0.3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func rhythmRow(_ icon: MONUIconName, _ when: String, _ what: String, last: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                MONUIcon(icon, size: 18)
                    .foregroundStyle(theme.accentText)
                    .frame(width: 30, height: 30)
                    .background(theme.accentSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                Text(when)
                    .font(theme.sans(15, weight: .semibold))
                    .foregroundStyle(theme.ink)
                Spacer()
                Text(what)
                    .font(theme.sans(14))
                    .foregroundStyle(theme.inkSecondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            if !last {
                Rectangle().fill(theme.line).frame(height: 1).padding(.leading, 56)
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.9)) { step -= 1 }
                } label: {
                    MONUIcon(.chevL, size: 18)
                        .foregroundStyle(theme.ink)
                        .frame(width: 54, height: 54)
                        .background(theme.surface)
                        .clipShape(Circle())
                        .overlay { Circle().stroke(theme.line, lineWidth: 1) }
                }
                .buttonStyle(.monuPress)
            }

            Button {
                if step == stepCount - 1 {
                    store.completeSetup(vision: vision, dreams: dreams, habit: habit, monthGoals: goals, reminders: reminders)
                    onClose()
                } else {
                    hideKeyboard()
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.9)) { step += 1 }
                }
            } label: {
                Text(primaryTitle)
                    .font(theme.sans(16, weight: .bold))
                    .foregroundStyle(theme.accentInk)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(theme.accentColor)
                    .clipShape(Capsule())
            }
            .buttonStyle(.monuPress)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .padding(.top, 8)
    }

    private var primaryTitle: String {
        switch step {
        case 0: "Let's begin"
        case stepCount - 1: "Start planning"
        default: currentStepEmpty ? "Skip" : "Next"
        }
    }

    private var currentStepEmpty: Bool {
        switch step {
        case 1: vision.isBlank
        case 2: dreams.allSatisfy(\.isBlank)
        case 3: habit.isBlank
        case 4: goals.allSatisfy(\.isBlank)
        default: false
        }
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// MARK: - Year recap

struct MONUYearRecapView: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    let year: Int
    let onClose: () -> Void

    @State private var reflection = MONUYearReflection()

    var body: some View {
        let recap = store.yearRecap(year)
        ZStack(alignment: .topTrailing) {
            MONUBackdrop()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 26) {
                    VStack(alignment: .leading, spacing: 4) {
                        MONUEyebrow(text: "Journey recap", accentTint: true)
                        Text(String(year))
                            .font(theme.serif(64, weight: .semibold))
                            .foregroundStyle(theme.ink)
                            .kerning(-1)
                        Text("Your year, one month at a time.")
                            .font(theme.serif(19).italic())
                            .foregroundStyle(theme.inkSecondary)
                    }
                    .padding(.top, 30)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        tile("\(recap.tasksDone)", "tasks finished", .check)
                        tile("\(recap.habitChecks)", "habit check-ins", .flame)
                        tile("\(recap.goalsMet)/\(recap.goalsSet)", "month goals met", .today)
                        tile("\(recap.weeksReviewed)", "weeks reviewed", .repeatIcon)
                    }

                    if !store.visionStatement.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            MONUEyebrow(text: "Your vision")
                            Text("“\(store.visionStatement)”")
                                .font(theme.serif(18).italic())
                                .foregroundStyle(theme.ink)
                                .lineSpacing(4)
                        }
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        MONURowHead(title: "Month by month")
                        VStack(spacing: 0) {
                            ForEach(recap.months) { month in
                                monthRow(month, last: month.month == 12)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 18) {
                        MONURowHead(title: "Close the year")
                        MONUPromptBlock(question: "What are you proudest of?", placeholder: "The moment you'll remember", text: $reflection.proud)
                        MONUPromptBlock(question: "What will you leave behind?", placeholder: "A habit, a worry, a story you tell yourself", text: $reflection.letGo)
                        MONUPromptBlock(question: "One word for \(String(year + 1))", placeholder: "Steady", text: $reflection.word)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 60)
            }
            .scrollDismissesKeyboard(.interactively)

            Button {
                store.setYearReflection(reflection, year: year)
                onClose()
            } label: {
                Text("Done")
                    .font(theme.sans(15, weight: .bold))
                    .foregroundStyle(theme.accentInk)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(theme.accentColor)
                    .clipShape(Capsule())
            }
            .buttonStyle(.monuPress)
            .padding(.trailing, 20)
            .padding(.top, 8)
        }
        .onAppear {
            reflection = store.rhythm.yearReflections[String(year)] ?? MONUYearReflection()
            store.markRecapSeen(year)
        }
        .onDisappear {
            store.setYearReflection(reflection, year: year)
        }
    }

    private func tile(_ value: String, _ label: String, _ icon: MONUIconName) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            MONUIcon(icon, size: 17).foregroundStyle(theme.accentText)
            Text(value)
                .font(theme.serif(28, weight: .semibold))
                .foregroundStyle(theme.ink)
            Text(label)
                .font(theme.sans(12.5))
                .foregroundStyle(theme.inkSecondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(theme.line, lineWidth: 1) }
    }

    private func monthRow(_ month: MONURecapMonth, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Circle()
                    .fill(month.isEmpty ? theme.lineStrong : theme.accentText)
                    .frame(width: 10, height: 10)
                    .padding(.top, 6)
                if !last {
                    Rectangle().fill(theme.lineStrong).frame(width: 1.5).frame(maxHeight: .infinity)
                }
            }
            .frame(width: 10)

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(month.name)
                        .font(theme.serif(18, weight: .semibold))
                        .foregroundStyle(month.isFuture ? theme.inkTertiary : theme.ink)
                    Spacer()
                    if month.tasksDone + month.habitChecks > 0 {
                        Text("\(month.tasksDone) tasks · \(month.habitChecks) check-ins")
                            .font(theme.sans(11.5))
                            .foregroundStyle(theme.inkTertiary)
                    }
                }

                ForEach(month.wins, id: \.self) { win in
                    Text(win)
                        .font(theme.serif(15.5).italic())
                        .foregroundStyle(theme.ink)
                }

                if !month.goals.isEmpty {
                    FlowChips(items: month.goals)
                }

                if month.isEmpty {
                    Text(month.isFuture ? "Still to come" : "A quiet month")
                        .font(theme.sans(13))
                        .foregroundStyle(theme.inkTertiary)
                }
            }
            .padding(.bottom, last ? 0 : 20)
        }
    }

    private struct FlowChips: View {
        @Environment(\.monuTheme) private var theme
        let items: [MONUGoal]

        var body: some View {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(items) { goal in
                    HStack(spacing: 6) {
                        Image(systemName: goal.done ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 12))
                            .foregroundStyle(goal.done ? theme.sage : theme.inkTertiary)
                        Text(goal.title)
                            .font(theme.sans(13))
                            .foregroundStyle(goal.done ? theme.inkSecondary : theme.inkTertiary)
                    }
                }
            }
        }
    }
}
