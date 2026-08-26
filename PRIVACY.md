# Privacy

Claude Pet is designed to work locally.

## Data accessed

To determine Claude Code activity, the extension scans file metadata and reads recent portions of local JSONL session files from `~/.claude/projects`, or from the directory selected in the `claudePet.claudeDataPath` setting. Short excerpts may be displayed in local desktop notification dialogs.

## Data use

- Session files are accessed read-only.
- The extension does not alter Claude Code session files.
- The extension does not include telemetry or analytics.
- The extension does not send session contents to the publisher or to a remote service.
- Pet settings and window position are stored locally by VS Code and the desktop companion.

VS Code, Claude Code, and extensions installed alongside Claude Pet may have their own privacy behavior and policies.

## Questions

For privacy questions, open an issue at <https://github.com/kotashovv/claude-pet-vs/issues> without including private Claude session content.
