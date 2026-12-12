# Mina — Roadmap

Working plan for V1. Each milestone is a vertical slice that ends in a runnable app and a commit on `main`. Ideas that are agreed but not scheduled live in [`backlog.md`](backlog.md).

Status: ✅ done · 🚧 in progress · ⏳ open

| # | Milestone | Status |
|---|---|---|
| C | Concept: project idea, UX and themes, session host, architecture, file formats | ✅ |
| M0 | Project skeleton: Xcode project, `MinaKit` with slices, lint, CI, scripts, iCloud container entitlement verified for a Developer ID build | ✅ |
| M1 | Walking skeleton: Mac and iOS app read and write lists in the iCloud container; a Mac picks up a task marked to run and writes its status | 🚧 Mac: done; iOS app moved to M8, pickup to M6 |
| M2 | Tasks: sidebar, lists and groups, smart views (*Today*, *Scheduled*, *Inbox*), task detail with start, due, reminders, estimate and recurrence, quick capture, ⌘K | ⏳ |
| M2b | Planning: notifications (reminders, start, due heads-up, actions), my calendars and their groups, meetings in *Today* (columns) and *Scheduled*, planned versus free time, meeting notes and minutes with the floating window and the menu bar | ⏳ |
| M3 | Contexts and knowledge: named contexts, references (repositories, topics, notes, documents, host), topics and pages, index | ⏳ |
| M4 | Sessions: worktrees, terminal, hooks and `SessionObserver`, *Needs you*, menu bar list, resume, continue in an external terminal, Claude usage rings | ⏳ |
| M5 | Agent access: MCP server (shared, scoped), `mina` CLI, knowledge proposals, `ask_user` | ⏳ |
| M6 | Hosts: host files, pickup rules, *Hosts* view | ⏳ |
| M7 | Automations: background helper, schedule trigger, runs, results for review, continue as session, AI briefing template | ⏳ |
| M8 | iOS app: capture and edit tasks, lists and knowledge, status of runs, theme | ⏳ |
| M9 | Polish and release: animations, themes, performance targets, Developer ID release, self-update | ⏳ |

## Decisions taken autonomously

Decisions made while building without the product owner present. Revisit when convenient.

- **M1 scope:** the iOS app's reading and writing moves to M8 (it shares `MinaStore`), and picking up tasks marked to run moves to M6 (it needs contexts and hosts). M1 delivers the Mac side: data root, store, index, file watching, host file, lists and tasks in the UI.
- **`MarkdownDocument` is not `Sendable`:** Yams' `Node` is not; documents stay inside the `ContainerStore` actor, the `Snapshot` it hands out is `Sendable`.
- **Text values are quoted when needed** (`'true'`, `'09:00'`, `"Idea: …"`), dates are written plain (`2026-12-18`), so other tools read them as dates.
- **Unreadable files** show in the sidebar ("1 file can't be read") with the reason; Mina never rewrites them.
- **Moving a task** to another list moves its file to that folder under the same name (the name is still never changed).
- **Launch arguments** for screenshots and checks: `--data-root=<folder>`, `--select=<entry or list id>`; `scripts/demo-container.sh` writes a demo container.

## Decisions by the product owner (2026-12-12)

- Build autonomously across milestones; commit and push on green; report at the end (rules in `AGENTS.md`, *Working autonomously*).
- Order stays: tasks first (M1–M2b), then contexts, sessions, MCP, hosts, automations; the iOS app's code is built along and tested in the simulator.
- Notes are edited as Markdown styled in place; Sylvra code is copied and adapted; UI in English only.
- Work content may go into the personal iCloud; local contexts are not a priority.
- Development uses a configurable data folder until the iCloud container is set up with Xcode's automatic signing.
