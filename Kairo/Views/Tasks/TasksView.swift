import SwiftUI
import SwiftData

struct TasksView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Query private var tasks: [TodoTask]

    @State private var filter: TaskFilter = .today
    @State private var editing: TodoTask?
    @State private var newTitle = ""
    @FocusState private var quickAddFocused: Bool

    var body: some View {
        let selected = appState.selectedTaskID.flatMap { id in tasks.first { $0.id == id } }

        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: KSpacing.section) {
                    PageHeader(title: "Tasks", subtitle: "Organize your day. Stay focused.") {
                        Button { appState.showNewTask = true } label: { Label("Add Task", systemImage: "plus") }
                            .buttonStyle(PrimaryButtonStyle())
                            .help("New task (⌘N)")
                    }
                    summary
                    HStack {
                        SegmentedTabs(options: TaskFilter.allCases, selection: $filter, title: \.title,
                                      count: { f in tasks.filter { f.matches($0) }.count })
                        Spacer()
                    }
                    listCard
                }
                .padding(KLayout.pagePadding)
                .frame(maxWidth: KLayout.maxContentWidth)
                .frame(maxWidth: .infinity)
            }

            if let selected {
                Rectangle().fill(KColor.border).frame(width: 1)
                TaskDetailPanel(task: selected) {
                    withAnimation(.easeInOut(duration: 0.2)) { appState.selectedTaskID = nil }
                } onEdit: { editing = selected }
                .frame(width: KLayout.detailPanelWidth)
                .transition(.move(edge: .trailing).combined(with: .opacity))
                .id(selected.id)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: appState.selectedTaskID)
        .sheet(item: $editing) { TaskEditorSheet(task: $0) }
        .onAppear {
            // Opening a specific task (e.g. from search) should show it, whatever the filter.
            if let task = selected, !filter.matches(task) {
                filter = TaskFilter.allCases.first { $0.matches(task) } ?? .all
            }
        }
        .onChange(of: appState.selectedTaskID) { _, id in
            if let id, let task = tasks.first(where: { $0.id == id }), !filter.matches(task) {
                filter = TaskFilter.allCases.first { $0.matches(task) } ?? .all
            }
        }
    }

    // MARK: Summary

    private var summary: some View {
        let todayTasks = tasks.filter { TaskFilter.today.matches($0) }
        let done = todayTasks.filter(\.isCompleted).count
        let remaining = todayTasks.count - done
        let overdue = tasks.filter { $0.isOverdue() }.count
        return HStack(spacing: KSpacing.standard) {
            StatisticCard(symbol: "checkmark.circle.fill", label: "Completed today", value: "\(done)", tint: KColor.success,
                          footnote: done == 0 ? "Nothing finished yet" : "Nice work")
            StatisticCard(symbol: "circle.dashed", label: "Remaining today", value: "\(remaining)", tint: KColor.warning,
                          footnote: overdue > 0 ? "\(overdue) overdue" : "Nothing overdue")
            StatisticCard(symbol: "percent", label: "Today's progress",
                          value: todayTasks.isEmpty ? "—" : Formatting.percent(Double(done) / Double(todayTasks.count)),
                          footnote: todayTasks.isEmpty ? "No tasks due today" : "\(todayTasks.count) tasks for today")
        }
    }

    // MARK: List

    private var listCard: some View {
        let visible = tasks.filter { filter.matches($0) }.sorted(by: TaskFilter.sort)
        return VStack(alignment: .leading, spacing: 4) {
            if visible.isEmpty {
                emptyState
            } else if filter == .all {
                ForEach(sections(visible), id: \.title) { section in
                    sectionHeader(section.title, count: section.tasks.count, color: section.color)
                    rows(section.tasks)
                }
            } else {
                rows(visible)
            }
            quickAdd
        }
        .animation(.easeInOut(duration: 0.25), value: visible.map(\.id))
        .kairoCard(padding: KSpacing.standard)
    }

    private func rows(_ items: [TodoTask]) -> some View {
        ForEach(items) { task in
            TaskRow(task: task, isSelected: appState.selectedTaskID == task.id,
                    onSelect: { appState.selectedTaskID = task.id },
                    onEdit: { editing = task })
            .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .top)), removal: .opacity))
        }
    }

    private struct Section {
        let title: String
        let color: Color
        let tasks: [TodoTask]
    }

    private func sections(_ items: [TodoTask]) -> [Section] {
        let today = DayKey.today
        let overdue = items.filter { $0.isOverdue(today: today) }
        let dueToday = items.filter { $0.dueDay == today }
        let upcoming = items.filter { ($0.dueDay.map { $0 > today }) ?? false }
        let someday = items.filter { $0.dueDate == nil }
        return [
            Section(title: "Overdue", color: KColor.error, tasks: overdue),
            Section(title: "Today", color: KColor.warning, tasks: dueToday),
            Section(title: "Upcoming", color: KColor.secondaryAccent, tasks: upcoming),
            Section(title: "No due date", color: KColor.textTertiary, tasks: someday),
        ].filter { !$0.tasks.isEmpty }
    }

    private func sectionHeader(_ title: String, count: Int, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(title).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(KColor.textSecondary)
            Text("\(count)").font(.system(size: 11).monospacedDigit()).foregroundStyle(KColor.textTertiary)
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 2)
    }

    @ViewBuilder
    private var emptyState: some View {
        switch filter {
        case .all:
            EmptyStateView(symbol: "checklist", title: "Your task list is empty.", message: "Capture what you need to do and Kairo will keep it in order.",
                           actionTitle: "Add a task") { appState.showNewTask = true }
        case .today:
            EmptyStateView(symbol: "sun.max", title: "Nothing due today.", message: "Tasks due today and anything overdue show up here.")
        case .upcoming:
            EmptyStateView(symbol: "calendar", title: "No upcoming tasks.", message: "Give a task a future due date to plan ahead.")
        case .completed:
            EmptyStateView(symbol: "checkmark.seal", title: "No completed tasks yet.", message: "Finished tasks stay here so you can look back.")
        }
    }

    private var quickAdd: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus").font(.system(size: 13, weight: .medium)).foregroundStyle(KColor.textTertiary).frame(width: 19)
            TextField(filter == .today ? "Add a task for today… (press Return)" : "Add a task… (press Return)", text: $newTitle)
                .textFieldStyle(.plain)
                .font(KFont.body)
                .focused($quickAddFocused)
                .onSubmit {
                    withAnimation { _ = TaskService(context: context).quickAdd(title: newTitle, dueToday: filter == .today) }
                    newTitle = ""
                    quickAddFocused = true
                }
        }
        .padding(.horizontal, 12)
        .frame(height: 42)
        .background(RoundedRectangle(cornerRadius: KRadius.control).fill(quickAddFocused ? KColor.background : .clear))
    }
}
