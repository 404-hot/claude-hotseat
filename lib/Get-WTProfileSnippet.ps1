<#
.SYNOPSIS
    Generates a Windows Terminal profile JSON snippet for the claude-hotseat account.

.DESCRIPTION
    Outputs a ready-to-paste Windows Terminal profile JSON block for the hotseat
    account. Does NOT write any files — the user pastes manually into WT settings.

    Uses templates/wt-profile.template.json if it exists alongside this file's repo
    root. Falls back to an inline generated snippet if the template is not found.

    Substitutions applied:
      {{GUID}}           — Fresh GUID generated at output time (format: {XXXXXXXX-...})
      {{HOME}}           — Literal resolved path to $HOME, double-backslash escaped for JSON

    The commandline string sets BOTH env vars:
      $env:CLAUDE_CONFIG_DIR  — points to ~/.claude-hotseat (literal path, not env var)
      $env:CLAUDE_ACCOUNT_TYPE = "hotseat"

    Copies the snippet to clipboard via Set-Clipboard. Silently skips clipboard
    if unavailable (e.g., SSH session without clipboard forwarding).

    Never writes to Windows Terminal settings.json — that file may contain JSONC
    (comments) which breaks standard JSON parsers, and a bad write can lock the
    user out of their terminal entirely.

.EXAMPLE
    .\Get-WTProfileSnippet.ps1
    # Prints snippet and copies to clipboard. Run from any directory.

.EXAMPLE
    # Also callable as the profile function:
    Get-ClaudeWTProfile
#>

Set-StrictMode -Version Latest

# ── Resolve paths ─────────────────────────────────────────────────────────────
$hotseatDir = Join-Path $HOME ".claude-hotseat"

# $HOME resolved to literal path at generation time — do NOT use env var in the snippet
# because WT expands env vars differently and we need a guaranteed value.
$literalHomePath = $HOME

# JSON requires backslashes doubled: C:\Users\User → C:\\Users\\User
$escapedHotseatPath = $hotseatDir -replace '\\', '\\'

# ── Generate fresh GUID ───────────────────────────────────────────────────────
$guid = [System.Guid]::NewGuid().ToString("B").ToUpper()

# ── Try template file first ───────────────────────────────────────────────────
# Template lives at <repo-root>/templates/wt-profile.template.json
# This script lives at <repo-root>/lib/Get-WTProfileSnippet.ps1
# So repo root is one level up from $PSScriptRoot.
$repoRoot = Split-Path $PSScriptRoot -Parent
$templatePath = Join-Path $repoRoot "templates\wt-profile.template.json"

$snippet = $null

if (Test-Path -LiteralPath $templatePath) {
    Write-Host "[claude-hotseat] Using template: $templatePath" -ForegroundColor DarkGray

    try {
        $templateContent = Get-Content -LiteralPath $templatePath -Raw -Encoding UTF8 -ErrorAction Stop

        # Substitute placeholders
        $snippet = $templateContent `
            -replace '\{\{GUID\}\}',            $guid `
            -replace '\{\{MEMBER_DIR_PATH\}\}', $escapedHotseatPath `
            -replace '\{\{MEMBER_DISPLAY\}\}',  "Hotseat" `
            -replace '\{\{MEMBER\}\}',          "hotseat" `
            -replace '\{\{COLOR_SCHEME\}\}',    "Tango Dark"

        # The template commandline may not include CLAUDE_ACCOUNT_TYPE.
        # If missing, we fall through to the inline generator for correctness.
        if ($snippet -notmatch 'CLAUDE_ACCOUNT_TYPE') {
            Write-Host "[claude-hotseat] Template missing CLAUDE_ACCOUNT_TYPE — using inline generator." -ForegroundColor DarkGray
            $snippet = $null
        }
    }
    catch {
        Write-Warning "[claude-hotseat] Could not read template file: $($_.Exception.Message)"
        Write-Host "  Falling back to inline snippet generation." -ForegroundColor DarkGray
        $snippet = $null
    }
}

# ── Inline generator (used when template is absent or incomplete) ─────────────
if (-not $snippet) {
    # The commandline value as a raw PowerShell string (what WT will execute):
    #   pwsh.exe -NoExit -Command "$env:CLAUDE_CONFIG_DIR = 'C:\Users\User\.claude-hotseat'; $env:CLAUDE_ACCOUNT_TYPE = 'hotseat'; Write-Host '...' -ForegroundColor Magenta"
    #
    # In JSON:
    #   - The outer string is double-quoted.
    #   - Inner double-quotes are escaped as \".
    #   - Backslashes in the path are doubled (JSON escape): \\ → literal \
    #   - Single-quoted PS strings inside the -Command do not need additional escaping.

    $snippet = @"
{
    "guid": "$guid",
    "name": "Claude \u2014 Hotseat",
    "commandline": "pwsh.exe -NoExit -Command \"`$env:CLAUDE_CONFIG_DIR = '$escapedHotseatPath'; `$env:CLAUDE_ACCOUNT_TYPE = 'hotseat'; Write-Host '[claude-hotseat] COMPANY HOTSEAT ACCOUNT' -ForegroundColor Magenta\"",
    "startingDirectory": "%USERPROFILE%",
    "colorScheme": "Tango Dark",
    "tabTitle": "Claude (Hotseat)",
    "suppressApplicationTitle": true,
    "hidden": false
}
"@
}

# ── Print to terminal ─────────────────────────────────────────────────────────
Write-Host ""
Write-Host "  Windows Terminal Profile Snippet" -ForegroundColor Cyan
Write-Host "  ================================" -ForegroundColor Cyan
Write-Host $snippet
Write-Host ""

# ── Paste instructions ────────────────────────────────────────────────────────
Write-Host "  Steps to add this profile to Windows Terminal:" -ForegroundColor Cyan
Write-Host "  1. Open Windows Terminal" -ForegroundColor DarkGray
Write-Host "  2. Click the dropdown arrow next to the + button > Settings" -ForegroundColor DarkGray
Write-Host "  3. Click 'Open JSON file' (bottom-left corner)" -ForegroundColor DarkGray
Write-Host "  4. Find the `"profiles`" > `"list`" array" -ForegroundColor DarkGray
Write-Host "  5. Paste the snippet above as a new entry" -ForegroundColor DarkGray
Write-Host "     (add a comma after the preceding entry before pasting)" -ForegroundColor DarkGray
Write-Host "  6. Save and close — the profile appears in the + dropdown immediately" -ForegroundColor DarkGray
Write-Host ""

# ── Copy to clipboard (silent fail if unavailable) ────────────────────────────
try {
    $snippet | Set-Clipboard
    Write-Host "  Snippet copied to clipboard." -ForegroundColor Green
}
catch {
    # Clipboard unavailable (SSH without forwarding, restricted context, etc.) — not fatal
    Write-Host "  Clipboard unavailable — copy the snippet above manually." -ForegroundColor DarkGray
}

Write-Host ""
