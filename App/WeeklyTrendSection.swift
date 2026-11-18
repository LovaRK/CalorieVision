import Charts
import SwiftUI
import CVDomain
import CVLogFeature

/// "Last 7 days": calories per local day, the goal as a dashed line, and the same
/// numbers as a list (which is also the accessible/table view of the chart). ADR-015.
struct WeeklyTrendSection: View {
    let trend: WeeklyTrend
    let calorieGoal: Decimal?
    let units: DisplayUnits

    @State private var selectedDate: Date?
    private let calendar = Calendar.current

    private var selectedDay: DaySummary? {
        guard let selectedDate else { return nil }
        return trend.days.first { calendar.isDate($0.day, inSameDayAs: selectedDate) }
    }

    var body: some View {
        Section {
            if trend.loggedDays.isEmpty {
                Text("Nothing logged in the last 7 days.")
                    .foregroundStyle(.secondary)
            } else {
                chart
                    .frame(height: 180)
                    .padding(.vertical, 8)
                Text(caption)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            ForEach(trend.days.reversed()) { day in
                LabeledContent(title(for: day.day)) {
                    Text(detail(for: day))
                }
            }
        } header: {
            Text(String(localized: "Last 7 days", bundle: .main))
        } footer: {
            Text("Days with no meals show as not logged, not 0. The average counts only days you logged.")
        }
    }

    private var chart: some View {
        Chart {
            ForEach(trend.loggedDays) { day in
                BarMark(
                    x: .value("Day", day.day, unit: .day),
                    y: .value("Calories", plotValue(day.summary.kilocalories)),
                    width: .ratio(0.6)
                )
                .cornerRadius(4)
                .foregroundStyle(Color.accentColor.opacity(selectedDay == nil || selectedDay?.day == day.day ? 1 : 0.35))
                .accessibilityLabel(title(for: day.day))
                .accessibilityValue(detail(for: day))
            }
            if let calorieGoal {
                // Neutral gray so the goal never reads as data; its value is in the caption,
                // not an in-chart label that can collide with axis labels.
                RuleMark(y: .value("Goal", plotValue(calorieGoal)))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    .foregroundStyle(Color.gray)
                    .accessibilityLabel("Daily goal")
                    .accessibilityValue(units.energy(calorieGoal))
            }
        }
        .chartXScale(domain: xDomain)
        .chartXAxis {
            AxisMarks(values: trend.days.map(\.day)) { _ in
                AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine()
                AxisValueLabel()
            }
        }
        .chartYAxisLabel(units.energy.label, position: .top)
        // A tap gesture, not `.chartXSelection`: on iOS that selection only lasts while the
        // finger is down, so a tap would never leave the day's numbers on screen.
        .chartOverlay { proxy in
            GeometryReader { geometry in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .accessibilityHidden(true) // VoiceOver reads the bars and the day list instead
                    .onTapGesture { location in
                        guard let plotFrame = proxy.plotFrame else { return }
                        let x = location.x - geometry[plotFrame].origin.x
                        guard let date: Date = proxy.value(atX: x) else { return }
                        select(date)
                    }
            }
        }
    }

    /// Tapping the selected day again clears it; tapping a day with no meals clears it too.
    private func select(_ date: Date) {
        guard let day = trend.days.first(where: { calendar.isDate($0.day, inSameDayAs: date) }),
              day.isLogged,
              selectedDay?.day != day.day
        else {
            selectedDate = nil
            return
        }
        selectedDate = day.day
    }

    /// Whole days, so days without meals still get their slot on the axis.
    private var xDomain: ClosedRange<Date> {
        let first = trend.days.first?.day ?? Date()
        let lastStart = trend.days.last?.day ?? first
        let end = calendar.date(byAdding: .day, value: 1, to: lastStart) ?? lastStart
        return first...end
    }

    private var caption: String {
        if let day = selectedDay {
            return "\(title(for: day.day)): \(detail(for: day))"
        }
        guard let average = trend.averageKilocaloriesPerLoggedDay else { return "" }
        let count = trend.loggedDays.count
        var text = "Average \(units.energy(average)) on \(count) logged \(count == 1 ? "day" : "days")."
        if let calorieGoal {
            text += " Dashed line: goal \(units.energy(calorieGoal))."
        }
        return text + " Tap a bar for that day."
    }

    private func title(for day: Date) -> String {
        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    private func detail(for day: DaySummary) -> String {
        guard day.isLogged else { return "Not logged" }
        let meals = day.mealCount == 1 ? "1 meal" : "\(day.mealCount) meals"
        return "\(units.energy(day.summary.kilocalories)) · \(meals)"
    }

    /// Swift Charts plots `Double`; used for drawing only. Every number shown as text
    /// comes from the `Decimal` values (ADR-015).
    private func plotValue(_ value: Decimal) -> Double {
        NSDecimalNumber(decimal: units.energyAmount(value)).doubleValue
    }
}
