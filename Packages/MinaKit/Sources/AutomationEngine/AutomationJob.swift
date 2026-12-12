import AgentAccess
import Foundation
import MinaCore
import MinaStore
import Platform

/// One automation run from start to result, the same in the app and in the helper (`specs/session_host.md` §3):
/// the task's prompt and contexts, its worktree (trusted), its context's tools and time limit, an MCP token scoped to
/// task and automation, `claude -p`, and the run file on this host.
public struct AutomationJob: Sendable {
    public var store: ContainerStore
    public var hostID: String
    public var claude: String
    public var extraArguments: [String]
    public var runner: any AutomationRunning
    public var worktrees: any WorktreePreparing
    /// Mina's MCP server for the run's tools, if one runs.
    public var mcp: (host: MCPServerHost, url: URL)?

    public init(
        store: ContainerStore, hostID: String, claude: String, extraArguments: [String] = [],
        runner: any AutomationRunning,
        worktrees: any WorktreePreparing = ManagedWorktrees(), mcp: (host: MCPServerHost, url: URL)? = nil
    ) {
        self.worktrees = worktrees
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

    /// Runs the automation and returns the finished run, or nil when this host may not run it
    /// (`AutomationEligibility`): then nothing runs and no run file is written. `onUpdate` sees the run when it starts
    /// and when it ends.
    public func run(
        _ automation: Automation, now: Date = Date(), onUpdate: @Sendable (AutomationRun) async -> Void = { _ in }
    ) async -> AutomationRun? {
        let snapshot = await store.current
        guard AutomationEligibility.verdict(for: automation, snapshot: snapshot, hostID: hostID) == .allowed,
            let task = snapshot.task(automation.task)
        else { return nil }
        var run = AutomationRun(
            id: AutomationRun.makeID(automation: automation.id, at: now), automation: automation.id,
            task: automation.task, started: now, host: hostID)
        try? await store.writeRun(run, hostID: hostID)
        await onUpdate(run)
        let contexts = snapshot.effectiveContexts(of: task).compactMap { snapshot.context($0.id) }
        let directory: URL
        do {
            directory = try await self.directory(contexts: contexts, task: task)
        } catch {
            run.finished = Date()
            run.state = .failed
            run.result = "The worktree could not be prepared, so the run did not start: \(error.localizedDescription)"
            try? await store.writeRun(run, hostID: hostID)
            await onUpdate(run)
            return run
        }
        run.directory = directory.path
        let prompt = SessionPrompt.make(task: task, contexts: contexts, topics: snapshot.topics) + "\n\n" + Self.note
        let tools = contexts.flatMap(\.run.tools)
        let limit = contexts.compactMap(\.run.limitMinutes).max() ?? 30
        var arguments = await Self.mcpArguments(
            mcp: mcp, scope: CommandScope(taskID: task.id, hostID: hostID, automationID: automation.id))
        if !tools.isEmpty { arguments += ["--allowedTools", tools.joined(separator: ",")] }
        arguments += extraArguments + [prompt]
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

    /// The task's worktree; the home folder only when its contexts name no repository at all. A worktree that cannot
    /// be prepared throws: an agent never falls back to working in the home folder (product rule 6).
    func directory(contexts: [ContextItem], task: TaskItem) async throws -> URL {
        guard
            let repository = contexts.lazy.compactMap(\.workingRepository).first
                ?? contexts.lazy.flatMap(\.repositories).first
        else { return FileManager.default.homeDirectoryForCurrentUser }
        return try await worktrees.prepare(repository, taskID: task.id, title: task.title)
    }

    /// `--mcp-config` for Mina's MCP server with a token for `scope` (also used to continue a run as a session).
    public static func mcpArguments(mcp: (host: MCPServerHost, url: URL)?, scope: CommandScope) async -> [String] {
        guard let mcp else { return [] }
        let token = await mcp.host.register(scope: scope)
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
