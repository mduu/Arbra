# Mina — Roadmap

Working plan for V1. Each milestone is a vertical slice that ends in a runnable app and a commit on `main`. Ideas that are agreed but not scheduled live in [`backlog.md`](backlog.md).

Status: ✅ done · 🚧 in progress · ⏳ open

| # | Milestone | Status |
|---|---|---|
| C | Concept: project idea, UX and themes, session host, architecture, file formats | ✅ |
| M0 | Project skeleton: Xcode project, `MinaKit` with slices, lint, CI, scripts, iCloud container entitlement verified for a Developer ID build | 🚧 skeleton done; signing and iCloud container pending (the Mac is not yet registered, no profile for `com.marcduerst.mina`) |
| M1 | Walking skeleton: Mac and iOS app read and write lists in the iCloud container; a Mac picks up a task marked to run and writes its status | ⏳ |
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

- (none yet)

## Decisions by the product owner (2026-12-12)

- Build autonomously across milestones; commit and push on green; report at the end (rules in `AGENTS.md`, *Working autonomously*).
- Order stays: tasks first (M1–M2b), then contexts, sessions, MCP, hosts, automations; the iOS app's code is built along and tested in the simulator.
- Notes are edited as Markdown styled in place; Sylvra code is copied and adapted; UI in English only.
- Work content may go into the personal iCloud; local contexts are not a priority.
- Development uses a configurable data folder until the iCloud container is set up with Xcode's automatic signing.
