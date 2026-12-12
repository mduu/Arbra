/// Where a task lives: the built-in inbox or a list.
public enum ListRef: Hashable, Sendable {
    case inbox
    case list(ItemID)
}

/// A list: a folder with its settings in `_list.md` (`specs/file_formats.md` §5).
public struct TaskList: Identifiable, Hashable, Sendable {
    public var id: ItemID
    public var title: String
    /// The group it belongs to, if any.
    public var group: ItemID?
    public var order: String?
    /// The folder name, set once at creation.
    public var folder: String
    /// Optional description (the body of `_list.md`).
    public var body: String
    /// Contexts added to and removed from the group's.
    public var contexts: ContextChoice
    /// Remote Control for the list's sessions; nil inherits from the group and settings.
    public var remoteControl: Bool?

    public init(
        id: ItemID = .random(), title: String, group: ItemID? = nil, order: String? = nil, folder: String,
        body: String = "", contexts: ContextChoice = ContextChoice()
    ) {
        self.id = id
        self.title = title
        self.group = group
        self.order = order
        self.folder = folder
        self.body = body
        self.contexts = contexts
    }
}

/// A group of lists (`specs/file_formats.md` §5.1).
public struct ListGroup: Identifiable, Hashable, Sendable {
    public var id: ItemID
    public var title: String
    public var order: String?
    /// Contexts every list of the group inherits.
    public var contexts: [ItemID]
    /// Remote Control for the group's sessions; nil inherits from the settings.
    public var remoteControl: Bool?

    public init(id: ItemID = .random(), title: String, order: String? = nil, contexts: [ItemID] = []) {
        self.id = id
        self.title = title
        self.order = order
        self.contexts = contexts
    }
}
