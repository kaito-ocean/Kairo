import SwiftUI
import SwiftData

// MARK: - Completion control

/// Checkbox for simple habits; progress ring + entry popover for quantifiable ones.
struct HabitCheckControl: View {
    let habit: Habit
    var day: DayKey = .today
    var size: CGFloat = 22

    @Environment(\.modelContext) private var context
    @State private var showEntry = false

    var body: some View {
        let completion = habit.completion(on: day)
        let done = completion?.isCompleted ?? false
        if habit.isQuantifiable {
            Button { showEntry = true } label: {
                ProgressRing(progress: progress(completion), done: done, color: habit.habitColor.color, size: size)
            }
            .buttonStyle(.plain)
            .help("Log progress")
            .accessibilityLabel("Log progress for \(habit.name)")
            .accessibilityValue(done ? "Completed" : "\(Int(progress(completion) * 100)) percent")
            .popover(isPresented: $showEntry, arrowEdge: .trailing) {
                ProgressEntryView(habit: habit, day: day)
            }
        } else {
            KCheckbox(isOn: done, tint: habit.habitColor.color, size: size, label: habit.name) {
                HabitService(context: context).toggle(habit, on: day)
            }
        }
    }

    private func progress(_ c: HabitCompletion?) -> Double {
        guard let target = habit.targetValue, target > 0 else { return c?.isCompleted == true ? 1 : 0 }
        if c?.isCompleted == true { return 1 }
        return min((c?.completedValue ?? 0) / target, 1)
    }
}

struct ProgressRing: View {
    let progress: Double
    let done: Bool
    let color: Color
    var size: CGFloat = 22

    var body: some View {
        ZStack {
            Circle().stroke(KColor.textTertiary.opacity(0.6), lineWidth: 2)
            Circle()
                .trim(from: 0, to: done ? 1 : progress)
                .stroke(color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if done {
                Circle().fill(color)
                Image(systemName: "checkmark").font(.system(size: size * 0.45, weight: .bold)).foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: progress)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: done)
        .contentShape(Circle())
    }
}

/// Popover to log an amount, e.g. "1.5 / 2 liters".
struct ProgressEntryView: View {
    let habit: Habit
    let day: DayKey

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var value: Double = 0

    private var target: Double { habit.targetValue ?? 1 }
    private var step: Double { target <= 5 ? 0.25 : (target <= 50 ? 1 : 5) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                IconBadge(symbol: habit.icon, color: habit.habitColor.color, size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(habit.name).font(KFont.bodyMedium)
                    Text(day == .today ? "Today" : Formatting.day(day)).font(KFont.caption).foregroundStyle(KColor.textSecondary)
                }
            }
            HStack(spacing: 8) {
                Button { value = max(0, value - step) } label: { Image(systemName: "minus") }
                    .buttonStyle(SecondaryButtonStyle(compact: true))
                    .accessibilityLabel("Decrease")
                TextField("0", value: $value, format: .number.precision(.fractionLength(0...2)))
                    .textFieldStyle(KTextFieldStyle())
                    .multilineTextAlignment(.center)
                    .frame(width: 70)
                    .onSubmit(save)
                Button { value += step } label: { Image(systemName: "plus") }
                    .buttonStyle(SecondaryButtonStyle(compact: true))
                    .accessibilityLabel("Increase")
                Text("/ \(habit.targetDescription ?? "")")
                    .font(KFont.body).foregroundStyle(KColor.textSecondary)
            }
            ProgressView(value: min(value / target, 1))
                .tint(habit.habitColor.color)
            HStack {
                Button("Mark done") { value = target; save() }.buttonStyle(SecondaryButtonStyle(compact: true))
                Spacer()
                Button("Save", action: save).buttonStyle(PrimaryButtonStyle(compact: true)).keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 300)
        .onAppear { value = habit.completion(on: day)?.completedValue ?? 0 }
    }

    private func save() {
        HabitService(context: context).setProgress(habit, value: value, on: day)
        dismiss()
    }
}

// MARK: - Habit card (Habits page)

struct HabitCard: View {
    let habit: Habit
    let stats: HabitStats?
    var onOpen: () -> Void
    var onEdit: () -> Void
    var onDuplicate: () -> Void
    var onArchiveToggle: () -> Void
    var onDelete: () -> Void

    @Environment(\.modelContext) private var context
    @State private var hovering = false

    private var calendar: Calendar { KairoCalendar.current }

    var body: some View {
        let snapshot = HabitService.snapshot(of: habit)
        HStack(spacing: KSpacing.card) {
            // Left
            HStack(spacing: 12) {
                IconBadge(symbol: habit.icon, color: habit.habitColor.color, size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(habit.name).font(KFont.cardTitle).foregroundStyle(KColor.textPrimary).lineLimit(1)
                        if habit.isArchived { TagView(text: "Archived") }
                    }
                    Text(habit.details.isEmpty ? habit.frequency.summary() : habit.details)
                        .font(KFont.secondary).foregroundStyle(KColor.textSecondary).lineLimit(1)
                    HStack(spacing: 6) {
                        TagView(text: habit.frequency.summary(), color: KColor.textSecondary, symbol: "repeat")
                        if let target = habit.targetDescription { TagView(text: target, color: habit.habitColor.color, symbol: "target") }
                    }
                    .padding(.top, 2)
                }
            }
            .frame(minWidth: 200, maxWidth: .infinity, alignment: .leading)

            // Center: last 7 days + mini history
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    ForEach((0..<7).reversed(), id: \.self) { offset in
                        let day = DayKey.today.adding(days: -offset, calendar: calendar)
                        DayDot(habit: habit, snapshot: snapshot, day: day)
                    }
                }
                MiniHistory(snapshot: snapshot, color: habit.habitColor.color)
            }
            .fixedSize()

            // Right
            HStack(spacing: KSpacing.card) {
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 3) {
                        Image(systemName: "flame.fill").font(.system(size: 11)).foregroundStyle(KColor.warning)
                        Text("\(stats?.currentStreak ?? 0)").font(.system(size: 17, weight: .bold).monospacedDigit())
                    }
                    Text("day streak").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                }
                VStack(alignment: .trailing, spacing: 2) {
                    Text(Formatting.percent(stats?.rate)).font(.system(size: 17, weight: .bold).monospacedDigit())
                    Text("30-day rate").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                }
                .frame(minWidth: 64, alignment: .trailing)
                Menu {
                    menuItems
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(KColor.textSecondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .menuStyle(.button)
        .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .frame(width: 28)
                .help("More options")
            }
        }
        .kairoCard(padding: KSpacing.component, hoverable: true)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .contextMenu { menuItems }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Open", onOpen)
    }

    @ViewBuilder
    private var menuItems: some View {
        Button("Open", systemImage: "arrow.up.right", action: onOpen)
        Button("Edit…", systemImage: "pencil", action: onEdit)
        Button("Duplicate", systemImage: "plus.square.on.square", action: onDuplicate)
        Button(habit.isArchived ? "Restore" : "Archive", systemImage: habit.isArchived ? "tray.and.arrow.up" : "archivebox", action: onArchiveToggle)
        Divider()
        Button("Delete…", systemImage: "trash", role: .destructive, action: onDelete)
    }
}

/// One day in the 7-day strip: clickable to log that day.
private struct DayDot: View {
    let habit: Habit
    let snapshot: HabitSnapshot
    let day: DayKey

    @Environment(\.modelContext) private var context
    @State private var showEntry = false

    var body: some View {
        let planned = snapshot.isPlanned(on: day, calendar: KairoCalendar.current)
        let done = snapshot.isCompleted(on: day)
        let color = habit.habitColor.color
        VStack(spacing: 3) {
            Text(KairoCalendar.veryShortWeekdaySymbol(day.weekday()))
                .font(.system(size: 9, weight: day == .today ? .bold : .medium))
                .foregroundStyle(day == .today ? color : KColor.textTertiary)
            Button {
                if habit.isQuantifiable { showEntry = true } else { HabitService(context: context).toggle(habit, on: day) }
            } label: {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(done ? color : (planned ? KColor.subtleFill : .clear))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(done ? .clear : KColor.border, style: StrokeStyle(lineWidth: 1, dash: planned ? [] : [2, 2]))
                    )
                    .overlay {
                        if done { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white) }
                    }
                    .frame(width: 20, height: 20)
                    .animation(.spring(response: 0.3, dampingFraction: 0.6), value: done)
            }
            .buttonStyle(.plain)
            .disabled(habit.isArchived)
            .help("\(Formatting.fullDay(day)) — \(done ? "completed" : (planned ? "not completed" : "not planned"))")
            .popover(isPresented: $showEntry) { ProgressEntryView(habit: habit, day: day) }
        }
    }
}

/// Last ~5 weeks of history as a single row of tiny squares.
private struct MiniHistory: View {
    let snapshot: HabitSnapshot
    let color: Color

    var body: some View {
        let calendar = KairoCalendar.current
        let today = DayKey.today
        HStack(spacing: 2) {
            ForEach((0..<35).reversed(), id: \.self) { offset in
                let day = today.adding(days: -offset, calendar: calendar)
                let planned = snapshot.isPlanned(on: day, calendar: calendar)
                let done = snapshot.isCompleted(on: day)
                RoundedRectangle(cornerRadius: 1.2)
                    .fill(done ? color : (planned ? KColor.border : KColor.subtleFill.opacity(0.5)))
                    .frame(width: 3, height: 10)
            }
        }
        .accessibilityHidden(true)
    }
}
