#Requires -Version 5.1
<#
.SYNOPSIS
    Removes claude-hotseat from this machine.

.DESCRIPTION
    Removes the PowerShell profile block and aliases installed by setup.ps1.
    Does NOT delete ~/.claude-hotseat/ or any auth tokens — your hotseat
    directory is left intact so you can reinstall without re-authenticating.

.PARAMETER RemoveHotseatDir
    Also delete ~/.claude-hotseat/ and all its contents, including auth tokens.
    Use this for a full clean removal. Cannot be undone.

.EXAMPLE
    .\Uninstall.ps1
    .\Uninstall.ps1 -RemoveHotseatDir
#>
[CmdletBinding()]
param(
    [switch]$RemoveHotseatDir
)

$sentinel = "# claude-hotseat: managed block — do not edit manually"
$endMarker = "# end claude-hotseat block"
$hotseatDir = Join-Path $HOME ".claude-hotseat"

Write-Host ""
Write-Host "[claude-hotseat] Uninstall" -ForegroundColor Cyan
Write-Host ""

# ── Remove profile block ──────────────────────────────────────────────────────

if (-not (Test-Path $PROFILE)) {
    Write-Host "[claude-hotseat] SKIP Profile not found — nothing to remove" -ForegroundColor DarkGray
} else {
    $content = Get-Content $PROFILE -Raw -ErrorAction SilentlyContinue
    if ($content -and $content.Contains($sentinel)) {
        # Remove everything from sentinel to end marker (inclusive)
        $pattern = "(?s)\r?\n?" + [regex]::Escape($sentinel) + ".*?" + [regex]::Escape($endMarker) + "\r?\n?"
        $updated = [regex]::Replace($content, $pattern, "`n")
        $updated = $updated.TrimEnd() + "`n"
        Set-Content -Path $PROFILE -Value $updated -Encoding UTF8 -NoNewline
        Write-Host "[claude-hotseat] OK   Removed claude-hotseat block from: $PROFILE" -ForegroundColor Green
    } else {
        Write-Host "[claude-hotseat] SKIP No claude-hotseat block found in profile" -ForegroundColor DarkGray
    }
}

# ── Remove hotseat dir (optional) ─────────────────────────────────────────────

if ($RemoveHotseatDir) {
    if (Test-Path $hotseatDir) {
        Write-Host ""
        Write-Host "[claude-hotseat] WARNING: About to delete $hotseatDir" -ForegroundColor Red
        Write-Host "               This will remove your hotseat auth tokens." -ForegroundColor Red
        Write-Host "               You will need to re-authenticate after reinstalling." -ForegroundColor Red
        Write-Host ""
        $confirm = Read-Host "  Type 'DELETE' to confirm"
        if ($confirm -eq 'DELETE') {
            Remove-Item -Path $hotseatDir -Recurse -Force
            Write-Host "[claude-hotseat] OK   Deleted: $hotseatDir" -ForegroundColor Green
        } else {
            Write-Host "[claude-hotseat] SKIP Deletion cancelled" -ForegroundColor DarkGray
        }
    } else {
        Write-Host "[claude-hotseat] SKIP $hotseatDir does not exist" -ForegroundColor DarkGray
    }
} else {
    Write-Host "[claude-hotseat] NOTE $hotseatDir was NOT deleted (use -RemoveHotseatDir to remove)" -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "[claude-hotseat] Uninstall complete." -ForegroundColor Green
Write-Host "               Restart PowerShell to clear the removed functions." -ForegroundColor DarkGray
Write-Host ""
