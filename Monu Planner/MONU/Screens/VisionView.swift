import SwiftUI

struct VisionView: View {
    @Environment(\.monuTheme) private var theme
    @ObservedObject var store: MONUStore
    var onAddDream: () -> Void = {}
    var onAddHabit: (String) -> Void = { _ in }
    var onEditVision: () -> Void = {}
    var onRhythm: (MONURhythmPrompt) -> Void = { _ in }
    var onEditDream: (MONUDream) -> Void = { _ in }
    var onEditHabit: (MONUDreamHabit) -> Void = { _ in }
    @State private var openDreamID: String?
    @State private var showMandala: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-monuMandala")
        #else
        return false
        #endif
    }()
    @State private var mandalaDreamID: String?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.bottom, 18)

                visionCard
                    .padding(.bottom, 22)

                rhythmSection
                    .padding(.bottom, 24)

                dreamsHeader
                    .padding(.bottom, 12)

                Text(showMandala
                    ? "The Mandalart method — one intention in the center, eight supports around it."
                    : "Big dreams, built from small habits you can actually keep.")
                    .font(theme.sans(13.5))
                    .foregroundStyle(theme.inkSecondary)
                    .lineSpacing(4)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 14)

                Group {
                    if showMandala {
                        mandalaSection
                    } else {
                        VStack(spacing: 12) {
                            ForEach(store.dreams) { dream in
                                dreamCard(dream)
                            }

                            addDreamButton
                        }
                        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: store.dreams.count)
                    }
                }
                .transition(.blurReplace)
                .animation(.easeOut(duration: 0.35), value: showMandala)
            }
            .monuTopInset()
            .padding(.horizontal, 18)
            .padding(.bottom, MONULayout.bottomScrollInset)
        }
        .onAppear {
            if openDreamID == nil {
                openDreamID = store.dreams.first?.id
            }
        }
    }

    // MARK: - Planning rhythm

    private var rhythmSection: some View {
        let goals = store.currentMonthGoals
        let reviewed = store.rhythm.weekReviews[MONURhythm.weekKey(MONURhythm.reviewWeekStart())] != nil
        let year = Calendar.current.component(.year, from: Date())
        return VStack(alignment: .leading, spacing: 0) {
            MONURowHead(title: "Your rhythm", hint: "Year → month → week → day")
            MONUCard(padding: 4) {
                if !store.rhythm.setupDone {
                    rhythmRow(.compass, "Set up your year", "Vision, dreams, a habit, month goals") { onRhythm(.setup) }
                    rowDivider
                }
                rhythmRow(
                    .today,
                    "\(MONURhythm.monthName(Date())) goals",
                    goals.isEmpty ? "Not set yet" : "\(goals.filter(\.done).count) of \(goals.count) done"
                ) { onRhythm(.monthGoals) }
                rowDivider
                rhythmRow(
                    .repeatIcon,
                    "Weekly review",
                    reviewed ? "Done for \(MONURhythm.weekRangeLabel(MONURhythm.reviewWeekStart()))" : "Best on Sunday · 5 min"
                ) { onRhythm(.weeklyReview) }
                rowDivider
                rhythmRow(.spark, "\(String(year)) so far", "Your year, month by month") { onRhythm(.yearRecap(year: year)) }
            }
        }
    }

    private var rowDivider: some View {
        Rectangle().fill(theme.line).frame(height: 1).padding(.leading, 62)
    }

    private func rhythmRow(_ icon: MONUIconName, _ title: String, _ subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                MONUIconChip(icon: icon, tone: theme.accentText, size: 36, iconSize: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(theme.sans(15.5, weight: .semibold))
                        .foregroundStyle(theme.ink)
                    Text(subtitle)
                        .font(theme.sans(13))
                        .foregroundStyle(theme.inkSecondary)
                }
                Spacer()
                MONUIcon(.chevR, size: 16)
                    .foregroundStyle(theme.inkTertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            MONUEyebrow(text: "Vision · \(store.visionYear)", accentTint: true)
            Text("Who you're becoming")
                .font(theme.serif(30, weight: .medium))
                .foregroundStyle(theme.ink)
                .kerning(-0.3)
        }
        .padding(.top, 4)
    }

    private var visionCard: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: theme.isDark
                            ? [Color(hex: 0x2C271F), Color(hex: 0x232019)]
                            : [.white, theme.accentSoft],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(theme.line, lineWidth: 1)
                }
                .shadow(color: theme.cardShadow, radius: 15, x: 0, y: 10)

            MONUIcon(.spark, size: 120)
                .foregroundStyle(theme.accentSoft)
                .opacity(theme.isDark ? 0.3 : 0.7)
                .offset(x: 20, y: -30)

            VStack(alignment: .leading, spacing: 0) {
                MONUEyebrow(text: "My future vision", accentTint: true)
                Group {
                    if store.visionStatement.isEmpty {
                        Text("What does your best life look like? Write it down — it becomes your compass.")
                            .foregroundStyle(theme.inkSecondary)
                    } else {
                        Text("“\(store.visionStatement)”")
                            .foregroundStyle(theme.ink)
                    }
                }
                .font(theme.serif(23, weight: .medium))
                .italic()
                .lineSpacing(6)
                .padding(.top, 10)

                Button(action: onEditVision) {
                    HStack(spacing: 7) {
                        MONUIcon(.pencil, size: 14)
                        Text(store.visionStatement.isEmpty ? "Write your vision" : "Refine your vision")
                            .font(theme.sans(13, weight: .semibold))
                    }
                    .foregroundStyle(theme.inkSecondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(theme.isDark ? Color.white.opacity(0.07) : Color(hex: 0x2B2620).opacity(0.05))
                    .clipShape(Capsule())
                    .overlay { Capsule().stroke(theme.line, lineWidth: 1) }
                }
                .buttonStyle(.plain)
                .padding(.top, 16)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var dreamsHeader: some View {
        HStack(alignment: .center) {
            Text("Dreams in motion")
                .font(theme.serif(20, weight: .semibold))
                .foregroundStyle(theme.ink)
            Spacer()

            Button {
                withAnimation(.easeOut(duration: 0.35)) {
                    showMandala.toggle()
                    mandalaDreamID = nil
                }
            } label: {
                HStack(spacing: 5) {
                    MONUIcon(showMandala ? .listIcon : .grid, size: 14)
                    Text(showMandala ? "List" : "Mandala")
                        .font(theme.sans(12.5, weight: .bold))
                }
                .foregroundStyle(theme.accentText)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(theme.accentSoft)
                .clipShape(Capsule())
                .overlay { Capsule().stroke(theme.accentColor.opacity(0.35), lineWidth: 1) }
            }
            .buttonStyle(.monuPress)
            .sensoryFeedback(.selection, trigger: showMandala)
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Mandalart (曼陀羅思考法)

    private var mandalaSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let dreamID = mandalaDreamID,
               let dream = store.dreams.first(where: { $0.id == dreamID }) {
                Button {
                    withAnimation(.easeOut(duration: 0.3)) { mandalaDreamID = nil }
                } label: {
                    HStack(spacing: 5) {
                        MONUIcon(.chevL, size: 13)
                        Text("All dreams")
                            .font(theme.sans(13, weight: .semibold))
                    }
                    .foregroundStyle(theme.inkSecondary)
                }
                .buttonStyle(.monuPress)
                .padding(.horizontal, 4)

                MONUMandalaView(
                    centerTitle: dream.title,
                    centerSubtitle: dream.timeframe,
                    cells: dream.habits.map { habit in
                        MONUMandalaCell(
                            id: habit.id,
                            title: habit.title,
                            subtitle: "\(habit.streak)d streak",
                            done: habit.done
                        )
                    },
                    onCellTap: { store.toggleDreamHabit(dreamID: dream.id, habitID: $0.id) },
                    onEmptyTap: { onAddHabit(dream.id) }
                )

                Text("Tap a habit to check it off today. Tap + to add a support.")
                    .font(theme.sans(12))
                    .foregroundStyle(theme.inkTertiary)
                    .padding(.horizontal, 4)
            } else {
                MONUMandalaView(
                    centerTitle: "Vision \(String(store.visionYear))",
                    centerSubtitle: store.dreams.isEmpty ? "dream big" : "\(store.dreams.count) dreams",
                    cells: store.dreams.map { dream in
                        MONUMandalaCell(
                            id: dream.id,
                            title: dream.title,
                            subtitle: dream.timeframe,
                            progress: dream.progress
                        )
                    },
                    onCenterTap: onEditVision,
                    onCellTap: { cell in
                        withAnimation(.easeOut(duration: 0.3)) { mandalaDreamID = cell.id }
                    },
                    onEmptyTap: onAddDream
                )

                Text("Ohtani's grid: your vision at the center, eight dreams around it. Tap one to see its habits.")
                    .font(theme.sans(12))
                    .foregroundStyle(theme.inkTertiary)
                    .padding(.horizontal, 4)
            }
        }
        .animation(.easeOut(duration: 0.3), value: mandalaDreamID)
    }

    private func dreamCard(_ dream: MONUDream) -> some View {
        let isOpen = openDreamID == dream.id

        return MONUCard(padding: 0) {
            Button {
                withAnimation(.easeOut(duration: 0.42)) {
                    openDreamID = isOpen ? nil : dream.id
                }
            } label: {
                HStack(spacing: 14) {
                    MONUProgressRing(
                        value: dream.progress,
                        size: 48,
                        stroke: 5,
                        color: theme.accentText,
                        track: theme.isDark ? Color.white.opacity(0.1) : Color.black.opacity(0.06)
                    ) {
                        MONUIcon(dream.icon, size: 20)
                            .foregroundStyle(theme.accentText)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(dream.title)
                            .font(theme.sans(16.5, weight: .semibold))
                            .foregroundStyle(theme.ink)

                        HStack(spacing: 8) {
                            Text(dream.timeframe)
                            Circle().fill(theme.inkTertiary).frame(width: 3, height: 3)
                            Text("\(dream.habits.count) habits")
                        }
                        .font(theme.sans(12.5))
                        .foregroundStyle(theme.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    MONUIcon(.chevD, size: 18)
                        .foregroundStyle(theme.inkTertiary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .padding(16)
            }
            .buttonStyle(.plain)

            if isOpen {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        MONUEyebrow(text: "Why this matters")
                        Text(dream.why)
                            .font(theme.serif(15.5))
                            .italic()
                            .foregroundStyle(theme.ink)
                            .lineSpacing(4)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.028))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(.bottom, 14)

                    MONUEyebrow(text: "Small doable habits")
                        .padding(.bottom, 10)

                    VStack(spacing: 8) {
                        ForEach(dream.habits) { habit in
                            dreamHabitRow(dreamID: dream.id, habit: habit)
                        }
                    }

                    HStack(spacing: 8) {
                        Button {
                            onAddHabit(dream.id)
                        } label: {
                            HStack(spacing: 9) {
                                MONUIcon(.plus, size: 15)
                                Text("Add a doable habit")
                                    .font(theme.sans(13.5, weight: .bold))
                            }
                            .foregroundStyle(theme.isDark ? theme.accentColor : Color(hex: 0x7A4327))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 9)
                            .background(theme.accentSoft)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.monuPress)

                        Button {
                            onEditDream(dream)
                        } label: {
                            HStack(spacing: 6) {
                                MONUIcon(.pencil, size: 13)
                                Text("Edit")
                                    .font(theme.sans(13.5, weight: .bold))
                            }
                            .foregroundStyle(theme.inkSecondary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 9)
                            .background(theme.isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.monuPress)
                    }
                    .padding(.top, 13)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
        .clipped()
    }

    private func dreamHabitRow(dreamID: String, habit: MONUDreamHabit) -> some View {
        HStack(spacing: 12) {
            MONUCheckButton(done: habit.done, size: 24) {
                store.toggleDreamHabit(dreamID: dreamID, habitID: habit.id)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(habit.title)
                    .font(theme.sans(14.5, weight: .medium))
                    .foregroundStyle(habit.done ? theme.inkTertiary : theme.ink)
                    .strikethrough(habit.done)
                Text(habit.cadence)
                    .font(theme.sans(12))
                    .foregroundStyle(theme.inkTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 3) {
                MONUIcon(.flame, size: 13)
                Text("\(habit.streak)")
                    .font(theme.sans(12.5, weight: .bold))
            }
            .foregroundStyle(theme.accentText)
        }
        .contentShape(Rectangle())
        .contextMenu {
            Button {
                onEditHabit(habit)
            } label: {
                Label("Edit habit", systemImage: "pencil")
            }
            Button(role: .destructive) {
                store.deleteHabit(habit.id)
            } label: {
                Label("Delete habit", systemImage: "trash")
            }
        }
    }

    private var addDreamButton: some View {
        Button(action: onAddDream) {
            HStack(spacing: 10) {
                MONUIcon(.plus, size: 18)
                Text("Add a dream")
                    .font(theme.sans(15, weight: .semibold))
            }
            .foregroundStyle(theme.inkSecondary)
            .frame(maxWidth: .infinity)
            .padding(16)
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.6, dash: [6, 4]))
                    .foregroundStyle(theme.lineStrong)
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview("Vision Redesign") {
    struct PreviewWrapper: View {
        @StateObject private var store = MONUStore()
        var body: some View {
            VisionView(store: store)
                .background(store.theme.background)
                .environment(\.monuTheme, store.theme)
        }
    }
    return PreviewWrapper()
}
