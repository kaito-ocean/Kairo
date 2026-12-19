import SwiftUI
import SwiftData

/// Create or edit a habit.
struct HabitEditorSheet: View {
    let habit: Habit?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.accentChoice) private var accent
    @Query private var allHabits: [Habit]
    @AppStorage(SettingsKey.notificationsEnabled) private var notificationsEnabled = false

    @State private var draft = HabitDraft()
    @State private var showProblems = false
    @FocusState private var nameFocused: Bool

    static let icons = [
        "drop.fill", "figure.run", "book.fill", "brain.head.profile", "leaf.fill", "bed.double.fill",
        "dumbbell.fill", "figure.walk", "bicycle", "heart.fill", "fork.knife", "cup.and.saucer.fill",
        "pencil.and.scribble", "laptopcomputer", "music.note", "paintbrush.fill", "globe", "sun.max.fill",
        "moon.stars.fill", "pills.fill", "phone.down.fill", "dollarsign.circle.fill", "house.fill", "star.fill",
    ]

    private static let unitSuggestions = ["liters", "pages", "minutes", "glasses", "steps", "km"]

    var body: some View {
        SheetScaffold(
            title: habit == nil ? "New Habit" : "Edit Habit",
            subtitle: habit == nil ? "Small, specific and repeatable works best." : nil,
            symbol: draft.icon
        ) {
            FormField(label: "Name") {
                TextField("e.g. Read 20 pages", text: $draft.name)
                    .textFieldStyle(KTextFieldStyle())
                    .focused($nameFocused)
            }
            FormField(label: "Description", hint: "Optional") {
                TextField("Why does this matter to you?", text: $draft.details, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(KFont.body)
                    .lineLimit(2...4)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: KRadius.control).fill(KColor.background))
                    .overlay(RoundedRectangle(cornerRadius: KRadius.control).strokeBorder(KColor.border))
            }

            HStack(alignment: .top, spacing: KSpacing.card) {
                FormField(label: "Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 6), count: 8), spacing: 6) {
                        ForEach(Self.icons, id: \.self) { icon in
                            Button { draft.icon = icon } label: {
                                Image(systemName: icon)
                                    .font(.system(size: 13))
                                    .frame(width: 30, height: 30)
                                    .foregroundStyle(draft.icon == icon ? .white : KColor.textSecondary)
                                    .background(RoundedRectangle(cornerRadius: 7).fill(draft.icon == icon ? draft.color.color : KColor.background))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(icon)
                        }
                    }
                }
                FormField(label: "Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(24), spacing: 8), count: 3), spacing: 8) {
                        ForEach(HabitColor.allCases) { color in
                            Button { draft.color = color } label: {
                                Circle()
                                    .fill(color.color)
                                    .frame(width: 22, height: 22)
                                    .overlay(Circle().strokeBorder(.white, lineWidth: draft.color == color ? 2 : 0).padding(1))
                                    .overlay(Circle().strokeBorder(color.color, lineWidth: draft.color == color ? 1.5 : 0).padding(-2))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(color.rawValue.capitalized)
                            .accessibilityAddTraits(draft.color == color ? .isSelected : [])
                        }
                    }
                }
            }

            FormField(label: "Frequency") {
                VStack(alignment: .leading, spacing: 10) {
                    SegmentedTabs(options: HabitFrequency.Kind.allCases, selection: $draft.frequencyKind, title: \.title)
                    switch draft.frequencyKind {
                    case .daily:
                        EmptyView()
                    case .weekdays:
                        HStack(spacing: 6) {
                            ForEach(KairoCalendar.orderedWeekdays(), id: \.self) { weekday in
                                let on = draft.weekdays.contains(weekday)
                                Button {
                                    if on { draft.weekdays.remove(weekday) } else { draft.weekdays.insert(weekday) }
                                } label: {
                                    Text(KairoCalendar.shortWeekdaySymbol(weekday))
                                        .font(.system(size: 12, weight: .medium))
                                        .frame(width: 44, height: 28)
                                        .foregroundStyle(on ? .white : KColor.textPrimary)
                                        .background(RoundedRectangle(cornerRadius: 7).fill(on ? accent.color : KColor.background))
                                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(on ? .clear : KColor.border))
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(on ? .isSelected : [])
                            }
                        }
                    case .interval:
                        Stepper(value: $draft.interval, in: 1...365) {
                            Text(draft.interval == 1 ? "Every day" : "Every \(draft.interval) days, starting on the start date")
                                .font(KFont.body)
                        }
                    }
                }
            }

            FormField(label: "Target") {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Track a quantity (e.g. 2 liters, 20 pages)", isOn: $draft.isQuantifiable.animation())
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .font(KFont.body)
                    if draft.isQuantifiable {
                        HStack(spacing: 8) {
                            TextField("Amount", value: $draft.targetValue, format: .number.precision(.fractionLength(0...2)))
                                .textFieldStyle(KTextFieldStyle())
                                .frame(width: 90)
                            TextField("Unit", text: $draft.targetUnit)
                                .textFieldStyle(KTextFieldStyle())
                                .frame(width: 120)
                            ForEach(Self.unitSuggestions.prefix(4), id: \.self) { unit in
                                Button(unit) { draft.targetUnit = unit }
                                    .buttonStyle(SecondaryButtonStyle(compact: true))
                            }
                        }
                        Text("The habit completes automatically when you reach the target.")
                            .font(KFont.caption).foregroundStyle(KColor.textTertiary)
                    }
                }
            }

            HStack(alignment: .top, spacing: KSpacing.section) {
                FormField(label: "Reminder") {
                    HStack(spacing: 8) {
                        Toggle("Remind me", isOn: $draft.reminderEnabled.animation())
                            .toggleStyle(.switch).controlSize(.small).font(KFont.body)
                        if draft.reminderEnabled {
                            DatePicker("Time", selection: $draft.reminderTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .datePickerStyle(.field)
                        }
                    }
                }
                FormField(label: "Start date") {
                    DatePicker("Start date", selection: $draft.startDate, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.field)
                }
            }

            if showProblems { ValidationMessages(problems: draft.problems) }
        } footer: {
            if habit != nil {
                Text("Changing the schedule never removes past completions.")
                    .font(KFont.caption).foregroundStyle(KColor.textTertiary)
            }
            Spacer()
            Button("Cancel") { dismiss() }
                .buttonStyle(SecondaryButtonStyle())
                .keyboardShortcut(.cancelAction)
            Button(habit == nil ? "Create Habit" : "Save Changes", action: save)
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
        }
        .onAppear {
            if let habit { draft = HabitDraft(habit: habit) }
            nameFocused = true
        }
    }

    private func save() {
        guard draft.isValid else {
            withAnimation { showProblems = true }
            return
        }
        let service = HabitService(context: context)
        if let habit {
            service.update(habit, from: draft)
        } else {
            service.create(from: draft, sortOrder: (allHabits.map(\.sortOrder).max() ?? -1) + 1)
        }
        if draft.reminderEnabled && !notificationsEnabled {
            notificationsEnabled = true
            Task { await NotificationService.shared.requestAuthorization() }
        }
        dismiss()
    }
}
