import MinaCore
import SwiftUI

/// One task in a list: checkbox, title, due date. Pure: data in, closures out.
public struct TaskRow: View {
    let task: TaskItem
    let listName: String?
    let onToggle: () -> Void

    public init(task: TaskItem, listName: String? = nil, onToggle: @escaping () -> Void) {
        self.task = task
        self.listName = listName
        self.onToggle = onToggle
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Button(action: onToggle) {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isDone ? Color.accentColor : Color.secondary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .help(task.isDone ? "Mark as not done" : "Mark as done")
            .accessibilityLabel(task.isDone ? "Done" : "Not done")

            VStack(alignment: .leading, spacing: 2) {
                Text(task.title)
                    .strikethrough(task.isDone)
                    .foregroundStyle(task.isDone ? .secondary : .primary)
                let details = [listName, stepSummary, task.estimate?.text, task.repeatRule.map { _ in "repeats" }]
                    .compactMap { $0 }
                if !details.isEmpty {
                    Text(details.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if task.flagged {
                Image(systemName: "flag.fill").foregroundStyle(.orange).help("Flagged")
            }
            if let start = task.start, task.due == nil, !task.isDone {
                Text("Starts " + DueFormat.text(start)).font(.caption).foregroundStyle(.secondary)
            }
            if let due = task.due {
                Text(DueFormat.text(due))
                    .font(.caption)
                    .foregroundStyle(DueFormat.isOverdue(due) && !task.isDone ? Color.red : Color.secondary)
            }
        }
        .padding(.vertical, 3)
    }

    private var stepSummary: String? {
        let steps = task.steps
        guard !steps.isEmpty else { return nil }
        return "\(steps.filter(\.isDone).count) of \(steps.count) steps"
    }
}

/// Short, relative texts for due dates.
public enum DueFormat {
    public static func text(_ value: DateValue, now: Date = Date(), calendar: Calendar = .current) -> String {
        let date = value.date(in: calendar)
        let day = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: today, to: day).day ?? 0
        let time = value.hasTime ? " " + date.formatted(date: .omitted, time: .shortened) : ""
        switch days {
        case 0: return "Today" + time
        case 1: return "Tomorrow" + time
        case -1: return "Yesterday" + time
        default: return date.formatted(.dateTime.day().month(.abbreviated)) + time
        }
    }

    public static func isOverdue(_ value: DateValue, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        value.hasTime ? value.date(in: calendar) < now : value.date(in: calendar) < calendar.startOfDay(for: now)
    }
}

#Preview {
    VStack(alignment: .leading) {
        TaskRow(
            task: TaskItem(title: "Clean up feed tracking", due: .day(of: Date()), body: "- [x] a\n- [ ] b"),
            onToggle: {})
        TaskRow(
            task: TaskItem(title: "Flagged and overdue", due: .day(year: 2026, month: 1, day: 3), flagged: true),
            onToggle: {})
        TaskRow(task: TaskItem(title: "Done already", done: Date()), onToggle: {})
    }
    .padding()
    .frame(width: 420)
}
