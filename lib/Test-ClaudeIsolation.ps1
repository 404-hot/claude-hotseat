<#
.SYNOPSIS
    Smoke test: verifies CLAUDE_CONFIG_DIR isolation is working correctly on this machine.

.DESCRIPTION
    Standalone version of the isolation test — called by setup.ps1 as part of its
    pre-flight checks, before $PROFILE functions are loaded. Also callable directly
    by the user at any time to verify their hotseat terminal is correctly isolated.

    Six assertions:
      T1 — CLAUDE_CONFIG_DIR is set and non-empty
      T2 — ~/.claude-hotseat/ directory exists on disk
      T3 — CLAUDE_CONFIG_DIR does NOT equal ~/.claude (primary dir)
      T4 — Write to CLAUDE_CONFIG_DIR goes to the correct location (cross-contamination write test)
      T5 — Primary ~/.claude dir was NOT modified during T4 (cross-contamination read-back)
      T6 — claude binary is found on PATH

    T4 + T5 together are the critical cross-contamination test: they verify that a
    filesystem write actually lands in the hotseat dir and does NOT appear in ~/.claude.

.OUTPUTS
    Writes pass/fail results to the terminal.
    Exits with code 0 if all 6 tests pass, code 1 if any test fails.

.EXAMPLE
    # Run from setup.ps1
    & "$PSScriptRoot\lib\Test-ClaudeIsolation.ps1"

.EXAMPLE
    # Run directly
    .\Test-ClaudeIsolation.ps1
#>

Set-StrictMode -Version Latest

$pass = 0
$fail = 0
$tempFile = $null

Write-Host ""
Write-Host "[claude-hotseat] Running isolation smoke test..." -ForegroundColor Cyan
Write-Host ""

function Assert-Condition {
    param(
        [bool]$Condition,
        [string]$Label,
        [string]$FailDetail = ""
    )
    if ($Condition) {
        Write-Host "  [PASS] $Label" -ForegroundColor Green
        $script:pass++
    } else {
        Write-Host "  [FAIL] $Label" -ForegroundColor Red
        if ($FailDetail) {
            Write-Host "         $FailDetail" -ForegroundColor Yellow
        }
        $script:fail++
    }
}

$hotseatDir = Join-Path $HOME ".claude-hotseat"
$primaryDir = Join-Path $HOME ".claude"

# ── T1: CLAUDE_CONFIG_DIR is set and non-empty ───────────────────────────────
Assert-Condition `
    -Condition ($null -ne $env:CLAUDE_CONFIG_DIR -and $env:CLAUDE_CONFIG_DIR -ne '') `
    -Label "CLAUDE_CONFIG_DIR is set" `
    -FailDetail "Run: hotseat  (or open the Claude — Hotseat Windows Terminal profile)"

# ── T2: ~/.claude-hotseat/ directory exists ──────────────────────────────────
Assert-Condition `
    -Condition (Test-Path -LiteralPath $hotseatDir -PathType Container) `
    -Label "Hotseat directory exists ($hotseatDir)" `
    -FailDetail "Run setup.ps1 to create the hotseat directory."

# ── T3: CLAUDE_CONFIG_DIR does NOT equal ~/.claude ───────────────────────────
$primaryDirNormalized  = $primaryDir.TrimEnd('\', '/')
$configDirNormalized   = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR.TrimEnd('\', '/') } else { "" }

Assert-Condition `
    -Condition ($configDirNormalized -ne $primaryDirNormalized) `
    -Label "CLAUDE_CONFIG_DIR does not point to primary .claude dir" `
    -FailDetail "Current value: '$env:CLAUDE_CONFIG_DIR'  (must differ from: $primaryDir)"

# ── T4 + T5: Cross-contamination test ────────────────────────────────────────
# Write a temp file to CLAUDE_CONFIG_DIR. Then verify it did NOT appear in ~/.claude.
# Clean up the temp file regardless of result.

$crossContamPass = $false
$crossContamDetail = ""

if ($null -ne $env:CLAUDE_CONFIG_DIR -and $env:CLAUDE_CONFIG_DIR -ne '' -and
    (Test-Path -LiteralPath $env:CLAUDE_CONFIG_DIR -PathType Container)) {

    $randomTag = Get-Random
    $tempFileName = ".isolation-test-$randomTag"
    $tempFile = Join-Path $env:CLAUDE_CONFIG_DIR $tempFileName

    try {
        New-Item -ItemType File -Path $tempFile -Force -ErrorAction Stop | Out-Null

        # T4: verify the file landed in CLAUDE_CONFIG_DIR
        $appearedInHotseat = Test-Path -LiteralPath $tempFile
        Assert-Condition `
            -Condition $appearedInHotseat `
            -Label "Test write landed in CLAUDE_CONFIG_DIR ($env:CLAUDE_CONFIG_DIR)" `
            -FailDetail "File was not found at expected path: $tempFile"

        # T5: verify the file did NOT appear in ~/.claude
        $leakedToPrimary = (Get-ChildItem -LiteralPath $primaryDir -Filter $tempFileName -ErrorAction SilentlyContinue).Count -gt 0

        Assert-Condition `
            -Condition (-not $leakedToPrimary) `
            -Label "Test write did NOT appear in primary ~/.claude dir" `
            -FailDetail "Cross-contamination detected! File found in: $primaryDir — isolation is BROKEN."
    }
    catch {
        # If we can't even write the temp file, both T4 and T5 fail
        Write-Host "  [FAIL] Test write landed in CLAUDE_CONFIG_DIR ($env:CLAUDE_CONFIG_DIR)" -ForegroundColor Red
        Write-Host "         Could not create temp file: $($_.Exception.Message)" -ForegroundColor Yellow
        $script:fail++

        Write-Host "  [FAIL] Test write did NOT appear in primary ~/.claude dir" -ForegroundColor Red
        Write-Host "         Skipped — temp file creation failed." -ForegroundColor Yellow
        $script:fail++
    }
    finally {
        # Always clean up — regardless of pass/fail
        if ($tempFile -and (Test-Path -LiteralPath $tempFile -ErrorAction SilentlyContinue)) {
            Remove-Item -LiteralPath $tempFile -Force -ErrorAction SilentlyContinue
        }
    }
} else {
    # CLAUDE_CONFIG_DIR not set or dir doesn't exist — can't run cross-contamination test
    Write-Host "  [FAIL] Test write landed in CLAUDE_CONFIG_DIR" -ForegroundColor Red
    Write-Host "         Skipped — CLAUDE_CONFIG_DIR is not set or directory does not exist." -ForegroundColor Yellow
    $script:fail++

    Write-Host "  [FAIL] Test write did NOT appear in primary ~/.claude dir" -ForegroundColor Red
    Write-Host "         Skipped — prerequisite check failed." -ForegroundColor Yellow
    $script:fail++
}

# ── T6: claude binary on PATH ────────────────────────────────────────────────
$claudeFound = $null -ne (Get-Command claude -ErrorAction SilentlyContinue)

Assert-Condition `
    -Condition $claudeFound `
    -Label "claude binary found on PATH" `
    -FailDetail "Install Claude Code: https://claude.ai/code  Then verify with: where.exe claude"

# ── Summary ───────────────────────────────────────────────────────────────────
Write-Host ""

if ($fail -eq 0) {
    Write-Host "  All $pass tests passed. Isolation is working correctly." -ForegroundColor Green
} else {
    Write-Host "  $fail test(s) failed out of $($pass + $fail). Review output above." -ForegroundColor Red
    Write-Host ""
    Write-Host "  Common fixes:" -ForegroundColor Yellow
    Write-Host "    - If CLAUDE_CONFIG_DIR is not set: run 'hotseat' or open the hotseat WT profile" -ForegroundColor DarkGray
    Write-Host "    - If hotseat dir missing: re-run setup.ps1" -ForegroundColor DarkGray
    Write-Host "    - If cross-contamination detected: check CLAUDE_CONFIG_DIR value carefully" -ForegroundColor DarkGray
    Write-Host "    - If claude not on PATH: install Claude Code from https://claude.ai/code" -ForegroundColor DarkGray
}

Write-Host ""

# Exit code: 0 = all pass, 1 = any fail
if ($fail -gt 0) {
    exit 1
}
exit 0
