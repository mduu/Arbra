<p align="center">
  <img src="specs/design/app-icon-reference.png" alt="Mina app icon (reference)" width="160">
</p>

<h1 align="center">Mina</h1>

<p align="center"><em>Tasks, knowledge and agent sessions, grown into one calm place.</em></p>

Mina is a native macOS app for **tasks with structure**, **knowledge that agents can use** and **Claude Code sessions that don't get lost**. It is my personal tool, built around how I work, and the sibling of [Sylvra](https://github.com/mduu/sylvra), my review app.

**Why "Mina"?** A short, warm name for a personal assistant: an old German short form of Wilhelmina (*the protector*), and in Japanese 皆 (*mina*) means *all, everyone* — everything in one place. Sylvra and Mina come from the same workshop.

## What it will focus on

- **Tasks and lists** — structured to-dos in lists, with subtasks, start and due dates, reminders and smart views like *Today* and *Scheduled*, in the spirit of Apple Reminders.
- **Planning** — start and due dates, reminders and recurring tasks; meetings from the calendar next to the tasks; notes for meetings, at hand when the meeting starts; effort estimates against free time; notifications and an optional AI briefing for the day and the week.
- **Contexts** — named sets of repositories, knowledge, notes, documents and a host, applied to lists and tasks; a session gets the whole context of its task.
- **Automations** — a trigger (for now a schedule) runs a task by itself, with the result waiting for review.
- **Knowledge** — notes and memory on topics (for example a team's domains) that sessions fetch when they need them.
- **Sessions** — Claude Code sessions linked to their task, worktree and pull request; the ones that need you come first.
- **Hosts** — each Mac runs the tasks assigned to it, for example a work and a private MacBook.
- **Agent access** — an MCP server and an `mina` command line tool, so agents read their context on demand and write back as proposals.
- **Everywhere, without a server** — plain Markdown files in the personal iCloud container; an iOS app captures tasks and shows their status, and later lets you follow and answer sessions.

## Principles

- **Plain files.** Everything is Markdown you, your editor and your agents can read and edit.
- **One window, no modes.** Sidebar, list, detail.
- **Explorable.** Few concepts, every action visible, safe to try: you learn Mina by looking around, without a manual.
- **Fast and light.** Native, instant, and easy on memory and battery.
- **Nothing runs unseen.** Every running session and automation is visible in the menu bar and can be stopped with one click.
- **Beautiful.** Three themes in light and dark (Terracotta, Amber, Gold), AI content always marked.

## Status

In development: the Mac app and the iOS app (TestFlight) are being built milestone by milestone ([roadmap](specs/roadmap.md)). The design lives in [`specs/`](specs/):

- [Project idea](specs/projectidea.md) — vision, core features and non-goals.
- [Architecture](specs/architecture.md) — modules, the one core, sessions, MCP, CI and release.
- [File formats](specs/file_formats.md) — every file in the iCloud container, with examples.
- [Roadmap](specs/roadmap.md) and [backlog](specs/backlog.md).
- [Session host](specs/session_host.md) — how sessions and automations run, and how they stay visible.
- [UX design](specs/ux_design.md) — layout, colour system, themes and app icon, with an [interactive theme preview](specs/design/themes.html).

## Contributing

Issues are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md). Agents and humans follow [AGENTS.md](AGENTS.md).

## License

[MIT](LICENSE)
