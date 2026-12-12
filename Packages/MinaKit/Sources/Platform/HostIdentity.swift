import Foundation

/// This Mac as a host (`specs/file_formats.md` §9): a stable ID kept outside the container, and a name.
public struct HostIdentity: Sendable, Equatable {
    public var id: String
    public var name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    /// Loads this Mac's identity or creates it once. The ID lives in Application Support, never in iCloud.
    public static func current(
        storage: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appending(path: "Mina/host-id"),
        makeID: () -> String
    ) -> HostIdentity {
        #if os(macOS)
            let name = Host.current().localizedName ?? ProcessInfo.processInfo.hostName
        #else
            let name = ProcessInfo.processInfo.hostName
        #endif
        if let data = try? Data(contentsOf: storage),
            let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
            !text.isEmpty
        {
            return HostIdentity(id: text, name: name)
        }
        let id = makeID()
        try? FileManager.default.createDirectory(
            at: storage.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(id.utf8).write(to: storage, options: .atomic)
        return HostIdentity(id: id, name: name)
    }
}
