#if os(macOS)
    import Foundation
    import OSLog

    /// Marks Mina's own worktrees as trusted in Claude Code's configuration (`~/.claude.json`), so a session started from
    /// Mina does not stop at the trust dialog (decided by the product owner, `specs/roadmap.md`). Only the
    /// `projects.<path>.hasTrustDialogAccepted` key of the given folder is touched; the file is backed up once per change
    /// and written atomically.
    public struct ClaudeTrust: Sendable {
        public let configuration: URL
        private static let logger = Logger(subsystem: "com.marcduerst.mina", category: "trust")

        public init(
            configuration: URL = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".claude.json")
        ) {
            self.configuration = configuration
        }

        /// Whether Claude already trusts the folder.
        public func isTrusted(_ folder: URL) -> Bool {
            guard let root = load(), let projects = root["projects"] as? [String: Any],
                let project = projects[Self.key(folder)] as? [String: Any]
            else { return false }
            return project["hasTrustDialogAccepted"] as? Bool == true
        }

        /// Trusts the folder. Does nothing when it is trusted already or the configuration cannot be read as JSON
        /// (never overwrite a file Mina does not understand).
        public func trust(_ folder: URL) throws {
            let exists = FileManager.default.fileExists(atPath: configuration.path)
            guard var root = exists ? load() : [:] else {
                Self.logger.error("Claude's configuration is not readable JSON; the trust dialog will show")
                return
            }
            var projects = root["projects"] as? [String: Any] ?? [:]
            var project = projects[Self.key(folder)] as? [String: Any] ?? [:]
            guard project["hasTrustDialogAccepted"] as? Bool != true else { return }
            project["hasTrustDialogAccepted"] = true
            projects[Self.key(folder)] = project
            root["projects"] = projects
            let data = try JSONSerialization.data(
                withJSONObject: root, options: [.prettyPrinted, .withoutEscapingSlashes])
            if exists {
                let backup = configuration.appendingPathExtension("mina-backup")
                try? FileManager.default.removeItem(at: backup)
                try FileManager.default.copyItem(at: configuration, to: backup)
            }
            try data.write(to: configuration, options: .atomic)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: configuration.path)
        }

        static func key(_ folder: URL) -> String {
            folder.standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false).trimmingSuffix("/")
        }

        private func load() -> [String: Any]? {
            guard let data = try? Data(contentsOf: configuration) else { return nil }
            return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        }
    }

    extension String {
        fileprivate func trimmingSuffix(_ suffix: String) -> String {
            count > 1 && hasSuffix(suffix) ? String(dropLast(suffix.count)) : self
        }
    }
#endif
