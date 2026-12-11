# Arbra — Session host

How Arbra runs interactive Claude Code sessions and automation runs, what the user sees of them, and how they end. Product context: [`projectidea.md`](projectidea.md) §5.3 and §5.4.

## 1. Decision

| Work | Runs in | Lives while |
|---|---|---|
| **Interactive session** (a task's terminal) | The Arbra app, one pseudo-terminal (PTY) per session | The app runs. Closing the window keeps the app in the menu bar and the sessions running; quitting the app ends them after a confirmation. |
| **Automation run** (headless) | The Arbra background helper, started by launchd | The run finishes, fails, hits its limit or is stopped. Independent of the app. |

Interactive sessions sit behind a `SessionHost` protocol, so a host outside the app (§6) can replace the in-app host later without changes to the features that use it.

**Why:** simple, transparent (Arbra owns and shows every process), no external dependency, terminal behaviour without surprises. A conversation is never lost when the app ends: Claude Code stores it and Arbra resumes it with `claude --resume`. Only the work in progress stops.

## 2. Requirements

### 2.1 Transparency (must)
- Every running session and automation run is listed in **one place in the menu bar**: task, host state (running, needs you, idle), runtime. The list is there also with the window closed.
- Each entry has **Stop**; the list has **Stop all**. Stop sends an interrupt first and terminates the process after a grace period (for example 5 s).
- **Quitting Arbra** with sessions running shows them and offers: *Stop all and quit*, *Keep in menu bar*, *Cancel*. Never a silent kill, never a silent keep.
- No process outlives what is shown: when Arbra starts, it finds sessions left over from a crash (by their recorded process IDs), shows them and offers to stop them or resume their conversations.
- Each process Arbra starts is a child of the app or the helper and carries the task ID in its name, so it can be found in Activity Monitor.

### 2.2 Lifecycle (must)
- Start a session from a task, in the worktree of the context's working repository, with a connection to Arbra's shared MCP server (scoped by a session token), only the MCP servers its context names, and the hooks that report status.
- Status comes from Claude Code hooks: **running**, **needs you**, **idle**, **done**, **failed**. One `SessionObserver` actor derives it; no other component interprets hook events.
- **Resume**: a session that ended (app quit, crash, stop) can be resumed from its task; Arbra passes the stored Claude session ID.
- **Limits**: a maximum number of parallel sessions per host (from the host file); further starts queue visibly.
- **Cancel**: every start, queue entry and run can be cancelled.

### 2.3 Terminal (must)
- A full terminal in the task's detail, detachable into its own window; scrollback kept while the session runs.
- Input from the reply field goes into the session's PTY.

### 2.4 Remote access
- **Remote Control** (should): a session can be started with Claude Code's Remote Control (`--remote-control <name>`, named after the task). It is then visible in claude.ai/code and the Claude apps for as long as the session runs, which in V1 means as long as the app runs.
- **External terminal** (should): *Continue in Ghostty* ends the session in Arbra and opens the external terminal in the worktree with `claude --resume <id>` and the same hooks and MCP server. Arbra keeps showing the status and takes the session back on request.
- **Live view in Arbra and an external terminal at once** (optional): needs a host that several clients can attach to (§6). Not in V1.
- **Answers from the iPhone** (V2): through Remote Control in the Claude app; Arbra's own iOS app only if it adds something (the link to the task).

## 3. Automation runs

- The helper is a small executable inside `Arbra.app`, registered as a launch agent with `SMAppService`. macOS lists it under *System Settings → General → Login Items*, where the user can switch it off.
- launchd starts it on schedule (and on wake, to catch up missed runs). It runs `claude -p --output-format stream-json` with the task's context, allowed tools and limits, writes the run's state and log into the run's own files, and exits.
- The app shows runs from these files; while it runs, it also lists them in the menu bar and can stop them. With the app closed, the helper posts a notification when a run finishes or fails.
- A run can be continued as an interactive session in the app (`claude --resume <id>`).

## 4. Security

- Processes are started with argument arrays, never shell strings built from task titles, paths or branch names.
- A host runs only tasks marked to run whose context names it and allows running (product rule 4); automation runs get only the tools their context allows.
- Hook and MCP endpoints accept only sessions Arbra started (a per-session token passed in the environment).

## 5. Out of scope (V1)

- Sessions that survive quitting, updating or crashing the app.
- Live view in several terminals at once.
- Agents other than Claude Code (later behind the `AgentProvider` protocol).

## 6. Later: a host outside the app

If sessions must survive quitting, updating or crashing the app, the `SessionHost` protocol gets a second implementation. The transparency requirements (§2.1) apply unchanged.

| | Arbra helper with its own PTYs | tmux |
|---|---|---|
| Survives quit, update, crash of the app | yes | yes |
| Live view in an external terminal | with an own `arbra attach` command | yes (`tmux attach`) |
| Transparency | full: Arbra owns the processes | weak: an invisible server that needs `tmux ls` |
| Dependency | none | Homebrew, own configuration |
| Terminal behaviour | like a normal terminal | tmux draws the screen itself: scrolling, selection, mouse and colours differ; own key bindings |
| Effort | large: PTYs, scrollback, reattach protocol | small to medium; the integration is known to be fragile |

Preference: the Arbra helper, because transparency is a requirement and tmux's terminal behaviour would show through in the app.
