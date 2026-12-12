import Testing

@testable import Platform

struct ClaudeCapabilitiesTests {
    @Test func readsFlagsFromHelp() {
        let help = """
              -n, --name <name>                     Set a display name for this session
              --remote-control [name]               Start an interactive session with Remote
              --remote-control-session-name-prefix <prefix>
            """
        let capabilities = ClaudeCapabilities.parse(help: help)
        #expect(capabilities.remoteControl)
        #expect(capabilities.flags.contains("--name"))
        #expect(!ClaudeCapabilities.parse(help: "  --resume  Resume").remoteControl)
    }
}
