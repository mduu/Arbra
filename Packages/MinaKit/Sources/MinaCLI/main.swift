import Foundation
import MinaCore

/// The `mina` command line tool (specs/architecture.md §6): `mina hook` and `mina mcp`.
let arguments = Array(CommandLine.arguments.dropFirst())

switch arguments.first {
case "--version", "version":
    print("mina \(MinaVersion.current)")
case "hook":
    exit(HookCommand.run(Array(arguments.dropFirst())))
case "mcp":
    exit(await MCPCommand.run(Array(arguments.dropFirst())))
default:
    print(
        """
        mina \(MinaVersion.current)
        Usage:
          mina mcp [--data-root=<path>]   Serve Mina's tools to an agent over MCP (stdio).
                                          Scope from MINA_TASK_ID and MINA_HOST_ID; data root also from MINA_DATA_ROOT.
          mina hook --log <file>          Append a Claude Code hook event (JSON on stdin) to a session log.
          mina --version
        """)
}
