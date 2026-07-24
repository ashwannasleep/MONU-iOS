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
    @State private var todayScope: MONUTodayScope = .day
    @State private var showCapture = false
    @State private var showVisionEditor = false
    @State private var addSheet: MONUAddSheetKind?
    @State private var showFocus = false
    @State private var dayDetail: MONUDaySelection?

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
        .environment(\.monuTheme, store.theme)
        .preferredColorScheme(store.isDark ? .dark : .light)
        .task {
            await store.loadAll()
        }
        .onChange(of: scenePhase) { _, phase in
            // Calendars change outside the app — refresh whenever we return.
            if phase == .active {
                Task { await store.refreshEvents() }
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
        .fullScreenCover(isPresented: $showFocus) {
            MONUPomodoroOverlay(store: store) { showFocus = false }
                .environment(\.monuTheme, store.theme)
        }
    }

    /// Floating pill above the tab bar while a focus session is minimized.
    private var focusResumeChip: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            Button {
                showFocus = true
            } label: {
                HStack(spacing: 8) {
                    MONUIcon(store.focusIsRunning ? .timer : .play, size: 15)
                    Text(String(format: "%02d:%02d", store.focusRemaining / 60, store.focusRemaining % 60))
                        .font(store.theme.sans(14, weight: .bold))
                        .monospacedDigit()
                    Text(store.focusIsRunning ? "focusing" : "paused")
                        .font(store.theme.sans(13, weight: .semibold))
                }
                .foregroundStyle(store.theme.accentInk)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(store.theme.accentColor)
                .clipShape(Capsule())
                .shadow(color: store.theme.accentColor.opacity(0.45), radius: 10, x: 0, y: 5)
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
                        store.startFocus("Deep focus — one thing at a time")
                        showFocus = true
                    },
                    onSelectDay: { dayDetail = MONUDaySelection(date: $0) },
                    onEditHabit: { addSheet = .editHabit($0) }
                )
            case .vision:
                VisionView(
                    store: store,
                    onAddDream: { addSheet = .dream },
                    onAddHabit: { addSheet = .habit(dreamID: $0) },
                    onEditVision: { showVisionEditor = true },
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
        .transition(.blurReplace)
        .animation(.easeOut(duration: 0.35), value: selectedTab)
    }
}

#Preview("MONU Main") {
    MONUMainView()
        .environmentObject(AuthenticationManager())
}
