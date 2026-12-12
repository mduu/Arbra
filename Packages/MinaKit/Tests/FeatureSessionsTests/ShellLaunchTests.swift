import Foundation
import Testing

@testable import FeatureSessions

struct ShellLaunchTests {
    @Test func interactiveLoginShell() {
        let launch = ShellLaunch.make(shell: "/bin/zsh", command: nil, baseEnvironment: ["PATH": "/usr/bin"])
        #expect(launch.executable == "/bin/zsh")
        #expect(launch.arguments.isEmpty)
        #expect(launch.execName == "-zsh")
        #expect(launch.environment.contains("TERM=xterm-256color"))
        #expect(launch.environment.contains("PATH=/usr/bin"))
        #expect(launch.environment.contains("LANG=en_US.UTF-8"))
    }

    @Test func dropsTheClaudeCodeAndTmuxSessionMinaWasStartedFrom() {
        let launch = ShellLaunch.make(
            shell: "/bin/zsh", command: nil,
            baseEnvironment: [
                "CLAUDECODE": "1", "CLAUDE_CODE_ENTRYPOINT": "cli", "TMUX": "/tmp/tmux-501/default,1,0",
                "TMUX_PANE": "%1", "CLAUDE_CONFIG_DIR": "/Users/me/.claude", "HOME": "/Users/me",
            ])
        #expect(!launch.environment.contains { $0.hasPrefix("CLAUDECODE=") || $0.hasPrefix("CLAUDE_CODE_") })
        #expect(!launch.environment.contains { $0.hasPrefix("TMUX=") || $0.hasPrefix("TMUX_PANE=") })
        // The user's own setup stays.
        #expect(launch.environment.contains("CLAUDE_CONFIG_DIR=/Users/me/.claude"))
        #expect(launch.environment.contains("HOME=/Users/me"))
    }

    @Test func commandIsPassedAsArgumentNotSpliced() {
        let launch = ShellLaunch.make(shell: "/bin/bash", command: "swift test '{x}'", baseEnvironment: [:])
        #expect(launch.executable == "/bin/bash")
        #expect(launch.arguments == ["-l", "-c", ShellLaunch.commandWrapper, "/bin/bash", "swift test '{x}'"])
    }

    @Test func nonPOSIXShellRunsCommandViaZsh() {
        let launch = ShellLaunch.make(
            shell: "/opt/homebrew/bin/fish", command: "ls", baseEnvironment: ["LANG": "de_CH"])
        #expect(launch.executable == "/bin/zsh")
        #expect(launch.arguments.suffix(2) == ["/opt/homebrew/bin/fish", "ls"])
        #expect(launch.environment.contains("LANG=de_CH"))
        #expect(launch.environment.contains("SHELL=/opt/homebrew/bin/fish"))
    }

    @Test func programsStartDirectlyWithTheirEnvironment() {
        let launch = ShellLaunch.program(
            executable: "/usr/local/bin/claude", arguments: ["--name", "Fix it; rm -rf /"],
            extraEnvironment: ["MINA_SESSION_ID": "s1", "TERM": "xterm-kitty"],
            baseEnvironment: ["CLAUDECODE": "1", "HOME": "/Users/me"], shell: "/bin/zsh")
        #expect(launch.executable == "/usr/local/bin/claude")
        #expect(launch.execName == "claude")
        #expect(launch.arguments == ["--name", "Fix it; rm -rf /"])
        #expect(launch.environment.contains("MINA_SESSION_ID=s1"))
        #expect(launch.environment.contains("TERM=xterm-kitty"))
        #expect(launch.environment.contains("TERM_PROGRAM=Mina"))
        #expect(launch.environment.contains("HOME=/Users/me"))
        #expect(!launch.environment.contains { $0.hasPrefix("CLAUDECODE=") })
    }

    @Test func externalTerminalLookup() {
        #expect(ExternalTerminal.named("com.mitchellh.ghostty").name == "Ghostty")
        #expect(ExternalTerminal.named("org.example.term").name == "org.example.term")
    }

    @Test func externalTerminalPreference() throws {
        let defaults = try #require(UserDefaults(suiteName: "external-\(UUID().uuidString)"))
        #expect(TerminalPreferences.externalTerminal(in: defaults) == .terminal)
        defaults.set("com.mitchellh.ghostty", forKey: TerminalPreferences.externalTerminalKey)
        #expect(TerminalPreferences.externalTerminal(in: defaults).name == "Ghostty")
    }
}

struct TerminalFontSizeTests {
    @Test func keepsStoredSizesWithinRange() {
        #expect(TerminalPreferences.fontSize(0) == TerminalPreferences.defaultFontSize)
        #expect(TerminalPreferences.fontSize(15) == 15)
        #expect(TerminalPreferences.fontSize(3) == TerminalPreferences.fontSizes.lowerBound)
        #expect(TerminalPreferences.fontSize(99) == TerminalPreferences.fontSizes.upperBound)
        #expect(TerminalPreferences.fontSize(13.6) == 14)
    }
}
