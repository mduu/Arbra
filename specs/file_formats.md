# Arbra — File formats

Every file Arbra keeps in the iCloud container, with an example. Product rules behind it: plain Markdown is the single source of truth, one writer per file, code never goes into iCloud ([`projectidea.md`](projectidea.md), [`architecture.md`](architecture.md) §4).

## 1. Principles

- **Markdown with YAML frontmatter**, UTF-8, LF line endings: the common format for metadata in Markdown, understood by editors, GitHub and agents. The frontmatter holds what Arbra needs to find and sort; the body holds what people write.
- **Parsed with a library** ([Yams](https://github.com/jpsim/Yams)), never with an own YAML parser.
- **Stable IDs**: every task, list, context, topic, automation and host has an `id` of 8 lowercase characters (Crockford base32, for example `7k3m9pqa`). Links between files use IDs, never titles or paths.
- **File names are set once** at creation, from the title plus the ID (`clean-up-feed-tracking-7k3m9pqa.md`), and never renamed afterwards: renaming in iCloud risks conflicts. The `title` in the frontmatter is authoritative.
- **One writer per file**: tasks, lists, contexts, knowledge and automations are written by the user (in the Mac or iOS app, or any editor). Everything a host writes lives under `hosts/<host-id>/`. Any device may create a new file.
- **Agents propose**: what an agent adds to a task (notes, steps, links) or to knowledge lands in its host's files and shows in the task with the AI accent until the user accepts it into the task's own file.
- **Round-trip safe**: Arbra keeps unknown frontmatter keys and their order, and never changes the body unless the user edits it. It writes the frontmatter in one canonical form: comments inside the frontmatter are not kept. Files edited by hand or by other tools stay valid.
- **Nothing generated in the container**: indexes (for example the knowledge index) are built in memory and served through the app, the CLI and the MCP server.

## 2. Layout

```
<container>/Documents/          (~/.arbra points here)
├── arbra.md                    Format version, theme
├── inbox/                      Built-in list without settings
│   └── <task>.md
├── lists/
│   └── <list-slug>/            A list is a folder
│       ├── _list.md            The list's settings
│       └── <task>.md           One file per task
├── contexts/<context>.md
├── knowledge/
│   └── <topic-slug>/
│       ├── _topic.md
│       ├── <page>.md
│       └── memory/<date>-<slug>.md
├── automations/<automation>.md
└── hosts/<host-id>/            Written only by that host
    ├── host.md
    ├── status/<task-id>.md     State of the task on this host
    ├── runs/<run-id>.md        One file per automation run, with its result
    └── proposals/<id>.md       Knowledge proposed by agents
```

**Local contexts** (`local: true`) keep their files out of iCloud: the host stores them in `~/Library/Application Support/Arbra/local/` with the same layout (`lists/`, `contexts/`, `knowledge/`). `ArbraStore` indexes both roots as one. For the iOS app, the host's status files of these tasks carry the task's `title`.

## 3. `arbra.md`

```markdown
---
format: 1
theme: moss
done-retention-months: 4
---
```

`done-retention-months`: how long done tasks are kept (§10). `format` is the version of these formats. A migration carries the version it upgrades to and the version after which it is removed; migrations never run on every launch.

## 4. Task

`lists/team/clean-up-feed-tracking-7k3m9pqa.md`

```markdown
---
id: 7k3m9pqa
title: Clean up feed tracking
created: 2026-12-11T09:12:00+01:00
due: 2026-12-18
flagged: true
tags: [cleanup]
order: a3
contexts: [k2v8w1rd]
run: true
---
Remove the old feed tracking events. Check first who still reads them.

- [x] Review the tickets
- [ ] Open the pull request
```

| Key | Meaning |
|---|---|
| `id`, `title`, `created` | Required. |
| `due` | Date (`2026-12-18`) or date and time (`2026-12-18T14:00:00+01:00`). Tasks with `due` appear in *Scheduled*. |
| `flagged`, `tags` | As in Reminders. |
| `order` | Position in the list as a fractional index (`a3` sorts between `a2` and `a4`; moving a task rewrites only its own file). |
| `contexts` | Contexts added to the list's ones. `contexts-removed` lists inherited contexts this task does not use. |
| `references` | Single references of the task's own, same shape as in a context (§6). |
| `run` | `true`: the task may be picked up and run by the host of its context (if that context allows running). The user sets it; a host never does. |
| `done` | Time it was ticked off. Absent: open. |

**Body**: the notes. Top-level checkbox items (`- [ ]`, `- [x]`) are the task's **steps**. When a task runs, its title, notes and steps are the prompt.

## 5. List settings: `_list.md`

`lists/team/_list.md`

```markdown
---
id: q4n2c7xe
title: Team
group: Work
order: a1
contexts: [k2v8w1rd]
---
Work for the team. Optional description.
```

The folder name is set once from the title; the `title` here is authoritative. `inbox/` is a built-in list without `_list.md`.

## 6. Context

`contexts/team-k2v8w1rd.md`

```markdown
---
id: k2v8w1rd
name: Team
host: h7pc3m2a
local: false
run:
  allowed: true
  tools: [Read, Grep, Glob, Edit, "Bash(git *)", "Bash(gh pr *)"]
  mcp: [monitoring, chat]
  limit-minutes: 30
repositories:
  - github: example/feed-service
    working: true
  - github: example/shared-contracts
  - path: ~/Dev/Git/scratch
knowledge: [b9t4m6qz]
documents:
  - path: ~/Documents/Specs/feed-ranking.pdf
---
We own the feed and its ranking. Pull requests need one review from the team.
```

| Key | Meaning |
|---|---|
| `host` | The host its tasks run on (`hosts/<id>/host.md`). |
| `local` | `true`: the context and every list that uses it stay on that host (§2). |
| `run.allowed` | Tasks of this context may run on its host at all. |
| `run.tools` | Allowed tools, in Claude Code's permission rule syntax. |
| `run.mcp` | MCP servers the session gets, by the names the host lists (§10). The Arbra MCP server is always included. |
| `run.limit-minutes` | Time limit for automation runs. |
| `repositories` | `github: owner/repo` (each host maps it to its own clone) or `path:` (only on this context's host). `working: true` marks the repository the session's worktree is made from; at most one. |
| `knowledge` | Topic IDs. |
| `documents` | Paths on the context's host; only referenced, never copied. |

**Body**: the context's notes, given to every session of the context.

## 7. Knowledge

`knowledge/payments/_topic.md`

```markdown
---
id: b9t4m6qz
title: Payments
summary: The payment domain my team owns: checkout, refunds, providers.
tags: [domain]
---
```

`knowledge/payments/refunds.md`

```markdown
---
title: Refunds
summary: How refunds flow from the shop to the payment provider and back.
tags: [process]
related: [providers]
updated: 2026-12-02
---
A refund starts in the shop's back office …
```

`knowledge/payments/memory/2026-12-09-refund-retries.md`

```markdown
---
date: 2026-12-09
source: 7k3m9pqa
summary: Refund retries are capped at three; more caused duplicate payouts.
---
Found while fixing the retry job …
```

- A page stays under 20 KB. `summary` is one line; the knowledge index is one line per page built from it.
- Memory entries record a decision or insight with its date and source (a task ID).

## 8. Automation

`automations/morning-alerts-r5j8d2nw.md`

```markdown
---
id: r5j8d2nw
title: Morning alerts
task: m3x7p0ka
trigger:
  schedule:
    days: [mon, tue, wed, thu, fri]
    at: "08:00"
enabled: true
---
```

The referenced task holds the prompt and the context (with host, tools and limits). Other triggers later add keys under `trigger`.

## 9. Host files

Everything under `hosts/<host-id>/` is written only by that host.

`hosts/h7pc3m2a/host.md`

```markdown
---
id: h7pc3m2a
name: Work MacBook
last-seen: 2026-12-11T10:42:00+01:00
agents:
  - claude-code 2.1.345
max-sessions: 4
mcp: [monitoring, chat]
---
```

`mcp` lists the names of MCP servers available on this host; their configuration stays in the user's Claude Code settings and never enters the container.

`hosts/h7pc3m2a/status/7k3m9pqa.md`

```markdown
---
task: 7k3m9pqa
state: needs-you
updated: 2026-12-11T10:40:12+01:00
session: 3f1c9a2e-0d4b-4c55-9a51-1f0e7b2c8d10
pull-request: https://github.com/example/feed-service/pull/412
question: Remove the two events the checkout still reads?
failures: 0
---
## Proposed steps

- [ ] Ask the checkout team before removing `feed_impression`

## Notes

The checkout still reads `feed_impression` and `feed_click`.
```

| `state` | Meaning |
|---|---|
| `claimed` | The host took the task; the session starts. |
| `running` | The session works. |
| `needs-you` | A question or approval is open (`question`). |
| `idle` | The session waits without a question. |
| `done` | Finished; the task waits for review. |
| `failed` | `reason` says why; after two failures in a row an *Inbox* entry. |

The body holds what agents added (AI content): proposed steps, notes. For tasks of local contexts the file also carries `title`.

`hosts/h7pc3m2a/runs/2026-12-11-0800-r5j8d2nw.md`: one file per automation run, frontmatter `automation`, `task`, `started`, `finished`, `state`, `session`; the body is the result for review.

`hosts/h7pc3m2a/proposals/<id>.md`: a knowledge page or memory entry an agent proposes, with `topic`, `kind` (`page`, `change`, `memory`), `source` and the proposed text. Accepting it writes the knowledge file and deletes the proposal.

## 10. Deleting

- **Delete** works for every task, open or done: after a confirmation the file is removed for good. ⌘Z undoes it while the app runs.
- **Clear completed** per list, as in Reminders: deletes all done tasks of the list after a confirmation that names their number.
- **Retention**: done tasks are deleted automatically once they have been done for longer than the retention period (`done-retention-months` in `arbra.md`, set in Arbra's settings, **default 4 months**; `0` turns it off). Done tasks are rarely of interest after a few months; this keeps the container small.
  - A Mac running Arbra deletes them at launch and once a day. Deleting is idempotent, so two Macs doing it at once do no harm; the iOS app does not delete.
  - Never deleted automatically: a task an automation runs, and a task with a running session.
  - Automation runs (`hosts/<id>/runs/`) follow the same period; each host deletes its own.
- Until then, done tasks stay in their list folder.
- Each host removes its own status and run files of deleted tasks; worktrees follow the cleanup rules in [`architecture.md`](architecture.md) §5.3. Deleting a list or context asks what happens to its tasks.

## 11. Open questions

- **Requests from iOS** (V2): `requests/<id>.md` as new files the host processes.
