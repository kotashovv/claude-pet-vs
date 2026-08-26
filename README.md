# Claude Pet

![Claude Pet — a pixel companion for Claude Code](media/hero.png)

Claude Pet is a tiny pixel crab that lives above your Windows desktop and reacts to Claude Code activity—even when VS Code is minimized. The crab is drawn at runtime from square vector blocks; there are no sprite sheets or video files.

> Claude Pet is an independent community project. It is not affiliated with, endorsed by, or sponsored by Anthropic. “Claude” and “Claude Code” are referenced only to describe compatibility.

![Working, thinking, sleeping, and agent states](media/features.png)

## What the crab does

- **Idle:** sits, sways, and blinks.
- **Thinking:** watches a floating pixel question mark.
- **Working:** taps rapidly with alternating claws.
- **Success:** jumps and celebrates when a tool result arrives.
- **Error:** turns red and shows an alert mark.
- **Sleeping:** breathes slowly and produces pixel `Z`s after a configurable idle period.

When Claude asks a question, the pet shows a square terminal-style question dialog. When a task finishes, it celebrates and shows `Задача завершена` plus the first 40 characters of the report.

Dialogs have close, minimize, and pin controls. By default, clicking the dialog body focuses the most recently used external Claude terminal instead of VS Code. This can be changed to the VS Code terminal or dismiss-only behavior in settings.

Claude Pet watches the modification time and latest event in Claude Code JSONL sessions under `~/.claude/projects`. This means it also reacts when Claude runs in a VS Code terminal. It never changes those files or sends their contents to the extension publisher.

![Notification controls and wall-attached behavior](media/notifications.png)

## Install

1. Open VS Code.
2. Run **Extensions: Install from VSIX...** from the Command Palette.
3. Select `claude-pet-0.6.0.vsix`.
4. If prompted, reload the VS Code window.

The pet appears near the lower-right corner. Drag it anywhere with the left mouse button. Right-click it to toggle always-on-top or hide it.

## Commands

Open the Command Palette and type `Claude Pet`:

- `Show Pet` / `Hide Pet`
- `Automatic Status`
- `Set Working`
- `Set Thinking`
- `Set Sleeping`
- `Celebrate`
- `Configure Pet`
- `Test Completion Notification`

Manual states remain active until `Automatic Status` is selected.

## Settings

- `claudePet.enabled` — start automatically.
- `claudePet.alwaysOnTop` — stay above other windows.
- `claudePet.scale` — size from 0.6× to 3×.
- `claudePet.animationSpeed` — animation speed from 0.25× to 3×.
- `claudePet.wallWalking` — let the crab walk in changing directions along the attached screen edge.
- `claudePet.hideAtEdgeWhenIdle` — make an idle crab slide partly outside the screen and peek in.
- `claudePet.dialogClickAction` — focus an external terminal, focus the VS Code terminal, or only dismiss the dialog.
- `claudePet.dialogFontScale` — dialog font multiplier from 0.8× to 2× (default 1.35×).
- `claudePet.color` — crab color in `#RRGGBB` format.
- `claudePet.idleToSleepSeconds` — delay before sleep.
- `claudePet.activityWindowSeconds` — recent activity window.
- `claudePet.claudeDataPath` — custom Claude session directory.

Drag the pet firmly against an edge to attach it. Its feet rotate toward that edge, including an upside-down ceiling pose. The upper-right corner is always reserved for window controls. Dialogs stay upright and smoothly unfold even while the pet itself is rotated.

Hover over a hiding pet and it immediately comes out, wakes up, and waves. A short leave delay gives you time to follow it with the pointer before it hides again.

Only one main pet can run per Windows user, even when several VS Code windows are open. Recently active Claude and subagent session files are represented by up to five animated micro-crabs beside the parent (with a `+` marker for more). The newest agent event owns the single dialog.

Dialogs use their own transparent window. A wall-attached crab never detaches: the dialog opens toward the center of the current monitor. Its close button floats just outside the upper-left corner of the panel.

The adjacent `−` control minimizes the current dialog without dismissing it. While minimized, the dialog appears only when the pet is hovered. Hovering the dialog keeps it open so the controls remain reachable; the displayed pin control restores the always-visible mode. This preference is saved with the pet position.

Micro-crabs are always placed behind the parent's back—the inward-facing side when attached—so walls and ceilings cannot clip them. The dialog leaves a safe gap for the family while remaining visually close to the main pet.

## Platform support

Claude Pet uses a lightweight WPF companion window and therefore currently supports Windows 10 and Windows 11. The companion remains visible when VS Code is minimized and closes when VS Code itself exits.

## Privacy and security

Activity detection is local and read-only. Claude Pet contains no telemetry and does not use a remote service. See [Privacy](PRIVACY.md) and [Security](SECURITY.md) for details.

## Development

```powershell
npm test
npm run assets
npm run package
```

The extension is intentionally dependency-free at runtime. The only development dependency is the official VS Code extension packager.

Publication maintainers can use the ready-to-paste [Marketplace copy](docs/MARKETPLACE_COPY.md) and the Russian [publishing checklist](PUBLISHING.md).
