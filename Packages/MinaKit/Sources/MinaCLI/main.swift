import Foundation
import MinaCore

/// The `mina` command line tool (specs/architecture.md §6): `mina hook`, later the commands of the MCP server.
let arguments = Array(CommandLine.arguments.dropFirst())

switch arguments.first {
case "--version", "version":
    print("mina \(MinaVersion.current)")
case "hook":
    exit(HookCommand.run(Array(arguments.dropFirst())))
default:
    print(
        """
        mina \(MinaVersion.current)
        Usage:
          mina hook --log <file>   Append a Claude Code hook event (JSON on stdin) to a session log.
          mina --version
        More commands follow with milestone M5.
        """)
}
