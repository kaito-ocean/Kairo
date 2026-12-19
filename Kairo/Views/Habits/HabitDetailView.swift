import SwiftUI
import SwiftData
import Charts

/// Full history for one habit: stats, personal contribution graph, weekly and
/// monthly charts, a month calendar, and the raw completion records.
struct HabitDetailView: View {
    let habit: Habit
    let completions: [HabitCompletion]

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @State private var editing = false
    @State private var confirmDelete = false

    var body: some View {
        let calendar = KairoCalendar.current
        let today = DayKey.today
        let snapshot = HabitService.snapshots(habits: [habit], completions: completions.filter { $0.habitID == habit.id }, calendar: calendar).first
            ?? HabitService.snapshot(of: habit)
        let streaks = StreakCalculator.streaks(for: snapshot, today: today, calendar: calendar)
        let allTime = AnalyticsEngine.habitStats(habits: [snapshot], range: DayRange(start: min(snapshot.firstDay, today), end: today), today: today, calendar: calendar).first
        let yearRange = DayRange(start: today.adding(months: -12, calendar: calendar).adding(days: 1, calendar: calendar), end: today)
        let contributions = ContributionCalculator.contributions(habits: [snapshot], range: yearRange, today: today, calendar: calendar)

        ScrollView {
            VStack(alignment: .leading, spacing: KSpacing.section) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { appState.habitDetailID = nil }
                } label: {
                    Label("Habits", systemImage: "chevron.left")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(KColor.textSecondary)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape, modifiers: [])
                .help("Back to all habits (Esc)")

                header

                HStack(spacing: KSpacing.standard) {
                    StatisticCard(symbol: "flame.fill", label: "Current streak", value: Formatting.days(streaks.current), tint: KColor.warning)
                    StatisticCard(symbol: "trophy.fill", label: "Longest streak", value: Formatting.days(streaks.longest), tint: habit.habitColor.color)
                    StatisticCard(symbol: "checkmark.circle.fill", label: "Total completions", value: "\(snapshot.completedDays.count)", tint: KColor.success)
                    StatisticCard(symbol: "percent", label: "Completion rate", value: Formatting.percent(allTime?.rate), tint: KColor.secondaryAccent,
                                  footnote: "Since \(Formatting.day(snapshot.firstDay))")
                }

                VStack(alignment: .leading, spacing: KSpacing.component) {
                    CardHeader(title: "Last 12 months", subtitle: "\(contributions.reduce(0) { $0 + $1.completed }) completions") {
                        ContributionLegend()
                    }
                    ContributionGrid(contributions: contributions) { day in
                        DayDetailView(day: day, habitFilter: habit.id)
                    }
                }
                .kairoCard(padding: KSpacing.section)

                HStack(alignment: .top, spacing: KSpacing.card) {
                    WeeklyHistoryChart(snapshot: snapshot, color: habit.habitColor.color)
                    MonthlyHistoryChart(snapshot: snapshot, color: habit.habitColor.color)
                }

                HStack(alignment: .top, spacing: KSpacing.card) {
                    HabitMonthCalendar(habit: habit, snapshot: snapshot)
                    CompletionRecordsList(habit: habit)
                }
            }
            .padding(KLayout.pagePadding)
            .frame(maxWidth: KLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.top)
        .sheet(isPresented: $editing) { HabitEditorSheet(habit: habit) }
        .confirmationDialog("Delete “\(habit.name)”?", isPresented: $confirmDelete) {
            Button("Archive Instead") { HabitService(context: context).archive(habit) }
            Button("Delete Habit and History", role: .destructive) {
                appState.habitDetailID = nil
                HabitService(context: context).delete(habit)
            }
        } message: {
            Text("Deleting permanently removes \(snapshot.completedDays.count) completion records. Archiving keeps them.")
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: KSpacing.component) {
            IconBadge(symbol: habit.icon, color: habit.habitColor.color, size: 52)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(habit.name).font(KFont.pageTitle).foregroundStyle(KColor.textPrimary)
                    if habit.isArchived { TagView(text: "Archived") }
                }
                if !habit.details.isEmpty {
                    Text(habit.details).font(KFont.body).foregroundStyle(KColor.textSecondary)
                }
                HStack(spacing: 6) {
                    TagView(text: habit.frequency.summary(), symbol: "repeat")
                    if let target = habit.targetDescription { TagView(text: target, color: habit.habitColor.color, symbol: "target") }
                    if let minutes = habit.reminderMinutes,
                       let time = Calendar.current.date(from: DateComponents(hour: minutes / 60, minute: minutes % 60)) {
                        TagView(text: Formatting.time(time), symbol: "bell")
                    }
                }
            }
            Spacer()
            if !habit.isArchived {
                VStack(spacing: 4) {
                    HabitCheckControl(habit: habit, size: 30)
                    Text("Today").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                }
                .padding(.trailing, 8)
            }
            Button("Edit") { editing = true }.buttonStyle(SecondaryButtonStyle())
            Menu {
                Button(habit.isArchived ? "Restore" : "Archive", systemImage: "archivebox") {
                    if habit.isArchived { HabitService(context: context).unarchive(habit) } else { HabitService(context: context).archive(habit) }
                }
                Divider()
                Button("Delete…", systemImage: "trash", role: .destructive) { confirmDelete = true }
            } label: {
                Image(systemName: "ellipsis").frame(width: 20)
            }
            .menuStyle(.button)
        .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .frame(width: 36, height: 36)
            .background(RoundedRectangle(cornerRadius: KRadius.control).strokeBorder(KColor.border))
            .help("More options")
        }
    }
}

// MARK: - Charts

private struct WeeklyHistoryChart: View {
    let snapshot: HabitSnapshot
    let color: Color

    var body: some View {
        let calendar = KairoCalendar.current
        let today = DayKey.today
        let thisWeek = today.startOfWeek(calendar: calendar)
        let weeks: [(start: DayKey, completed: Int, planned: Int)] = (0..<12).reversed().map { back in
            let start = thisWeek.adding(days: -7 * back, calendar: calendar)
            var completed = 0, planned = 0
            for offset in 0..<7 {
                let day = start.adding(days: offset, calendar: calendar)
                guard day <= today else { continue }
                if snapshot.isPlanned(on: day, calendar: calendar) {
                    planned += 1
                    if snapshot.isCompleted(on: day) { completed += 1 }
                }
            }
            return (start, completed, planned)
        }

        VStack(alignment: .leading, spacing: KSpacing.component) {
            CardHeader(title: "Weekly history", subtitle: "Completions per week, last 12 weeks")
            Chart(weeks, id: \.start) { week in
                BarMark(x: .value("Week", week.start.date(in: calendar), unit: .weekOfYear), y: .value("Planned", week.planned), width: .ratio(0.6))
                    .foregroundStyle(color.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                BarMark(x: .value("Week", week.start.date(in: calendar), unit: .weekOfYear), y: .value("Completed", week.completed), width: .ratio(0.6))
                    .foregroundStyle(color)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .weekOfYear, count: 3)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day()).font(.system(size: 10))
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3])).foregroundStyle(KColor.border)
                    AxisValueLabel().font(.system(size: 10))
                }
            }
            .frame(height: 160)
        }
        .kairoCard()
    }
}

private struct MonthlyHistoryChart: View {
    let snapshot: HabitSnapshot
    let color: Color

    var body: some View {
        let calendar = KairoCalendar.current
        let today = DayKey.today
        let months: [(start: DayKey, rate: Double, hasData: Bool)] = (0..<12).reversed().map { back in
            let start = today.startOfMonth.adding(months: -back, calendar: calendar)
            let end = min(start.adding(months: 1, calendar: calendar).adding(days: -1, calendar: calendar), today)
            var completed = 0, planned = 0
            for day in DayRange(start: start, end: end).days(calendar: calendar) where snapshot.isPlanned(on: day, calendar: calendar) {
                planned += 1
                if snapshot.isCompleted(on: day) { completed += 1 }
            }
            return (start, planned > 0 ? Double(completed) / Double(planned) : 0, planned > 0)
        }

        VStack(alignment: .leading, spacing: KSpacing.component) {
            CardHeader(title: "Monthly history", subtitle: "Completion rate per month")
            Chart(months.filter(\.hasData), id: \.start) { month in
                BarMark(x: .value("Month", month.start.date(in: calendar), unit: .month), y: .value("Rate", month.rate), width: .ratio(0.6))
                    .foregroundStyle(color.gradient)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            .chartYScale(domain: 0...1)
            .chartYAxis {
                AxisMarks(position: .leading, values: [0, 0.5, 1]) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3])).foregroundStyle(KColor.border)
                    AxisValueLabel { if let v = value.as(Double.self) { Text(Formatting.percent(v)).font(.system(size: 10)) } }
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month, count: 2)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated)).font(.system(size: 10))
                }
            }
            .frame(height: 160)
        }
        .kairoCard()
    }
}

// MARK: - Month calendar

private struct HabitMonthCalendar: View {
    let habit: Habit
    let snapshot: HabitSnapshot

    @State private var month = DayKey.today.startOfMonth
    @State private var selected: DayKey?

    var body: some View {
        let calendar = KairoCalendar.current
        let firstCell = month.startOfWeek(calendar: calendar)
        let nextMonth = month.adding(months: 1, calendar: calendar)
        let weeks = Int(ceil(Double(firstCell.days(to: nextMonth, calendar: calendar)) / 7.0))
        let color = habit.habitColor.color

        VStack(alignment: .leading, spacing: KSpacing.standard) {
            HStack {
                Text(month.date(in: calendar).formatted(.dateTime.month(.wide).year()))
                    .font(KFont.cardTitle)
                Spacer()
                IconButton(symbol: "chevron.left", help: "Previous month", size: 26) { month = month.adding(months: -1, calendar: calendar) }
                IconButton(symbol: "chevron.right", help: "Next month", size: 26) { month = month.adding(months: 1, calendar: calendar) }
                    .disabled(nextMonth > .today)
            }
            HStack(spacing: 4) {
                ForEach(KairoCalendar.orderedWeekdays(calendar: calendar), id: \.self) { weekday in
                    Text(KairoCalendar.shortWeekdaySymbol(weekday, calendar: calendar))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(KColor.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            VStack(spacing: 4) {
                ForEach(0..<weeks, id: \.self) { w in
                    HStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { d in
                            let day = firstCell.adding(days: w * 7 + d, calendar: calendar)
                            let inMonth = day.month == month.month && day.year == month.year
                            let done = snapshot.isCompleted(on: day)
                            let planned = snapshot.isPlanned(on: day, calendar: calendar)
                            let future = day > .today
                            Button { selected = day } label: {
                                Text("\(day.day)")
                                    .font(.system(size: 11.5, weight: day == .today ? .bold : .regular).monospacedDigit())
                                    .foregroundStyle(done ? .white : (inMonth ? (future ? KColor.textTertiary : KColor.textPrimary) : KColor.textTertiary.opacity(0.5)))
                                    .frame(maxWidth: .infinity, minHeight: 30)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(done ? color : (planned && !future && inMonth ? color.opacity(0.08) : .clear))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .strokeBorder(day == .today ? color : .clear, lineWidth: 1.5)
                                    )
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(future || !inMonth)
                            .opacity(inMonth ? 1 : 0.4)
                            .help(Formatting.fullDay(day))
                            .popover(isPresented: Binding(get: { selected == day }, set: { if !$0 { selected = nil } })) {
                                CompletionRecordEditor(habit: habit, day: day)
                            }
                        }
                    }
                }
            }
            HStack(spacing: 12) {
                legendItem(color: color, text: "Completed")
                legendItem(color: color.opacity(0.15), text: "Planned")
            }
            .font(KFont.caption)
            .foregroundStyle(KColor.textSecondary)
        }
        .kairoCard()
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 10, height: 10)
            Text(text)
        }
    }
}

/// Inspect and edit the record for one day (completion, amount, note).
struct CompletionRecordEditor: View {
    let habit: Habit
    let day: DayKey

    @Environment(\.modelContext) private var context
    @State private var notes = ""

    var body: some View {
        let completion = habit.completion(on: day)
        VStack(alignment: .leading, spacing: 12) {
            Text(Formatting.fullDay(day)).font(KFont.cardTitle)
            HStack(spacing: 10) {
                HabitCheckControl(habit: habit, day: day, size: 22)
                Text(completion?.isCompleted == true ? "Completed" : "Not completed").font(KFont.body)
                Spacer()
                if let value = completion?.completedValue, let target = habit.targetDescription {
                    Text("\(Formatting.number(value)) / \(target)").font(KFont.secondary).foregroundStyle(KColor.textSecondary)
                }
            }
            if let completion, completion.isCompleted {
                Text("Logged \(Formatting.dateTime(completion.completionDate))")
                    .font(KFont.caption).foregroundStyle(KColor.textTertiary)
            }
            FormField(label: "Note") {
                TextField("How did it go?", text: $notes, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(2...4)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: KRadius.control).fill(KColor.background))
                    .overlay(RoundedRectangle(cornerRadius: KRadius.control).strokeBorder(KColor.border))
                    .onSubmit(saveNotes)
            }
            HStack {
                Spacer()
                Button("Save note", action: saveNotes).buttonStyle(SecondaryButtonStyle(compact: true))
            }
        }
        .padding(16)
        .frame(width: 300)
        .onAppear { notes = habit.completion(on: day)?.notes ?? "" }
        .onDisappear(perform: saveNotes)
    }

    private func saveNotes() {
        guard notes != (habit.completion(on: day)?.notes ?? "") else { return }
        HabitService(context: context).setNotes(habit, notes: notes, on: day)
    }
}

private struct CompletionRecordsList: View {
    let habit: Habit

    var body: some View {
        let records = habit.sortedCompletions.prefix(12)
        VStack(alignment: .leading, spacing: KSpacing.standard) {
            CardHeader(title: "Recent records", subtitle: "Every log is kept, including partial progress")
            if records.isEmpty {
                EmptyStateView(symbol: "clock", title: "No records yet.", message: "Complete this habit to start its history.", compact: true)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(records)) { record in
                        HStack(spacing: 10) {
                            Image(systemName: record.isCompleted ? "checkmark.circle.fill" : "circle.dotted")
                                .foregroundStyle(record.isCompleted ? habit.habitColor.color : KColor.textTertiary)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(record.day.map(Formatting.day) ?? "—").font(KFont.body)
                                if let notes = record.notes, !notes.isEmpty {
                                    Text(notes).font(KFont.caption).foregroundStyle(KColor.textSecondary).lineLimit(1)
                                }
                            }
                            Spacer()
                            if let value = record.completedValue {
                                Text("\(Formatting.number(value)) \(habit.targetUnit ?? "")")
                                    .font(KFont.secondary.monospacedDigit()).foregroundStyle(KColor.textSecondary)
                            }
                        }
                        .padding(.vertical, 7)
                        Divider().overlay(KColor.border)
                    }
                }
            }
        }
        .kairoCard()
    }
}
