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
            // Claude Code rewrites this file while it runs. Read it, change it, and write only if it is still what was
            // read; otherwise start over, so a change Claude Code made meanwhile is not lost.
            for _ in 0..<3 {
                let before = try? Data(contentsOf: configuration)
                guard let data = try updated(adding: folder, to: before) else { return }
                guard (try? Data(contentsOf: configuration)) == before else { continue }
                if before != nil {
                    let backup = configuration.appendingPathExtension("mina-backup")
                    try? FileManager.default.removeItem(at: backup)
                    try FileManager.default.copyItem(at: configuration, to: backup)
                }
                try data.write(to: configuration, options: .atomic)
                try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: configuration.path)
                return
            }
            Self.logger.error("Claude's configuration kept changing; the trust dialog may show")
        }

        /// The configuration with the folder trusted, or nil when nothing is to write (already trusted, or a file Mina
        /// does not understand, which it never overwrites).
        private func updated(adding folder: URL, to data: Data?) throws -> Data? {
            guard
                var root = data == nil
                    ? [:] : data.flatMap({ try? JSONSerialization.jsonObject(with: $0) }) as? [String: Any]
            else {
                Self.logger.error("Claude's configuration is not readable JSON; the trust dialog will show")
                return nil
            }
            var projects = root["projects"] as? [String: Any] ?? [:]
            var project = projects[Self.key(folder)] as? [String: Any] ?? [:]
            guard project["hasTrustDialogAccepted"] as? Bool != true else { return nil }
            project["hasTrustDialogAccepted"] = true
            projects[Self.key(folder)] = project
            root["projects"] = projects
            return try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .withoutEscapingSlashes])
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
