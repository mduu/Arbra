# Mina — UX design

Layout, interaction principles, colour system, themes and app icon. Mina belongs to the same family as [Sylvra](https://github.com/mduu/sylvra): same craft, same colour system, its own base colours.

- Theme tokens (all values, light and dark): [`design/themes.json`](design/themes.json)
- Interactive preview of all themes: [`design/themes.html`](design/themes.html) (open it in a browser)
- App icon reference: [`design/app-icon-reference.png`](design/app-icon-reference.png)

## 1. Principles

- **One window, no modes.** Everything is reachable from one sidebar. A new area is a sidebar entry, never a mode of its own.
- **Understandable without a manual.** Someone who has never seen Mina finds the session that waits for them and captures a task within 30 seconds.
- **Explorable.** One learns Mina by looking around and trying, and understands its concepts without explanations:
  - **Few concepts, reused.** Task, list, group, context, knowledge, automation. Everything else is a task with something attached (a session, a meeting, a recurrence) and behaves like a task.
  - **Visible, not hidden.** Every action is a visible control or menu item first; gestures, shortcuts and context menus only repeat it. Every icon has a tooltip. What a thing inherits shows where it comes from (*from list Team*, *from context Me*).
  - **Empty states teach.** An empty view says in one sentence what belongs there and offers the one action to start (*No automations yet — an automation runs a task when its trigger fires. New automation…*).
  - **Grows with use.** A task starts as a title; dates, reminders, recurrence, contexts and the like are added from one *Add* menu and appear only once set.
  - **Safe to try.** Everything can be undone (⌘Z) or is confirmed first; nothing runs, sends or deletes as a side effect of looking around. Starting an agent is always an explicit action that says what it will do.
  - **Plain words.** Everyday terms, the same word for the same thing everywhere (in the UI, the files, the CLI and the specs).
- **One place per thing.** No second entry point to the same content; the command palette leads everywhere.
- **Fast.** The UI reads from an in-memory index; files are followed in the background; nothing blocks the main thread.
- **Calm and beautiful.** Restrained colour, generous spacing, short animations that help understanding. Work with Mina should be a pleasure.
- **Keyboard first.** Every frequent action has a shortcut.

## 2. Layout

One `NavigationSplitView` with sidebar, list and detail, like Reminders or Mail.

| Area | Content |
|---|---|
| Sidebar footer | The **Claude usage rings** (as in Sylvra): outside in the 5-hour window (only on plans that have one), the weekly limit across all models, and model-specific weekly limits when Claude Code reports them; the AI gradient above 20 % left, orange at 20 %, red under 10 %. A click opens a popover with one row per limit (reset time, % left, bar), a warning for the tightest one and a refresh button. |
| Sidebar | **Needs you** (sessions waiting for an answer, with count), **Today**, **Scheduled** (tasks with a start or due date), **Inbox**; then the **lists**, optionally in **groups** (collapsible, like in Reminders); then **Knowledge**, **Automations**, **Hosts** |
| List | The tasks of the selected entry: checkbox, title, status chip (running, needs you, automation), host |
| Detail | The selected task: title, chips (list, host, start, due, reminders, estimate), steps, AI summary, the session's terminal, reply field, actions |

- At most one optional inspector on the right. One toolbar per window. No nested panels, no tool strips, no tab groups.
- The session terminal lives in the task's detail and can be detached into its own window.
- **Quick capture:** a global shortcut and a menu bar item, like Reminders' quick entry.
- **Command palette** (⌘K): finds tasks, lists, sessions, contexts and knowledge.
- **Menu bar item:** quick capture, the current and next meeting (a click opens its note), *Needs you*, and every running session and automation run with *Stop* and *Stop all*; it stays when the window is closed (see [`session_host.md`](session_host.md) §2.1).
- **Command log** (a window from the *Window* menu): every process Mina started and every MCP call, newest first, filterable, failures in red; tokens never shown, file contents only as their size. For transparency and debugging, as in Sylvra.

### 2.1 Today and Scheduled

- **Today** is a briefing in **columns** on the Mac (stacked on the iPhone and in narrow windows):
  1. *Meetings*: the day as a timeline; each meeting shows whether it has a note, and a click opens or creates it.
  2. *Tasks*: *Overdue*, *Due today*, *Started today*.
  3. *Briefing*: the AI briefing, with the AI accent (only if an automation writes one).
  The header shows the sum of the estimates next to the free time between meetings (for example *5 h planned · 3½ h free*), in the warning colour when it does not fit, and the filter *Work · Private · All* (groups), which applies to all columns.
- **Scheduled** has sections *This week*, *Next week*, *Later*; within a week, one row per day with its meetings (compact, secondary text) above its tasks. Each week shows planned versus free time.
- Meetings are read-only, in the secondary text colour with their calendar's colour as a small dot; they never look like tasks.
- A task's start and due show as chips: start in the secondary colour, due in the warning colour when it is today, in the error colour when it is overdue.
- **Meeting note window**: a small floating window with the note of one meeting (title, time, Markdown with checklists), above other windows and over full-screen apps such as a video call; it remembers its position and size. Opened from the menu bar (current and next meeting), a global shortcut (*note of the current or next meeting*), *Today*, or by itself when a meeting starts (setting). Typing into it saves right away. A checklist item becomes a task with ⌘⏎ … or a context-menu entry.
- **Notes for a meeting** are captured as fast as a task: quick capture accepts *note for…* and offers the next meetings; the text is appended to that meeting's note.
- Setting dates by keyboard and natural language in quick capture and the detail (*tomorrow*, *fri 14:00*, *in 2 weeks*); a date picker as fallback.

### 2.2 Terminal

Made for Claude Code, as in Sylvra: 10,000 lines of scrollback; ⇧⏎ is a new line (kitty keyboard protocol); both ⌥ keys type the layout's characters (`~ @ [ ] { } |` on Swiss and German keyboards) while ⌥ with arrows, Backspace and Enter acts as Meta, with *Use left Option key as Meta* in the settings; ⌘F searches the terminal; plain URLs are clickable; pasting or dropping an image types its file path. A session that ended when Mina quit shows *This session ended when Mina quit* with *Resume* and *Close*. *Continue in…* hands the session to the external terminal (Terminal, iTerm2, Ghostty, Warp or any app by bundle identifier).

### 2.3 Keyboard

- Every frequent action has a shortcut and a menu item; ⌘K reaches everything else.
- No single-letter menu shortcuts in places where one types (task notes, reply field, terminal): they would fire while typing. Single keys work only while a list has the focus.

## 3. Colour system

The structure is Sylvra's: tinted surfaces, one bright primary colour, a single precious accent, neutrals from the system where possible. Only the base colour changes per theme. All colours come from `DesignSystem`; feature code never uses hard-coded colours.

### 3.1 Themes

Theme and appearance (Auto, Light, Dark) are two independent settings. The iOS app takes the theme over through the iCloud container.

| Theme | Character | Primary (light / dark) | Sidebar (light / dark) | Accent (light / dark) | User accent (light / dark) |
|---|---|---|---|---|---|
| Moss | Forest green with amber | `#0B6B3C` / `#8FD3A8` | `#12482F` / `#0B1510` | `#C98A1E` / `#F2C46D` | `#0B6B3C` → `#3FB57A` / `#8FD3A8` → `#3FB57A` |
| Bark | Red-brown with leaf green | `#8E4222` / `#E8A27C` | `#5A2614` / `#150E0C` | `#44781C` / `#A8D672` | `#8E4222` → `#E8A27C` / `#E8A27C` → `#F2C46D` |
| Wine | Warm red with vine-leaf green | `#9E2A2B` / `#EE8A82` | `#5C1517` / `#160A0B` | `#44781C` / `#A8D672` | `#9E2A2B` → `#EE8A82` / `#EE8A82` → `#F29AB8` |
| Royal Blue | Strong blue with gold | `#1740C8` / `#8FB0FF` | `#14307F` / `#090F20` | `#E0A21F` / `#F2C46D` | `#1740C8` → `#5C88FF` / `#8FB0FF` → `#5C88FF` |
| Turquoise | Blue-green with coral | `#00615D` / `#5FD6D0` | `#04504C` / `#061415` | `#F0754A` / `#F59E7A` | `#00615D` → `#1FC8BC` / `#5FD6D0` → `#1FC8BC` |
| Graphite | Black, white and grey with signal yellow | `#0F1216` / `#EDEDED` | `#1C2026` / `#0A0A0A` | `#F5C400` / `#FFD60A` | `#0F1216` → `#8A929C` / `#EDEDED` → `#8A929C` |

**Moss** is the default theme: it matches the app icon (always Moss) and the name.

### 3.2 Tokens

Every theme defines the same tokens for light and dark (full list with roles in `design/themes.json`):

- **Brand:** `primary`, `secondary`, `tint`, `accent`, `onPrimary`, `onAccent`
- **Surfaces:** `surface` (list), `elevated` (detail, cards), `selected`, `line`, `deep` (terminal), `term`
- **Text:** `text`, `text2`
- **Sidebar:** `sidebar`, `sbText`, `sbText2`, `sbSel`, `sbSelText`, `sbLine`, `sbDot1`, `sbDot2`, `sbBadge`, `sbBadgeText`
- **User accent:** `uaA`, `uaB`

A theme that does not set a sidebar or user accent token falls back to the matching general token (`text`, `selected`, `primary`, …).

### 3.3 Light appearance

- **Dark sidebar.** In light appearance the sidebar is a deep, saturated version of the base colour with light text, not a pastel background with dark text. The selected row is a lighter shade of the same colour with white text.
- **Sidebar badges** (such as the count of *Needs you*) are a very light tint of the primary colour with dark text. Exception: Graphite keeps its signal yellow, its only colour. Bark and Wine use the light badge in dark appearance too; a green badge on dark red looked restless.
- **Strong, not pastel.** Surfaces carry a clear tint; separators and secondary text are dark enough to read.

### 3.4 Contrast

Every text colour reaches at least **4.5:1** on its background, checked by calculation for all themes in both appearances — including primary text on the selection, white text on primary buttons and text on badges. Colours that must be told apart also differ in lightness, not in hue alone.

### 3.5 AI and user accents

As in Sylvra, it is visible at a glance who said what.

- **AI accent** — everything an agent produced (summaries, results of sessions and automations, proposed knowledge) gets a thin border (1 pt, 75 % opacity, corner radius 12) in the gradient violet `#B399F2` → indigo `#6E78F0` → teal `#59C7C7`, top left to bottom right, and a faint background in the same gradient (16 % to 6 %). The same in every theme and reserved exclusively for AI content.
- **User accent** — what the user writes (reply fields, questions to an agent, notes in progress) gets a thin border (75 % opacity) in a two-colour gradient from the theme's own colours (`uaA` → `uaB`): in light appearance from primary to secondary, in dark appearance from the light primary to a related tone. Sylvra's green → turquoise is not used: it clashes with Moss and Turquoise.
- In Royal Blue and Turquoise the user accent is close in hue to the AI gradient; there the difference is that the AI accent has three colours and a tinted background.

### 3.6 Status colours

Warning and critical are shared by all themes and muted, never neon: warning `#E8891C` / `#F5A23D`, critical `#D93A3A` / `#F06262` (light / dark), as in Sylvra.

## 4. App icon

![App icon reference from the earlier name Arbra](design/app-icon-reference.png)

> **To be redesigned for Mina.** The reference below was made for the project's earlier name *Arbra* (Latin *arbor*, tree), hence the tree. The colours, the material (frosted glass and gold, as Sylvra) and the steps to the real icon stay; the motif is open.

- **One icon in Moss**, independent of the active theme. No theme variants, no recoloured Dock icon, no alternate icons on iOS. The system's light, dark, tinted and clear variants come from Icon Composer.
- **Motif:** a deciduous tree, a linden or young oak: one calm canopy of frosted glass, the trunk and branches in polished gold that continue inside the canopy like the veins of a leaf. It was meant as the sibling of Sylvra's violet leaf with its golden vein.
- **Colours:** canopy around `#99CBA6`, background `#2C4E3D` → `#05120C` (Moss dark), gold `#E2B44F` → `#F7DC86` → `#FFF1BF` (as Sylvra).
- **The image is a reference, not the final icon.** It was generated with image models and recoloured to Moss. For the real icon:
  1. Check it at 32 and 16 px: canopy and golden trunk must stay recognisable.
  2. Redraw it as vector layers, like Sylvra's `leaf.svg` and `vein.svg`: the canopy as one shape, trunk and veins as another. Soften the deep notch on the left of the canopy.
  3. Build it in Icon Composer (`App/AppIcon.icon`): the canopy as a glass layer with translucency, specular highlight and neutral shadow; the gold as its own layer with specular highlight and layer-colour shadow.

## 5. Typography and iconography

- SF Pro for the UI, SF Mono (configurable) for the terminal and code. Clear hierarchy, few sizes.
- SF Symbols with a consistent weight.

## 6. Motion and accessibility

- Follow Apple's Human Interface Guidelines; every deviation is listed with its reason in §7.
- Animations are used where they **help to understand** what happens, never as decoration: short, spring-based, interruptible, and they respect Reduce Motion. Examples:
  - Ticking off a task: the checkmark draws itself, the row settles into *Done*.
  - A session starts to wait for you: its row moves into *Needs you* and the count pops gently.
  - An agent's result arrives: its AI accent fades in.
  - A subtask is added by an agent: it unfolds in place, marked with the AI accent.
- Support Auto, Light and Dark appearance in every theme.
- Cheap wins: labels on icon-only buttons, full keyboard navigation, Dynamic Type for UI chrome, Increase Contrast where the system provides it.
- Both appearances are designed with equal care; dark is not just inverted light.

## 7. Deviations from the Human Interface Guidelines

| Deviation | Why |
|---|---|
| Theme colours beyond the system accent colour | Recognisability and a calm mood of its own. Standard controls keep the system accent where possible. |
| Dark, saturated sidebar in light appearance | The sidebar stands clearly apart from the list; a pastel sidebar looked washed out (§3.3). |
| Multi-hue AI gradient | AI-generated content must be recognisable at a glance and never confused with what the user wrote (§3.5). |
| Sessions keep running when the window is closed; the app stays in the menu bar | Running agent work must not stop because a window was closed. Quitting stops it after a confirmation that lists it. |
