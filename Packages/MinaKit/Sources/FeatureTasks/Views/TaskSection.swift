import MinaCore

/// A titled group of tasks in a task list (for example *Overdue* or *This week*).
public struct TaskSection: Identifiable, Sendable {
    public var id: String
    public var title: String?
    public var tasks: [TaskItem]
    /// Collapsed by default (for example *Completed*).
    public var collapsible: Bool

    public init(id: String, title: String? = nil, tasks: [TaskItem], collapsible: Bool = false) {
        self.id = id
        self.title = title
        self.tasks = tasks
        self.collapsible = collapsible
    }
}
