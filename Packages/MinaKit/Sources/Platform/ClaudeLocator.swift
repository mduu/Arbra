#if os(macOS)
    import Foundation

    /// Finds the `claude` executable (`specs/architecture.md` §5: detected, not hardcoded). A GUI app's PATH lacks the
    /// user's shell additions, so common install places are checked first.
    public enum ClaudeLocator {
        public static func find(fileManager: FileManager = .default) -> String? {
            if let override = ProcessInfo.processInfo.environment["MINA_CLAUDE_PATH"],
                fileManager.isExecutableFile(atPath: override)
            {
                return override
            }
            let home = fileManager.homeDirectoryForCurrentUser.path
            let candidates = [
                home + "/.local/bin/claude", home + "/.claude/local/claude", "/opt/homebrew/bin/claude",
                "/usr/local/bin/claude",
                home + "/.npm-global/bin/claude",
            ]
            return candidates.first { fileManager.isExecutableFile(atPath: $0) }
        }
    }
#endif
