<div align="center">
  <img src="./assets/icon.png" alt="Orchestrator HUD Bar logo" width="96" height="96" />
  <h1>Orchestrator HUD Bar</h1>
  <p>A native macOS menu bar app (<code>MenuBarExtra</code>, SwiftUI) for monitoring <strong>Orca</strong> bots, parallel coding agents, local stack slots, and <strong>Claude Code</strong> sessions directly—with no Electron runtime, third-party menu bar framework, or renderer-private APIs.</p>
  <p>Pairs cleanly with the companion Orca sidebar plugin: <a href="https://github.com/Ki-re/orca-orchestrator-hud">Ki-re/orca-orchestrator-hud</a>.</p>
</div>

<p align="center">
  <img src="./assets/desktop-preview.png" alt="Orchestrator HUD Bar running on a mock macOS desktop with the menu bar badge, expanded popover, and Decision Popup" width="100%" />
</p>

<p align="center"><em>Preview rendered headlessly on a mock macOS desktop with synthetic demo data (<code>--demo</code>).</em></p>

## What it shows

- **Live menu bar badge:** Custom **Command Constellation** template icon with active stalled/input-request count (`2!`), active task count (`1`), or an idle dash (`—`).
- **Dispatcher-only `Needs input` by default:** When using an Orca Dispatcher bot that triages internal lead-to-coordinator questions, only explicit `needs_you` bot items count as **Needs input** or trigger the top banner and `N!` badge. Enable **Include worker questions** in **Settings** (or `includeWorkerQuestions: true` in Orca HUD's `settings.json`) if you want raw `orchestration inbox` worker questions surfaced too.
- **Clear Tasks vs. Agents separation:** Active task counts track bot items separately from live working agent sessions (a single stack slot often runs a lead plus multiple parallel workers), and duplicate agent entries are deduplicated across CLI and Direct Claude Code sources.
- **Direct Claude Code mode (no Orca required):** Switch seamlessly between **Orca**, **Claude**, and **Both** right under the logo, or disable Claude integration completely in **Settings**. Claude mode reads `claude agents --all --json`, live `~/.claude/sessions/*.json` PIDs + 64KB JSONL transcript tails (including `AskUserQuestion` choices and pending tool approvals), `~/.claude/tasks/*/*.json` + recent todos, optional `~/.claude/schedules/*.json`, and optional real-time `~/.claude/hud-state/*.json` hooks. Includes one-click **Copy resume** (`claude --resume <id>`), **Folder**, and copy-choice actions.
- **Expanded popover (`460pt`):** Contextual top banner (**Open**, **Resume**, **Review**, or **Retry**), icon-only 5-tab segmented bar (**Tasks**, **Agents**, **PR watchers**, **Schedules**, **Slots**), and balanced single-row filter chips.
- **Native macOS Decision Popup:** Clicking **Open** on any waiting decision (or clicking an option chip right in the popover) opens a focused floating macOS panel with the ticket badge, links (**Ticket**, **PR**), formatted Markdown context with a highlighted **Recommendation** callout, selectable choice cards with detail hints, a multi-line free-input reply box, and keyboard shortcuts (`Esc` to cancel, `⌘↩` to send). Replies send straight to the owning Orca bot item (with a **Copy & Open in Orca** fallback if delivery fails) or copy to clipboard for standalone Claude Direct sessions.
- **Structured question parity:** Displays Orca bot-item questions and Claude `AskUserQuestion` prompts with short summaries, collapsible **Full context**, and highlighted **Recommended** choices. Supports inline replies for pending Orca orchestration questions using `plugin:orchestrator-hud`.
- **Non-blocking slot loading:** Reads local stack slot commands independently so slow slot commands never block tasks, agents, watchers, or schedules. Supports JSON arrays, `{ "slots": [...] }`, and whitespace-aligned tables, with an interactive numbered chip grid and base-slot reservations.
- **Assigned agents:** Every PR watcher and schedule displays its assigned agent, triggers or cron schedule, and deadline or next run time.
- **In-app Settings:** Toggle **Claude Code integration**, switch **Data source** (`Orca`, `Claude`, `Both`), toggle **Include worker questions**, toggle auto-refresh, choose refresh intervals (`10s`, `20s`, `30s`, `60s`), switch appearance (`Dark`, `System`, `Light`), copy the optional **Claude Code hooks** snippet, view resolved paths, and toggle **Launch at login** (`SMAppService`).

## Install from GitHub Releases

Download `Orchestrator-HUD-macOS-arm64.zip` (and optional `SHA256SUMS.txt`) from the latest `v*` release:

```text
https://github.com/Ki-re/orchestrator-hud-bar/releases
```

Unzip and move `Orchestrator HUD.app` to `/Applications`.

> **Unsigned app note:** The bundle is ad-hoc signed rather than notarized with an Apple Developer ID. On first launch, macOS Gatekeeper may block it until you remove the quarantine attribute:
>
> ```bash
> xattr -dr com.apple.quarantine "/Applications/Orchestrator HUD.app"
> open "/Applications/Orchestrator HUD.app"
> ```

## Requirements

- macOS 13 or later (Apple Silicon)
- Orca running locally, or Claude Code CLI for standalone Claude mode
- For building from source: Swift 6.2 or later (`xcode-select --install`)

## Build from source

```bash
./build.sh
open "dist/Orchestrator HUD.app"
```

Useful flags:

- `./build.sh --open` — build, verify, sign, and launch in one step.
- `./build.sh --zip` — also package `dist/Orchestrator-HUD-macOS-arm64.zip` and `dist/SHA256SUMS.txt`.
- `./build.sh --export-icon /path/to/icon.png` — optionally export a 256×256 PNG copy of the CoreGraphics **Command Constellation** icon.

`build.sh` compiles the release binary, runs all 14 standalone verification checks against the production model (including off-MainActor Swift 6 decoding), generates `AppIcon.icns` purely via CoreGraphics, and ad-hoc signs + verifies the bundle. The app runs with `LSUIElement` so it stays out of the Dock.

## Demo preview mode

Launch with synthetic sample data (no Orca connection required):

```bash
open "dist/Orchestrator HUD.app" --args --demo
```

Render the mock macOS desktop hero preview headlessly at Retina `@2x` (`2880×1800`, defaults to the `agents` tab):

```bash
"dist/Orchestrator HUD.app/Contents/MacOS/OrchestratorHUD" --render-desktop-preview ./assets/desktop-preview.png
```

Render an isolated popover PNG for a single tab:

```bash
"dist/Orchestrator HUD.app/Contents/MacOS/OrchestratorHUD" --render-preview /path/to/preview.png --tab tasks
```

Supported `--tab` values: `tasks`, `agents`, `watchers`, `schedules`, `slots`, `settings`.

## Settings

By default, the app reads the same local settings file as the companion Orca plugin:

```text
~/Library/Application Support/orca/plugins-data/ki-re.orchestrator-hud/settings.json
```

Supported fields are `botFilter`, `pollIntervalSeconds`, `stallThresholdMinutes`, `includeWorkerQuestions`, `slotCommand`, `slotWorkingDir`, `maxSlots`, and `issueUrlTemplate`. Missing file or fields are fine.

Overrides via environment variables:

- `ORCHESTRATOR_HUD_SETTINGS` — path to an alternate settings JSON file.
- `ORCA_CLI_COMMAND` — path to the Orca CLI (defaults to `/Applications/Orca.app/Contents/Resources/bin/orca`).
- `CLAUDE_CLI_COMMAND` — path to the Claude CLI (if using Claude mode).

## Privacy & local execution

Orchestrator HUD Bar runs strictly on your machine using local CLI commands (`orca`, `claude`, and your optional `slotCommand`) and local `~/.claude` files when Claude integration is enabled. It makes **zero external network requests**, includes **zero telemetry or analytics**, and never reads browser sessions, cookies, or credentials. External ticket and PR links (`http://` / `https://` only) open in your default browser only when you click them.

## Development

The verification executable links `Models.swift`, `CLI.swift`, and `ClaudeClient.swift` directly with `Tests/OrchestratorHUDMenuBarTests/main.swift`, so it runs with Command Line Tools alone (no XCTest or Swift Testing macros required). It covers:

1. Bot item parsing and `needs_you` detection, including issue keys, PR URLs, and dispatch IDs.
2. Structured bot-item question parsing (direct payloads and `events` history fallback).
3. Pending orchestration question parsing and item linking.
4. Watcher vs. schedule classification, assigned agents, and agent state distinction.
5. Slot parsing across JSON arrays, `{ "slots": [...] }`, and whitespace tables, plus base reservations and sibling `"1"` inference.
6. Safe `http`/`https` URL validation, stall detection, and summary counts.
7. Synthetic demo fixture sanity checks.
8. Off-MainActor Orca decoding regression checks (`-default-isolation MainActor`).
9. Direct Claude Code JSON, session PID, transcript tail, hook, and task/todo parsers.
10. Off-MainActor Claude parsing and `claudeDemo` synthetic invariants.
11. `includeWorkerQuestions` settings decoding, Dispatcher-only `Needs input` semantics, and agent deduplication preserving parallel workers.
12. Decision Popup Markdown block parser (`recommendation`, headings, bullets, paragraphs, off-MainActor) and reply composer.

## License

MIT
