import Foundation
import UserNotifications

// MARK: - Planning rhythm
//
// A paper planner guides you by its pages: the year spread in January,
// a goals page each month, a weekly spread every Sunday. The rhythm gives
// MONU the same cadence:
//
//   once      → set up the year (vision, dreams, a habit, this month's goals)
//   monthly   → three goals for the month
//   weekly    → a short review + one focus for next week
//   daily     → Today shows just today, led by that focus
//   yearly    → a recap built from everything above
//
// Stored on-device as JSON and mirrored to the account (MONUPlanSync.swift).

struct MONUGoal: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var title: String
    var done = false
}

struct MONUWeekReview: Codable, Equatable {
    var wins = ""
    var change = ""
    var nextFocus = ""
    var savedAt = Date()
}

struct MONUYearReflection: Codable, Equatable {
    var proud = ""
    var letGo = ""
    var word = ""
}

struct MONURhythmState: Codable, Equatable {
    var setupDone = false
    /// The user closed the first-run setup without finishing; don't
    /// open it on launch again (the Today card still offers it).
    var setupDeferred = false
    /// "yyyy-MM" → that month's goals.
    var monthGoals: [String: [MONUGoal]] = [:]
    /// Monday "yyyy-MM-dd" of the reviewed week → its review.
    var weekReviews: [String: MONUWeekReview] = [:]
    /// Monday "yyyy-MM-dd" → the one focus chosen for that week.
    var weekFocus: [String: String] = [:]
    /// "yyyy" → end-of-year reflection.
    var yearReflections: [String: MONUYearReflection] = [:]
    var recapSeen: Set<Int> = []
    /// Prompt id → the day key it was snoozed on ("Later" hides it for a day).
    var snoozed: [String: String] = [:]

    private static let key = "monu_rhythm_v1"

    static func load() -> MONURhythmState {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-monuRhythmFresh") { return MONURhythmState() }
        #endif
        guard let data = UserDefaults.standard.data(forKey: key),
              let state = try? JSONDecoder().decode(MONURhythmState.self, from: data) else {
            return MONURhythmState()
        }
        return state
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }

    #if DEBUG
    static func previewSample() -> MONURhythmState {
        if ProcessInfo.processInfo.arguments.contains("-monuRhythmFresh") { return MONURhythmState() }
        var state = MONURhythmState()
        state.setupDone = true
        let now = Date()
        state.monthGoals[MONURhythm.monthKey(now)] = [
            MONUGoal(title: "Run 3 times a week", done: true),
            MONUGoal(title: "Finish chapter two"),
            MONUGoal(title: "One phone-free evening weekly"),
        ]
        state.weekFocus[MONURhythm.weekKey(now)] = "Protect the mornings for deep work."
        let cal = MONURhythm.isoCalendar
        let year = cal.component(.year, from: now)
        let wins = [
            1: ("Ran my first 5k", ["Start running", "Read 2 books"]),
            2: ("Finished the book outline", ["Outline the book"]),
            3: ("A quiet weekend in the mountains", ["Plan a trip", "Run 15k total"]),
            5: ("Said no to a project", ["Rest more"]),
            6: ("Half-marathon training began", ["Training plan", "Sleep by 11"]),
            8: ("Wrote 20,000 words", ["Write every weekday"]),
            9: ("Ran 18k without stopping", ["Long run each Sunday"]),
            10: ("Crossed the half-marathon finish line", ["Race day", "Taper well"]),
        ]
        for (month, item) in wins {
            guard let date = cal.date(from: DateComponents(year: year, month: month, day: 10)) else { continue }
            state.monthGoals[MONURhythm.monthKey(date)] = item.1.enumerated().map {
                MONUGoal(title: $0.element, done: $0.offset == 0)
            }
            state.weekReviews[MONURhythm.weekKey(date)] = MONUWeekReview(wins: item.0, savedAt: date)
        }
        return state
    }
    #endif
}

/// What the Today screen is asking the user to do next, if anything.
enum MONURhythmPrompt: Equatable {
    case setup
    case yearRecap(year: Int)
    case monthGoals
    case weeklyReview

    var id: String {
        switch self {
        case .setup: "setup"
        case .yearRecap(let year): "recap-\(year)"
        case .monthGoals: "month-\(MONURhythm.monthKey(Date()))"
        case .weeklyReview: "review-\(MONURhythm.weekKey(MONURhythm.reviewWeekStart()))"
        }
    }
}

/// Calendar math for the rhythm. Weeks run Monday–Sunday everywhere so a
/// Sunday review always covers the week that is ending.
enum MONURhythm {
    nonisolated static let isoCalendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        cal.minimumDaysInFirstWeek = 4
        cal.timeZone = .current
        return cal
    }()

    nonisolated static func monthKey(_ date: Date) -> String {
        let c = isoCalendar.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    }

    nonisolated static func weekStart(_ date: Date) -> Date {
        isoCalendar.dateInterval(of: .weekOfYear, for: date)?.start ?? isoCalendar.startOfDay(for: date)
    }

    nonisolated static func weekKey(_ date: Date) -> String {
        let c = isoCalendar.dateComponents([.year, .month, .day], from: weekStart(date))
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// The week a review made today is about: on Fri–Sun the current week,
    /// on Monday the week that just ended.
    nonisolated static func reviewWeekStart(_ now: Date = Date()) -> Date {
        let weekday = isoCalendar.component(.weekday, from: now) // 1 = Sunday
        let anchor = weekday == 2 ? isoCalendar.date(byAdding: .day, value: -1, to: now) ?? now : now
        return weekStart(anchor)
    }

    /// Fri, Sat, Sun and Mon are review days.
    nonisolated static func isReviewWindow(_ now: Date = Date()) -> Bool {
        [6, 7, 1, 2].contains(isoCalendar.component(.weekday, from: now))
    }

    nonisolated static func monthName(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "MMMM"
        return f.string(from: date)
    }

    nonisolated static func weekRangeLabel(_ start: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "MMM d"
        let end = isoCalendar.date(byAdding: .day, value: 6, to: start) ?? start
        return "\(f.string(from: start)) – \(f.string(from: end))"
    }
}

struct MONUWeekStats {
    var tasksDone = 0
    var tasksTotal = 0
    var habitChecks = 0
    var activeDays = 0
}

struct MONURecapMonth: Identifiable {
    let month: Int
    let name: String
    let goals: [MONUGoal]
    let wins: [String]
    let tasksDone: Int
    let habitChecks: Int
    let isFuture: Bool
    var id: Int { month }
    var isEmpty: Bool { goals.isEmpty && wins.isEmpty && tasksDone == 0 && habitChecks == 0 }
}

struct MONUYearRecap {
    let year: Int
    let months: [MONURecapMonth]
    let tasksDone: Int
    let habitChecks: Int
    let goalsMet: Int
    let goalsSet: Int
    let weeksReviewed: Int
    let bucketLived: Int
}

extension MONUStore {
    // MARK: Prompt

    /// The one rhythm step that matters right now, or nil.
    var rhythmPrompt: MONURhythmPrompt? {
        let now = Date()
        let candidates: [MONURhythmPrompt] = {
            var list: [MONURhythmPrompt] = []
            if !rhythm.setupDone { list.append(.setup) }
            let cal = MONURhythm.isoCalendar
            let month = cal.component(.month, from: now)
            let day = cal.component(.day, from: now)
            let year = cal.component(.year, from: now)
            if month == 12 && day >= 15, !rhythm.recapSeen.contains(year) {
                list.append(.yearRecap(year: year))
            } else if month == 1 && day <= 14, !rhythm.recapSeen.contains(year - 1) {
                list.append(.yearRecap(year: year - 1))
            }
            if currentMonthGoals.isEmpty { list.append(.monthGoals) }
            if MONURhythm.isReviewWindow(now),
               rhythm.weekReviews[MONURhythm.weekKey(MONURhythm.reviewWeekStart(now))] == nil {
                list.append(.weeklyReview)
            }
            return list
        }()
        let today = Self.dateKey(now)
        return candidates.first { rhythm.snoozed[$0.id] != today }
    }

    func snooze(_ prompt: MONURhythmPrompt) {
        rhythm.snoozed[prompt.id] = Self.dateKey(Date())
    }

    // MARK: Month goals

    var currentMonthGoals: [MONUGoal] {
        rhythm.monthGoals[MONURhythm.monthKey(Date())] ?? []
    }

    func setMonthGoals(_ titles: [String], for date: Date = Date()) {
        let key = MONURhythm.monthKey(date)
        let existing = rhythm.monthGoals[key] ?? []
        let cleaned = titles.map(\.trimmed).filter { !$0.isEmpty }
        // Keep the done state of goals whose text didn't change.
        rhythm.monthGoals[key] = cleaned.map { title in
            existing.first { $0.title == title } ?? MONUGoal(title: title)
        }
    }

    func toggleMonthGoal(_ id: String, for date: Date = Date()) {
        let key = MONURhythm.monthKey(date)
        guard var goals = rhythm.monthGoals[key],
              let i = goals.firstIndex(where: { $0.id == id }) else { return }
        goals[i].done.toggle()
        rhythm.monthGoals[key] = goals
    }

    // MARK: Week

    /// What leads the Today screen: this week's chosen focus, else the
    /// first open month goal, else a gentle default.
    /// The focus chosen in last week's review, if any.
    var currentWeekFocus: String? {
        guard let focus = rhythm.weekFocus[MONURhythm.weekKey(Date())], !focus.isBlank else { return nil }
        return focus
    }

    var todayIntention: (label: String, text: String) {
        if let focus = rhythm.weekFocus[MONURhythm.weekKey(Date())], !focus.isBlank {
            return ("This week's focus", focus)
        }
        if let goal = currentMonthGoals.first(where: { !$0.done }) {
            return ("\(MONURhythm.monthName(Date())) goal", goal.title)
        }
        if let next = tasks.first(where: { !$0.done }) {
            return ("Next up", next.title)
        }
        return ("Today", tasks.isEmpty ? "Nothing planned" : "All done")
    }

    func weekStats(from start: Date) -> MONUWeekStats {
        let cal = MONURhythm.isoCalendar
        guard let end = cal.date(byAdding: .day, value: 7, to: start) else { return MONUWeekStats() }
        let range = start..<end
        var stats = MONUWeekStats()
        var active = Set<String>()
        for task in apiTasks where range.contains(task.localDay) {
            stats.tasksTotal += 1
            if task.done == true {
                stats.tasksDone += 1
                active.insert(Self.dateKey(task.localDay))
            }
        }
        let dayKeys = Set((0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }.map(Self.dateKey))
        for habit in apiHabits {
            for (key, value) in Self.parseLog(habit.log) where value && dayKeys.contains(key) {
                stats.habitChecks += 1
                active.insert(key)
            }
        }
        stats.activeDays = active.count
        return stats
    }

    func saveWeekReview(_ review: MONUWeekReview, weekStart: Date) {
        let key = MONURhythm.weekKey(weekStart)
        rhythm.weekReviews[key] = review
        // The focus belongs to the week after the one reviewed.
        if let next = MONURhythm.isoCalendar.date(byAdding: .day, value: 7, to: weekStart) {
            let focus = review.nextFocus.trimmed
            rhythm.weekFocus[MONURhythm.weekKey(next)] = focus.isEmpty ? nil : focus
        }
    }

    // MARK: Setup

    func completeSetup(vision: String, dreams: [String], habit: String, monthGoals: [String], reminders: Bool) {
        if !vision.isBlank { visionStatement = vision.trimmed }
        var firstDreamID: String?
        let existingTitles = Set(self.dreams.map(\.title))
        for title in dreams.map(\.trimmed) where !title.isEmpty && !existingTitles.contains(title) {
            let id = addDream(title, timeframe: "This year")
            if firstDreamID == nil { firstDreamID = id }
        }
        if !habit.isBlank {
            addHabit(habit.trimmed, dreamID: firstDreamID)
        }
        if monthGoals.contains(where: { !$0.isBlank }) {
            setMonthGoals(monthGoals)
        }
        rhythm.setupDone = true
        if reminders && !rhythmRemindersOn { toggleRhythmReminders() }
    }

    // MARK: Year recap

    func yearRecap(_ year: Int) -> MONUYearRecap {
        let cal = MONURhythm.isoCalendar
        let now = Date()
        let currentYear = cal.component(.year, from: now)
        let currentMonth = cal.component(.month, from: now)
        let prefix = String(format: "%04d-", year)

        var tasksByMonth = [Int: Int]()
        for task in apiTasks where task.done == true {
            let c = cal.dateComponents([.year, .month], from: task.localDay)
            if c.year == year, let m = c.month { tasksByMonth[m, default: 0] += 1 }
        }
        var habitsByMonth = [Int: Int]()
        for habit in apiHabits {
            for (key, value) in Self.parseLog(habit.log) where value && key.hasPrefix(prefix) {
                let parts = key.split(separator: "-")
                if parts.count >= 2, let m = Int(parts[1]) { habitsByMonth[m, default: 0] += 1 }
            }
        }
        var winsByMonth = [Int: [String]]()
        for (key, review) in rhythm.weekReviews.sorted(by: { $0.key < $1.key }) where key.hasPrefix(prefix) {
            let win = review.wins.trimmed
            let parts = key.split(separator: "-")
            if !win.isEmpty, parts.count >= 2, let m = Int(parts[1]) {
                winsByMonth[m, default: []].append(win)
            }
        }

        let months = (1...12).map { m -> MONURecapMonth in
            let date = cal.date(from: DateComponents(year: year, month: m, day: 1)) ?? now
            return MONURecapMonth(
                month: m,
                name: MONURhythm.monthName(date),
                goals: rhythm.monthGoals[MONURhythm.monthKey(date)] ?? [],
                wins: winsByMonth[m] ?? [],
                tasksDone: tasksByMonth[m] ?? 0,
                habitChecks: habitsByMonth[m] ?? 0,
                isFuture: year > currentYear || (year == currentYear && m > currentMonth)
            )
        }
        let goals = months.flatMap(\.goals)
        return MONUYearRecap(
            year: year,
            months: months,
            tasksDone: tasksByMonth.values.reduce(0, +),
            habitChecks: habitsByMonth.values.reduce(0, +),
            goalsMet: goals.filter(\.done).count,
            goalsSet: goals.count,
            weeksReviewed: rhythm.weekReviews.keys.filter { $0.hasPrefix(prefix) }.count,
            bucketLived: bucket.filter(\.done).count
        )
    }

    func markRecapSeen(_ year: Int) {
        if !rhythm.recapSeen.contains(year) { rhythm.recapSeen.insert(year) }
    }

    func setYearReflection(_ reflection: MONUYearReflection, year: Int) {
        rhythm.yearReflections[String(year)] = reflection
    }

    // MARK: Reminders

    func toggleRhythmReminders() {
        let ids = ["monu_rhythm_weekly", "monu_rhythm_monthly"]
        if rhythmRemindersOn {
            rhythmRemindersOn = false
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
            return
        }
        Task {
            let ok = await NotificationManager.shared.requestAuthorization()
            guard ok else { return }
            rhythmRemindersOn = true

            let weekly = UNMutableNotificationContent()
            weekly.title = "Your weekly review"
            weekly.body = "Five minutes: what went well, and one focus for next week."
            weekly.sound = .default
            var sunday = DateComponents()
            sunday.weekday = 1
            sunday.hour = 19
            try? await UNUserNotificationCenter.current().add(UNNotificationRequest(
                identifier: ids[0], content: weekly,
                trigger: UNCalendarNotificationTrigger(dateMatching: sunday, repeats: true)
            ))

            let monthly = UNMutableNotificationContent()
            monthly.title = "A new month"
            monthly.body = "Pick three goals that would make this month count."
            monthly.sound = .default
            var first = DateComponents()
            first.day = 1
            first.hour = 9
            try? await UNUserNotificationCenter.current().add(UNNotificationRequest(
                identifier: ids[1], content: monthly,
                trigger: UNCalendarNotificationTrigger(dateMatching: first, repeats: true)
            ))
        }
    }
}
