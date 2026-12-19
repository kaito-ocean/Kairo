import SwiftUI
import SwiftData

/// Right-hand inspector for a task, with inline editing and the focus timer.
struct TaskDetailPanel: View {
    @Bindable var task: TodoTask
    let onClose: () -> Void
    let onEdit: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.accentChoice) private var accent
    @State private var confirmDelete = false

    private var service: TaskService { TaskService(context: context) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("Task details").font(.system(size: 12, weight: .semibold)).foregroundStyle(KColor.textSecondary)
                Spacer()
                IconButton(symbol: "pencil", help: "Edit all fields", size: 28, action: onEdit)
                IconButton(symbol: "trash", help: "Delete task", size: 28) { confirmDelete = true }
                IconButton(symbol: "xmark", help: "Close (Esc)", size: 28, action: onClose)
                    .keyboardShortcut(.escape, modifiers: [])
            }
            .padding(.horizontal, KSpacing.card)
            .padding(.top, 40)
            .padding(.bottom, KSpacing.standard)

            ScrollView {
                VStack(alignment: .leading, spacing: KSpacing.card) {
                    HStack(alignment: .top, spacing: 10) {
                        KCheckbox(isOn: task.isCompleted, size: 22, label: task.title) {
                            withAnimation { service.toggleCompletion(task) }
                        }
                        .padding(.top, 3)
                        TextField("Title", text: $task.title, axis: .vertical)
                            .textFieldStyle(.plain)
                            .font(.system(size: 18, weight: .semibold))
                            .strikethrough(task.isCompleted)
                            .onSubmit { service.save() }
                    }

                    TextField("Add a description", text: $task.details, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(KFont.body)
                        .foregroundStyle(KColor.textSecondary)
                        .lineLimit(1...6)

                    timerCard

                    VStack(spacing: 0) {
                        propertyRow("Status", symbol: "circle.dashed") {
                            Picker("Status", selection: Binding(get: { task.status }, set: { service.setStatus(task, $0) })) {
                                ForEach(TaskStatus.allCases) { Text($0.title).tag($0) }
                            }
                            .labelsHidden().fixedSize()
                        }
                        propertyRow("Priority", symbol: "flag") {
                            Picker("Priority", selection: $task.priority) {
                                ForEach(TaskPriority.allCases.reversed()) { Text($0.title).tag($0) }
                            }
                            .labelsHidden().fixedSize()
                        }
                        propertyRow("Due date", symbol: "calendar") {
                            if task.dueDate != nil {
                                HStack(spacing: 4) {
                                    DatePicker("Due", selection: Binding(get: { task.dueDate ?? Date() },
                                                                         set: { task.dueDate = KairoCalendar.current.startOfDay(for: $0) }),
                                               displayedComponents: .date)
                                    .labelsHidden().datePickerStyle(.field)
                                    Button { task.dueDate = nil; task.recurrence = .none } label: { Image(systemName: "xmark.circle.fill") }
                                        .buttonStyle(.plain).foregroundStyle(KColor.textTertiary).help("Remove due date")
                                }
                            } else {
                                Button("Set date") { task.dueDate = KairoCalendar.current.startOfDay(for: Date()) }
                                    .buttonStyle(SecondaryButtonStyle(compact: true))
                            }
                        }
                        propertyRow("Category", symbol: "tag") {
                            TextField("None", text: Binding(get: { task.category ?? "" },
                                                            set: { let t = $0.trimmingCharacters(in: .whitespaces); task.category = t.isEmpty ? nil : $0 }))
                                .textFieldStyle(.plain).multilineTextAlignment(.trailing).font(KFont.body).frame(maxWidth: 140)
                        }
                        propertyRow("Estimate", symbol: "hourglass") {
                            Stepper(value: Binding(get: { task.estimatedDuration ?? 0 },
                                                   set: { task.estimatedDuration = $0 > 0 ? $0 : nil }), in: 0...1440, step: 5) {
                                Text(task.estimatedDuration.map { Formatting.duration(minutes: $0) } ?? "None")
                                    .font(KFont.body).monospacedDigit()
                            }
                        }
                        propertyRow("Actual", symbol: "stopwatch") {
                            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                                let seconds = task.trackedSeconds(now: ctx.date)
                                Text(seconds > 0 ? Formatting.duration(seconds: seconds) : "Not tracked")
                                    .font(KFont.body).monospacedDigit().foregroundStyle(KColor.textSecondary)
                            }
                        }
                        if task.recurrence != .none {
                            propertyRow("Repeats", symbol: "repeat") {
                                Text(task.recurrence.title).font(KFont.body).foregroundStyle(KColor.textSecondary)
                            }
                        }
                        if let reminder = task.reminderDate {
                            propertyRow("Reminder", symbol: "bell") {
                                Text(Formatting.dateTime(reminder)).font(KFont.body).foregroundStyle(KColor.textSecondary)
                            }
                        }
                    }

                    FormField(label: "Notes") {
                        TextEditor(text: $task.notes)
                            .font(KFont.body)
                            .scrollContentBackground(.hidden)
                            .padding(6)
                            .frame(minHeight: 90)
                            .background(RoundedRectangle(cornerRadius: KRadius.control).fill(KColor.background))
                            .overlay(RoundedRectangle(cornerRadius: KRadius.control).strokeBorder(KColor.border))
                    }

                    if !(task.sessions ?? []).isEmpty { sessionsList }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Created \(Formatting.dateTime(task.createdAt))")
                        if let completed = task.completedAt { Text("Completed \(Formatting.dateTime(completed))") }
                    }
                    .font(KFont.caption)
                    .foregroundStyle(KColor.textTertiary)
                }
                .padding(KSpacing.card)
            }
        }
        .background(KColor.card)
        .onDisappear { service.save() }
        .confirmationDialog("Delete “\(task.title)”?", isPresented: $confirmDelete) {
            Button("Delete Task", role: .destructive) {
                onClose()
                service.delete(task)
            }
        } message: {
            Text("The task and its tracked time will be removed. This cannot be undone.")
        }
    }

    // MARK: Timer

    private var timerCard: some View {
        let running = task.activeSession != nil
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(running ? "Timer running" : "Focus timer", systemImage: "timer")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(running ? accent.color : KColor.textSecondary)
                Spacer()
                if let est = task.estimatedDuration {
                    Text("of \(Formatting.duration(minutes: est))").font(KFont.caption).foregroundStyle(KColor.textTertiary)
                }
            }
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let seconds = task.trackedSeconds(now: ctx.date)
                VStack(alignment: .leading, spacing: 6) {
                    Text(Formatting.clock(seconds))
                        .font(KFont.timer)
                        .foregroundStyle(KColor.textPrimary)
                        .contentTransition(.numericText())
                    if let est = task.estimatedDuration, est > 0 {
                        ProgressView(value: min(Double(seconds) / Double(est * 60), 1))
                            .tint(Double(seconds) > Double(est * 60) ? KColor.warning : accent.color)
                    }
                }
            }
            HStack(spacing: 8) {
                if running {
                    Button { service.pauseTimer(task) } label: { Label("Pause", systemImage: "pause.fill") }
                        .buttonStyle(SecondaryButtonStyle(compact: true))
                } else {
                    Button { service.startTimer(task) } label: {
                        Label((task.sessions ?? []).isEmpty ? "Start" : "Resume", systemImage: "play.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle(compact: true))
                }
                if running || !(task.sessions ?? []).isEmpty {
                    Button { withAnimation { service.finishTimer(task) } } label: { Label("Finish", systemImage: "checkmark") }
                        .buttonStyle(SecondaryButtonStyle(compact: true))
                        .disabled(task.isCompleted && !running)
                        .help("Stop the timer, save the time and complete the task")
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(running ? accent.softFill : KColor.background))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(running ? accent.color.opacity(0.3) : KColor.border))
    }

    private var sessionsList: some View {
        let sessions = (task.sessions ?? []).sorted { $0.startedAt > $1.startedAt }
        return FormField(label: "Time sessions") {
            VStack(spacing: 4) {
                ForEach(sessions.prefix(8)) { session in
                    HStack {
                        Text(Formatting.dateTime(session.startedAt)).font(KFont.caption)
                        Spacer()
                        if session.isRunning {
                            TagView(text: "Running", color: accent.color)
                        } else {
                            Text(Formatting.duration(seconds: session.duration)).font(KFont.caption.monospacedDigit())
                        }
                    }
                    .foregroundStyle(KColor.textSecondary)
                }
            }
        }
    }

    private func propertyRow<Content: View>(_ label: String, symbol: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Label(label, systemImage: symbol)
                .font(KFont.secondary)
                .foregroundStyle(KColor.textSecondary)
                .frame(width: 100, alignment: .leading)
            Spacer()
            content()
        }
        .frame(minHeight: 34)
        .overlay(alignment: .bottom) { Rectangle().fill(KColor.border.opacity(0.6)).frame(height: 1) }
    }
}
