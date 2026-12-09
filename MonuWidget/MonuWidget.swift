import WidgetKit
import SwiftUI

// MARK: - Snapshot contract (mirrors the struct written by MONUStore)

struct MonuSnapshot: Codable {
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

    static let appGroup = "group.com.ashleychang.monuplanner"
    static let key = "monu_widget_snapshot"

    static func load() -> MonuSnapshot? {
        guard let defaults = UserDefaults(suiteName: appGroup),
              let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(MonuSnapshot.self, from: data)
    }

    static let placeholder = MonuSnapshot(
        date: "", tasksDone: 2, tasksTotal: 5, habitsDone: 1, habitsTotal: 3,
        streak: 4, accent: "pastelBlue", isDark: false,
        topTasks: [
            SnapshotTask(t: "Plan the week", d: true),
            SnapshotTask(t: "Morning walk", d: false),
            SnapshotTask(t: "Write 200 words", d: false),
        ]
    )

    /// Shown before the app has written anything (e.g. never opened, or
    /// signed out) — real users never see the sample tasks.
    static let empty = MonuSnapshot(
        date: "", tasksDone: 0, tasksTotal: 0, habitsDone: 0, habitsTotal: 0,
        streak: 0, accent: "pastelBlue", isDark: false, topTasks: []
    )

    /// Must match `MONUStore.dateKey` in the app.
    static func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    /// This snapshot as it should look on `day`. A snapshot saved on an
    /// earlier day has no tasks or habits for `day` yet, so those reset;
    /// the streak and appearance carry over.
    func asOf(_ day: Date) -> MonuSnapshot {
        guard date != Self.dayKey(day) else { return self }
        var rolled = self
        rolled.date = Self.dayKey(day)
        rolled.tasksDone = 0
        rolled.tasksTotal = 0
        rolled.habitsDone = 0
        rolled.topTasks = []
        // A streak survives one quiet day; older than that, it's broken.
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: day) ?? day
        if date != Self.dayKey(yesterday) { rolled.streak = 0 }
        return rolled
    }

    var progress: Double {
        tasksTotal > 0 ? Double(tasksDone) / Double(tasksTotal) : 0
    }

    var accentColor: Color {
        switch accent {
        case "pastelYellow": Color(red: 0.90, green: 0.85, blue: 0.60)
        case "pastelOrange": Color(red: 0.90, green: 0.75, blue: 0.55)
        case "pastelPink": Color(red: 0.90, green: 0.75, blue: 0.80)
        case "pastelPurple": Color(red: 0.80, green: 0.75, blue: 0.85)
        case "mint": Color(red: 0.75, green: 0.85, blue: 0.80)
        case "silver": Color(red: 0.80, green: 0.80, blue: 0.80)
        default: Color(red: 0.75, green: 0.80, blue: 0.90) // pastelBlue
        }
    }
}

// MARK: - Timeline

struct MonuEntry: TimelineEntry {
    let date: Date
    let snapshot: MonuSnapshot
}

struct MonuProvider: TimelineProvider {
    func placeholder(in context: Context) -> MonuEntry {
        MonuEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (MonuEntry) -> Void) {
        // The widget gallery shows sample content; the home screen shows real data.
        if context.isPreview {
            completion(MonuEntry(date: .now, snapshot: .placeholder))
        } else {
            let saved = MonuSnapshot.load() ?? .empty
            completion(MonuEntry(date: .now, snapshot: saved.asOf(.now)))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MonuEntry>) -> Void) {
        let saved = MonuSnapshot.load() ?? .empty
        let now = Date.now
        // The app pushes reloads on every data change. The second entry
        // flips the widget to a fresh day at midnight even if the app never
        // opens, instead of showing yesterday's numbers.
        let midnight = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now))
            ?? now.addingTimeInterval(86_400)
        let entries = [
            MonuEntry(date: now, snapshot: saved.asOf(now)),
            MonuEntry(date: midnight, snapshot: saved.asOf(midnight)),
        ]
        completion(Timeline(entries: entries, policy: .after(midnight)))
    }
}

// MARK: - Views

private struct MonuWidgetColors {
    let bg: Color
    let ink: Color
    let inkSoft: Color

    init(dark: Bool) {
        bg = dark ? Color(red: 0.10, green: 0.09, blue: 0.07) : Color(red: 0.965, green: 0.949, blue: 0.914)
        ink = dark ? Color(red: 0.95, green: 0.93, blue: 0.87) : Color(red: 0.14, green: 0.12, blue: 0.09)
        inkSoft = dark ? Color(red: 0.71, green: 0.67, blue: 0.60) : Color(red: 0.45, green: 0.41, blue: 0.35)
    }
}

struct MonuRing: View {
    let progress: Double
    let color: Color
    let size: CGFloat
    let label: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.25), lineWidth: 7)
            Circle()
                .trim(from: 0, to: max(progress, 0.001))
                .stroke(color, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(label)
                .font(.system(size: size * 0.3, weight: .semibold, design: .serif))
        }
        .frame(width: size, height: size)
    }
}

struct MonuWidgetSmallView: View {
    let snapshot: MonuSnapshot

    var body: some View {
        let colors = MonuWidgetColors(dark: snapshot.isDark)
        VStack(spacing: 8) {
            MonuRing(
                progress: snapshot.progress,
                color: snapshot.accentColor,
                size: 64,
                label: "\(snapshot.tasksDone)/\(snapshot.tasksTotal)"
            )
            .foregroundStyle(colors.ink)

            Text("tasks today")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(colors.inkSoft)

            HStack(spacing: 3) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 11))
                Text("\(snapshot.streak) day streak")
                    .font(.system(size: 11, weight: .bold))
            }
            .foregroundStyle(colors.ink)
        }
        .containerBackground(colors.bg, for: .widget)
    }
}

struct MonuWidgetMediumView: View {
    let snapshot: MonuSnapshot

    var body: some View {
        let colors = MonuWidgetColors(dark: snapshot.isDark)
        HStack(spacing: 16) {
            VStack(spacing: 6) {
                MonuRing(
                    progress: snapshot.progress,
                    color: snapshot.accentColor,
                    size: 58,
                    label: "\(snapshot.tasksDone)/\(snapshot.tasksTotal)"
                )
                .foregroundStyle(colors.ink)

                HStack(spacing: 3) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 10))
                    Text("\(snapshot.streak)")
                        .font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(colors.ink)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("TODAY")
                    .font(.system(size: 10, weight: .bold))
                    .kerning(1.2)
                    .foregroundStyle(colors.inkSoft)

                if snapshot.topTasks.isEmpty {
                    Text("A clear day — plan something gentle.")
                        .font(.system(size: 13, design: .serif))
                        .italic()
                        .foregroundStyle(colors.inkSoft)
                } else {
                    ForEach(Array(snapshot.topTasks.prefix(3).enumerated()), id: \.offset) { _, task in
                        HStack(spacing: 7) {
                            Circle()
                                .fill(task.d ? snapshot.accentColor : .clear)
                                .strokeBorder(snapshot.accentColor, lineWidth: 1.5)
                                .frame(width: 10, height: 10)
                            Text(task.t)
                                .font(.system(size: 13, weight: .medium))
                                .strikethrough(task.d)
                                .foregroundStyle(task.d ? colors.inkSoft : colors.ink)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .containerBackground(colors.bg, for: .widget)
    }
}

// MARK: - Widget definitions

struct MonuTodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MonuTodayWidget", provider: MonuProvider()) { entry in
            MonuWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("MONU Today")
        .description("Your day at a glance — tasks, streak, and momentum.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct MonuWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MonuEntry

    var body: some View {
        switch family {
        case .systemMedium:
            MonuWidgetMediumView(snapshot: entry.snapshot)
        default:
            MonuWidgetSmallView(snapshot: entry.snapshot)
        }
    }
}

@main
struct MonuWidgetBundle: WidgetBundle {
    var body: some Widget {
        MonuTodayWidget()
    }
}
