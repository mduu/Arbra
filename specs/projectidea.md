# Arbra — Project Idea

> *Arbra* — from Latin *arbor*, the tree. Tasks and knowledge grow like a tree, with branches, twigs and subtasks. The sibling of [Sylvra](https://github.com/mduu/sylvra) (from *silva*, the forest): Sylvra is the leaf, Arbra the tree.
> **Mood:** one calm place where work grows and nothing gets lost.

## 1. Vision

Arbra is a native macOS app for **tasks with structure**, **knowledge that agents can use**, **automations that run by themselves** and **Claude Code sessions that stay linked to their task**. An iOS app follows as a remote client.

With coding agents, a growing share of the work is done by sessions that run in parallel, wait for an answer, finish while nobody looks, or get lost in a list of chats. Arbra puts that work back where it belongs: next to the task it serves. A task knows its session, its worktree and its pull request; the sessions that need me come first; recurring work runs on a schedule and waits for review; and agents fetch the knowledge they need instead of being fed everything.

Everything is **plain Markdown** in the personal iCloud container — readable and editable by me, my editor and my agents, available on every device, without a server.

Arbra should be a tool one **enjoys** opening every day: as quick as Apple Reminders for capturing, as calm and beautiful as Sylvra for working.

## 2. Problem

- **Sessions get lost.** Agent sessions live in chat lists and terminal tabs, detached from the task they belong to. Which one waits for me, which one is done, which one belongs to what — I have to remember.
- **Tasks and agent work live apart.** The to-do is in one app, the session in another, the pull request in a third. Nothing links them.
- **Recurring work is manual.** Summaries, dependency checks and clean-ups that an agent could do on a schedule are started by hand, or forgotten.
- **Agents lack context, or get too much.** Knowledge about domains, systems and past decisions is either missing from a session or pasted in whole and blows the context.
- **Existing agent workspaces are hard to learn.** Several modes, panels in panels, tool strips and a large feature set make them powerful but hard to understand without a manual.
- **Capturing on the go is awkward.** An idea on the phone ends up in a different app than the one where the work happens.

## 3. Target user

The primary user is **me**: a senior engineer who

- works with Claude Code every day, often with several sessions in parallel,
- uses two Macs (for example a work and a private MacBook) and an iPhone,
- keeps tasks in lists with subtasks and due dates, Reminders-style,
- wants recurring work done by agents, with the result waiting for review,
- cares about a calm, keyboard-friendly, beautiful tool.

Arbra is **tailored to one person's way of working**, not a general-purpose tool. Features for teams or other users come later, if at all.

## 4. Product principles

1. **Plain files.** Markdown is the single source of truth. No hidden database the files depend on.
2. **Tasks first.** Arbra is a task app with structure; sessions, automations and knowledge hang off lists and tasks.
3. **One window, no modes.** Sidebar, list, detail. A new area is a sidebar entry, never a mode.
4. **Understandable without a manual.** Someone who has never seen Arbra finds the waiting session and captures a task within 30 seconds.
5. **Fast and light.** The UI reads from an in-memory index; nothing blocks the main thread; no noticeable loading. Arbra itself costs little memory, CPU and battery on every device — one of the main reasons for a native app.
6. **Agents propose, I decide.** What an agent writes into knowledge is a proposal; an automation's result waits for review; I tick tasks off.
7. **Only Macs run agents, and only what is assigned to them.** A host runs a task only if it is marked to run and its context names that host and allows running.
8. **Don't touch my working copy unasked.** Sessions work in Arbra-managed worktrees, which never go into iCloud.
9. **Calm and beautiful.** Native SwiftUI, restrained colour, short animations that explain. AI content is always marked.
10. **Nothing runs unseen.** Every running session and automation is visible at a glance, also with the window closed, and can be stopped with one click.
11. **Small on purpose.** No plugins, marketplace or workflow engine at the start. A feature earns its place by daily use.

## 5. Core features (V1)

### 5.1 Tasks and lists
- Lists as the top-level order, optionally in groups (for example *Work*, *Private*, *Arbra*). A list is a folder; **each task is a small Markdown file of its own**, so the Mac and the iPhone never write the same file at once.
- A list has one or more **contexts** (§5.2). Its tasks inherit them and can change them.
- A task has a title, notes, due date, tags, steps as checkboxes and a **stable ID** that survives renames. A step that needs its own session or due date becomes a task of its own with one click.
- Smart views as in Reminders: *Today*, *Scheduled*, *Flagged*, *Done*; plus *Needs you* and *Inbox*.
- **Quick capture** with a global shortcut and a menu bar item.
- **Command palette** (⌘K) finds tasks, lists, sessions, knowledge and context.

### 5.2 Context
Everything a session should know, work on and run on is the **context** of its list or task. Starting a task gives its session the whole context, without copying anything into a prompt by hand.

- A context is **defined once, by name** (for example *Team*, *Arbra*, *Household*), and applied to lists and tasks. Changing it changes every list and task that uses it.
- A context holds **references** and a **host**:
  - **Repositories**: a GitHub repository (remote URL) or a local repository on disk. Each host maps a GitHub repository to its own clone, or clones it on demand; a local repository exists only on the host it lives on.
  - **Knowledge topics** from the central knowledge (§5.5).
  - **Notes**: text written for this context, in Markdown.
  - **Documents**: files picked with the file picker (specs, PDFs, exports). Arbra only **references** them; they stay where they are, on that Mac.
  - **Host**: the Mac its sessions and automations run on (§5.6), whether tasks may run there at all, and which tools they may use. A task still runs only when it is explicitly **marked to run**.
- A context can be **local to its host** (for example work content on the work Mac): its lists, tasks and notes stay on that Mac and are not synced; the iPhone sees only their titles and status.
- A **list's contexts are the default** for its tasks. A task can add contexts or single references and remove inherited ones; it shows what comes from the list and what is its own.
- The **host** follows the same order: the task's own wins over its list's. If two contexts on the same level name different hosts, Arbra shows the conflict and asks which one applies.
- One repository is the **working repository**: the session runs in a worktree of it. Further repositories are available to read (or get worktrees of their own, if the task changes them).
- A session sees an **index** of its context (repositories, topics with their page index, notes, documents) and reads what it needs through the Arbra MCP server (§5.8), instead of loading everything up front.
- References that live only on one Mac (a local repository, a document on disk) are marked with that host. The iOS app shows them by name but cannot open them.

### 5.3 Sessions
- A Claude Code session is started from a task, with its context (§5.2), in an Arbra-managed **git worktree** of the working repository.
- **Every session has a task.** One concept, no exceptions: a quick session started without a task creates one in the *Inbox* (title from the first prompt, editable), which can be moved to a list later.
- The task shows its sessions, worktree and pull request; a session shows its task.
- **Session status** — running, needs you, idle, done — comes from Claude Code hooks that Arbra passes to the session, observed by one component.
- *Needs you* is the first sidebar entry, with a count.
- The terminal lives in the task's detail and can be detached into its own window.
- **Remote Control**: Arbra can start a session with Claude Code's Remote Control, named after its task. It then also shows up in claude.ai/code and the Claude apps, where it can be followed and answered.
- **Continue in an external terminal** (for example Ghostty): Arbra opens the terminal in the session's worktree and resumes the session there (`claude --resume <id>`, with the same hooks). The session then ends in Arbra; Arbra keeps showing its status. *Optional:* a live view in Arbra and the external terminal at the same time, if the session host allows it ([`session_host.md`](session_host.md)).
- **Transparent**: a menu bar item lists every running session and automation run with its task and runtime, and stops each one, or all, with one click. Quitting Arbra lists what still runs and asks what to do with it.

### 5.4 Automations
An automation is **a trigger that runs a task**: when the trigger fires, the task is run by an agent on its host, and the result waits for review.

- **Triggers**: in V1 a **schedule** (for example every weekday at 8:00). Other triggers can follow later (§6) without changing the model.
- The task brings everything else: prompt, context, allowed tools, time or cost limit, and where the result goes.
- A small **background helper** inside `Arbra.app`, started by launchd, runs automations also when the app is not running; missed runs catch up on wake. macOS lists it under *Login Items*, where it can be switched off.
- Runs are **headless** (`claude -p`), without a terminal; the tools come from the context and the task's MCP servers. The result lands as a file and an *Inbox* entry for review, from which tasks can be created with a click.
- **Visible in Arbra**: the *Automations* sidebar entry lists every automation with its trigger, last and next run and last result. An automation's detail lists its runs with state, duration, result and full log, and can start or stop a run by hand. A running run shows in the menu bar like a session.
- **Continue as a session**: a run is a normal Claude Code session; it can be resumed interactively in Arbra to ask follow-up questions.
- With the app closed, the helper sends a notification when a run finishes or fails; Arbra shows every run when it opens again, and the iOS app shows their state.
- Two failures in a row create an *Inbox* entry and a notification.
- Example: every morning at 8:00, check a chat channel for new alerts; for each alert, analyse it with the monitoring tools (logs, metrics) and put the findings up for review.

### 5.5 Knowledge
- Knowledge is kept **centrally, by topic** — a domain my team owns, a system, a project — not inside a list. A topic is a folder of small Markdown pages (domains, systems, glossary, contacts) plus a **memory** of decisions and insights from sessions, with date and source.
- A topic is added to the **context** of lists and tasks (§5.2); the same topic can serve many lists.
- Arbra generates a one-line-per-page index; a session sees the index of the topics in its context and reads only the page it needs. It can still search all knowledge.
- Sessions access knowledge through the Arbra MCP server (§5.8).
- What an agent writes is a **proposal** until I accept it. Pages stay small (for example under 20 KB).

### 5.6 Hosts
- Every Mac running Arbra is a host with its own file: name, available agents, repositories, tools, maximum parallel sessions, last seen.
- The host comes from the context of the list or task (§5.2).
- A Mac picks up only tasks assigned to it — no race between Macs.
- A *Hosts* view shows which host is online and what runs where.

### 5.7 Sync and the iOS app
- The personal **iCloud container** is the only shared storage; no Arbra server.
- **One writer per file**: I and the iOS app write tasks and lists; a Mac writes the status of its runs only into its own files.
- The **iOS app** (V1) captures and edits tasks, lists and knowledge and shows the status of runs. It never runs an agent.

### 5.8 Agent access: MCP server and CLI
Agents reach back into Arbra through an **MCP server**, planned from the start. It is how a session reads its context on demand, and how agents write into Arbra without breaking its rules (one writer per file, knowledge only as a proposal).

- **Small tool set** in V1: read the context index and its items, search knowledge, propose steps and notes for the session's task, link a pull request, add a new task, propose knowledge, ask the user a question (it shows up in *Needs you*; for automations without a terminal the only clean way to ask).
- **One server for all sessions**, inside the process that started them: the app for interactive sessions, the background helper for automation runs. Sessions connect over HTTP on the loopback interface. No MCP process per session.
- **Scoped per session**: each session gets its own token, passed in its MCP configuration. The token decides which task and context the session can read and write; without a token, nothing.
- **CLI**: the same commands as a small `arbra` executable, sharing one command table with the MCP server. It also offers `arbra mcp` over stdio for sessions started outside Arbra (for example in an external terminal while the app is closed).
- **Only the MCP servers a session needs**: Arbra starts its sessions with the MCP servers their context names, not every server of the user's global configuration. MCP servers are the largest share of memory per session.
- Agents do not control Arbra's user interface.

## 6. Later (V2 and beyond)

- **Answer sessions from the iPhone**: follow a session, answer questions, approve, stop. Claude Code's Remote Control already covers much of this in the Claude app; Arbra's own iOS app adds it only where it brings more (for example the link to the task). Commands are new files in the container, never edits.
- **Apple Watch**: *Needs you* as notification and complication; capture a task by dictation.
- **Live status channel** over CloudKit (Apple's private database with push), if iCloud file sync is too slow for following sessions.
- **More triggers** for automations: for example a task moved into a list, a new file in a folder, the Mac waking up, or a change on GitHub found by polling. Triggers stay local; Arbra has no server to receive webhooks.
- **Multi-step workflows** (wait for a deploy, ask a question, create child tasks) — only when single-task automations are no longer enough.
- **Other agents** (for example Gemini CLI or Codex) behind the same agent provider protocol.

## 7. Non-goals

- No server, no account system, no telemetry.
- No team or multi-user features; Arbra is one person's tool.
- No plugin system, marketplace or workflow engine at the start.
- No IDE and no Git client: code is written by agents in worktrees and read in the IDE; Arbra links to pull requests, it does not review them (that is Sylvra's job).
- No agent execution on iPhone, iPad or Watch.
- No code, worktrees or build output in iCloud.
- No Windows, Linux or Android versions; no web app.
- No replacement for Apple Reminders as a system service: Arbra has its own app and files.

## 8. Success criteria

- Capturing a task: **under 5 seconds** from anywhere, on the Mac and the iPhone.
- Finding the session that waits for me: **one glance** at the sidebar.
- No lost session: every session Arbra starts is linked to its task, worktree and (if any) pull request.
- An automation runs unattended and its result is waiting for review the next morning.
- The UI responds instantly with hundreds of tasks and dozens of knowledge pages.
- Arbra's own share stays small: idle in the menu bar it uses well under 100 MB and no measurable CPU; the MCP server adds no process per session.
- Someone who has never seen Arbra finds the waiting session and captures a task within **30 seconds**.

## 9. Assumptions and constraints

- macOS first, latest major version as the minimum target; the iOS app follows.
- Claude Code is installed and authenticated on every host; Arbra never handles AI provider credentials.
- The personal iCloud Drive is available on every device. Sync takes seconds to minutes, without guarantee — enough for capture and status.
- A host must be awake to run its tasks; a Mac that is always on (for example a Mac mini) makes this reliable.
- An Apple Developer account is available for signing, iCloud containers and TestFlight.

## 10. Open questions

- **Work content in personal iCloud**: allowed or not is still to be checked against the employer's rules; local contexts (§5.2) keep it off iCloud either way.
- **Session host**: decided for V1 in [`session_host.md`](session_host.md) — sessions run in the app, which stays in the menu bar when its window is closed; automations run in a background helper. A host outside the app may follow.
