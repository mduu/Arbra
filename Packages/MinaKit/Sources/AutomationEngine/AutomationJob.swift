import AgentAccess
import Foundation
import MinaCore
import MinaStore
import OSLog
import Platform

/// One automation run from start to result, the same in the app and in the helper (`specs/session_host.md` §3):
/// the task's prompt and contexts, its worktree (trusted), its context's tools and time limit, an MCP token scoped to
/// task and automation, `claude -p`, and the run file on this host.
public struct AutomationJob: Sendable {
    public var store: ContainerStore
    public var hostID: String
    public var claude: String
    public var extraArguments: [String]
    public var runner: AutomationRunner
    /// Mina's MCP server for the run's tools, if one runs.
    public var mcp: (host: MCPServerHost, url: URL)?

    public init(
        store: ContainerStore, hostID: String, claude: String, extraArguments: [String] = [], runner: AutomationRunner,
        mcp: (host: MCPServerHost, url: URL)? = nil
    ) {
        self.store = store
        self.hostID = hostID
        self.claude = claude
        self.extraArguments = extraArguments
        self.runner = runner
        self.mcp = mcp
    }

    public static let note = """
        This is an automation run without a terminal: nobody can answer you here. Use Mina's tools: \
        automation_state_get / automation_state_set to remember where you left off, task_add (with source_key) for \
        new work, ask_user if you must ask. End with a short result for review.
        """

    /// Runs the automation and returns the finished run. `onUpdate` sees the run when it starts and when it ends.
    public func run(
        _ automation: Automation, now: Date = Date(), onUpdate: @Sendable (AutomationRun) async -> Void = { _ in }
    ) async
        -> AutomationRun
    {
        let snapshot = await store.current
        var run = AutomationRun(
            id: AutomationRun.makeID(automation: automation.id, at: now), automation: automation.id,
            task: automation.task, started: now,
            host: hostID)
        guard let task = snapshot.task(automation.task) else {
            run.finished = Date()
            run.state = .failed
            run.result = "The task of this automation was not found."
            try? await store.writeRun(run, hostID: hostID)
            await onUpdate(run)
            return run
        }
        try? await store.writeRun(run, hostID: hostID)
        await onUpdate(run)
        let contexts = snapshot.effectiveContexts(of: task).compactMap { snapshot.context($0.id) }
        let prompt = SessionPrompt.make(task: task, contexts: contexts, topics: snapshot.topics) + "\n\n" + Self.note
        let tools = contexts.flatMap(\.run.tools)
        let limit = contexts.compactMap(\.run.limitMinutes).max() ?? 30
        var arguments = await mcpArguments(task: task.id, automation: automation.id)
        if !tools.isEmpty { arguments += ["--allowedTools", tools.joined(separator: ",")] }
        arguments += extraArguments + [prompt]
        let directory = await Self.directory(contexts: contexts, task: task)
        let started = run
        let store = store
        let hostID = hostID
        let progress = await runner.run(
            AutomationRunner.Request(
                automation: automation.id, claude: claude, arguments: arguments, directory: directory,
                limitMinutes: limit),
            onStart: { pid in
                var running = started
                running.pid = pid
                try? await store.writeRun(running, hostID: hostID)
            })
        run.finished = Date()
        run.state = progress.state
        run.session = progress.session
        run.result = progress.result ?? progress.limitMessage ?? ""
        try? await store.writeRun(run, hostID: hostID)
        await onUpdate(run)
        return run
    }

    static func directory(contexts: [ContextItem], task: TaskItem) async -> URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        guard
            let repository = contexts.lazy.compactMap(\.workingRepository).first
                ?? contexts.lazy.flatMap(\.repositories).first,
            let folder = try? await WorktreeManager().prepare(repository, taskID: task.id, title: task.title)
        else { return home }
        do {
            try ClaudeTrust().trust(folder)
        } catch {
            Logger(subsystem: "com.marcduerst.mina", category: "automations").error("Trust failed: \(error)")
        }
        return folder
    }

    private func mcpArguments(task: ItemID, automation: ItemID) async -> [String] {
        guard let mcp else { return [] }
        let token = await mcp.host.register(scope: CommandScope(taskID: task, hostID: hostID, automationID: automation))
        let file = FileManager.default.temporaryDirectory.appending(path: "mina-mcp-\(UUID().uuidString).json")
        do {
            try Data(MCPServerHost.claudeMCPConfig(url: mcp.url, token: token).utf8).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        } catch {
            return []
        }
        return ["--mcp-config", file.path]
    }
}
