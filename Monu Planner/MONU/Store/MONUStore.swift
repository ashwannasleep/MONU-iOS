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

struct MONUWeekDay: Identifiable {
    let id = UUID()
    let weekday: String
    let date: Int
    let progress: Double
    let isToday: Bool
}

struct MONUMonthCell: Identifiable {
    let id = UUID()
    let day: Int?
    let isToday: Bool
    let progress: Double
    let hasDot: Bool
    var hasEvent: Bool = false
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
        didSet { UserDefaults.standard.set(visionStatement, forKey: "monu_vision_statement") }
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

    // Data
    @Published var events: [MONUEvent] = []
    /// Calendar events for the visible week + month, keyed by "yyyy-MM-dd".
    @Published var eventsByDay: [String: [MONUEvent]] = [:]
    @Published var habits: [MONUHabit] = []
    @Published var tasks: [MONUTask] = []
    @Published var week: [MONUWeekDay] = []
    @Published var weekPriorities: [String] = []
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
    private var apiTasks: [DailyTask] = []
    private var apiHabits: [Habit] = []
    private var apiGoals: [FutureGoal] = []
    private var apiBucket: [BucketItem] = []
    private var apiCaptures: [FocusTask] = []

    private let eventKit = EventKitProvider()
    private let googleCal = GoogleCalendarProvider()
    private let calendar = Calendar.current

    var theme: MONUTheme {
        MONUTheme(isDark: isDark, accentName: accentName)
    }

    var greeting: String {
        let hour = calendar.component(.hour, from: Date())
        if hour < 12 { return "Good morning" }
        if hour < 18 { return "Good afternoon" }
        return "Good evening"
    }

    init() {
        let defaults = UserDefaults.standard
        visionStatement = defaults.string(forKey: "monu_vision_statement") ?? ""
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
        name = "Maya"
        appleLinked = true

        let today = Temporal.Date(Date(), timeZone: .current)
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
        ]

        apiTasks = [
            DailyTask(date: today, text: "Finish the vision board", time: "10:00 AM", duration: "high", order: 1, done: true),
            DailyTask(date: today, text: "Stretch for 10 minutes", time: "6:00 PM", duration: "low", order: 2, done: false),
            DailyTask(date: today, text: "Plan next week", duration: "med", order: 3, done: false),
        ]

        apiGoals = [
            FutureGoal(category: "{\"tf\":\"By October\",\"why\":\"To prove consistency beats intensity.\",\"icon\":\"mountain\"}", title: "Run a half marathon", done: false),
            FutureGoal(category: "{\"tf\":\"This year\",\"why\":\"I have stories worth telling.\",\"icon\":\"note\"}", title: "Write my first book", done: false),
        ]

        apiBucket = [
            BucketItem(text: "See the northern lights", category: "Adventure", link: "Iceland, winter", done: false),
            BucketItem(text: "Learn to surf", category: "Growth", link: "Start this summer", done: false),
        ]

        visionStatement = "I live with intention — calm in body, clear in mind. I create work I'm proud of and stay close to the people I love."
        rebuild()

        // Drive the Today list directly so previews are deterministic
        // regardless of the Temporal.Date timezone boundary.
        tasks = [
            MONUTask(id: "p1", title: "Finish the vision board", time: "10:00 AM", priority: .high, done: true, pomo: false),
            MONUTask(id: "p2", title: "Stretch for 10 minutes", time: "6:00 PM", priority: .low, done: false, pomo: true),
            MONUTask(id: "p3", title: "Plan next week", time: nil, priority: .med, done: false, pomo: true),
        ]
        streak = 21
    }
    #endif

    private func fetchList<M: Model>(_ type: M.Type) async -> [M] {
        do {
            let result = try await Amplify.API.query(request: .list(type))
            if case .success(let items) = result {
                return items.map { $0 }
            }
        } catch {
            print("⚠️ MONUStore fetch \(type) failed: \(error)")
        }
        return []
    }

    /// Recomputes every published view model from the backing records.
    private func rebuild() {
        let todayKey = Self.dateKey(Date())

        tasks = apiTasks
            .filter { calendar.isDateInToday($0.date.foundationDate) }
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

        let dreamHabitIDs = Set(apiHabits.filter { ($0.plan ?? "").hasPrefix("dream:") }.map(\.id))
        habits = apiHabits
            .filter { !dreamHabitIDs.contains($0.id) }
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
                    why: meta?.why ?? (meta == nil && !goal.category.isEmpty ? goal.category : "Because it matters to me."),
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
        week = buildWeek()
        weekPriorities = tasks
            .filter { !$0.done }
            .sorted { rank($0.priority) < rank($1.priority) }
            .prefix(3)
            .map(\.title)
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
            .filter { month.contains($0.date.foundationDate) }
            .sorted {
                let l = $0.date.foundationDate, r = $1.date.foundationDate
                return l == r ? Self.taskSortKey($0) < Self.taskSortKey($1) : l < r
            }
            .map { api in
                MONUMonthTask(
                    id: api.id,
                    dayLabel: formatter.string(from: api.date.foundationDate),
                    title: api.text,
                    done: api.done ?? false,
                    priority: MONUTaskPriority(rawValue: api.duration ?? "") ?? .med
                )
            }
    }

    /// Every task dated in the current week, in date order — the Week
    /// view's to-do list. Uses the weekday name as the day label.
    var weekTasks: [MONUMonthTask] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: Date()) else { return [] }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return apiTasks
            .filter { week.contains($0.date.foundationDate) }
            .sorted {
                let l = $0.date.foundationDate, r = $1.date.foundationDate
                return l == r ? Self.taskSortKey($0) < Self.taskSortKey($1) : l < r
            }
            .map { api in
                MONUMonthTask(
                    id: api.id,
                    dayLabel: formatter.string(from: api.date.foundationDate),
                    title: api.text,
                    done: api.done ?? false,
                    priority: MONUTaskPriority(rawValue: api.duration ?? "") ?? .med
                )
            }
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

    private func rank(_ p: MONUTaskPriority) -> Int {
        switch p {
        case .high: 0
        case .med: 1
        case .low: 2
        }
    }

    // MARK: Tasks

    func toggleTask(_ id: String) {
        guard let j = apiTasks.firstIndex(where: { $0.id == id }) else { return }
        apiTasks[j].done = !(apiTasks[j].done ?? false)
        let record = apiTasks[j]
        rebuild()
        Task { _ = try? await Amplify.API.mutate(request: .update(record)) }
    }

    func addTask(_ title: String, priority: MONUTaskPriority, on date: Date = Date(), time: String? = nil) {
        let record = DailyTask(
            date: Temporal.Date(date, timeZone: .current),
            text: title,
            time: time,
            duration: priority.rawValue,
            order: (apiTasks.compactMap(\.order).max() ?? 0) + 1,
            done: false
        )
        apiTasks.append(record)
        rebuild()
        Task { _ = try? await Amplify.API.mutate(request: .create(record)) }
        mirrorToCalendarIfEnabled(taskID: record.id, title: title, date: date, time: time)
    }

    func deleteTask(_ id: String) {
        guard let j = apiTasks.firstIndex(where: { $0.id == id }) else { return }
        let record = apiTasks.remove(at: j)
        rebuild()
        Task { _ = try? await Amplify.API.mutate(request: .delete(record)) }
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

    /// "h:mm a" + a calendar day → concrete Date.
    static func combine(date: Date, time: String) -> Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        guard let parsed = formatter.date(from: time) else { return nil }
        let timeComps = Calendar.current.dateComponents([.hour, .minute], from: parsed)
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        comps.hour = timeComps.hour
        comps.minute = timeComps.minute
        return Calendar.current.date(from: comps)
    }

    /// Timed tasks come first, in clock order; untimed keep manual order.
    private static func taskSortKey(_ api: DailyTask) -> (Int, Int) {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        if let raw = api.time, let parsed = formatter.date(from: raw) {
            let comps = Calendar.current.dateComponents([.hour, .minute], from: parsed)
            return ((comps.hour ?? 0) * 60 + (comps.minute ?? 0), api.order ?? 0)
        }
        return (Int.max, api.order ?? 0)
    }

    /// Tasks scheduled on any calendar day — powers the tappable dates.
    func tasks(on date: Date) -> [MONUTask] {
        apiTasks
            .filter { calendar.isDate($0.date.foundationDate, inSameDayAs: date) }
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
        Task { _ = try? await Amplify.API.mutate(request: .update(record)) }
    }

    func toggleDreamHabit(dreamID: String, habitID: String) {
        toggleHabit(habitID)
    }

    func updateHabit(_ id: String, title: String) {
        guard let j = apiHabits.firstIndex(where: { $0.id == id }) else { return }
        apiHabits[j].name = title
        let record = apiHabits[j]
        rebuild()
        Task { _ = try? await Amplify.API.mutate(request: .update(record)) }
    }

    func deleteHabit(_ id: String) {
        guard let j = apiHabits.firstIndex(where: { $0.id == id }) else { return }
        let record = apiHabits.remove(at: j)
        rebuild()
        Task { _ = try? await Amplify.API.mutate(request: .delete(record)) }
    }

    /// Adds a habit; pass a `dreamID` to attach it to a dream, or nil for a
    /// standalone daily habit shown on the Today tab.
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
        Task { _ = try? await Amplify.API.mutate(request: .create(record)) }
    }

    // MARK: Dreams

    func addDream(_ title: String, timeframe: String) {
        let meta = MONUDreamMeta(tf: timeframe.isEmpty ? "Someday" : timeframe, why: "Because it matters to me.", icon: "spark")
        let record = FutureGoal(category: meta.encoded(), title: title, done: false)
        apiGoals.append(record)
        rebuild()
        Task { _ = try? await Amplify.API.mutate(request: .create(record)) }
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
        Task { _ = try? await Amplify.API.mutate(request: .update(record)) }
    }

    /// Removes a dream and the habits that belonged to it.
    func deleteDream(_ id: String) {
        guard let j = apiGoals.firstIndex(where: { $0.id == id }) else { return }
        let record = apiGoals.remove(at: j)
        let orphans = apiHabits.filter { $0.plan == "dream:\(id)" }
        apiHabits.removeAll { $0.plan == "dream:\(id)" }
        rebuild()
        Task {
            _ = try? await Amplify.API.mutate(request: .delete(record))
            for habit in orphans {
                _ = try? await Amplify.API.mutate(request: .delete(habit))
            }
        }
    }

    func updateDreamWhy(_ dreamID: String, why: String) {
        guard let j = apiGoals.firstIndex(where: { $0.id == dreamID }) else { return }
        var meta = MONUDreamMeta.decode(apiGoals[j].category)
            ?? MONUDreamMeta(tf: "Someday", why: "", icon: "spark")
        meta.why = why
        apiGoals[j].category = meta.encoded()
        let record = apiGoals[j]
        rebuild()
        Task { _ = try? await Amplify.API.mutate(request: .update(record)) }
    }

    // MARK: Bucket

    func toggleBucket(_ id: String) {
        guard let i = bucket.firstIndex(where: { $0.id == id }),
              let j = apiBucket.firstIndex(where: { $0.id == id }) else { return }
        bucket[i].done.toggle()
        apiBucket[j].done = bucket[i].done
        let record = apiBucket[j]
        Task { _ = try? await Amplify.API.mutate(request: .update(record)) }
    }

    func addBucket(_ title: String, category: MONUBucketCategory, note: String) {
        let record = BucketItem(text: title, category: category.rawValue, link: note.isEmpty ? nil : note, done: false)
        apiBucket.append(record)
        rebuild()
        Task { _ = try? await Amplify.API.mutate(request: .create(record)) }
    }

    func updateBucket(_ id: String, title: String, category: MONUBucketCategory, note: String) {
        guard let j = apiBucket.firstIndex(where: { $0.id == id }) else { return }
        apiBucket[j].text = title
        apiBucket[j].category = category.rawValue
        apiBucket[j].link = note.isEmpty ? nil : note
        let record = apiBucket[j]
        rebuild()
        Task { _ = try? await Amplify.API.mutate(request: .update(record)) }
    }

    func deleteBucket(_ id: String) {
        guard let j = apiBucket.firstIndex(where: { $0.id == id }) else { return }
        let record = apiBucket.remove(at: j)
        rebuild()
        Task { _ = try? await Amplify.API.mutate(request: .delete(record)) }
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
            let record = FocusTask(title: text, date: Temporal.Date(Date(), timeZone: .current), done: false)
            apiCaptures.append(record)
            rebuild()
            Task { _ = try? await Amplify.API.mutate(request: .create(record)) }
        }
    }

    func deleteCapture(_ id: String) {
        guard let j = apiCaptures.firstIndex(where: { $0.id == id }) else { return }
        let record = apiCaptures.remove(at: j)
        rebuild()
        Task { _ = try? await Amplify.API.mutate(request: .delete(record)) }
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

        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm"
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

    /// Week days that have calendar events, in order — powers the Week view.
    var weekSchedule: [(id: String, label: String, events: [MONUEvent])] {
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE d"
        return (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else { return nil }
            let key = Self.dateKey(day)
            guard let dayEvents = eventsByDay[key], !dayEvents.isEmpty else { return nil }
            return (id: key, label: formatter.string(from: day), events: dayEvents)
        }
    }

    // MARK: Focus session (Pomodoro)
    // Wall-clock based so it stays correct across backgrounding, and lives
    // in the store so closing the overlay doesn't kill the session.

    @Published var focusTitle: String?
    @Published var focusTotal: Int
    @Published var focusEndDate: Date?
    @Published var focusPausedRemaining: Int = 0

    var focusIsRunning: Bool { focusEndDate != nil }

    var focusRemaining: Int {
        if let end = focusEndDate {
            return max(0, Int(end.timeIntervalSinceNow.rounded()))
        }
        return focusPausedRemaining
    }

    func startFocus(_ title: String) {
        focusTitle = title
        focusPausedRemaining = focusTotal
        focusEndDate = Date().addingTimeInterval(TimeInterval(focusTotal))
    }

    func pauseFocus() {
        focusPausedRemaining = focusRemaining
        focusEndDate = nil
    }

    func resumeFocus() {
        guard focusTitle != nil, focusPausedRemaining > 0 else { return }
        focusEndDate = Date().addingTimeInterval(TimeInterval(focusPausedRemaining))
    }

    func resetFocus() {
        focusPausedRemaining = focusTotal
        focusEndDate = nil
    }

    func endFocus() {
        focusTitle = nil
        focusEndDate = nil
        focusPausedRemaining = 0
    }

    /// Changing the length restarts the countdown at the new duration.
    func setFocusMinutes(_ minutes: Int) {
        UserDefaults.standard.set(minutes, forKey: "monu_focus_minutes")
        focusTotal = minutes * 60
        focusPausedRemaining = focusTotal
        if focusIsRunning {
            focusEndDate = Date().addingTimeInterval(TimeInterval(focusTotal))
        }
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

    private func scheduleDailyReminder() {
        let content = UNMutableNotificationContent()
        content.title = "Your moment awaits"
        content.body = "Small steps today, big dreams tomorrow. Check in with MONU."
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
            doneDays.insert(Self.dateKey(task.date.foundationDate))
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
        let dayTasks = apiTasks.filter { calendar.isDate($0.date.foundationDate, inSameDayAs: date) }
        guard !dayTasks.isEmpty else { return 0 }
        return Double(dayTasks.filter { $0.done == true }.count) / Double(dayTasks.count)
    }

    private func buildWeek() -> [MONUWeekDay] {
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        let symbols = ["S", "M", "T", "W", "T", "F", "S"]
        return (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else { return nil }
            return MONUWeekDay(
                weekday: symbols[calendar.component(.weekday, from: day) - 1],
                date: calendar.component(.day, from: day),
                progress: tasksProgress(on: day),
                isToday: calendar.isDateInToday(day)
            )
        }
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
            cells.append(MONUMonthCell(
                day: n,
                isToday: calendar.isDateInToday(date),
                progress: tasksProgress(on: date),
                hasDot: habitDays.contains(key),
                hasEvent: !(eventsByDay[key]?.isEmpty ?? true)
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
        let result = try await Amplify.API.query(request: .list(type))
        guard case .success(let items) = result else { return }
        for item in items {
            _ = try await Amplify.API.mutate(request: .delete(item))
        }
    }
}
