import MinaCore

/// The `mina` command line tool: CLI, `mina mcp` and `mina hook` (specs/architecture.md §6).
/// A thin entry point; commands come with milestone M5.
let arguments = CommandLine.arguments.dropFirst()
if arguments.first == "--version" {
    print("mina \(MinaVersion.current)")
} else {
    print("mina \(MinaVersion.current) — commands follow with milestone M5.")
}
