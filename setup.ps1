#Requires -Version 5.1
<#
.SYNOPSIS
    claude-hotseat setup script.

.DESCRIPTION
    Creates ~/.claude-hotseat/ on this machine, copies your skills and MCP config,
    and installs PowerShell functions + a Windows Terminal profile snippet.

    Run once. Safe to re-run (idempotent).

.PARAMETER SkipProfile
    Do not modify $PROFILE. Use if you manage your PowerShell profile manually.

.PARAMETER SkipWTSnippet
    Do not print the Windows Terminal profile JSON snippet at the end.

.PARAMETER SkipSkillsSync
    Do not copy ~/.claude/skills/ into the hotseat directory.

.EXAMPLE
    .\setup.ps1
    .\setup.ps1 -SkipWTSnippet
    .\setup.ps1 -SkipProfile -SkipSkillsSync
#>
[CmdletBinding()]
param(
    [switch]$SkipProfile,
    [switch]$SkipWTSnippet,
    [switch]$SkipSkillsSync
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# ─── Paths ───────────────────────────────────────────────────────────────────

$script:RepoRoot    = $PSScriptRoot
$script:HotseatDir  = Join-Path $HOME ".claude-hotseat"
$script:PrimaryDir  = Join-Path $HOME ".claude"
$script:LibDir      = Join-Path $script:RepoRoot "lib"

# ─── Helpers ─────────────────────────────────────────────────────────────────

function Write-Step([string]$msg) {
    Write-Host "[claude-hotseat] $msg" -ForegroundColor Cyan
}

function Write-OK([string]$msg) {
    Write-Host "[claude-hotseat] OK  $msg" -ForegroundColor Green
}

function Write-Skip([string]$msg) {
    Write-Host "[claude-hotseat] SKIP $msg" -ForegroundColor DarkGray
}

function Write-Warn([string]$msg) {
    Write-Host "[claude-hotseat] WARN $msg" -ForegroundColor Yellow
}

function Write-Fail([string]$msg) {
    Write-Host "[claude-hotseat] FAIL $msg" -ForegroundColor Red
}

function Write-Detail([string]$msg) {
    Write-Host "               $msg" -ForegroundColor DarkGray
}

# ─── Pre-flight checks ────────────────────────────────────────────────────────

function Invoke-PreFlight {
    Write-Host ""
    Write-Step "Running pre-flight checks..."
    Write-Host ""

    $allGood = $true

    # PS version
    $psVer = $PSVersionTable.PSVersion
    if ($psVer.Major -ge 7) {
        Write-OK "PowerShell $psVer"
    } else {
        Write-Warn "PowerShell $psVer detected. PS 7+ is strongly recommended."
        Write-Detail "ConvertTo-Json depth behavior differs on PS 5.x and may cause MCP config issues."
        Write-Detail "Upgrade: winget install Microsoft.PowerShell"
        Write-Detail "Proceeding — verify MCP config after Sync-ClaudeMcp completes."
        $allGood = $false
    }

    # Claude Code
    if (Get-Command claude -ErrorAction SilentlyContinue) {
        $claudePath = (Get-Command claude).Source
        Write-OK "Claude Code found: $claudePath"
    } else {
        Write-Warn "Claude Code not found on PATH."
        Write-Detail "Install from: https://claude.ai/code"
        Write-Detail "Setup will continue, but you need Claude Code before using the hotseat."
        $allGood = $false
    }

    # Windows Terminal
    if (Get-Command wt.exe -ErrorAction SilentlyContinue) {
        Write-OK "Windows Terminal found"
    } else {
        Write-Warn "Windows Terminal not found — WT profile snippet will be skipped."
        Write-Detail "Install: winget install Microsoft.WindowsTerminal"
        $script:SkipWTSnippet = $true
    }

    # Primary .claude dir
    if (Test-Path $script:PrimaryDir) {
        Write-OK "Primary config dir found: $script:PrimaryDir"
    } else {
        Write-Warn "Primary ~/.claude not found."
        Write-Detail "This is unusual. Ensure Claude Code is installed and you have logged in at least once."
        $allGood = $false
    }

    # $PROFILE directory
    $profileDir = Split-Path $PROFILE -Parent
    if (Test-Path $profileDir) {
        Write-OK "PowerShell profile directory: $profileDir"
    } else {
        Write-Warn "PowerShell profile directory does not exist — will create it."
    }

    Write-Host ""

    if (-not $allGood) {
        Write-Warn "Some checks did not pass. Setup will continue with reduced functionality."
        Write-Warn "Review warnings above and re-run setup after resolving them."
        Write-Host ""
    }
}

# ─── Step 1: Create hotseat directory ────────────────────────────────────────

function New-HotseatDirectory {
    Write-Step "Creating hotseat directory: $script:HotseatDir"

    $libScript = Join-Path $script:LibDir "New-HotseatDir.ps1"
    if (Test-Path $libScript) {
        . $libScript
        $isNew = New-HotseatDir -HotseatPath $script:HotseatDir
        if ($isNew) {
            Write-OK "Created: $script:HotseatDir"
        } else {
            Write-Skip "Already exists: $script:HotseatDir"
        }
    } else {
        # Inline fallback
        $existed = Test-Path $script:HotseatDir
        New-Item -ItemType Directory -Path $script:HotseatDir -Force | Out-Null
        if (-not $existed) {
            Write-OK "Created: $script:HotseatDir"
        } else {
            Write-Skip "Already exists: $script:HotseatDir"
        }
    }
}

# ─── Step 2: Copy skills ──────────────────────────────────────────────────────

function Copy-Skills {
    if ($SkipSkillsSync) {
        Write-Skip "Skills sync skipped (-SkipSkillsSync)"
        return
    }

    $skillsSource = Join-Path $script:PrimaryDir "skills"
    $skillsTarget = Join-Path $script:HotseatDir "skills"

    if (-not (Test-Path $skillsSource)) {
        Write-Skip "No skills directory at $skillsSource — skipping"
        return
    }

    Write-Step "Copying skills to hotseat dir..."

    $libScript = Join-Path $script:LibDir "Sync-ClaudeSkills.ps1"
    if (Test-Path $libScript) {
        . $libScript
        Sync-ClaudeSkillsLib -SourcePath $skillsSource -TargetDir $script:HotseatDir
    } else {
        Copy-Item -Path $skillsSource -Destination $script:HotseatDir -Recurse -Force
        $count = (Get-ChildItem $skillsTarget -Recurse -File -ErrorAction SilentlyContinue).Count
        Write-OK "Skills copied: $count files"
    }
}

# ─── Step 3: Inject PowerShell profile ───────────────────────────────────────

function Add-ProfileFunctions {
    if ($SkipProfile) {
        Write-Skip "Profile injection skipped (-SkipProfile)"
        return
    }

    Write-Step "Injecting functions into PowerShell profile..."

    $libScript = Join-Path $script:LibDir "Write-ProfileEntry.ps1"
    if (Test-Path $libScript) {
        . $libScript
        $wrote = Write-ProfileEntry
        if ($wrote) {
            Write-OK "Profile updated: $PROFILE"
        } else {
            Write-Skip "Profile already has claude-hotseat block: $PROFILE"
        }
    } else {
        Write-Warn "Write-ProfileEntry.ps1 not found in lib/. Profile not updated."
        Write-Detail "Ensure the repo is intact and re-run setup."
    }
}

# ─── Step 4: Run isolation smoke test ────────────────────────────────────────

function Invoke-IsolationTest {
    Write-Step "Running isolation smoke test..."

    # Set env vars for the test
    $env:CLAUDE_CONFIG_DIR   = $script:HotseatDir
    $env:CLAUDE_ACCOUNT_TYPE = "hotseat"

    $libScript = Join-Path $script:LibDir "Test-ClaudeIsolation.ps1"
    if (Test-Path $libScript) {
        $result = & $libScript
        if ($result -eq $false) {
            Write-Warn "Isolation test had failures. Review output above."
            Write-Detail "This may indicate a Claude Code version compatibility issue."
            Write-Detail "The hotseat will still work, but re-verify after first use."
        }
    } else {
        Write-Skip "Test-ClaudeIsolation.ps1 not found — skipping smoke test"
    }

    # Clear env vars after test (they get set by the profile functions at runtime)
    Remove-Item Env:\CLAUDE_CONFIG_DIR   -ErrorAction SilentlyContinue
    Remove-Item Env:\CLAUDE_ACCOUNT_TYPE -ErrorAction SilentlyContinue
}

# ─── Step 5: Print WT profile snippet ─────────────────────────────────────────

function Show-WTProfileSnippet {
    if ($SkipWTSnippet) { return }

    $libScript = Join-Path $script:LibDir "Get-WTProfileSnippet.ps1"
    if (Test-Path $libScript) {
        . $libScript
        Get-WTProfileSnippet -HotseatDir $script:HotseatDir
    } else {
        # Inline fallback
        $escapedPath = $script:HotseatDir -replace '\\', '\\\\'
        $guid = [System.Guid]::NewGuid().ToString("B").ToUpper()
        $snippet = @"
{
    "guid": "$guid",
    "name": "Claude \u2014 Hotseat",
    "commandline": "pwsh.exe -NoExit -Command \"\`$env:CLAUDE_CONFIG_DIR = '$escapedPath'; \`$env:CLAUDE_ACCOUNT_TYPE = 'hotseat'; Write-Host '[claude-hotseat] COMPANY HOTSEAT ACCOUNT' -ForegroundColor Magenta\"",
    "startingDirectory": "%USERPROFILE%",
    "colorScheme": "Tango Dark",
    "tabTitle": "Claude (Hotseat)",
    "suppressApplicationTitle": true,
    "hidden": false
}
"@
        Write-Host ""
        Write-Host "  Windows Terminal Profile" -ForegroundColor Cyan
        Write-Host "  ========================" -ForegroundColor Cyan
        Write-Host $snippet
        try { $snippet | Set-Clipboard } catch {}
        Write-Host "  (copied to clipboard)" -ForegroundColor DarkGray
    }
}

# ─── Main ─────────────────────────────────────────────────────────────────────

Write-Host ""
Write-Host "  ╔══════════════════════════════════╗" -ForegroundColor Magenta
Write-Host "  ║     claude-hotseat  setup        ║" -ForegroundColor Magenta
Write-Host "  ║  Company backup account utility  ║" -ForegroundColor Magenta
Write-Host "  ╚══════════════════════════════════╝" -ForegroundColor Magenta
Write-Host ""

Invoke-PreFlight
New-HotseatDirectory
Copy-Skills
Add-ProfileFunctions
Invoke-IsolationTest

Write-Host ""
Write-Host "  ─────────────────────────────────────────────────" -ForegroundColor DarkGray
Write-Host "  [claude-hotseat]  SETUP COMPLETE" -ForegroundColor Green
Write-Host "  ─────────────────────────────────────────────────" -ForegroundColor DarkGray
Write-Host ""
Write-Host "  Next steps:" -ForegroundColor Cyan
Write-Host ""
Write-Host "  1. Restart PowerShell (or run: . `$PROFILE)" -ForegroundColor White
Write-Host "     (loads the new hotseat functions)" -ForegroundColor DarkGray
Write-Host ""
Write-Host "  2. When your personal Claude tokens run out:" -ForegroundColor White
Write-Host "     Type: hotseat" -ForegroundColor Cyan
Write-Host "     (or open the 'Claude — Hotseat' Windows Terminal profile)" -ForegroundColor DarkGray
Write-Host ""
Write-Host "  3. First time only: log in with the COMPANY hotseat account" -ForegroundColor White
Write-Host "     (your browser will open — wait for it to redirect back)" -ForegroundColor DarkGray
Write-Host ""
Write-Host "  4. After logging in, run: Sync-ClaudeMcp" -ForegroundColor White
Write-Host "     (copies your MCP tools config to the hotseat terminal)" -ForegroundColor DarkGray
Write-Host ""

Show-WTProfileSnippet

Write-Host ""
Write-Host "  Useful commands after setup:" -ForegroundColor DarkGray
Write-Host "    hotseat          — switch this terminal to the company account" -ForegroundColor DarkGray
Write-Host "    claude-who       — show which account is active" -ForegroundColor DarkGray
Write-Host "    claude-check     — verify isolation is working" -ForegroundColor DarkGray
Write-Host "    Sync-ClaudeMcp   — re-sync MCP tools from your primary config" -ForegroundColor DarkGray
Write-Host "    Sync-ClaudeSkills — re-sync skills from your primary config" -ForegroundColor DarkGray
Write-Host ""
