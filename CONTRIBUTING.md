# Contributing to claude-hotseat

Thanks for your interest in contributing.

## Getting started

1. Fork the repo and clone it locally
2. Create a feature branch: `git checkout -b feature/your-feature`
3. Make your changes
4. Test on PowerShell 7.x
5. Open a PR against `main`

## Development guidelines

### PowerShell only

No Bash, batch (except `launch-setup.bat`), Python, or Node. Every executable file is `.ps1`.

### Safety rules (non-negotiable)

- **Never overwrite `~/.claude-hotseat/.claude.json`** — this contains live auth tokens
- **Never write to `~/.claude/`** — the primary account dir is read-only to this tool
- **Never log `$raw`, `$sourceConfig`, `$targetConfig`** — these contain plaintext API keys
- **Always use `ConvertTo-Json -Depth 20`** — default depth=2 silently corrupts nested MCP config
- **Always set both env vars together**: `$CLAUDE_CONFIG_DIR` and `$CLAUDE_ACCOUNT_TYPE`

### Idempotency

`setup.ps1` must be safe to run twice. Every operation must handle the "already exists" case:
- Directories: `New-Item -Force`
- Profile injection: sentinel comment check
- Auth files: never touch them on re-run

### Output conventions

All terminal output uses the `[claude-hotseat]` prefix and consistent color scheme:
- Cyan: step starting
- Green: step completed
- Yellow: warning
- Red: error
- DarkGray: detail/path info

## Testing

Before submitting a PR:

1. Run `setup.ps1` on a clean machine (or test user account)
2. Run `claude-check` — all 6 tests must pass
3. Run `setup.ps1` a second time — must complete without errors (idempotency)
4. Verify `~/.claude-hotseat/.claude.json` is not overwritten on re-run
5. Verify `~/.claude/` is not modified

## Reporting bugs

Use the [bug report template](.github/ISSUE_TEMPLATE/bug_report.yml).

## Questions

Open a [Discussion](https://github.com/404-hot/claude-hotseat/discussions) rather than an issue.
