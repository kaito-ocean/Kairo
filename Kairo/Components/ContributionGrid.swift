import SwiftUI

/// Kairo's signature GitHub-inspired contribution graph.
///
/// Feed it contiguous, ascending `DayContribution`s (from `ContributionCalculator`).
/// Columns are weeks, rows are weekdays (in the user's week order). Cells size
/// themselves to the available width and the grid scrolls horizontally when a
/// long range does not fit.
struct ContributionGrid<Detail: View>: View {
    let contributions: [DayContribution]
    /// Called when the hovered day changes (nil when the pointer leaves).
    var onHover: ((DayContribution?) -> Void)? = nil
    /// Content of the popover shown when a day is clicked. Return EmptyView to disable.
    @ViewBuilder var detail: (DayKey) -> Detail

    @Environment(\.accentChoice) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var availableWidth: CGFloat = 700
    @State private var hoveredDay: DayKey?
    @State private var selectedDay: DayKey?
    @State private var appeared = false

    private let spacing: CGFloat = 3
    private let weekdayLabelWidth: CGFloat = 30
    private let monthLabelHeight: CGFloat = 16

    private var calendar: Calendar { KairoCalendar.current }

    /// Weeks × 7 slots; nil where the slot falls outside the range.
    private var weeks: [[DayContribution?]] {
        guard let first = contributions.first else { return [] }
        let byDay = Dictionary(uniqueKeysWithValues: contributions.map { ($0.day, $0) })
        var result: [[DayContribution?]] = []
        var weekStart = first.day.startOfWeek(calendar: calendar)
        let last = contributions.last?.day ?? first.day
        while weekStart <= last {
            result.append((0..<7).map { byDay[weekStart.adding(days: $0, calendar: calendar)] })
            weekStart = weekStart.adding(days: 7, calendar: calendar)
        }
        return result
    }

    private func cellSize(weekCount: Int) -> CGFloat {
        guard weekCount > 0 else { return 12 }
        let fit = (availableWidth - weekdayLabelWidth) / CGFloat(weekCount) - spacing
        return min(max(fit, 11), 26).rounded(.down)
    }

    var body: some View {
        let weeks = self.weeks
        let size = cellSize(weekCount: weeks.count)

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 0) {
                weekdayLabels(cell: size)
                VStack(alignment: .leading, spacing: 4) {
                    monthLabels(weeks: weeks, cell: size)
                    HStack(alignment: .top, spacing: spacing) {
                        ForEach(weeks.indices, id: \.self) { w in
                            VStack(spacing: spacing) {
                                ForEach(0..<7, id: \.self) { d in
                                    cell(weeks[w][d], size: size, column: w, columns: weeks.count)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .defaultScrollAnchor(.trailing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
        .onAppear {
            if reduceMotion { appeared = true } else { withAnimation(.easeOut(duration: 0.5)) { appeared = true } }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Contribution graph")
    }

    // MARK: Pieces

    private func weekdayLabels(cell: CGFloat) -> some View {
        let ordered = KairoCalendar.orderedWeekdays(calendar: calendar)
        return VStack(alignment: .leading, spacing: spacing) {
            Color.clear.frame(height: monthLabelHeight + 4 - spacing)
            ForEach(0..<7, id: \.self) { row in
                Text(row % 2 == 1 ? KairoCalendar.shortWeekdaySymbol(ordered[row], calendar: calendar) : "")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(KColor.textTertiary)
                    .frame(width: weekdayLabelWidth, height: cell, alignment: .leading)
            }
        }
    }

    private func monthLabels(weeks: [[DayContribution?]], cell: CGFloat) -> some View {
        var labels: [(Int, String)] = []
        var lastColumn = -10
        for (index, week) in weeks.enumerated() {
            let days = week.compactMap { $0?.day }
            guard let firstDay = days.first else { continue }
            let monthStart = days.first(where: { $0.day == 1 })
            if index == 0 || monthStart != nil {
                let day = monthStart ?? firstDay
                // Skip labels that would collide with the previous one.
                if index - lastColumn >= 3 || weeks.count <= 6 {
                    labels.append((index, day.date(in: calendar).formatted(.dateTime.month(.abbreviated))))
                    lastColumn = index
                }
            }
        }
        return ZStack(alignment: .topLeading) {
            Color.clear.frame(width: CGFloat(weeks.count) * (cell + spacing), height: monthLabelHeight)
            ForEach(labels, id: \.0) { column, text in
                Text(text)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(KColor.textSecondary)
                    .fixedSize()
                    .offset(x: CGFloat(column) * (cell + spacing))
            }
        }
    }

    @ViewBuilder
    private func cell(_ contribution: DayContribution?, size: CGFloat, column: Int, columns: Int) -> some View {
        if let contribution {
            let isHovered = hoveredDay == contribution.day
            let isSelected = selectedDay == contribution.day
            let shape = RoundedRectangle(cornerRadius: max(2.5, size * 0.24), style: .continuous)
            shape
                .fill(fill(for: contribution))
                .overlay(shape.strokeBorder(stroke(for: contribution, highlighted: isHovered || isSelected), lineWidth: isHovered || isSelected ? 1.5 : 1))
                .frame(width: size, height: size)
                .scaleEffect(appeared ? (isHovered ? 1.12 : 1) : 0.6)
                .opacity(appeared ? 1 : 0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovered)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: contribution.level)
                .contentShape(Rectangle())
                .onHover { hovering in
                    if hovering {
                        hoveredDay = contribution.day
                        onHover?(contribution)
                    } else if hoveredDay == contribution.day {
                        hoveredDay = nil
                        onHover?(nil)
                    }
                }
                .onTapGesture {
                    guard !contribution.isFuture else { return }
                    selectedDay = contribution.day
                }
                .popover(isPresented: Binding(
                    get: { selectedDay == contribution.day },
                    set: { if !$0 && selectedDay == contribution.day { selectedDay = nil } }
                ), arrowEdge: .bottom) {
                    detail(contribution.day)
                }
                .help(Self.tooltip(for: contribution))
                .accessibilityElement()
                .accessibilityLabel(Self.tooltip(for: contribution))
                .accessibilityAddTraits(.isButton)
        } else {
            Color.clear.frame(width: size, height: size)
        }
    }

    private func fill(for c: DayContribution) -> Color {
        switch c.level {
        case .unscheduled: .clear
        default: accent.contributionColor(level: c.level.rawValue)
        }
    }

    private func stroke(for c: DayContribution, highlighted: Bool) -> Color {
        if highlighted { return accent.color }
        if c.isFuture { return KColor.border.opacity(0.5) }
        if c.level == .unscheduled { return KColor.border }
        return .black.opacity(0.03)
    }

    static func tooltip(for c: DayContribution) -> String {
        let date = Formatting.fullDay(c.day)
        if c.isFuture { return "\(date)\nUpcoming" }
        if c.planned == 0 { return "\(date)\nNo habits planned" }
        return "\(date)\n\(c.completed) of \(c.planned) habits completed · \(Formatting.percent(c.rate))"
    }
}

/// Explains the color scale.
struct ContributionLegend: View {
    @Environment(\.accentChoice) private var accent

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 2.5).strokeBorder(KColor.border).frame(width: 10, height: 10)
                Text("Nothing planned")
            }
            HStack(spacing: 3) {
                Text("Less").padding(.trailing, 2)
                ForEach(0..<5, id: \.self) { level in
                    RoundedRectangle(cornerRadius: 2.5)
                        .fill(accent.contributionColor(level: level))
                        .frame(width: 10, height: 10)
                }
                Text("More").padding(.leading, 2)
            }
        }
        .font(.system(size: 10.5))
        .foregroundStyle(KColor.textSecondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Color scale from no habits completed to all habits completed. Outlined squares mean nothing was planned.")
    }
}

/// Range choices for the dashboard graph.
enum ContributionRange: String, CaseIterable, Identifiable {
    case days30, days90, months6, months12, calendarYear

    var id: String { rawValue }

    var title: String {
        switch self {
        case .days30: "Last 30 days"
        case .days90: "Last 90 days"
        case .months6: "Last 6 months"
        case .months12: "Last 12 months"
        case .calendarYear: "Full year (\(DayKey.today.year))"
        }
    }

    /// The displayed range. "Full year" includes upcoming days, shown as empty.
    func range(today: DayKey = .today, calendar: Calendar = KairoCalendar.current) -> DayRange {
        switch self {
        case .days30: DayRange.last(30, endingAt: today, calendar: calendar)
        case .days90: DayRange.last(90, endingAt: today, calendar: calendar)
        case .months6: DayRange(start: today.adding(months: -6, calendar: calendar).adding(days: 1, calendar: calendar), end: today)
        case .months12: DayRange(start: today.adding(months: -12, calendar: calendar).adding(days: 1, calendar: calendar), end: today)
        case .calendarYear: DayRange(start: DayKey(year: today.year, month: 1, day: 1), end: DayKey(year: today.year, month: 12, day: 31))
        }
    }

    /// The range used for statistics (never includes future days).
    func statsRange(today: DayKey = .today, calendar: Calendar = KairoCalendar.current) -> DayRange {
        let r = range(today: today, calendar: calendar)
        return DayRange(start: r.start, end: min(r.end, today))
    }
}
