import SwiftUI
import SwiftData

extension TaskPriority {
    var color: Color {
        switch self {
        case .low: KColor.textTertiary
        case .medium: KColor.secondaryAccent
        case .high: KColor.warning
        case .urgent: KColor.error
        }
    }
}

/// Compact priority glyph: 1–4 bars, Linear-style.
struct PriorityIndicator: View {
    let priority: TaskPriority

    var body: some View {
        Group {
            if priority == .urgent {
                Image(systemName: "exclamationmark.square.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(priority.color)
            } else {
                HStack(alignment: .bottom, spacing: 1.5) {
                    ForEach(0..<3, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 0.8)
                            .fill(i <= priority.rawValue ? priority.color : KColor.border)
                            .frame(width: 3, height: CGFloat(5 + i * 3))
                    }
                }
                .frame(width: 12, height: 12, alignment: .bottom)
            }
        }
        .help("\(priority.title) priority")
        .accessibilityLabel("\(priority.title) priority")
    }
}

struct TaskRow: View {
    let task: TodoTask
    var isSelected = false
    var compact = false
    var onSelect: (() -> Void)? = nil
    var onEdit: (() -> Void)? = nil

    @Environment(\.modelContext) private var context
    @Environment(\.accentChoice) private var accent
    @State private var hovering = false
    @State private var confirmDelete = false

    var body: some View {
        let service = TaskService(context: context)
        HStack(spacing: 10) {
            KCheckbox(isOn: task.isCompleted, size: compact ? 18 : 19, label: task.title) {
                withAnimation(.easeInOut(duration: 0.25)) { service.toggleCompletion(task) }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .font(compact ? KFont.body : KFont.bodyMedium)
                    .foregroundStyle(task.isCompleted ? KColor.textTertiary : KColor.textPrimary)
                    .strikethrough(task.isCompleted, color: KColor.textTertiary)
                    .lineLimit(1)
                if !compact && !task.details.isEmpty {
                    Text(task.details).font(KFont.caption).foregroundStyle(KColor.textSecondary).lineLimit(1)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: task.isCompleted)

            Spacer(minLength: 8)

            if task.activeSession != nil {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    TagView(text: Formatting.clock(task.trackedSeconds(now: context.date)), color: accent.color, symbol: "timer")
                }
            }
            if let category = task.category, !compact {
                TagView(text: category, color: KColor.textSecondary)
            }
            if let due = task.dueDate {
                let overdue = task.isOverdue()
                Label(Formatting.relativeDay(due), systemImage: overdue ? "exclamationmark.circle" : "calendar")
                    .font(.system(size: 11.5, weight: overdue ? .semibold : .regular))
                    .foregroundStyle(overdue ? KColor.error : KColor.textSecondary)
                    .labelStyle(.titleAndIcon)
                    .lineLimit(1)
                    .fixedSize()
            }
            if task.recurrence != .none {
                Image(systemName: "repeat").font(.system(size: 10.5)).foregroundStyle(KColor.textTertiary)
                    .help(task.recurrence.title)
            }
            PriorityIndicator(priority: task.priority)

            if !compact {
                Menu { menuItems(service) } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(KColor.textSecondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .menuStyle(.button)
        .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .frame(width: 24)
                .opacity(hovering || isSelected ? 1 : 0.35)
                .help("More options")
            }
        }
        .padding(.horizontal, compact ? 8 : 12)
        .frame(minHeight: compact ? 36 : 46)
        .background(
            RoundedRectangle(cornerRadius: KRadius.control, style: .continuous)
                .fill(isSelected ? accent.softFill : (hovering ? KColor.subtleFill : .clear))
        )
        .contentShape(Rectangle())
        .onTapGesture { onSelect?() }
        .onHover { hovering = $0 }
        .contextMenu { menuItems(service) }
        .confirmationDialog("Delete “\(task.title)”?", isPresented: $confirmDelete) {
            Button("Delete Task", role: .destructive) { withAnimation { service.delete(task) } }
        } message: {
            Text("The task and its tracked time will be removed. This cannot be undone.")
        }
    }

    @ViewBuilder
    private func menuItems(_ service: TaskService) -> some View {
        Button(task.isCompleted ? "Mark as not done" : "Mark as done", systemImage: "checkmark.circle") {
            withAnimation { service.toggleCompletion(task) }
        }
        if let onEdit { Button("Edit…", systemImage: "pencil", action: onEdit) }
        if !task.isCompleted {
            if task.activeSession != nil {
                Button("Pause timer", systemImage: "pause.circle") { service.pauseTimer(task) }
            } else {
                Button("Start timer", systemImage: "play.circle") { service.startTimer(task) }
            }
        }
        Button("Duplicate", systemImage: "plus.square.on.square") { withAnimation { _ = service.duplicate(task) } }
        Menu("Priority") {
            ForEach(TaskPriority.allCases.reversed()) { p in
                Button(p.title) { task.priority = p; service.save() }
            }
        }
        Divider()
        Button("Delete…", systemImage: "trash", role: .destructive) { confirmDelete = true }
    }
}
