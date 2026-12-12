import AgentAccess
import AppKit
import Foundation
import MinaCore
import MinaStore
import OSLog
import Platform
import UserNotifications

/// The background helper (`specs/session_host.md` §3): launchd starts it every minute and on wake. It reads only
/// automations and runs, runs what is due, posts a notification per result, and exits. Nothing stays resident.
public enum HelperMain {
    private static let logger = Logger(subsystem: "com.marcduerst.mina", category: "helper")

    /// Runs one pass and returns the exit code.
    public static func run() async -> Int32 {
        guard let configuration = HelperConfiguration.load() else {
            logger.info("No helper configuration yet; nothing to do")
            return 0
        }
        let root = URL(filePath: configuration.dataRoot, directoryHint: .isDirectory)
        let host = HostIdentity.current(makeID: { ItemID.random().rawValue })
        let store = ContainerStore(layout: ContainerLayout(root: root))
        do {
            let light = try await store.loadAutomationsOnly()
            for run in AutomationPlanner.stale(light.runs, host: host.id, isAlive: { kill($0, 0) == 0 }) {
                var ended = run
                ended.state = .failed
                ended.finished = Date()
                ended.result =
                    run.result.isEmpty ? "The run ended without a result (Mina's helper stopped)." : run.result
                try? await store.writeRun(ended, hostID: host.id)
            }
            let due = AutomationPlanner.due(light.automations, runs: light.runs, now: Date())
            guard !due.isEmpty else { return 0 }
            guard let claude = ClaudeLocator.find() else {
                logger.error("Claude Code was not found; due automations wait")
                return 1
            }
            _ = try await store.load()
            let mcp = await startMCP(store: store)
            let runner = AutomationRunner()
            let stop = stopOnTerminate(runner)
            defer { stop.cancel() }
            let job = AutomationJob(
                store: store, hostID: host.id, claude: claude, extraArguments: configuration.claudeArguments,
                runner: runner, mcp: mcp)
            for automation in due {
                let run = await job.run(automation)
                await notify(automation: automation, run: run, store: store)
            }
            await mcp?.host.stop()
            return 0
        } catch {
            logger.error("Helper pass failed: \(error)")
            return 1
        }
    }

    private static func startMCP(store: ContainerStore) async -> (host: MCPServerHost, url: URL)? {
        let host = MCPServerHost(
            table: CommandTable(
                store: store,
                onAsk: { taskID, question in
                    let title = await store.current.task(taskID)?.title ?? "Question"
                    await post(title: title, body: question, taskID: taskID)
                }))
        guard let url = try? await host.start() else { return nil }
        return (host, url)
    }

    /// launchd stops the helper with SIGTERM (the user switched it off): stop the agent with it.
    private static func stopOnTerminate(_ runner: AutomationRunner) -> any DispatchSourceSignal {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM)
        source.setEventHandler {
            Task {
                await runner.stopAll()
                exit(0)
            }
        }
        source.resume()
        return source
    }

    private static func notify(automation: Automation, run: AutomationRun, store: ContainerStore) async {
        switch run.state {
        case .done:
            await post(title: automation.title, body: "The result waits for your review.", taskID: automation.task)
        case .limited:
            await post(title: "Claude limit reached", body: "\(automation.title) did not run to the end.", taskID: nil)
        default: await post(title: automation.title, body: "The run failed.", taskID: automation.task)
        }
    }

    /// Posts as Mina (the helper lives inside Mina.app and has no bundle of its own); skipped while Mina runs, which
    /// notices the finished run file and notifies itself.
    private static func post(title: String, body: String, taskID: ItemID?) async {
        let mina = "com.marcduerst.mina"
        if !NSRunningApplication.runningApplications(withBundleIdentifier: mina).isEmpty { return }
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = "task"
        if let taskID { content.userInfo = ["taskID": taskID.rawValue] }
        do {
            try await center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
            logger.info("Posted a notification")
        } catch {
            logger.error("Notification failed: \(error, privacy: .public)")
        }
    }
}
