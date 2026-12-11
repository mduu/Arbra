# AGENTS.md

Guidelines for AI coding agents (Claude Code, Codex, Copilot, …) working on this repository.

## Project

**Arbra** is a native macOS app for tasks with structure, knowledge that agents can use, automations that run by themselves, and Claude Code sessions linked to their tasks. An iOS app follows as a remote client. It is the sibling of [Sylvra](https://github.com/mduu/sylvra) and follows its conventions. Read these before making non-trivial changes:

- `specs/projectidea.md` — vision, core features, non-goals and open questions
- `specs/session_host.md` — how sessions and automation runs are hosted, shown and stopped
- `specs/ux_design.md` — layout, interaction principles, colour system, themes, app icon
- `specs/design/themes.json` — every theme token, light and dark

The project is in its concept stage: more specs (architecture, file formats) will be added to `specs/`. If a change contradicts the specs, point it out and update the spec in the same change (or ask first if it is a product decision).

## Language

- Everything in the repository is **English**: code, comments, commit messages, docs, UI strings (localizable via String Catalogs).

## Tech stack

- Swift 6 with strict concurrency checking; no warnings in new code.
- SwiftUI first; AppKit via `NSViewRepresentable` only where needed (terminal, performance-critical text).
- Observation (`@Observable`), `async/await`, actors. No Combine in new code.
- Swift Testing (`import Testing`) for unit tests.
- Minimal third-party dependencies. Do not add a dependency without stating why in the PR description. Accepted so far: [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm) for the terminal (as in Sylvra) and the official [MCP Swift SDK](https://github.com/modelcontextprotocol/swift-sdk) for the MCP server.
- Light on resources: Arbra's own memory, CPU and energy use are a feature. No polling where an event exists; no process per session that a shared one can replace.
- Platforms: macOS first; iOS/iPadOS later as a remote client over the iCloud container (it never runs agents).

## Code organization: feature slices

Code is organized **by topic**, as in Sylvra (vertical slice architecture, not a strict 1:1 implementation). The structure below is the plan; create it as the code lands.

```
App/                          App target: @main, scenes, composition root, routing
Packages/ArbraKit/Sources/
  ArbraCore/                  Shared domain models and protocols (no UI, no I/O)
  Platform/                   Shared infrastructure: file store, iCloud container, ProcessRunner, Keychain …
  DesignSystem/               Themes and colour tokens, typography, animations, AI and user accents, shared components
  Feature<Name>/              One slice per topic: Tasks, Lists, Context, Knowledge, Sessions, Automations, Hosts, Settings
    Screens/ Views/ ViewModels/ Domain/ Services/ Adapters/
```

Rules:
- Feature slices **never import each other**. Compose them in the `App` target or via protocols in `ArbraCore`.
- Put code into a shared module only if at least two slices really need it. When in doubt, keep it in the slice.
- `ArbraCore` depends on nothing; `Platform` and `DesignSystem` depend only on `ArbraCore`.

## SwiftUI conventions

- **Container / presentational** split:
  - `*Screen` — top-level destination; owns its `*ScreenModel`, loading and side effects.
  - `*Panel`, `*Inspector`, `*Sheet` — containers for screen regions; may own state and side effects.
  - `*View`, `*Row`, `*Badge` — **pure** presentational views: data in, closures out. No services, no side-effecting `Task {}`, no service lookups from the environment.
- `*ScreenModel` / `*Model` are `@Observable @MainActor`.
- Every presentational view has a SwiftUI preview with fixture data.
- Colours, fonts, spacing and animations come from `DesignSystem` — no hard-coded colours. Every colour is a theme token (`specs/design/themes.json`); views never assume a particular theme.
- Follow Apple's Human Interface Guidelines. Any deviation must be listed with its reason in `specs/ux_design.md`.
- Animations must help understanding, be short and interruptible, and respect Reduce Motion.
- Support Auto / Light / Dark appearance in every theme. Every text colour reaches at least 4.5:1 on its background.
- Accessibility: take the cheap wins (labels, keyboard navigation), but functionality and ease of use take priority.

## Build, lint and test

There is no code yet. Once it exists, it follows Sylvra's setup:

```bash
scripts/test.sh        # package tests (swift test) + app build
scripts/lint.sh        # SwiftLint + swift format lint
scripts/format.sh      # swift format (in place)
```

- All feature code and its tests live in the `ArbraKit` package; the app target (`App/`) only composes slices.
- New slice = new target in `Packages/ArbraKit/Package.swift` (+ test target), never a folder in `App/`.

Run lint and the relevant tests before reporting a task as done. If you cannot run them, say so.

## Coding conventions

- Follow the Swift API Design Guidelines. Prefer value types; use `final class` only when reference semantics are needed.
- No force unwraps (`!`) or `try!` outside tests.
- All I/O (files, iCloud, git, agent processes, terminal, network) runs off the main actor.
- Spawn processes with argument arrays — never build shell command strings from user data (task titles, paths, branch names).
- AI agents are accessed only through an `AgentProvider` protocol — no provider-specific code outside its adapter.
- Use `Logger` (OSLog) with a subsystem/category; never log tokens, task contents or knowledge pages.
- Public types and non-obvious logic get concise doc comments. No comments that restate the code.

## Product rules (must not be violated)

1. **Plain files are the single source of truth.** Tasks, lists, contexts, knowledge and automations are Markdown the user and their agents can read and edit with any tool. No hidden database that the files depend on.
2. **One writer per file in the iCloud container.** The user and the iOS app write tasks and lists; a Mac writes the status of its runs only into its own files. Commands from iOS are new files, never edits of existing ones.
3. **Only Macs run agents.** The iOS app captures, shows and (later) answers; it never starts an agent itself.
4. **A host runs only what is assigned to it.** A Mac picks up a task only if it is explicitly marked to run, assigned to that host, and in a list the user enabled for running.
5. **Code never goes into iCloud.** Worktrees and build output stay local on the host.
6. **Don't touch the user's working copy unasked.** Sessions work in Arbra-managed worktrees.
7. **Agents propose, the user decides.** What an agent writes into knowledge is a proposal until the user accepts it.
8. **Secrets only in the Keychain.** No tokens in `UserDefaults`, files or logs.
9. **AI content is always visually marked** with the AI accent; what the user writes carries the user accent.
10. **Nothing runs unseen.** Long-running work, every running session and automation is visible (also with the window closed, in the menu bar) and cancellable.

## Testing guidelines

- Unit-test parsers and transforms of the Markdown formats thoroughly, using fixture data in `Tests/Fixtures`.
- Abstract `Process`, PTY, file system and iCloud behind protocols so services can be tested with fakes. Tests must not call real AI agents.
- Add a regression test with every bug fix.

## CI

- PR validation runs on GitHub Actions (`.github/workflows/`) once there is code. Keep it lean: no new workflows, triggers, matrix builds or artifact uploads without a clear reason.
- Releases are built locally, not on CI.

## Git workflow

- Small, focused commits with imperative messages (`Add task list parser`).
- Do not commit or push unless asked.
- Do not commit secrets, `.DS_Store`, `xcuserdata` or build products.
