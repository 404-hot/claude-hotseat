# claude-hotseat

> Switch to the company's backup Claude Code account when your personal tokens run out — without disrupting your active session.

---

## What is this?

When you hit Claude Code's token limit on your personal account, you normally have to log out and back in — which kills your active terminal session. **claude-hotseat** gives you a second terminal that uses the company's shared backup Claude account instead. Both terminals run at the same time. Your personal session is never interrupted.

The hotseat terminal is a full replacement — same skills, same tools (n8n, Notion, Slack, etc.), same everything. Only the billing account changes.

---

## How it works

```
Your personal account                 Company hotseat account
~/.claude/                            ~/.claude-hotseat/
  .claude.json  ← your tokens           .claude.json  ← company tokens
  skills/       ← your skills  ──────►  skills/       ← copied from primary
  settings.json                         (synced by setup)

Normal terminal                       Hotseat terminal
CLAUDE_CONFIG_DIR not set             CLAUDE_CONFIG_DIR=~/.claude-hotseat
→ uses ~/.claude  ✓                   → uses ~/.claude-hotseat  ✓
```

Claude Code reads `CLAUDE_CONFIG_DIR` to decide which account to use. Each terminal is isolated — switching one never affects the other.

---

## Prerequisites

Before running setup, make sure you have:

- **Claude Code** — [install here](https://claude.ai/code) if you don't have it
- **Windows Terminal** — [install from Microsoft Store](https://apps.microsoft.com/detail/9n0dx20hk701) (recommended but optional)
- **Git** — to clone this repo ([install here](https://git-scm.com/download/win))
- **The company hotseat account credentials** — contact Jon before you start

---

## Step 0: Allow PowerShell scripts (do this once)

Windows blocks `.ps1` scripts by default. Open PowerShell and run:

```powershell
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```

Type `Y` when prompted. You only need to do this once.

> **Alternative:** If you'd rather not change this setting, just double-click `launch-setup.bat` instead of running `setup.ps1` directly. It handles the execution policy automatically.

---

## Installation

```powershell
# 1. Clone the repo
git clone https://github.com/404-hot/claude-hotseat
cd claude-hotseat

# 2. Run setup
.\setup.ps1
```

**Or double-click `launch-setup.bat`** — no PowerShell knowledge needed.

Setup will:
- Create `~/.claude-hotseat/` on your machine
- Copy your skills into the hotseat directory
- Add `hotseat`, `claude-who`, and other commands to your PowerShell profile
- Print a Windows Terminal profile snippet (if WT is installed)
- Run a quick isolation smoke test

**Setup is safe to re-run** — it won't overwrite your auth tokens or create duplicates.

---

## First use

After setup, you need to authenticate to the company hotseat account once:

```powershell
# 1. Reload your profile (or just open a new PowerShell window)
. $PROFILE

# 2. Switch to hotseat
hotseat

# 3. Start Claude — you'll be prompted to log in
claude
```

When the login prompt appears:
1. Your **browser will open** — this is normal
2. Log in with the **company hotseat account** (credentials from Jon)
3. **Wait for the browser to redirect back** before closing it — closing early breaks the auth flow
4. The terminal will continue automatically after login

> **First time only.** After this, the hotseat terminal opens directly into Claude without a login prompt.

After logging in, sync your MCP tools:

```powershell
Sync-ClaudeMcp
```

That's it. The hotseat is ready.

---

## Daily use

### When to switch

When Claude Code says your tokens are exhausted:

```
Error: You've reached your usage limit...
```

Don't log out. Open a new terminal and switch to hotseat:

**Option A — New PowerShell window:**
```powershell
hotseat
claude
```

**Option B — Windows Terminal profile (recommended):**
Click the `+` dropdown in Windows Terminal → **Claude — Hotseat**

The hotseat terminal opens pre-configured. No commands needed.

### Telling accounts apart

| What you see | Which account |
|---|---|
| Normal terminal, no special prompt | Your personal account |
| `[claude-hotseat] COMPANY HOTSEAT ACCOUNT` on open | Hotseat account |
| Magenta/orange color scheme in WT | Hotseat account |
| `claude-who` shows hotseat | Hotseat account |

Run `claude-who` at any time to check:

```powershell
claude-who
# [claude-hotseat] Active: COMPANY HOTSEAT ACCOUNT
# [claude-hotseat] Path: C:\Users\You\.claude-hotseat
```

### When your personal tokens reset

Just close the hotseat terminal (or open a new regular terminal). Your personal account is unchanged — it was never touched.

---

## Windows Terminal profile (recommended)

The WT profile is the smoothest way to use hotseat — one click opens a pre-configured terminal.

During setup, the snippet is printed and copied to your clipboard. If you missed it:

```powershell
Get-ClaudeWTProfile
```

Then:
1. Open Windows Terminal
2. Click the `˅` dropdown next to the `+` tab → **Settings**
3. Click **Open JSON file** (bottom-left corner)
4. Find the `"profiles"` → `"list"` array
5. Add a comma after the last profile entry, then paste the snippet
6. Save and close

The **Claude — Hotseat** profile will appear in the `+` dropdown. It uses a distinct color scheme (orange/tango) so you can't accidentally mistake it for your personal terminal.

---

## Keeping in sync

The hotseat directory is a snapshot of your primary config at setup time. If you update your skills or MCP tools, re-sync:

```powershell
# Re-sync MCP tools (n8n, Notion, Slack, etc.)
Sync-ClaudeMcp

# Re-sync skills
Sync-ClaudeSkills
```

> **When to re-sync:** After adding a new MCP tool, after rotating API keys in your primary config, or after adding new skills.

> **Note on Sync-ClaudeMcp:** This replaces the entire MCP config in your hotseat directory with your primary config. Any manual edits to `~/.claude-hotseat/.claude.json` will be overwritten. See [docs/mcp-keys-guide.md](docs/mcp-keys-guide.md) if you need custom keys in the hotseat.

---

## Commands reference

| Command | What it does |
|---|---|
| `hotseat` | Switch current terminal to company hotseat account |
| `claude-who` | Show which account is active in this terminal |
| `claude-check` | Run isolation smoke test — verify hotseat is working |
| `Sync-ClaudeMcp` | Re-sync MCP tools from your primary config |
| `Sync-ClaudeSkills` | Re-sync skills from your primary config |
| `Get-ClaudeWTProfile` | Print Windows Terminal profile snippet |

---

## Troubleshooting

**Something broken? Start here:**

```
"cannot be loaded because running scripts is disabled"
  → See Step 0: run Set-ExecutionPolicy, or use launch-setup.bat

"hotseat: command not found" after setup
  → Run: . $PROFILE   (reload your profile)
  → Or open a new PowerShell window

Login prompt keeps appearing every time
  → See: docs/re-auth-notice.md

"MCP tools not available" in hotseat terminal
  → Run: Sync-ClaudeMcp   (only works after first login)

Wrong account active / working on wrong tokens
  → Run: claude-who   to check
  → Run: claude-check  to verify isolation

Skills not available in hotseat
  → Run: Sync-ClaudeSkills

Windows Terminal profile not in dropdown after pasting
  → Close ALL WT windows and reopen — WT reloads settings on restart
  → Check the JSON file for a missing comma before your pasted snippet

Setup ran but nothing changed
  → Run: . $PROFILE   to reload functions
  → Check that setup.ps1 completed without errors

"Access Denied" creating the hotseat directory
  → You're running in a restricted context
  → Open a normal user PowerShell (not admin, not system) and re-run setup.ps1
```

Still stuck? Message Jon on Slack with a screenshot of the error.

---

## Updating

When a new version is available:

```powershell
cd claude-hotseat
git pull
.\setup.ps1
. $PROFILE
```

Setup is idempotent — re-running it updates the profile functions without creating duplicates.

> **Note:** If your profile already has the `# claude-hotseat: managed block`, setup skips re-injection. To force a profile update, open `$PROFILE` in a text editor, delete the entire `# claude-hotseat: managed block` ... `# end claude-hotseat block` section, then re-run `setup.ps1`.

---

## Uninstall

```powershell
# Remove profile functions and aliases (keeps ~/.claude-hotseat/)
.\Uninstall.ps1

# Full removal including auth tokens
.\Uninstall.ps1 -RemoveHotseatDir
```

Your primary Claude account (`~/.claude`) is never touched by this tool.

---

## Security notes

- `~/.claude-hotseat/` contains auth tokens and API keys. It is excluded from git via `.gitignore`.
- Never commit `~/.claude-hotseat/.claude.json` or any file from that directory.
- The repo includes `.gitleaks.toml` to catch accidental key commits.
- `Sync-ClaudeMcp` reads your primary `~/.claude.json` — it never logs the contents to the terminal.
- Your personal `~/.claude/` is read-only to this tool. Setup never writes to it.

---

## License

MIT
