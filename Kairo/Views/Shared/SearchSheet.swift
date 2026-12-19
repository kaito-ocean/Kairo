import SwiftUI
import SwiftData

/// ⌘F palette: find habits and tasks and jump to them.
struct SearchSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @Query(sort: \Habit.sortOrder) private var habits: [Habit]
    @Query(sort: \TodoTask.createdAt, order: .reverse) private var tasks: [TodoTask]

    @State private var query = ""
    @State private var highlighted = 0
    @FocusState private var focused: Bool

    private enum Result: Identifiable {
        case habit(Habit)
        case task(TodoTask)
        var id: String {
            switch self {
            case .habit(let h): "h\(h.id)"
            case .task(let t): "t\(t.id)"
            }
        }
    }

    private var results: [Result] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let matchingHabits = habits.filter { q.isEmpty || $0.name.lowercased().contains(q) || $0.details.lowercased().contains(q) }
        let matchingTasks = tasks.filter {
            q.isEmpty ? !$0.isCompleted : ($0.title.lowercased().contains(q) || $0.details.lowercased().contains(q)
                                          || ($0.category?.lowercased().contains(q) ?? false) || $0.notes.lowercased().contains(q))
        }
        return Array((matchingHabits.prefix(6).map(Result.habit) + matchingTasks.prefix(8).map(Result.task)))
    }

    var body: some View {
        let items = results
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(KColor.textSecondary)
                TextField("Search habits and tasks", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16))
                    .focused($focused)
                    .onSubmit { if items.indices.contains(highlighted) { open(items[highlighted]) } }
                    .onKeyPress(.downArrow) { highlighted = min(highlighted + 1, max(items.count - 1, 0)); return .handled }
                    .onKeyPress(.upArrow) { highlighted = max(highlighted - 1, 0); return .handled }
                Text("esc").font(KFont.caption).foregroundStyle(KColor.textTertiary)
            }
            .padding(16)
            Divider().overlay(KColor.border)
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    if items.isEmpty {
                        Text(query.isEmpty ? "Nothing to search yet." : "No matches for “\(query)”.")
                            .font(KFont.body).foregroundStyle(KColor.textSecondary)
                            .frame(maxWidth: .infinity).padding(.vertical, 30)
                    }
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        Button { open(item) } label: { row(item, highlighted: index == highlighted) }
                            .buttonStyle(.plain)
                            .onHover { if $0 { highlighted = index } }
                    }
                }
                .padding(8)
            }
            .frame(height: 320)
        }
        .frame(width: 560)
        .background(KColor.card)
        .onAppear { focused = true }
        .onChange(of: query) { highlighted = 0 }
    }

    @ViewBuilder
    private func row(_ item: Result, highlighted: Bool) -> some View {
        HStack(spacing: 10) {
            switch item {
            case .habit(let habit):
                IconBadge(symbol: habit.icon, color: habit.habitColor.color, size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(habit.name).font(KFont.bodyMedium).foregroundStyle(KColor.textPrimary)
                    Text("Habit · \(habit.frequency.summary())\(habit.isArchived ? " · Archived" : "")")
                        .font(KFont.caption).foregroundStyle(KColor.textSecondary)
                }
            case .task(let task):
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16)).foregroundStyle(KColor.textTertiary).frame(width: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(task.title).font(KFont.bodyMedium).foregroundStyle(KColor.textPrimary).strikethrough(task.isCompleted)
                    Text(["Task", task.dueDate.map { Formatting.relativeDay($0) }, task.category].compactMap { $0 }.joined(separator: " · "))
                        .font(KFont.caption).foregroundStyle(KColor.textSecondary)
                }
            }
            Spacer()
            if highlighted { Image(systemName: "return").font(.system(size: 11)).foregroundStyle(KColor.textTertiary) }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: KRadius.control).fill(highlighted ? KColor.subtleFill : .clear))
        .contentShape(Rectangle())
    }

    private func open(_ item: Result) {
        switch item {
        case .habit(let h): appState.openHabit(h.id)
        case .task(let t): appState.openTask(t.id)
        }
        dismiss()
    }
}
