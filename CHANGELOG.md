# Changelog

All notable changes to claude-hotseat will be documented here.

Format follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

---

## [1.0.0] — 2026-03-04

### Added
- `setup.ps1` — idempotent setup script with pre-flight checks
- `launch-setup.bat` — double-click launcher (bypasses execution policy for non-technical users)
- `Uninstall.ps1` — clean removal with optional `~/.claude-hotseat/` deletion
- `lib/New-HotseatDir.ps1` — creates `~/.claude-hotseat/` safely
- `lib/Write-ProfileEntry.ps1` — injects PowerShell functions into `$PROFILE`
- `lib/Invoke-McpBootstrap.ps1` — syncs MCP tools config (primary → hotseat)
- `lib/Sync-ClaudeSkills.ps1` — syncs skills directory (primary → hotseat)
- `lib/Test-ClaudeIsolation.ps1` — 6-point isolation smoke test
- `lib/Get-WTProfileSnippet.ps1` — generates Windows Terminal profile JSON
- `hotseat` alias — one command to switch to company account
- `claude-who` alias — shows which account is active
- `claude-check` alias — runs isolation smoke test
- `Sync-ClaudeMcp` — re-syncs MCP tools on demand
- `Sync-ClaudeSkills` — re-syncs skills on demand
- `Get-ClaudeWTProfile` — generates WT profile snippet on demand
- Windows Terminal profile support with distinct color scheme (Tango Dark)
- `.gitleaks.toml` secrets scanner configuration
- Comprehensive README with troubleshooting decision tree
- `docs/re-auth-notice.md` — explains OAuth flow for non-technical users
- `docs/mcp-keys-guide.md` — guide for personal API key configuration
