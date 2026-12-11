<p align="center">
  <img src="specs/design/app-icon-reference.png" alt="Arbra app icon" width="160">
</p>

<h1 align="center">Arbra</h1>

<p align="center"><em>Tasks, knowledge and agent sessions, grown into one calm place.</em></p>

Arbra is a native macOS app for **tasks with structure**, **knowledge that agents can use** and **Claude Code sessions that don't get lost**. It is my personal tool, built around how I work, and the sibling of [Sylvra](https://github.com/mduu/sylvra), my review app.

**Why "Arbra"?** From Latin *arbor*, the tree. Tasks and knowledge grow like a tree, with branches, twigs and subtasks. Sylvra (from *silva*, the forest) and Arbra come from the same workshop.

## What it will focus on

- **Tasks and lists** — structured to-dos in lists, with subtasks, due dates and smart views like *Today* and *Scheduled*, in the spirit of Apple Reminders.
- **Automations** — a trigger (for now a schedule) runs a task by itself, with the result waiting for review.
- **Knowledge** — notes and memory on topics (for example a team's domains) that sessions fetch when they need them.
- **Sessions** — Claude Code sessions linked to their task, worktree and pull request; the ones that need you come first.
- **Hosts** — each Mac runs the tasks assigned to it, for example a work and a private MacBook.
- **Everywhere, without a server** — plain Markdown files in the personal iCloud container; an iOS app captures tasks and shows their status, and later lets you follow and answer sessions.

## Principles

- **Plain files.** Everything is Markdown you, your editor and your agents can read and edit.
- **One window, no modes.** Sidebar, list, detail.
- **Fast and beautiful.** Native SwiftUI, six themes in light and dark, AI content always marked.

## Status

Concept stage. No code yet; the design lives in [`specs/`](specs/):

- [Project idea](specs/projectidea.md) — vision, core features and non-goals.
- [Architecture](specs/architecture.md) — modules, the one core, sessions, MCP, CI and release.
- [Roadmap](specs/roadmap.md) and [backlog](specs/backlog.md).
- [Session host](specs/session_host.md) — how sessions and automations run, and how they stay visible.
- [UX design](specs/ux_design.md) — layout, colour system, themes and app icon, with an [interactive theme preview](specs/design/themes.html).

## License

[MIT](LICENSE)
