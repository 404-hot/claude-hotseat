<#
.SYNOPSIS
    Creates the ~/.claude-hotseat/ directory for the hotseat account.

.DESCRIPTION
    Creates the hotseat config directory if it does not exist.
    Never touches or creates .claude.json inside the directory —
    that file is created by Claude Code on first hotseat launch.
    Safe to run multiple times (idempotent).

.PARAMETER HotseatPath
    Full path to the hotseat directory. Typically: Join-Path $HOME ".claude-hotseat"

.OUTPUTS
    [bool] $true if the directory was newly created, $false if it already existed.

.EXAMPLE
    $created = New-HotseatDir -HotseatPath (Join-Path $HOME ".claude-hotseat")
#>
function New-HotseatDir {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$HotseatPath
    )

    # Check existence BEFORE calling New-Item -Force, so we can log correctly
    $alreadyExisted = Test-Path -LiteralPath $HotseatPath -PathType Container

    if ($alreadyExisted) {
        Write-Host "[claude-hotseat] Hotseat directory already exists: $HotseatPath" -ForegroundColor DarkGray

        # Explicit guard: never touch .claude.json inside the dir
        $authFile = Join-Path $HotseatPath ".claude.json"
        if (Test-Path -LiteralPath $authFile) {
            Write-Host "[claude-hotseat] Auth file present — preserving existing login tokens." -ForegroundColor DarkGray
        }

        return $false
    }

    # Directory does not exist — create it
    Write-Host "[claude-hotseat] Creating hotseat directory: $HotseatPath" -ForegroundColor Cyan

    try {
        New-Item -ItemType Directory -Path $HotseatPath -Force -ErrorAction Stop | Out-Null
    }
    catch [System.UnauthorizedAccessException] {
        Write-Error "[claude-hotseat] Permission denied creating directory: $HotseatPath"
        Write-Host "  This should not require admin rights." -ForegroundColor Yellow
        Write-Host "  Check that your user account owns: $(Split-Path $HotseatPath -Parent)" -ForegroundColor Yellow
        Write-Host "  Re-run setup.ps1 in a normal (non-restricted) PowerShell session." -ForegroundColor Yellow
        throw
    }
    catch {
        Write-Error "[claude-hotseat] Failed to create directory: $HotseatPath"
        Write-Host "  Error: $($_.Exception.Message)" -ForegroundColor Red
        throw
    }

    Write-Host "[claude-hotseat] Created: $HotseatPath" -ForegroundColor Green
    return $true
}
