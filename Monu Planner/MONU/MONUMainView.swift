import SwiftUI

/// Root of the signed-in experience: four tabs, the floating capture button,
/// and every overlay sheet.
struct MONUMainView: View {
    @EnvironmentObject var authManager: AuthenticationManager
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = MONUStore()

    @State private var selectedTab: MONURedesignTab = {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-monuTab"), i + 1 < args.count,
           let tab = MONURedesignTab(rawValue: args[i + 1]) {
            return tab
        }
        #endif
        return .today
    }()
    @State private var todayScope: MONUTodayScope = {
        #if DEBUG
        if let raw = MONUDebugArgs.value("-monuScope"), let scope = MONUTodayScope(rawValue: raw) {
            return scope
        }
        #endif
        return .day
    }()
    @State private var showCapture = false
    @State private var showVisionEditor = false
    @State private var addSheet: MONUAddSheetKind?
    @State private var showFocus = false
    @State private var dayDetail: MONUDaySelection?
    @State private var showSetup = false
    @State private var showMonthGoals = false
    @State private var showReview = false
    @State private var recap: MONURecapSelection?

    struct MONURecapSelection: Identifiable {
        let year: Int
        var id: Int { year }
    }

    struct MONUDaySelection: Identifiable {
        let date: Date
        var id: TimeInterval { date.timeIntervalSince1970 }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            MONUBackdrop()

            screenContent

            MONUBottomTabBar(selectedTab: $selectedTab) {
                showCapture = true
            }

            if store.focusTitle != nil && !showFocus {
                focusResumeChip
            }
        }
        .overlay {
            // A strip of paper behind the status bar, so scrolled pages
            // don't run under the clock.
            GeometryReader { proxy in
                let top = proxy.safeAreaInsets.top
                LinearGradient(
                    stops: [
                        .init(color: store.theme.background, location: 0),
                        .init(color: store.theme.background, location: top / (top + 8)),
                        .init(color: store.theme.background.opacity(0), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: top + 8)
                .offset(y: -top)
            }
            .allowsHitTesting(false)
        }
        .overlay(alignment: .top) {
            if let message = store.syncError {
                syncErrorBanner(message)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: message) {
                        try? await Task.sleep(for: .seconds(5))
                        store.syncError = nil
                    }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: store.syncError)
        .environment(\.monuTheme, store.theme)
        .tint(store.theme.accentText)
        .preferredColorScheme(store.isDark ? .dark : .light)
        .task {
            await store.loadAll()
            // First launch with nothing planned yet: walk through setup.
            if !store.rhythm.setupDone, !store.rhythm.setupDeferred,
               store.visionStatement.isEmpty, store.dreams.isEmpty {
                showSetup = true
            }
            #if DEBUG
            // Screenshots: open one of the planning sheets on launch.
            switch MONUDebugArgs.value("-monuOpen") {
            case "review": showReview = true
            case "monthGoals": showMonthGoals = true
            default: break
            }
            #endif
        }
        .onChange(of: scenePhase) { _, phase in
            // Calendars change outside the app — refresh whenever we return.
            if phase == .active {
                Task {
                    await store.refreshEvents()
                    await store.syncReminderSwitches()
                    await store.syncPlan()
                }
            }
        }
        .sheet(isPresented: $showCapture) {
            MONUCaptureSheet(store: store) { showCapture = false }
                .environment(\.monuTheme, store.theme)
        }
        .sheet(item: $addSheet) { sheet in
            MONUAddSheet(store: store, sheet: sheet) { addSheet = nil }
                .environment(\.monuTheme, store.theme)
        }
        .sheet(isPresented: $showVisionEditor) {
            MONUVisionSheet(store: store) { showVisionEditor = false }
                .environment(\.monuTheme, store.theme)
        }
        .sheet(item: $dayDetail) { selection in
            MONUDaySheet(store: store, date: selection.date) { dayDetail = nil }
                .environment(\.monuTheme, store.theme)
        }
        .fullScreenCover(isPresented: $showSetup) {
            MONUSetupFlow(store: store) { showSetup = false }
                .environment(\.monuTheme, store.theme)
        }
        .sheet(isPresented: $showMonthGoals) {
            MONUMonthGoalsSheet(store: store) { showMonthGoals = false }
                .environment(\.monuTheme, store.theme)
        }
        .sheet(isPresented: $showReview) {
            MONUWeeklyReviewSheet(store: store) { showReview = false }
                .environment(\.monuTheme, store.theme)
        }
        .fullScreenCover(item: $recap) { selection in
            MONUYearRecapView(store: store, year: selection.year) { recap = nil }
                .environment(\.monuTheme, store.theme)
        }
        .fullScreenCover(isPresented: $showFocus) {
            MONUPomodoroOverlay(store: store) { showFocus = false }
                .environment(\.monuTheme, store.theme)
        }
    }

    private func openRhythm(_ prompt: MONURhythmPrompt) {
        switch prompt {
        case .setup: showSetup = true
        case .monthGoals: showMonthGoals = true
        case .weeklyReview: showReview = true
        case .yearRecap(let year): recap = MONURecapSelection(year: year)
        }
    }

    private func syncErrorBanner(_ message: String) -> some View {
        Button {
            store.syncError = nil
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.icloud")
                    .font(.system(size: 16, weight: .semibold))
                Text(message)
                    .font(store.theme.sans(13.5, weight: .semibold))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(hex: 0xC25B4A))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 18)
        .padding(.top, 6)
    }

    /// Floating pill above the tab bar while a focus session is minimized.
    private var focusResumeChip: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            Button {
                showFocus = true
            } label: {
                HStack(spacing: 8) {
                    MONUIcon(store.focusIsRunning ? .timer : (store.focusIsComplete ? .check : .play), size: 15)
                    Text(String(format: "%02d:%02d", store.focusRemaining / 60, store.focusRemaining % 60))
                        .font(store.theme.sans(14, weight: .bold))
                        .monospacedDigit()
                    Text(store.focusIsRunning ? "focusing" : (store.focusIsComplete ? "done" : "paused"))
                        .font(store.theme.sans(13, weight: .semibold))
                }
                .foregroundStyle(store.theme.accentInk)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(store.theme.accentColor)
                .clipShape(Capsule())
            }
            .buttonStyle(.monuPress)
        }
        .padding(.bottom, 108)
    }

    @ViewBuilder
    private var screenContent: some View {
        Group {
            switch selectedTab {
            case .today:
                TodayView(
                    store: store,
                    scope: $todayScope,
                    onAddTask: { addSheet = .task },
                    onAddHabit: { addSheet = .habit(dreamID: nil) },
                    onStartPomodoro: { task in
                        store.startFocus(task.title)
                        showFocus = true
                    },
                    onStartFocus: {
                        store.startFocus("Focus")
                        showFocus = true
                    },
                    onSelectDay: { dayDetail = MONUDaySelection(date: $0) },
                    onEditHabit: { addSheet = .editHabit($0) },
                    onEditTask: { addSheet = .editTask($0) },
                    onRhythm: openRhythm,
                    onEditMonthGoals: { showMonthGoals = true }
                )
            case .vision:
                VisionView(
                    store: store,
                    onAddDream: { addSheet = .dream },
                    onAddHabit: { addSheet = .habit(dreamID: $0) },
                    onEditVision: { showVisionEditor = true },
                    onRhythm: openRhythm,
                    onEditDream: { addSheet = .editDream($0) },
                    onEditHabit: { dreamHabit in
                        addSheet = .editHabit(MONUHabit(
                            id: dreamHabit.id,
                            title: dreamHabit.title,
                            icon: .spark,
                            done: dreamHabit.done,
                            streak: dreamHabit.streak,
                            weekDots: []
                        ))
                    }
                )
            case .bucket:
                BucketView(
                    store: store,
                    onAdd: { addSheet = .bucket(editing: nil) },
                    onEdit: { addSheet = .bucket(editing: $0) }
                )
            case .settings:
                SettingsView(store: store, authManager: authManager)
            }
        }
        .id(selectedTab)
        // A plain fade. .blurReplace scales the page while it swaps, and the
        // scroll view inside kept touch areas from mid-transition: after
        // switching tabs, tapping Sign out hit Delete account below it.
        .transition(.opacity)
        .animation(.easeOut(duration: 0.35), value: selectedTab)
    }
}

#Preview("MONU Main") {
    MONUMainView()
        .environmentObject(AuthenticationManager())
}

#if DEBUG
/// Launch arguments for screenshots and previews (`-monuScope Week`).
enum MONUDebugArgs {
    static func value(_ name: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
}
#endif
