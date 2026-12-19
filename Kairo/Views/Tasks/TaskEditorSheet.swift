import SwiftUI
import SwiftData

/// Create or edit a task with every field.
struct TaskEditorSheet: View {
    let task: TodoTask?
    var dueToday = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query private var allTasks: [TodoTask]
    @AppStorage(SettingsKey.notificationsEnabled) private var notificationsEnabled = false

    @State private var draft = TaskDraft()
    @State private var showProblems = false
    @FocusState private var titleFocused: Bool

    private var categories: [String] {
        Array(Set(allTasks.compactMap(\.category))).sorted()
    }

    var body: some View {
        SheetScaffold(title: task == nil ? "New Task" : "Edit Task", symbol: "checklist", width: 540) {
            FormField(label: "Title") {
                TextField("What needs to get done?", text: $draft.title)
                    .textFieldStyle(KTextFieldStyle())
                    .focused($titleFocused)
            }
            FormField(label: "Description", hint: "Optional") {
                TextField("Add details", text: $draft.details, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(KFont.body)
                    .lineLimit(2...4)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: KRadius.control).fill(KColor.background))
                    .overlay(RoundedRectangle(cornerRadius: KRadius.control).strokeBorder(KColor.border))
            }

            HStack(alignment: .top, spacing: KSpacing.section) {
                FormField(label: "Due date") {
                    HStack(spacing: 8) {
                        Toggle("Due", isOn: $draft.hasDueDate.animation()).toggleStyle(.switch).controlSize(.small).labelsHidden()
                        if draft.hasDueDate {
                            DatePicker("Due date", selection: $draft.dueDate, displayedComponents: .date)
                                .labelsHidden().datePickerStyle(.field)
                        } else {
                            Text("No due date").font(KFont.body).foregroundStyle(KColor.textSecondary)
                        }
                    }
                }
                FormField(label: "Priority") {
                    Picker("Priority", selection: $draft.priority) {
                        ForEach(TaskPriority.allCases.reversed()) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }

            HStack(alignment: .top, spacing: KSpacing.section) {
                FormField(label: "Category", hint: categories.isEmpty ? "Optional, e.g. Work" : nil) {
                    HStack(spacing: 6) {
                        TextField("e.g. Work", text: $draft.category)
                            .textFieldStyle(KTextFieldStyle())
                            .frame(width: 150)
                        if !categories.isEmpty {
                            Menu("Pick") {
                                ForEach(categories, id: \.self) { c in Button(c) { draft.category = c } }
                            }
                            .fixedSize()
                        }
                    }
                }
                FormField(label: "Estimated duration") {
                    HStack(spacing: 8) {
                        Toggle("Estimate", isOn: $draft.hasEstimate.animation()).toggleStyle(.switch).controlSize(.small).labelsHidden()
                        if draft.hasEstimate {
                            Stepper(value: $draft.estimatedMinutes, in: 5...1440, step: 5) {
                                Text(Formatting.duration(minutes: draft.estimatedMinutes)).font(KFont.body).monospacedDigit()
                            }
                        } else {
                            Text("None").font(KFont.body).foregroundStyle(KColor.textSecondary)
                        }
                    }
                }
            }

            HStack(alignment: .top, spacing: KSpacing.section) {
                FormField(label: "Reminder") {
                    HStack(spacing: 8) {
                        Toggle("Reminder", isOn: $draft.hasReminder.animation()).toggleStyle(.switch).controlSize(.small).labelsHidden()
                        if draft.hasReminder {
                            DatePicker("Reminder", selection: $draft.reminderDate, displayedComponents: [.date, .hourAndMinute])
                                .labelsHidden().datePickerStyle(.field)
                        } else {
                            Text("Off").font(KFont.body).foregroundStyle(KColor.textSecondary)
                        }
                    }
                }
                FormField(label: "Repeat", hint: draft.hasDueDate ? nil : "Needs a due date") {
                    Picker("Repeat", selection: $draft.recurrence) {
                        ForEach(TaskRecurrence.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .disabled(!draft.hasDueDate)
                }
            }

            FormField(label: "Notes") {
                TextEditor(text: $draft.notes)
                    .font(KFont.body)
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .frame(height: 80)
                    .background(RoundedRectangle(cornerRadius: KRadius.control).fill(KColor.background))
                    .overlay(RoundedRectangle(cornerRadius: KRadius.control).strokeBorder(KColor.border))
            }

            if showProblems { ValidationMessages(problems: draft.problems) }
        } footer: {
            Spacer()
            Button("Cancel") { dismiss() }
                .buttonStyle(SecondaryButtonStyle())
                .keyboardShortcut(.cancelAction)
            Button(task == nil ? "Add Task" : "Save Changes", action: save)
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
        }
        .onAppear {
            if let task {
                draft = TaskDraft(task: task)
            } else {
                draft = TaskDraft(dueToday: dueToday || appState.selection == .dashboard)
            }
            titleFocused = true
        }
    }

    private func save() {
        guard draft.isValid else {
            withAnimation { showProblems = true }
            return
        }
        let service = TaskService(context: context)
        if let task { service.update(task, from: draft) } else { service.create(from: draft) }
        if draft.hasReminder && !notificationsEnabled {
            notificationsEnabled = true
            Task { await NotificationService.shared.requestAuthorization() }
        }
        dismiss()
    }
}
