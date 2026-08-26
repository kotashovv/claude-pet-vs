# Marketplace copy

This file contains ready-to-paste copy for the Visual Studio Marketplace listing.

## Name

Claude Pet

## Short description

A tiny pixel crab that lives on your Windows desktop and reacts to Claude Code activity.

## Suggested keywords

`claude`, `claude-code`, `desktop-pet`, `pixel-art`, `productivity`, `terminal`, `agent`, `crab`

## One-line pitch

See when Claude Code is working, thinking, waiting, or finished—without keeping VS Code in the foreground.

## Full description

Claude Pet is a lightweight desktop companion for Claude Code on Windows. The pixel crab stays visible above your other windows—even when VS Code is minimized—and changes its behavior to match the latest Claude activity.

It works its claws while tools are running, thinks when Claude is waiting, sleeps after an idle period, celebrates completed work, and reacts to errors. When several Claude agents are active, their activity appears as animated micro-crabs beside the main pet rather than opening duplicate pets.

Completion reports and questions appear in a compact terminal-style dialog. You can close it, minimize it until the pet is hovered, pin it open, and choose whether clicking it focuses an external Claude terminal, the VS Code terminal, or simply dismisses the message.

The pet can be dragged to any screen edge, rotate its feet toward walls or the ceiling, walk along screen edges, or hide partly outside the screen while idle. The upper-right corner remains reserved so common window controls stay unobstructed.

Claude Pet is rendered at runtime from crisp square blocks. It does not use sprite sheets, video, telemetry, or a remote service.

### Highlights

- Always-on-top Windows desktop companion
- Automatic working, thinking, idle, sleeping, celebration, and error states
- One main pet across multiple VS Code windows
- Micro-crabs for concurrently active Claude agents
- Wall and ceiling attachment with optional edge walking
- Idle edge hiding with instant hover reveal
- Close, minimize, hover-to-reveal, and pin controls for dialogs
- Configurable size, color, animation speed, text size, and timeouts
- External terminal, VS Code terminal, or dismiss-only click action
- Local, read-only Claude Code activity detection

### Requirements

- Windows 10 or Windows 11
- Visual Studio Code 1.85 or newer
- Claude Code session data in the default `~/.claude/projects` directory, or a custom directory selected in settings

### Privacy

Claude Pet checks local Claude Code session files to determine activity and prepare short notification previews. It does not modify these files and does not transmit their contents. See `PRIVACY.md` for details.

## Suggested Marketplace categories

Primary: `Other`

Possible additional category: `Visualization`

## Suggested release title

Claude Pet 0.6.0 — micro-crabs, pinned dialogs, and better wall behavior

## Unofficial-project notice

Claude Pet is an independent community project. It is not affiliated with, endorsed by, or sponsored by Anthropic. “Claude” and “Claude Code” are referenced only to describe compatibility.

## Russian short description

Пиксельный краб-питомец на рабочем столе Windows, который реагирует на активность Claude Code.

## Russian pitch

Сразу видно, когда Claude Code работает, думает, ждёт или завершил задачу — даже если VS Code свёрнут.
