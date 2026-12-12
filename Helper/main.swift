import AutomationEngine
import Foundation

// Mina's background helper (specs/session_host.md §3): one pass, then exit. launchd starts it again.
exit(await HelperMain.run())
