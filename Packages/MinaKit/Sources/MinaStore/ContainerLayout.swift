import Foundation
import MinaCore

/// The paths of the container's files (`specs/file_formats.md` §2).
public struct ContainerLayout: Sendable, Equatable {
    public var root: URL

    public init(root: URL) {
        self.root = root
    }

    public var settingsFile: URL { root.appending(path: "mina.md") }
    public var inbox: URL { root.appending(path: "inbox", directoryHint: .isDirectory) }
    public var lists: URL { root.appending(path: "lists", directoryHint: .isDirectory) }
    public var groups: URL { root.appending(path: "groups", directoryHint: .isDirectory) }
    public var hosts: URL { root.appending(path: "hosts", directoryHint: .isDirectory) }
    public var contexts: URL { root.appending(path: "contexts", directoryHint: .isDirectory) }
    public var knowledge: URL { root.appending(path: "knowledge", directoryHint: .isDirectory) }
    public var automations: URL { root.appending(path: "automations", directoryHint: .isDirectory) }

    public func topicFolder(_ folder: String) -> URL { knowledge.appending(path: folder, directoryHint: .isDirectory) }
    public func topicSettings(_ folder: String) -> URL { topicFolder(folder).appending(path: "_topic.md") }
    public func page(_ folder: String, _ fileName: String) -> URL {
        topicFolder(folder).appending(path: fileName + ".md")
    }
    public func memory(_ folder: String) -> URL {
        topicFolder(folder).appending(path: "memory", directoryHint: .isDirectory)
    }

    public func listFolder(_ folder: String) -> URL { lists.appending(path: folder, directoryHint: .isDirectory) }
    public func listSettings(_ folder: String) -> URL { listFolder(folder).appending(path: "_list.md") }
    public func hostFolder(_ hostID: String) -> URL { hosts.appending(path: hostID, directoryHint: .isDirectory) }
    public func hostFile(_ hostID: String) -> URL { hostFolder(hostID).appending(path: "host.md") }
    public func statusFolder(_ hostID: String) -> URL {
        hostFolder(hostID).appending(path: "status", directoryHint: .isDirectory)
    }
    public func statusFile(_ hostID: String, _ taskID: ItemID) -> URL {
        statusFolder(hostID).appending(path: taskID.rawValue + ".md")
    }
}
