# Changelog

## 0.6.0

- Kept micro-crab descendants visible on every attached screen edge.
- Moved side dialogs closer while reserving space for the agent family.
- Added a minimize control beside the close button.
- Minimized dialogs now reveal on pet hover and stay open while the dialog itself is hovered.
- Added a clear pin control to restore always-visible dialogs.
- Persisted the minimized/pinned preference with the pet position.

## 0.5.0

- Enforced one main desktop pet per Windows user across all VS Code windows.
- Added active-agent detection and up to five animated micro-crab descendants.
- Kept only the newest agent event in the single notification dialog.
- Added configurable dialog font scaling with a larger readable default.
- Moved dialogs into an independent transparent window so wall-attached pets remain attached.
- Dialogs now open toward the monitor center with an external upper-left close button.

## 0.4.0

- Added a clickable pixel close button to every dialog.
- Dialog body clicks now focus an external Claude terminal by default.
- Added configurable external-terminal, VS Code terminal, and dismiss-only click actions.
- Added hover reveal for a hiding pet, including a wake-and-wave animation and leave delay.

## 0.3.0

- Added edge attachment with feet oriented toward floors, walls, and ceilings.
- Added optional autonomous walking in changing directions along screen edges.
- Added optional idle peeking from behind the screen edge.
- Reserved the upper-right corner so the pet never covers common window controls.
- Separated dialog rendering from the pet rotation and added a smooth unfold animation.

## 0.2.0

- Added independently configurable pet size and animation speed.
- Added terminal-style dialogs for Claude questions and task completion reports.
- Completion report previews are limited to 40 characters.
- Clicking a dialog restores the matching VS Code project and opens the Claude terminal.
- Added quick access to size and speed settings from the pet context menu.

## 0.1.0

- Initial Windows desktop pet.
- Procedural block-based crab with idle, working, thinking, sleeping, celebration, and error animations.
- Automatic Claude Code JSONL activity detection.
- Drag position persistence, color and scale settings, and manual status commands.
