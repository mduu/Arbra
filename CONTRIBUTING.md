# Contributing to Arbra

Arbra is a personal tool, built in the open. This document explains how contributions work.

## Who can contribute

- **Issues are welcome from everyone**: bug reports, ideas and feedback help a lot. Please search existing issues first.
- **Pull requests are limited to collaborators.** If you would like to contribute code, open an issue first and describe what you want to change. Arbra is tailored to one person's way of working, so not every good idea fits.

## Before you start

1. Read the specs to understand the scope and design:
   - [`specs/projectidea.md`](specs/projectidea.md) — vision, scope, non-goals
   - [`specs/architecture.md`](specs/architecture.md) — modules, sessions, MCP, CI and release
   - [`specs/ux_design.md`](specs/ux_design.md) — layout, interactions, colour system, motion
2. Read [`AGENTS.md`](AGENTS.md). It contains the coding conventions and product rules — for humans and AI agents alike.
3. For larger changes, open an issue first so we can agree on the approach.

## Development setup

Requirements:

- macOS (latest major release) and Xcode (latest release)
- `git`, [SwiftLint](https://github.com/realm/SwiftLint) (`brew install swiftlint`)
- Optional: [Claude Code](https://docs.claude.com/en/docs/claude-code) for sessions and automations

There is no code yet. Once there is, run `scripts/format.sh`, `scripts/lint.sh` and `scripts/test.sh` before opening a pull request.

## Workflow

1. Create a branch from `main` (`feature/<short-name>`, `fix/<short-name>`).
2. Make small, focused commits with imperative messages (`Add task list parser`).
3. Keep the specs in sync: if your change contradicts or extends a spec, update it in the same pull request.
4. Open a pull request against `main`: describe **what** changed and **why**, link the issue, add screenshots for UI changes (light and dark), and state any new dependency and why it is needed.
5. PR validation (lint, build, tests) must pass. Pull requests are merged with **squash** or **rebase** — no merge commits.

## AI-assisted contributions

Using AI coding agents is welcome — Arbra is built for that era. You are responsible for every line you submit: review the generated code, make sure it follows `AGENTS.md`, and that tests pass.

## Reporting security issues

Please do **not** open a public issue for security vulnerabilities. Use GitHub's [private vulnerability reporting](https://github.com/mduu/arbra/security/advisories/new) instead.

## License

By contributing, you agree that your contributions are licensed under the [MIT License](LICENSE).
