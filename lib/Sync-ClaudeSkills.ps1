<#
.SYNOPSIS
    Copies ~/.claude/skills/ into the hotseat config directory.

.DESCRIPTION
    The hotseat terminal uses CLAUDE_CONFIG_DIR=~/.claude-hotseat, so Claude Code
    looks for skills in ~/.claude-hotseat/skills/ — NOT in ~/.claude/skills/.
    This function copies skills from the primary dir into the hotseat dir.

    Safe to re-run (idempotent via -Force on Copy-Item). Overwrites existing
    skill files in the target with the latest from the primary dir.
    Run this again whenever skills in ~/.claude/skills/ are updated.

    No symlinks are used — Windows symlinks require admin rights.

.PARAMETER SourcePath
    Path to the skills directory to copy from.
    Default: ~/.claude/skills

.PARAMETER TargetDir
    Parent directory to copy skills into (skills/ will be created inside it).
    Default: ~/.claude-hotseat

.EXAMPLE
    # Default — sync primary skills to hotseat
    .\Sync-ClaudeSkills.ps1

.EXAMPLE
    # Explicit paths
    .\Sync-ClaudeSkills.ps1 -SourcePath "C:\Users\User\.claude\skills" -TargetDir "C:\Users\User\.claude-hotseat"
#>
param(
    [string]$SourcePath = (Join-Path $HOME ".claude\skills"),
    [string]$TargetDir  = (Join-Path $HOME ".claude-hotseat")
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$targetSkillsPath = Join-Path $TargetDir "skills"

Write-Host "[claude-hotseat] Syncing skills from: $SourcePath" -ForegroundColor Cyan
Write-Host "[claude-hotseat] Destination: $targetSkillsPath" -ForegroundColor DarkGray

# ── Guard: source must exist ─────────────────────────────────────────────────
if (-not (Test-Path -LiteralPath $SourcePath)) {
    Write-Warning "[claude-hotseat] No skills directory found at: $SourcePath"
    Write-Host "  Nothing to sync. If you have skills, ensure they are in ~/.claude/skills/" -ForegroundColor Yellow
    Write-Host "  Re-run Sync-ClaudeSkills after adding skills to your primary profile." -ForegroundColor Yellow
    exit 0
}

# ── Guard: target hotseat dir must exist ─────────────────────────────────────
if (-not (Test-Path -LiteralPath $TargetDir)) {
    Write-Error "[claude-hotseat] Hotseat directory not found: $TargetDir"
    Write-Host "  Run setup.ps1 first to create the hotseat directory." -ForegroundColor Yellow
    exit 1
}

# ── Copy skills — Recurse + Force for idempotency ────────────────────────────
try {
    Copy-Item -Path $SourcePath -Destination $TargetDir -Recurse -Force -ErrorAction Stop
}
catch {
    Write-Error "[claude-hotseat] Failed to copy skills."
    Write-Host "  Source: $SourcePath" -ForegroundColor Red
    Write-Host "  Target: $TargetDir" -ForegroundColor Red
    Write-Host "  Error:  $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "  Check that both paths are accessible and you have write permission to the target." -ForegroundColor Yellow
    exit 1
}

# ── Report ────────────────────────────────────────────────────────────────────
if (Test-Path -LiteralPath $targetSkillsPath) {
    $count = (Get-ChildItem -LiteralPath $targetSkillsPath -Recurse -File -ErrorAction SilentlyContinue).Count
    Write-Host "[claude-hotseat] Skills synced: $count files copied to $targetSkillsPath" -ForegroundColor Green
} else {
    # Copy succeeded but target path check failed — shouldn't happen, but be explicit
    Write-Host "[claude-hotseat] Skills copied to $TargetDir" -ForegroundColor Green
    Write-Warning "[claude-hotseat] Could not count files in target — verify manually: $targetSkillsPath"
}
