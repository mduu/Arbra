#if os(macOS)
    import Foundation

    /// The flags the installed Claude Code offers, read from `claude --help` (`specs/architecture.md` §5: flags are
    /// detected at runtime, not hardcoded).
    public struct ClaudeCapabilities: Sendable, Equatable {
        public var flags: Set<String>

        public init(flags: Set<String>) {
            self.flags = flags
        }

        public var remoteControl: Bool { flags.contains("--remote-control") }

        /// Long flags (`--name`) in a help text.
        public static func parse(help: String) -> ClaudeCapabilities {
            let pattern = /(?:^|\s)(--[a-z][a-z0-9-]+)/
            return ClaudeCapabilities(flags: Set(help.matches(of: pattern).map { String($0.output.1) }))
        }

        /// Runs `claude --help` once (off the main actor; a few hundred milliseconds).
        public static func detect(claude: String) async -> ClaudeCapabilities {
            await Task.detached(priority: .utility) {
                let process = Process()
                process.executableURL = URL(filePath: claude)
                process.arguments = ["--help"]
                let output = Pipe()
                process.standardOutput = output
                process.standardError = Pipe()
                guard (try? process.run()) != nil else { return ClaudeCapabilities(flags: []) }
                let data = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                return parse(help: String(decoding: data, as: UTF8.self))
            }.value
        }
    }
#endif
