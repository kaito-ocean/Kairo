import SwiftUI
import SwiftData
import Charts

struct AnalyticsView: View {
    @Environment(AppState.self) private var appState
    @Query(sort: \Habit.sortOrder) private var habits: [Habit]
    @Query private var completions: [HabitCompletion]
    @State private var period: AnalyticsPeriod = .month

    var body: some View {
        let calendar = KairoCalendar.current
        let today = DayKey.today
        let snapshots = HabitService.snapshots(habits: habits, completions: completions, calendar: calendar)
        let range = period.range(habits: snapshots, today: today, calendar: calendar)
        let hasData = !completions.filter(\.isCompleted).isEmpty

        ScrollView {
            VStack(alignment: .leading, spacing: KSpacing.section) {
                PageHeader(title: "Analytics", subtitle: "Track your progress and gain insights.") {
                    SegmentedTabs(options: AnalyticsPeriod.allCases, selection: $period, title: \.rawValue)
                }

                if habits.isEmpty || !hasData {
                    EmptyStateView(symbol: "chart.bar.xaxis",
                                   title: "Your insights will appear as you build your activity history.",
                                   message: habits.isEmpty ? "Create a habit and complete it for a few days." : "Complete your habits for a few days to see trends here.",
                                   actionTitle: habits.isEmpty ? "Create your first habit" : "Go to today's habits") {
                        if habits.isEmpty { appState.showNewHabit = true } else { appState.navigate(to: .dashboard) }
                    }
                    .kairoCard()
                } else {
                    content(snapshots: snapshots, range: range, today: today, calendar: calendar)
                }
            }
            .padding(KLayout.pagePadding)
            .frame(maxWidth: KLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.top)
    }

    @ViewBuilder
    private func content(snapshots: [HabitSnapshot], range: DayRange, today: DayKey, calendar: Calendar) -> some View {
        let summary = AnalyticsEngine.summary(habits: snapshots, range: range, today: today, calendar: calendar, comparePrevious: period != .all)
        let stats = AnalyticsEngine.habitStats(habits: snapshots, range: range, today: today, calendar: calendar)
        let activity = StreakCalculator.activityStreak(habits: snapshots, today: today, calendar: calendar)
        let best = stats.filter { $0.planned >= 3 }.max { ($0.rate ?? 0) < ($1.rate ?? 0) }
        let points = AnalyticsEngine.ratePoints(habits: snapshots, range: range, today: today, calendar: calendar)
        let weekdays = AnalyticsEngine.weekdayTotals(habits: snapshots, range: range, today: today, calendar: calendar)
        let insights = AnalyticsEngine.insights(habits: snapshots, range: range, today: today, calendar: calendar)

        HStack(spacing: KSpacing.standard) {
            StatisticCard(symbol: "percent", label: "Completion rate", value: Formatting.percent(summary.rate),
                          change: summary.rateChange, changeSuffix: period.comparisonLabel, changeIsPoints: true,
                          footnote: period == .all ? "Since \(Formatting.day(range.start))" : nil)
            StatisticCard(symbol: "flame.fill", label: "Current streak", value: Formatting.days(activity.current), tint: KColor.warning,
                          footnote: "Longest: \(Formatting.days(activity.longest))")
            StatisticCard(symbol: "checkmark.circle.fill", label: "Total completions", value: "\(summary.completed)", tint: KColor.success,
                          change: summary.completedChange, changeSuffix: period.comparisonLabel,
                          footnote: period == .all ? "\(summary.planned) planned" : "No earlier data to compare")
            StatisticCard(symbol: "star.fill", label: "Best habit", value: best?.habit.name ?? "—", tint: KColor.secondaryAccent,
                          footnote: best.map { "\(Formatting.percent($0.rate)) completion" } ?? "Needs a few more days")
        }

        CompletionRateChart(points: points, weekly: range.count(calendar: calendar) > 120)

        HStack(alignment: .top, spacing: KSpacing.card) {
            HabitBreakdownChart(stats: stats.filter { $0.completed > 0 })
            WeekdayChart(totals: weekdays)
        }

        HStack(alignment: .top, spacing: KSpacing.card) {
            BestStreaksList(stats: stats)
            InsightsCard(insights: insights)
        }
    }
}

// MARK: - Completion rate

private struct CompletionRateChart: View {
    let points: [RatePoint]
    let weekly: Bool

    @Environment(\.accentChoice) private var accent
    @State private var selectedDate: Date?

    private var selected: RatePoint? {
        guard let selectedDate else { return nil }
        return points.min { abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: KSpacing.component) {
            CardHeader(title: "Completion rate", subtitle: weekly ? "Weekly average of planned habits completed" : "Share of planned habits completed each day")
            if points.count < 2 {
                EmptyStateView(symbol: "chart.xyaxis.line", title: "Not enough days yet.", message: "The trend line appears after two days with planned habits.", compact: true)
            } else {
                Chart {
                    ForEach(points) { point in
                        AreaMark(x: .value("Date", point.date), y: .value("Rate", point.rate))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(LinearGradient(colors: [accent.color.opacity(0.25), accent.color.opacity(0.01)], startPoint: .top, endPoint: .bottom))
                        LineMark(x: .value("Date", point.date), y: .value("Rate", point.rate))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(accent.color)
                            .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    }
                    if let selected {
                        RuleMark(x: .value("Date", selected.date))
                            .foregroundStyle(KColor.border)
                            .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                ChartTooltip(title: weekly ? "Week of \(Formatting.day(selected.day))" : Formatting.fullDay(selected.day),
                                             lines: ["\(Formatting.percent(selected.rate)) · \(selected.completed) of \(selected.planned) habits"])
                            }
                        PointMark(x: .value("Date", selected.date), y: .value("Rate", selected.rate))
                            .foregroundStyle(accent.color)
                            .symbolSize(60)
                    }
                }
                .chartYScale(domain: 0...1.05)
                .chartXSelection(value: $selectedDate)
                .chartYAxis {
                    AxisMarks(position: .leading, values: [0, 0.25, 0.5, 0.75, 1]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3])).foregroundStyle(KColor.border)
                        AxisValueLabel { if let v = value.as(Double.self) { Text(Formatting.percent(v)).font(.system(size: 10)) } }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 6)) { _ in
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day()).font(.system(size: 10))
                    }
                }
                .frame(height: 220)
                .animation(.smooth(duration: 0.45), value: points)
            }
        }
        .kairoCard()
    }
}

// MARK: - Breakdown

private struct HabitBreakdownChart: View {
    let stats: [HabitStats]
    @State private var selectedCount: Int?

    private var selectedHabit: HabitStats? {
        guard let selectedCount else { return nil }
        var running = 0
        for s in stats {
            running += s.completed
            if selectedCount <= running { return s }
        }
        return nil
    }

    var body: some View {
        let total = stats.reduce(0) { $0 + $1.completed }
        VStack(alignment: .leading, spacing: KSpacing.component) {
            CardHeader(title: "Habit breakdown", subtitle: "Share of completions in this period")
            if stats.isEmpty {
                EmptyStateView(symbol: "chart.pie", title: "No completions in this period.", compact: true)
            } else {
                HStack(spacing: KSpacing.card) {
                    Chart(stats) { s in
                        SectorMark(angle: .value("Completions", s.completed), innerRadius: .ratio(0.64), angularInset: 1.5)
                            .cornerRadius(4)
                            .foregroundStyle(HabitColor.named(s.habit.color).color)
                            .opacity(selectedHabit == nil || selectedHabit?.id == s.id ? 1 : 0.4)
                    }
                    .chartAngleSelection(value: $selectedCount)
                    .chartBackground { _ in
                        VStack(spacing: 0) {
                            Text(selectedHabit.map { "\($0.completed)" } ?? "\(total)").font(KFont.statisticSmall)
                            Text(selectedHabit?.habit.name ?? "completions").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                                .lineLimit(1).frame(maxWidth: 90)
                        }
                    }
                    .frame(width: 170, height: 170)

                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(stats.sorted { $0.completed > $1.completed }) { s in
                            HStack(spacing: 8) {
                                Circle().fill(HabitColor.named(s.habit.color).color).frame(width: 8, height: 8)
                                Text(s.habit.name).font(KFont.secondary).lineLimit(1)
                                Spacer(minLength: 6)
                                Text(Formatting.percent(s.rate)).font(.system(size: 12, weight: .semibold).monospacedDigit())
                                    .help("\(s.completed) of \(s.planned) planned days completed")
                            }
                        }
                        Text("Percent = completion rate of each habit")
                            .font(KFont.caption).foregroundStyle(KColor.textTertiary).padding(.top, 2)
                    }
                }
            }
        }
        .kairoCard()
    }
}

// MARK: - Weekday productivity

private struct WeekdayChart: View {
    let totals: [WeekdayTotal]
    @Environment(\.accentChoice) private var accent
    @State private var selected: String?

    var body: some View {
        let best = totals.max { $0.completed < $1.completed }
        VStack(alignment: .leading, spacing: KSpacing.component) {
            CardHeader(title: "Weekly productivity", subtitle: "Total habits completed by day of the week")
            Chart(totals) { t in
                BarMark(x: .value("Day", t.label), y: .value("Completed", t.completed), width: .ratio(0.55))
                    .foregroundStyle(t.weekday == best?.weekday && t.completed > 0 ? accent.color : accent.color.opacity(0.45))
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                    .annotation(position: .top) {
                        if selected == t.label {
                            ChartTooltip(title: t.label, lines: ["\(t.completed) completed", "\(Formatting.percent(t.rate)) of planned"])
                        }
                    }
            }
            .chartXSelection(value: $selected)
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3])).foregroundStyle(KColor.border)
                    AxisValueLabel().font(.system(size: 10))
                }
            }
            .frame(height: 170)
            .animation(.smooth(duration: 0.4), value: totals)
        }
        .kairoCard()
    }
}

// MARK: - Streaks & insights

private struct BestStreaksList: View {
    let stats: [HabitStats]
    @Environment(AppState.self) private var appState

    var body: some View {
        let ranked = stats.sorted { ($0.longestStreak, $0.currentStreak) > ($1.longestStreak, $1.currentStreak) }.prefix(6)
        VStack(alignment: .leading, spacing: KSpacing.standard) {
            CardHeader(title: "Best streaks", subtitle: "Ranked by longest streak")
            ForEach(Array(ranked.enumerated()), id: \.element.id) { index, s in
                Button { appState.openHabit(s.habit.id) } label: {
                    HStack(spacing: 10) {
                        Text("\(index + 1)").font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .foregroundStyle(KColor.textTertiary).frame(width: 16)
                        IconBadge(symbol: s.habit.icon, color: HabitColor.named(s.habit.color).color, size: 28)
                        Text(s.habit.name).font(KFont.bodyMedium).foregroundStyle(KColor.textPrimary).lineLimit(1)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(Formatting.days(s.longestStreak)).font(.system(size: 13, weight: .semibold).monospacedDigit())
                            Text("current \(s.currentStreak)").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                    .hoverHighlight()
                }
                .buttonStyle(.plain)
            }
        }
        .kairoCard()
    }
}

private struct InsightsCard: View {
    let insights: [Insight]
    @Environment(\.accentChoice) private var accent

    var body: some View {
        VStack(alignment: .leading, spacing: KSpacing.standard) {
            CardHeader(title: "Insights", subtitle: "Generated from your own history")
            if insights.isEmpty {
                EmptyStateView(symbol: "sparkles", title: "Not enough data yet.",
                               message: "Insights appear once this period has at least two weeks of activity.", compact: true)
            } else {
                ForEach(insights) { insight in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: insight.symbol)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(accent.color)
                            .frame(width: 26, height: 26)
                            .background(Circle().fill(accent.softFill))
                        Text(insight.text)
                            .font(KFont.body)
                            .foregroundStyle(KColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .kairoCard()
    }
}
