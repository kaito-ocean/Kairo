import SwiftUI
import Charts

/// One bar per day: completed habits, with the remaining planned habits stacked faintly behind.
struct WeeklyProgressChart: View {
    let contributions: [DayContribution]

    @Environment(\.accentChoice) private var accent
    @State private var selectedLabel: String?

    private struct Bar: Identifiable {
        let label: String
        let day: DayKey
        let kind: String
        let value: Int
        var id: String { "\(day.rawValue)-\(kind)" }
    }

    private var bars: [Bar] {
        contributions.flatMap { c -> [Bar] in
            let label = KairoCalendar.shortWeekdaySymbol(c.day.weekday())
            return [
                Bar(label: label, day: c.day, kind: "Completed", value: c.completed),
                Bar(label: label, day: c.day, kind: "Remaining", value: max(c.planned - c.completed, 0)),
            ]
        }
    }

    private var selected: DayContribution? {
        guard let selectedLabel else { return nil }
        return contributions.first { KairoCalendar.shortWeekdaySymbol($0.day.weekday()) == selectedLabel }
    }

    var body: some View {
        Chart {
            ForEach(bars) { bar in
                BarMark(
                    x: .value("Day", bar.label),
                    y: .value("Habits", bar.value),
                    width: .ratio(0.55)
                )
                .foregroundStyle(by: .value("Status", bar.kind))
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .opacity(selectedLabel == nil || selectedLabel == bar.label ? 1 : 0.45)
            }
            if let selected, let selectedLabel {
                RuleMark(x: .value("Day", selectedLabel))
                    .foregroundStyle(.clear)
                    .annotation(position: .top, spacing: 2, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        ChartTooltip(title: Formatting.fullDay(selected.day),
                                     lines: selected.isFuture ? ["Upcoming"] : ["\(selected.completed) of \(selected.planned) completed"])
                    }
            }
        }
        .chartForegroundStyleScale(["Completed": accent.color, "Remaining": accent.color.opacity(0.14)])
        .chartLegend(.hidden)
        .chartXSelection(value: $selectedLabel)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3])).foregroundStyle(KColor.border)
                AxisValueLabel().font(.system(size: 10)).foregroundStyle(KColor.textTertiary)
            }
        }
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let label = value.as(String.self) {
                        let isToday = contributions.contains { $0.day == .today && KairoCalendar.shortWeekdaySymbol($0.day.weekday()) == label }
                        Text(label)
                            .font(.system(size: 11, weight: isToday ? .bold : .regular))
                            .foregroundStyle(isToday ? accent.color : KColor.textSecondary)
                    }
                }
            }
        }
        .animation(.smooth(duration: 0.4), value: contributions)
    }
}

/// Floating label used for chart selections.
struct ChartTooltip: View {
    let title: String
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(KColor.textPrimary)
            ForEach(lines, id: \.self) { Text($0).font(.system(size: 11)).foregroundStyle(KColor.textSecondary) }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(KColor.card))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(KColor.border))
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
        .fixedSize()
    }
}
