import Foundation
import SwiftUI
import Amplify
import UserNotifications
import WidgetKit

// MARK: - View models

enum MONUTaskPriority: String {
    case high, med, low

    var color: Color {
        switch self {
        case .high: Color(hex: 0xC25B4A)
        case .med: Color(hex: 0xC99A4C)
        case .low: Color(hex: 0x241F18).opacity(0.08)
        }
    }
}

struct MONUEvent: Identifiable {
    let id: String
    let time: String
    let title: String
    let color: Color
    let source: String
}

struct MONUHabit: Identifiable {
    let id: String
    var title: String
    var icon: MONUIconName
    var done: Bool
    var streak: Int
    var weekDots: [Bool]
}

struct MONUTask: Identifiable {
    let id: String
    var title: String
    var time: String?
    var priority: MONUTaskPriority
    var done: Bool
    var pomo: Bool
}

/// One row of the Week spread.
struct MONUWeekPageDay: Identifiable {
    let id: String
    let date: Date
    let isToday: Bool
    let tasks: [MONUTask]
    let events: [MONUEvent]
}

struct MONUMonthCell: Identifiable {
    let id = UUID()
    let day: Int?
    let isToday: Bool
    let progress: Double
    let hasDot: Bool
    var hasEvent: Bool = false
    var tasks: Int = 0
    var tasksDone: Int = 0
}

struct MONUMonthTask: Identifiable {
    let id: String
    let dayLabel: String
    let title: String
    let done: Bool
    let priority: MONUTaskPriority
}

struct MONUDreamHabit: Identifiable {
    let id: String
    var title: String
    var cadence: String
    var streak: Int
    var done: Bool
}

struct MONUDream: Identifiable {
    let id: String
    var title: String
    var icon: MONUIconName
    var timeframe: String
    var progress: Double
    var why: String
    var habits: [MONUDreamHabit]
}

enum MONUBucketCategory: String, CaseIterable, Identifiable {
    case need = "Need"
    case want = "Want"
    case adventure = "Adventure"
    case growth = "Growth"

    var id: String { rawValue }

    var tone: Color {
        switch self {
        case .need: Color(hex: 0x5C7C8C)
        case .want: Color(hex: 0x8A6480)
        case .adventure: Color(hex: 0xB07A3C)
        case .growth: Color(hex: 0x71875F)
        }
    }

    var icon: MONUIconName {
        switch self {
        case .need: .bag
        case .want: .heart
        case .adventure: .mountain
        case .growth: .seed
        }
    }
}

struct MONUBucketItem: Identifiable {
    let id: String
    var title: String
    var category: MONUBucketCategory
    var note: String?
    var done: Bool
}

enum MONUCaptureKind: String, CaseIterable {
    case idea = "Idea"
    case task = "Task"
    case dream = "Dream"

    var icon: MONUIconName {
        switch self {
        case .idea: .bulb
        case .task: .check
        case .dream: .spark
        }
    }
}

struct MONUCapture: Identifiable {
    let id: String
    let text: String
    let kind: MONUCaptureKind
}

/// Extra dream fields packed into `FutureGoal.category` as JSON, so the
/// existing GraphQL schema keeps working without a migration.
private struct MONUDreamMeta: Codable {
    var tf: String
    var why: String
    var icon: String

    static func decode(_ raw: String) -> MONUDreamMeta? {
        guard raw.hasPrefix("{"), let data = raw.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(MONUDreamMeta.self, from: data)
    }

    func encoded() -> String {
        guard let data = try? JSONEncoder().encode(self) else { return "{}" }
        return String(data: data, encoding: .utf8) ?? "{}"
    }
}

// MARK: - Store

@MainActor
final class MONUStore: ObservableObject {
    // Profile & derived headline stats
    @Published var name: String = ""
    @Published var email: String = ""
    @Published var dateLabel: String = ""
    @Published var streak: Int = 0
    @Published var visionYear: Int = Calendar.current.component(.year, from: Date())
    @Published var visionStatement: String {
        didSet {
            UserDefaults.standard.set(visionStatement, forKey: "monu_vision_statement")
            planDidChange()
        }
    }

    // Settings
    @Published var appleLinked: Bool {
        didSet { UserDefaults.standard.set(appleLinked, forKey: "monu_apple_cal_linked") }
    }
    @Published var googleLinked: Bool {
        didSet { UserDefaults.standard.set(googleLinked, forKey: "monu_google_cal_linked") }
    }
    /// Opt-in: new timed tasks also become Apple Calendar events.
    @Published var pushTasksToCalendar: Bool {
        didSet { UserDefaults.standard.set(pushTasksToCalendar, forKey: "monu_push_tasks_cal") }
    }
    @Published var pomoOn: Bool {
        didSet { UserDefaults.standard.set(pomoOn, forKey: "monu_pomo_on") }
    }
    @Published var remindOn: Bool {
        didSet { UserDefaults.standard.set(remindOn, forKey: "monu_remind_on") }
    }
    @Published var isDark: Bool {
        didSet { UserDefaults.standard.set(isDark, forKey: "isDarkMode") }
    }
    @Published var accentName: MONUAccentName {
        didSet { UserDefaults.standard.set(accentName.rawValue, forKey: "selectedThemeColor") }
    }

    var calLinked: Bool { appleLinked || googleLinked }

    // Planning rhythm (yearly setup → monthly goals → weekly review → daily).
    // Saved on-device and mirrored to the account (see MONUPlanSync.swift).
    /// True while showing seeded marketing data — nothing is written to disk.
    var isPreviewData = false
    @Published var rhythm: MONURhythmState {
        didSet {
            guard !isPreviewData else { return }
            rhythm.save()
            planDidChange()
        }
    }
    var planRecord: YearlyGoal?
    var planPushTask: Task<Void, Never>?
    var isApplyingRemotePlan = false
    var planPulled = false
    var isSyncingPlan = false
    var isPushingPlan = false
    var planPushPending = false
    @Published var rhythmRemindersOn: Bool {
        didSet { UserDefaults.standard.set(rhythmRemindersOn, forKey: "monu_rhythm_reminders") }
    }

    // Data
    @Published var events: [MONUEvent] = []
    /// Calendar events for the visible week + month, keyed by "yyyy-MM-dd".
    @Published var eventsByDay: [String: [MONUEvent]] = [:]
    @Published var habits: [MONUHabit] = []
    @Published var tasks: [MONUTask] = []
    @Published var monthName: String = ""
    @Published var monthYear: Int = Calendar.current.component(.year, from: Date())
    @Published var monthCells: [MONUMonthCell] = []
    /// Which month the Month view is looking at (any day within it).
    @Published var displayedMonth: Date = Date()
    @Published var dreams: [MONUDream] = []
    @Published var bucket: [MONUBucketItem] = []
    @Published var captures: [MONUCapture] = []
    @Published var isLoading = false

    // Backing Amplify records (kept so edits can round-trip)
    private(set) var apiTasks: [DailyTask] = []
    private(set) var apiHabits: [Habit] = []
    private(set) var apiGoals: [FutureGoal] = []
    private(set) var apiBucket: [BucketItem] = []
    private var apiCaptures: [FocusTask] = []

    private let eventKit = EventKitProvider()
    private let googleCal = GoogleCalendarProvider()
    private let calendar = Calendar.current

    var theme: MONUTheme {
        MONUTheme(isDark: isDark, accentName: accentName)
    }

    var greeting: String {
        // Sample data is for screenshots, whose status bar reads 9:41.
        let hour = isPreviewData ? 9 : calendar.component(.hour, from: Date())
        if hour < 12 { return "Good morning" }
        if hour < 18 { return "Good afternoon" }
        return "Good evening"
    }

    init() {
        let defaults = UserDefaults.standard
        visionStatement = defaults.string(forKey: "monu_vision_statement") ?? ""
        rhythm = MONURhythmState.load()
        rhythmRemindersOn = defaults.bool(forKey: "monu_rhythm_reminders")
        appleLinked = defaults.bool(forKey: "monu_apple_cal_linked")
        googleLinked = defaults.bool(forKey: "monu_google_cal_linked")
        pushTasksToCalendar = defaults.bool(forKey: "monu_push_tasks_cal")
        pomoOn = defaults.object(forKey: "monu_pomo_on") as? Bool ?? true
        remindOn = defaults.bool(forKey: "monu_remind_on")
        isDark = defaults.bool(forKey: "isDarkMode")
        accentName = MONUAccentName(rawValue: defaults.string(forKey: "selectedThemeColor") ?? "") ?? .blue
        let savedMinutes = defaults.integer(forKey: "monu_focus_minutes")
        focusTotal = (savedMinutes > 0 ? savedMinutes : 25) * 60

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = "EEEE, MMMM d"
        dateLabel = formatter.string(from: Date())
        monthName = calendar.monthSymbols[calendar.component(.month, from: Date()) - 1]
    }

    // MARK: Loading

    func loadAll() async {
        isLoading = true

        #if DEBUG
        // Marketing/preview only: populate the UI with representative content
        // so screenshots aren't empty. Gated behind a debug launch argument,
        // so it can never appear for real users.
        if ProcessInfo.processInfo.arguments.contains("-monuUIPreview") {
            seedPreviewData()
            isLoading = false
            return
        }
        #endif

        name = UserDefaults.standard.string(forKey: "monu_name") ?? ""
        email = UserDefaults.standard.string(forKey: "user_email") ?? ""

        async let taskList = fetchList(DailyTask.self)
        async let habitList = fetchList(Habit.self)
        async let goalList = fetchList(FutureGoal.self)
        async let bucketList = fetchList(BucketItem.self)
        async let captureList = fetchList(FocusTask.self)

        apiTasks = await taskList
        apiHabits = await habitList
        apiGoals = await goalList
        apiBucket = await bucketList
        apiCaptures = await captureList
        await syncPlan()

        rebuild()
        isLoading = false

        if calLinked {
            await refreshEvents()
        }
    }

    #if DEBUG
    /// Representative in-memory content for marketing screenshots. Writes
    /// nothing to the network — it only fills the local model arrays.
    private func seedPreviewData() {
        isPreviewData = true
        rhythm = MONURhythmState.previewSample()
        name = ""
        appleLinked = true

        let today = MONUStore.temporalDate(for: Date())
        func dayKeyLog(_ backDays: Int) -> String {
            var log: [String: Bool] = [:]
            for d in 0...backDays {
                if let date = calendar.date(byAdding: .day, value: -d, to: Date()) {
                    log[Self.dateKey(date)] = true
                }
            }
            return Self.encodeLog(log)
        }

        apiHabits = [
            Habit(name: "Morning walk", icon: "leaf", days: ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"], log: dayKeyLog(11)),
            Habit(name: "Read 10 pages", icon: "book", days: ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"], log: dayKeyLog(5)),
            Habit(name: "Meditate", icon: "sparkles", days: ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"], log: dayKeyLog(20)),
            Habit(name: "Run 3× a week", days: ["Mon","Wed","Sat"], plan: "dream:preview-dream-run", log: dayKeyLog(8)),
            Habit(name: "Stretch after runs", days: ["Mon","Wed","Sat"], plan: "dream:preview-dream-run"),
            Habit(name: "Sleep by 10:30", days: ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"], plan: "dream:preview-dream-run", log: dayKeyLog(3)),
            Habit(name: "Write 300 words", days: ["Mon","Tue","Wed","Thu","Fri"], plan: "dream:preview-dream-book", log: dayKeyLog(6)),
            Habit(name: "Outline one chapter", days: ["Sun"], plan: "dream:preview-dream-book"),
        ]

        apiTasks = [
            DailyTask(date: today, text: "Finish the vision board", time: "10:00 AM", duration: "high", order: 1, done: true),
            DailyTask(date: today, text: "Stretch for 10 minutes", time: "6:00 PM", duration: "low", order: 2, done: false),
            DailyTask(date: today, text: "Plan next week", duration: "med", order: 3, done: false),
        ]
        func day(_ offset: Int) -> Temporal.Date {
            MONUStore.temporalDate(for: calendar.date(byAdding: .day, value: offset, to: Date()) ?? Date())
        }
        apiTasks += [
            DailyTask(date: day(-6), text: "Call the dentist", duration: "low", order: 1, done: true),
            DailyTask(date: day(-4), text: "Draft chapter one", duration: "high", order: 1, done: true),
            DailyTask(date: day(-4), text: "Long run, 10 km", duration: "med", order: 2, done: true),
            DailyTask(date: day(-2), text: "Groceries", duration: "low", order: 1, done: false),
            DailyTask(date: day(2), text: "Mom's birthday dinner", time: "7:00 PM", duration: "high", order: 1, done: false),
            DailyTask(date: day(5), text: "Book flights", duration: "med", order: 1, done: false),
            DailyTask(date: day(5), text: "Edit chapter one", duration: "med", order: 2, done: false),
            DailyTask(date: day(11), text: "Year in review", duration: "high", order: 1, done: false),
        ]

        apiGoals = [
            FutureGoal(id: "preview-dream-run", category: "{\"tf\":\"By October\",\"why\":\"I want to finish something hard.\",\"icon\":\"mountain\"}", title: "Run a half marathon", done: false),
            FutureGoal(id: "preview-dream-book", category: "{\"tf\":\"This year\",\"why\":\"I have wanted to since I was a kid.\",\"icon\":\"note\"}", title: "Write my first book", done: false),
            FutureGoal(id: "preview-dream-japanese", category: "{\"tf\":\"By summer\",\"why\":\"\",\"icon\":\"compass\"}", title: "Speak basic Japanese", done: false),
            FutureGoal(id: "preview-dream-kyoto", category: "{\"tf\":\"Spring\",\"why\":\"\",\"icon\":\"heart\"}", title: "Take Mom to Kyoto", done: false),
            FutureGoal(id: "preview-dream-home", category: "{\"tf\":\"In two years\",\"why\":\"\",\"icon\":\"seed\"}", title: "Save for a home", done: false),
            FutureGoal(id: "preview-dream-cook", category: "{\"tf\":\"This year\",\"why\":\"\",\"icon\":\"leaf\"}", title: "Cook most nights", done: false),
        ]

        apiBucket = [
            BucketItem(text: "See the northern lights", category: "Adventure", link: "Iceland, winter", done: false),
            BucketItem(text: "Learn to surf", category: "Growth", link: "Start this summer", done: false),
        ]

        visionStatement = "Healthy and rested. Doing work I'm proud of, with time for the people I love."
        rebuild()

        // Drive the Today list directly so previews are deterministic
        // regardless of the Temporal.Date timezone boundary.
        tasks = [
            MONUTask(id: "p1", title: "Finish the vision board", time: "10:00 AM", priority: .high, done: true, pomo: false),
            MONUTask(id: "p2", title: "Stretch for 10 minutes", time: "6:00 PM", priority: .low, done: false, pomo: true),
            MONUTask(id: "p3", title: "Plan next week", time: nil, priority: .med, done: false, pomo: true),
        ]
        streak = 21

        // A few calendar entries, so the schedule isn't empty and nothing
        // asks for real calendar access.
        func event(_ id: String, _ time: String, _ title: String, _ hex: UInt) -> MONUEvent {
            MONUEvent(id: id, time: time, title: title, color: Color(hex: hex), source: "Calendar")
        }
        func key(_ offset: Int) -> String {
            Self.dateKey(calendar.date(byAdding: .day, value: offset, to: Date()) ?? Date())
        }
        eventsByDay = [
            key(0): [event("e1", "9:30 AM", "Design review", 0x5C7C8C),
                     event("e2", "12:30 PM", "Lunch with Lena", 0x71875F)],
            key(1): [event("e3", "8:00 AM", "Dentist", 0x8A6480)],
            key(3): [event("e4", "6:30 PM", "Yoga", 0x71875F)],
        ]
        events = eventsByDay[key(0)] ?? []
        buildMonth()
    }
    #endif

    private func fetchList<M: Model>(_ type: M.Type) async -> [M] {
        await fetchListIfOK(type) ?? []
    }

    /// nil when the fetch failed (offline, auth, GraphQL error) — callers
    /// can then keep what they have instead of showing an empty list.
    private func fetchListIfOK<M: Model>(_ type: M.Type) async -> [M]? {
        do {
            return try await MONUAPI.listAll(type)
        } catch {
            print("⚠️ MONUStore fetch \(type) failed: \(error)")
        }
        return nil
    }

    // MARK: Saving

    /// Set when a save fails; the main view shows it as a banner.
    @Published var syncError: String?
    private var isResyncing = false

    /// Sends a change to the server. The UI has already been updated
    /// optimistically, so on failure tell the user and reload what the
    /// server actually has, rather than leaving a change on screen that
    /// will vanish on the next launch.
    private func persist<M: Model>(_ request: GraphQLRequest<M>) {
        Task {
            do {
                // GraphQL errors come back as `.failure`, not as a throw.
                let result = try await Amplify.API.mutate(request: request)
                if case .failure(let error) = result { throw error }
            } catch {
                print("⚠️ MONUStore save failed: \(error)")
                syncError = "Couldn't save your change. Check your connection and try again."
                await resyncFromServer()
            }
        }
    }

    private func resyncFromServer() async {
        guard !isResyncing else { return }
        isResyncing = true
        defer { isResyncing = false }
        // All-or-nothing: if we're offline, keep the current screen rather
        // than blanking it.
        guard let tasks = await fetchListIfOK(DailyTask.self),
              let habits = await fetchListIfOK(Habit.self),
              let goals = await fetchListIfOK(FutureGoal.self),
              let bucket = await fetchListIfOK(BucketItem.self),
              let captures = await fetchListIfOK(FocusTask.self) else { return }
        apiTasks = tasks
        apiHabits = habits
        apiGoals = goals
        apiBucket = bucket
        apiCaptures = captures
        rebuild()
    }

    /// Recomputes every published view model from the backing records.
    private func rebuild() {
        let todayKey = Self.dateKey(Date())

        tasks = apiTasks
            .filter { calendar.isDateInToday($0.localDay) }
            .sorted { Self.taskSortKey($0) < Self.taskSortKey($1) }
            .map { api in
                MONUTask(
                    id: api.id,
                    title: api.text,
                    time: api.time?.isEmpty == false ? api.time : nil,
                    priority: MONUTaskPriority(rawValue: api.duration ?? "") ?? .med,
                    done: api.done ?? false,
                    pomo: !(api.done ?? false)
                )
            }

        // Every habit is checked off on Today, including the ones attached to
        // a dream (setup's daily habit is one). Vision shows them again under
        // their dream.
        habits = apiHabits
            .map { api in
                let log = Self.parseLog(api.log)
                return MONUHabit(
                    id: api.id,
                    title: api.name,
                    icon: Self.habitIcon(api.icon),
                    done: log[todayKey] == true,
                    streak: Self.streak(in: log),
                    weekDots: weekDots(from: log)
                )
            }

        dreams = apiGoals
            .sorted { ($0.createdAt?.foundationDate ?? .distantPast) > ($1.createdAt?.foundationDate ?? .distantPast) }
            .map { goal in
                let meta = MONUDreamMeta.decode(goal.category)
                let linked = apiHabits
                    .filter { $0.plan == "dream:\(goal.id)" }
                    .map { api -> MONUDreamHabit in
                        let log = Self.parseLog(api.log)
                        return MONUDreamHabit(
                            id: api.id,
                            title: api.name,
                            cadence: Self.cadence(from: api.days),
                            streak: Self.streak(in: log),
                            done: log[todayKey] == true
                        )
                    }
                return MONUDream(
                    id: goal.id,
                    title: goal.title,
                    icon: MONUIconName(rawValue: meta?.icon ?? "") ?? .spark,
                    timeframe: meta?.tf ?? "Someday",
                    progress: Self.dreamProgress(done: goal.done ?? false, habits: linked),
                    why: meta?.why ?? (meta == nil && !goal.category.isEmpty ? goal.category : ""),
                    habits: linked
                )
            }

        bucket = apiBucket
            .sorted { ($0.createdAt?.foundationDate ?? .distantPast) > ($1.createdAt?.foundationDate ?? .distantPast) }
            .map { api in
                MONUBucketItem(
                    id: api.id,
                    title: api.text,
                    category: MONUBucketCategory(rawValue: api.category ?? "") ?? .want,
                    note: api.link?.isEmpty == false ? api.link : nil,
                    done: api.done ?? false
                )
            }

        captures = apiCaptures
            .filter { !($0.done ?? false) }
            .sorted { ($0.createdAt?.foundationDate ?? .distantPast) > ($1.createdAt?.foundationDate ?? .distantPast) }
            .map { MONUCapture(id: $0.id, text: $0.title, kind: .idea) }

        rebuildDerived()
    }

    private func rebuildDerived() {
        streak = overallStreak()
        buildMonth()
        publishWidgetSnapshot()
    }

    /// Every task dated in the current month, in date order — the Month
    /// view's to-do list.
    var monthTasks: [MONUMonthTask] {
        guard let month = calendar.dateInterval(of: .month, for: displayedMonth) else { return [] }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return apiTasks
            .filter { month.contains($0.localDay) }
            .sorted {
                let l = $0.localDay, r = $1.localDay
                return l == r ? Self.taskSortKey($0) < Self.taskSortKey($1) : l < r
            }
            .map { api in
                MONUMonthTask(
                    id: api.id,
                    dayLabel: formatter.string(from: api.localDay),
                    title: api.text,
                    done: api.done ?? false,
                    priority: MONUTaskPriority(rawValue: api.duration ?? "") ?? .med
                )
            }
    }

    /// Every task dated in the current week, in date order — the Week
    /// view's to-do list. Uses the weekday name as the day label.
    /// This week, day by day, for the Week spread.
    var weekPage: [MONUWeekPageDay] {
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        return (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else { return nil }
            let key = Self.dateKey(day)
            let dayTasks = apiTasks
                .filter { calendar.isDate($0.localDay, inSameDayAs: day) }
                .sorted { Self.taskSortKey($0) < Self.taskSortKey($1) }
                .map { api in
                    MONUTask(
                        id: api.id,
                        title: api.text,
                        time: api.time?.isEmpty == false ? api.time : nil,
                        priority: MONUTaskPriority(rawValue: api.duration ?? "") ?? .med,
                        done: api.done ?? false,
                        pomo: false
                    )
                }
            return MONUWeekPageDay(
                id: key,
                date: day,
                isToday: calendar.isDateInToday(day),
                tasks: dayTasks,
                events: eventsByDay[key] ?? []
            )
        }
    }

    /// "December 6 – 12", or "Nov 29 – Dec 5" across a month boundary.
    var weekRangeTitle: String {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: Date()),
              let end = calendar.date(byAdding: .day, value: 6, to: week.start) else { return "This week" }
        let start = week.start
        if calendar.isDate(start, equalTo: end, toGranularity: .month) {
            return "\(start.formatted(.dateTime.month(.wide).day())) – \(end.formatted(.dateTime.day()))"
        }
        return "\(start.formatted(.dateTime.month(.abbreviated).day())) – \(end.formatted(.dateTime.month(.abbreviated).day()))"
    }

    /// Mirrors today's numbers into the shared App Group so the home-screen
    /// widget stays current. The Codable shape is duplicated in
    /// MonuWidget/MonuWidget.swift — keep the two in sync.
    private func publishWidgetSnapshot() {
        struct Snapshot: Codable {
            var date: String
            var tasksDone: Int
            var tasksTotal: Int
            var habitsDone: Int
            var habitsTotal: Int
            var streak: Int
            var accent: String
            var isDark: Bool
            var topTasks: [SnapshotTask]

            struct SnapshotTask: Codable {
                var t: String
                var d: Bool
            }
        }

        guard let defaults = UserDefaults(suiteName: "group.com.ashleychang.monuplanner") else { return }
        let snapshot = Snapshot(
            date: Self.dateKey(Date()),
            tasksDone: tasks.filter(\.done).count,
            tasksTotal: tasks.count,
            habitsDone: habits.filter(\.done).count,
            habitsTotal: habits.count,
            streak: streak,
            accent: accentName.rawValue,
            isDark: isDark,
            topTasks: tasks.prefix(3).map { .init(t: $0.title, d: $0.done) }
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: "monu_widget_snapshot")
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    // MARK: Tasks

    func toggleTask(_ id: String) {
        guard let j = apiTasks.firstIndex(where: { $0.id == id }) else { return }
        apiTasks[j].done = !(apiTasks[j].done ?? false)
        let record = apiTasks[j]
        rebuild()
        persist(.update(record))
    }

    func addTask(_ title: String, priority: MONUTaskPriority, on date: Date = Date(), time: String? = nil) {
        let record = DailyTask(
            date: MONUStore.temporalDate(for: date),
            text: title,
            time: time,
            duration: priority.rawValue,
            order: (apiTasks.compactMap(\.order).max() ?? 0) + 1,
            done: false
        )
        apiTasks.append(record)
        rebuild()
        persist(.create(record))
        mirrorToCalendarIfEnabled(taskID: record.id, title: title, date: date, time: time)
    }

    func updateTask(_ id: String, title: String, priority: MONUTaskPriority, time: String?) {
        guard let j = apiTasks.firstIndex(where: { $0.id == id }) else { return }
        let eventChanged = apiTasks[j].text != title || apiTasks[j].time != time
        apiTasks[j].text = title
        apiTasks[j].duration = priority.rawValue
        apiTasks[j].time = time
        let record = apiTasks[j]
        rebuild()
        persist(.update(record))
        // A task mirrored to Apple Calendar gets its event replaced, so the
        // calendar shows the new title and time.
        if eventChanged {
            removeMirroredEvent(taskID: id)
            mirrorToCalendarIfEnabled(taskID: id, title: title, date: record.localDay, time: time)
        }
    }

    func deleteTask(_ id: String) {
        guard let j = apiTasks.firstIndex(where: { $0.id == id }) else { return }
        let record = apiTasks.remove(at: j)
        rebuild()
        persist(.delete(record))
        removeMirroredEvent(taskID: id)
    }

    // MARK: Task → calendar mirroring (opt-in)

    /// taskID → Apple Calendar event identifier, so deleting a task also
    /// removes the event it created.
    private var taskEventMap: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: "monu_task_event_map") as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: "monu_task_event_map") }
    }

    private func mirrorToCalendarIfEnabled(taskID: String, title: String, date: Date, time: String?) {
        guard pushTasksToCalendar, appleLinked,
              let time, let start = Self.combine(date: date, time: time) else { return }
        Task {
            let event = CalendarEvent(
                title: title,
                start: start,
                end: start.addingTimeInterval(3600),
                provider: .apple
            )
            if let eventID = try? await eventKit.addReturningIdentifier(event) {
                taskEventMap[taskID] = eventID
                await refreshEvents()
            }
        }
    }

    private func removeMirroredEvent(taskID: String) {
        guard let eventID = taskEventMap[taskID] else { return }
        taskEventMap[taskID] = nil
        Task {
            let stub = CalendarEvent(id: eventID, title: "", start: Date(), end: Date(), provider: .apple)
            try? await eventKit.delete(stub)
            await refreshEvents()
        }
    }

    func togglePushTasks() {
        if pushTasksToCalendar {
            pushTasksToCalendar = false
        } else if appleLinked {
            pushTasksToCalendar = true
        } else {
            // Needs calendar access first — link Apple, then enable.
            Task {
                do {
                    try await eventKit.requestAuthorization()
                    appleLinked = true
                    pushTasksToCalendar = true
                    await refreshEvents()
                } catch {
                    print("⚠️ Apple Calendar authorization failed: \(error)")
                }
            }
        }
    }

    // MARK: Task time ("h:mm a") storage format

    /// Task times are stored as "h:mm a" text. Always write them with a fixed
    /// English locale so "AM"/"PM" survive any device language or region.
    nonisolated static let storedTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "h:mm a"
        return f
    }()

    /// Same pattern in the device locale — only for reading times saved by
    /// older builds that used the device locale (e.g. "上午10:00").
    nonisolated private static let legacyTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f
    }()

    /// Stored task time → (hour, minute), tolerant of legacy formats.
    nonisolated static func parseTaskTime(_ raw: String) -> (hour: Int, minute: Int)? {
        guard let parsed = storedTimeFormatter.date(from: raw) ?? legacyTimeFormatter.date(from: raw) else { return nil }
        let comps = Calendar.current.dateComponents([.hour, .minute], from: parsed)
        guard let hour = comps.hour, let minute = comps.minute else { return nil }
        return (hour, minute)
    }

    /// "h:mm a" + a calendar day → concrete Date.
    static func combine(date: Date, time: String) -> Date? {
        guard let t = parseTaskTime(time) else { return nil }
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        comps.hour = t.hour
        comps.minute = t.minute
        return Calendar.current.date(from: comps)
    }

    /// Timed tasks come first, in clock order; untimed keep manual order.
    private static func taskSortKey(_ api: DailyTask) -> (Int, Int) {
        if let raw = api.time, let t = parseTaskTime(raw) {
            return (t.hour * 60 + t.minute, api.order ?? 0)
        }
        return (Int.max, api.order ?? 0)
    }

    // MARK: Task dates (AWSDate)

    /// Amplify's `Temporal.Date` ignores the time zone it's given and keeps
    /// midnight *UTC* of whatever instant it receives, so passing a local
    /// date straight in shifts tasks onto the wrong day. These two helpers
    /// treat the stored value as a plain calendar day (year-month-day).
    nonisolated private static let gregorianUTC: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    nonisolated private static var gregorianLocal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }

    /// Local calendar day → the AWSDate for that same year-month-day.
    nonisolated static func temporalDate(for localDate: Date) -> Temporal.Date {
        let comps = gregorianLocal.dateComponents([.year, .month, .day], from: localDate)
        let utcMidnight = gregorianUTC.date(from: comps) ?? localDate
        return Temporal.Date(utcMidnight, timeZone: .utc)
    }

    /// AWSDate → local midnight of that same year-month-day.
    nonisolated static func localDay(_ date: Temporal.Date) -> Date {
        let comps = gregorianUTC.dateComponents([.year, .month, .day], from: date.foundationDate)
        return gregorianLocal.date(from: comps) ?? date.foundationDate
    }

    /// Tasks scheduled on any calendar day — powers the tappable dates.
    func tasks(on date: Date) -> [MONUTask] {
        apiTasks
            .filter { calendar.isDate($0.localDay, inSameDayAs: date) }
            .sorted { Self.taskSortKey($0) < Self.taskSortKey($1) }
            .map { api in
                MONUTask(
                    id: api.id,
                    title: api.text,
                    time: api.time?.isEmpty == false ? api.time : nil,
                    priority: MONUTaskPriority(rawValue: api.duration ?? "") ?? .med,
                    done: api.done ?? false,
                    pomo: !(api.done ?? false)
                )
            }
    }

    // MARK: Habits

    func toggleHabit(_ id: String) {
        guard let j = apiHabits.firstIndex(where: { $0.id == id }) else { return }
        var log = Self.parseLog(apiHabits[j].log)
        let key = Self.dateKey(Date())
        log[key] = !(log[key] ?? false)
        apiHabits[j].log = Self.encodeLog(log)
        let record = apiHabits[j]
        rebuild()
        persist(.update(record))
    }

    func toggleDreamHabit(dreamID: String, habitID: String) {
        toggleHabit(habitID)
    }

    func updateHabit(_ id: String, title: String) {
        guard let j = apiHabits.firstIndex(where: { $0.id == id }) else { return }
        apiHabits[j].name = title
        let record = apiHabits[j]
        rebuild()
        persist(.update(record))
    }

    func deleteHabit(_ id: String) {
        guard let j = apiHabits.firstIndex(where: { $0.id == id }) else { return }
        let record = apiHabits.remove(at: j)
        rebuild()
        persist(.delete(record))
    }

    /// Adds a daily habit, shown on Today. Pass a `dreamID` to also list it
    /// under that dream on Vision.
    func addHabit(_ title: String, dreamID: String?) {
        let record = Habit(
            name: title,
            icon: "sparkles",
            days: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"],
            plan: dreamID.map { "dream:\($0)" } ?? "",
            log: "{}"
        )
        apiHabits.append(record)
        rebuild()
        persist(.create(record))
    }

    // MARK: Dreams

    @discardableResult
    func addDream(_ title: String, timeframe: String) -> String {
        let meta = MONUDreamMeta(tf: timeframe.isEmpty ? "Someday" : timeframe, why: "", icon: "spark")
        let record = FutureGoal(category: meta.encoded(), title: title, done: false)
        apiGoals.append(record)
        rebuild()
        persist(.create(record))
        return record.id
    }

    func updateDream(_ id: String, title: String, timeframe: String, why: String) {
        guard let j = apiGoals.firstIndex(where: { $0.id == id }) else { return }
        var meta = MONUDreamMeta.decode(apiGoals[j].category)
            ?? MONUDreamMeta(tf: "Someday", why: "", icon: "spark")
        meta.tf = timeframe.isEmpty ? "Someday" : timeframe
        meta.why = why
        apiGoals[j].title = title
        apiGoals[j].category = meta.encoded()
        let record = apiGoals[j]
        rebuild()
        persist(.update(record))
    }

    /// Removes a dream and the habits that belonged to it.
    func deleteDream(_ id: String) {
        guard let j = apiGoals.firstIndex(where: { $0.id == id }) else { return }
        let record = apiGoals.remove(at: j)
        let orphans = apiHabits.filter { $0.plan == "dream:\(id)" }
        apiHabits.removeAll { $0.plan == "dream:\(id)" }
        rebuild()
        persist(.delete(record))
        for habit in orphans {
            persist(.delete(habit))
        }
    }

    // MARK: Bucket

    func toggleBucket(_ id: String) {
        guard let i = bucket.firstIndex(where: { $0.id == id }),
              let j = apiBucket.firstIndex(where: { $0.id == id }) else { return }
        bucket[i].done.toggle()
        apiBucket[j].done = bucket[i].done
        let record = apiBucket[j]
        persist(.update(record))
    }

    func addBucket(_ title: String, category: MONUBucketCategory, note: String) {
        let record = BucketItem(text: title, category: category.rawValue, link: note.isEmpty ? nil : note, done: false)
        apiBucket.append(record)
        rebuild()
        persist(.create(record))
    }

    func updateBucket(_ id: String, title: String, category: MONUBucketCategory, note: String) {
        guard let j = apiBucket.firstIndex(where: { $0.id == id }) else { return }
        apiBucket[j].text = title
        apiBucket[j].category = category.rawValue
        apiBucket[j].link = note.isEmpty ? nil : note
        let record = apiBucket[j]
        rebuild()
        persist(.update(record))
    }

    func deleteBucket(_ id: String) {
        guard let j = apiBucket.firstIndex(where: { $0.id == id }) else { return }
        let record = apiBucket.remove(at: j)
        rebuild()
        persist(.delete(record))
    }

    // MARK: Quick capture

    /// Tasks land on today, dreams land in Vision, ideas stay in the inbox.
    func addCapture(_ text: String, kind: MONUCaptureKind) {
        switch kind {
        case .task:
            addTask(text, priority: .med)
        case .dream:
            addDream(text, timeframe: "Someday")
        case .idea:
            let record = FocusTask(title: text, date: MONUStore.temporalDate(for: Date()), done: false)
            apiCaptures.append(record)
            rebuild()
            persist(.create(record))
        }
    }

    func deleteCapture(_ id: String) {
        guard let j = apiCaptures.firstIndex(where: { $0.id == id }) else { return }
        let record = apiCaptures.remove(at: j)
        rebuild()
        persist(.delete(record))
    }

    // MARK: Calendar

    func toggleApple() {
        if appleLinked {
            appleLinked = false
            Task { await refreshEvents() }
        } else {
            Task {
                do {
                    try await eventKit.requestAuthorization()
                    appleLinked = true
                    await refreshEvents()
                } catch {
                    print("⚠️ Apple Calendar authorization failed: \(error)")
                }
            }
        }
    }

    func toggleGoogle() {
        if googleLinked {
            googleLinked = false
            Task {
                await googleCal.disconnect()
                await refreshEvents()
            }
        } else {
            Task {
                do {
                    try await googleCal.requestAuthorization()
                    googleLinked = true
                    await refreshEvents()
                } catch {
                    print("⚠️ Google Calendar authorization failed: \(error)")
                }
            }
        }
    }

    func refreshEvents() async {
        // Preview data brings its own events and never asks for access.
        guard !isPreviewData else { return }
        guard calLinked else {
            events = []
            eventsByDay = [:]
            return
        }

        // Cover the whole visible week and the displayed month in one fetch.
        let now = Date()
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now),
              let month = calendar.dateInterval(of: .month, for: displayedMonth) else { return }
        let start = min(week.start, month.start)
        let end = max(week.end, month.end)

        var fetched: [CalendarEvent] = []
        if appleLinked {
            // The provider forgets its connection between launches; when
            // access is already granted this reconnects without any prompt.
            if !eventKit.isConnected {
                try? await eventKit.requestAuthorization()
            }
            fetched += (try? await eventKit.fetchEvents(from: start, to: end)) ?? []
        }
        if googleLinked {
            await googleCal.waitForInitialRestore()
            fetched += (try? await googleCal.fetchEvents(from: start, to: end)) ?? []
        }

        // Locale-aware short time: "2:00 PM" or "14:00", never a bare "2:00".
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        var byDay: [String: [MONUEvent]] = [:]
        for event in fetched.mergedDeduping().sorted(by: { $0.start < $1.start }) {
            let mapped = MONUEvent(
                id: event.id,
                time: event.isAllDay ? "All day" : formatter.string(from: event.start),
                title: event.title,
                color: event.provider == .google ? Color(hex: 0xC25B4A) : Color(hex: 0x5C7C8C),
                source: event.provider == .google ? "Google" : "Apple"
            )
            // Multi-day events appear on every day they cover (end exclusive).
            var day = calendar.startOfDay(for: event.start)
            let lastMoment = max(event.end, event.start)
            repeat {
                byDay[Self.dateKey(day), default: []].append(mapped)
                guard let next = calendar.date(byAdding: .day, value: 1, to: day), next < lastMoment, next < end else { break }
                day = next
            } while true
        }
        eventsByDay = byDay
        events = byDay[Self.dateKey(now)] ?? []
        buildMonth()
    }

    func events(on date: Date) -> [MONUEvent] {
        eventsByDay[Self.dateKey(date)] ?? []
    }

    // MARK: Focus session (Pomodoro)
    // Wall-clock based so it stays correct across backgrounding, and lives
    // in the store so closing the overlay doesn't kill the session.

    @Published var focusTitle: String?
    @Published var focusTotal: Int
    @Published var focusEndDate: Date?
    @Published var focusPausedRemaining: Int = 0

    /// The countdown reached zero (the session stays open to show "complete").
    var focusIsComplete: Bool {
        guard let end = focusEndDate else { return false }
        return end.timeIntervalSinceNow <= 0.5
    }

    var focusIsRunning: Bool { focusEndDate != nil && !focusIsComplete }

    var focusRemaining: Int {
        if let end = focusEndDate {
            return max(0, Int(end.timeIntervalSinceNow.rounded()))
        }
        return focusPausedRemaining
    }

    private static let focusNotificationID = "monu_focus_complete"

    func startFocus(_ title: String) {
        focusTitle = title
        focusPausedRemaining = focusTotal
        focusEndDate = Date().addingTimeInterval(TimeInterval(focusTotal))
        scheduleFocusNotification()
    }

    func pauseFocus() {
        guard focusIsRunning else { return }
        focusPausedRemaining = focusRemaining
        focusEndDate = nil
        cancelFocusNotification()
    }

    func resumeFocus() {
        guard focusTitle != nil, focusPausedRemaining > 0 else { return }
        focusEndDate = Date().addingTimeInterval(TimeInterval(focusPausedRemaining))
        scheduleFocusNotification()
    }

    /// Play button: pause/resume, or go again once a session has finished.
    func toggleFocus() {
        if focusIsRunning {
            pauseFocus()
        } else if focusIsComplete {
            startFocus(focusTitle ?? "Deep focus")
        } else {
            resumeFocus()
        }
    }

    func resetFocus() {
        focusPausedRemaining = focusTotal
        focusEndDate = nil
        cancelFocusNotification()
    }

    func endFocus() {
        focusTitle = nil
        focusEndDate = nil
        focusPausedRemaining = 0
        cancelFocusNotification()
    }

    /// Changing the length restarts the countdown at the new duration.
    func setFocusMinutes(_ minutes: Int) {
        UserDefaults.standard.set(minutes, forKey: "monu_focus_minutes")
        focusTotal = minutes * 60
        focusPausedRemaining = focusTotal
        if focusIsRunning {
            focusEndDate = Date().addingTimeInterval(TimeInterval(focusTotal))
            scheduleFocusNotification()
        } else if focusIsComplete {
            // A finished session goes back to "ready" at the new length.
            focusEndDate = nil
        }
    }

    /// Local notification for when the timer ends while MONU is in the
    /// background (in the foreground the overlay/chip show "complete").
    private func scheduleFocusNotification() {
        guard let end = focusEndDate else { return }
        let interval = end.timeIntervalSinceNow
        guard interval > 1 else { return }
        let title = focusTitle
        Task {
            let center = UNUserNotificationCenter.current()
            // Only prompts the first time; afterwards returns the saved choice.
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = "Focus session complete"
            content.body = title.map { "“\($0)” · time for a break." } ?? "Time for a break."
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            center.removePendingNotificationRequests(withIdentifiers: [Self.focusNotificationID])
            try? await center.add(UNNotificationRequest(identifier: Self.focusNotificationID, content: content, trigger: trigger))
        }
    }

    private func cancelFocusNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.focusNotificationID])
    }

    // MARK: Settings toggles

    func toggleDark() { isDark.toggle() }
    func setAccent(_ name: MONUAccentName) { accentName = name }
    func togglePomo() { pomoOn.toggle() }

    func toggleRemind() {
        if remindOn {
            remindOn = false
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["monu_daily_reminder"])
        } else {
            Task {
                let ok = await NotificationManager.shared.requestAuthorization()
                guard ok else { return }
                remindOn = true
                scheduleDailyReminder()
            }
        }
    }

    /// Notifications can be turned off in iOS Settings while MONU is closed;
    /// keep the switches honest instead of showing reminders that never come.
    func syncReminderSwitches() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        guard status == .denied else { return }
        if remindOn { remindOn = false }
        if rhythmRemindersOn { rhythmRemindersOn = false }
    }

    private func scheduleDailyReminder() {
        let content = UNMutableNotificationContent()
        content.title = "Today’s plan"
        content.body = "Take a minute to look at today’s tasks."
        content.sound = .default
        var comps = DateComponents()
        comps.hour = 8
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: "monu_daily_reminder", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: Derived stats

    /// Consecutive days (ending today, or yesterday if today is untouched)
    /// with at least one finished task or logged habit.
    private func overallStreak() -> Int {
        var doneDays = Set<String>()
        for task in apiTasks where task.done == true {
            doneDays.insert(Self.dateKey(task.localDay))
        }
        for habit in apiHabits {
            for (key, value) in Self.parseLog(habit.log) where value {
                doneDays.insert(key)
            }
        }
        var count = 0
        var cursor = Date()
        if !doneDays.contains(Self.dateKey(cursor)) {
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor) ?? cursor
        }
        while doneDays.contains(Self.dateKey(cursor)) {
            count += 1
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor) ?? cursor
        }
        return count
    }

    private func tasksProgress(on date: Date) -> Double {
        let dayTasks = apiTasks.filter { calendar.isDate($0.localDay, inSameDayAs: date) }
        guard !dayTasks.isEmpty else { return 0 }
        return Double(dayTasks.filter { $0.done == true }.count) / Double(dayTasks.count)
    }

    var isShowingCurrentMonth: Bool {
        calendar.isDate(displayedMonth, equalTo: Date(), toGranularity: .month)
    }

    func showCurrentMonth() {
        guard !isShowingCurrentMonth else { return }
        displayedMonth = Date()
        buildMonth()
        Task { await refreshEvents() }
    }

    func changeMonth(by delta: Int) {
        guard let next = calendar.date(byAdding: .month, value: delta, to: displayedMonth) else { return }
        displayedMonth = next
        buildMonth()
        Task { await refreshEvents() }
    }

    private func buildMonth() {
        let anchor = displayedMonth
        let year = calendar.component(.year, from: anchor)
        let month = calendar.component(.month, from: anchor)
        monthName = calendar.monthSymbols[month - 1]
        monthYear = year

        guard let first = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = calendar.range(of: .day, in: .month, for: anchor) else {
            monthCells = []
            return
        }

        // Days where any habit was logged get a dot on the month grid.
        var habitDays = Set<String>()
        for habit in apiHabits {
            for (key, value) in Self.parseLog(habit.log) where value {
                habitDays.insert(key)
            }
        }

        var cells: [MONUMonthCell] = []
        let leading = calendar.component(.weekday, from: first) - 1
        for _ in 0..<leading {
            cells.append(MONUMonthCell(day: nil, isToday: false, progress: 0, hasDot: false))
        }
        for n in range {
            guard let date = calendar.date(from: DateComponents(year: year, month: month, day: n)) else { continue }
            let key = Self.dateKey(date)
            let dayTasks = apiTasks.filter { calendar.isDate($0.localDay, inSameDayAs: date) }
            cells.append(MONUMonthCell(
                day: n,
                isToday: calendar.isDateInToday(date),
                progress: tasksProgress(on: date),
                hasDot: habitDays.contains(key),
                hasEvent: !(eventsByDay[key]?.isEmpty ?? true),
                tasks: dayTasks.count,
                tasksDone: dayTasks.filter { $0.done == true }.count
            ))
        }
        monthCells = cells
    }

    private func weekDots(from log: [String: Bool]) -> [Bool] {
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else {
            return Array(repeating: false, count: 7)
        }
        return (0..<7).map { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else { return false }
            return log[Self.dateKey(day)] == true
        }
    }

    // MARK: Legacy-format helpers

    private static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func dateKey(_ date: Date) -> String {
        keyFormatter.string(from: date)
    }

    /// Habit logs were stored either as a JSON object or as "key:value" pairs.
    static func parseLog(_ raw: String?) -> [String: Bool] {
        guard let raw, !raw.isEmpty else { return [:] }
        if let data = raw.data(using: .utf8),
           let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Bool] {
            return dict
        }
        var result: [String: Bool] = [:]
        for pair in raw.split(separator: ",") {
            let parts = pair.split(separator: ":", maxSplits: 1)
            if parts.count == 2 {
                result[String(parts[0]).trimmingCharacters(in: .whitespaces)] = parts[1] == "true"
            }
        }
        return result
    }

    static func encodeLog(_ log: [String: Bool]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: log),
              let string = String(data: data, encoding: .utf8) else { return "{}" }
        return string
    }

    /// Consecutive logged days ending today (or yesterday, keeping the streak
    /// alive until the day is over).
    static func streak(in log: [String: Bool]) -> Int {
        let calendar = Calendar.current
        var count = 0
        var cursor = Date()
        if log[dateKey(cursor)] != true {
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor) ?? cursor
        }
        while log[dateKey(cursor)] == true {
            count += 1
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor) ?? cursor
        }
        return count
    }

    static func cadence(from days: [String?]?) -> String {
        let names = (days ?? []).compactMap { $0 }
        if names.count >= 7 || names.isEmpty { return "Daily" }
        return names.joined(separator: " · ")
    }

    /// A dream advances as its habits become consistent — 21 logged days
    /// counts a habit as fully built (hat tip, Atomic Habits).
    static func dreamProgress(done: Bool, habits: [MONUDreamHabit]) -> Double {
        if done { return 1 }
        guard !habits.isEmpty else { return 0 }
        let sum = habits.reduce(0.0) { $0 + min(Double($1.streak) / 21.0, 1.0) }
        return sum / Double(habits.count)
    }

    // MARK: -

    /// Maps legacy SF-symbol habit icons onto the MONU icon set.
    static func habitIcon(_ raw: String?) -> MONUIconName {
        guard let raw else { return .spark }
        if let direct = MONUIconName(rawValue: raw) { return direct }
        if raw.contains("book") || raw.contains("note") { return .note }
        if raw.contains("leaf") || raw.contains("nature") { return .leaf }
        if raw.contains("moon") || raw.contains("bed") { return .moon }
        if raw.contains("heart") { return .heart }
        if raw.contains("clock") || raw.contains("alarm") { return .clock }
        if raw.contains("figure") || raw.contains("walk") || raw.contains("run") { return .mountain }
        if raw.contains("sun") { return .sun }
        return .spark
    }
}

extension DailyTask {
    /// The task's calendar day as local midnight — see `MONUStore.localDay`.
    var localDay: Date { MONUStore.localDay(date) }
}

// MARK: - Account deletion

/// Wipes every record the user owns before the Cognito account is deleted.
enum MONUAccountDeleter {
    static func deleteAllUserData() async throws {
        try await deleteAll(DailyTask.self)
        try await deleteAll(Habit.self)
        try await deleteAll(BucketItem.self)
        try await deleteAll(FutureGoal.self)
        try await deleteAll(FocusTask.self)
        try await deleteAll(YearlyGoal.self)
        try await deleteAll(YearlyPopupTask.self)
        try await deleteAll(MonthlyEvent.self)
        try await deleteAll(UserSettings.self)
    }

    private static func deleteAll<M: Model>(_ type: M.Type) async throws {
        for item in try await MONUAPI.listAll(type) {
            let deleted = try await Amplify.API.mutate(request: .delete(item))
            if case .failure(let error) = deleted { throw error }
        }
    }
}
