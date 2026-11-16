import SwiftUI
import WidgetKit
import CVDomain

private let appGroup = "group.com.plovark.calorievision"

private func loadSnapshot() -> WidgetSnapshot? {
    guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
        .appending(path: "widget-snapshot.json", directoryHint: .notDirectory),
        let data = try? Data(contentsOf: url)
    else { return nil }
    return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
}

struct TodayEntry: TimelineEntry {
    let date: Date
    /// `nil` when the app has not written numbers for today yet.
    let snapshot: WidgetSnapshot?
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry { TodayEntry(date: .now, snapshot: nil) }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        // Numbers are only valid for the day they were written. Refresh at the next midnight so a
        // stale day is never shown as today; the app also reloads the widget on every change.
        let calendar = Calendar.current
        let midnight = calendar.nextDate(after: .now, matching: DateComponents(hour: 0, minute: 0),
                                         matchingPolicy: .nextTime) ?? .now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry(at: .now)], policy: .after(midnight)))
    }

    private func entry(at date: Date) -> TodayEntry {
        let snapshot = loadSnapshot()
        let current = snapshot?.isCurrent(at: date, calendar: .current) == true ? snapshot : nil
        return TodayEntry(date: date, snapshot: current)
    }
}

private func kcal(_ value: Decimal) -> String {
    value.formatted(.number.precision(.fractionLength(0)))
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                content(snapshot)
            } else {
                VStack(spacing: 4) {
                    Image(systemName: "fork.knife")
                    Text("Open CalorieVision to update").font(.caption).multilineTextAlignment(.center)
                }
                .foregroundStyle(.secondary)
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    @ViewBuilder
    private func content(_ snapshot: WidgetSnapshot) -> some View {
        switch family {
        case .systemMedium:
            HStack(spacing: 16) {
                total(snapshot)
                bars(snapshot)
            }
        default:
            total(snapshot)
        }
    }

    private func total(_ snapshot: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Today").font(.caption).foregroundStyle(.secondary)
            Text(kcal(snapshot.todayKilocalories)).font(.system(.largeTitle, design: .rounded, weight: .bold))
                .minimumScaleFactor(0.6)
            Text("kcal").font(.caption).foregroundStyle(.secondary)
            if let goal = snapshot.goalKilocalories {
                ProgressView(value: min(NSDecimalNumber(decimal: snapshot.todayKilocalories).doubleValue, NSDecimalNumber(decimal: goal).doubleValue),
                             total: NSDecimalNumber(decimal: goal).doubleValue)
                Text("of \(kcal(goal)) goal").font(.caption2).foregroundStyle(.secondary)
            } else {
                Text(snapshot.todayMealCount == 0 ? "Nothing logged yet" : "\(snapshot.todayMealCount) meals")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func bars(_ snapshot: WidgetSnapshot) -> some View {
        let peak = max(snapshot.days.map { NSDecimalNumber(decimal: $0.kilocalories).doubleValue }.max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 4) {
            Text("Last 7 days").font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(snapshot.days, id: \.day) { day in
                    VStack(spacing: 2) {
                        if day.isLogged {
                            RoundedRectangle(cornerRadius: 3).fill(Color.accentColor)
                                .frame(height: max(4, 60 * NSDecimalNumber(decimal: day.kilocalories).doubleValue / peak))
                        } else {
                            Capsule().fill(.secondary.opacity(0.3)).frame(height: 2) // not logged ≠ 0 kcal
                        }
                        Text(day.day.formatted(.dateTime.weekday(.narrow))).font(.system(size: 9)).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .bottom)
                }
            }
            .frame(height: 76, alignment: .bottom)
        }
        .frame(maxWidth: .infinity)
    }
}

@main
struct CalorieVisionWidgetBundle: WidgetBundle {
    var body: some Widget { TodayWidget() }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CalorieVisionToday", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today")
        .description("Today's calories against your goal, and the last 7 days.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
