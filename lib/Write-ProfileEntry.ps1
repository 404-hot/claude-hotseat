<#
.SYNOPSIS
    Injects the claude-hotseat function block into the user's PowerShell $PROFILE.

.DESCRIPTION
    Idempotent via a sentinel comment. If the sentinel is already present in the
    profile, the write is skipped entirely — no duplicate blocks are ever added.
    Creates the profile file (and its parent directory) if either does not exist.

    The injected block includes:
      - Use-HotseatAccount  (alias: hotseat)
      - Get-ClaudeAccount   (alias: claude-who)
      - Sync-ClaudeMcp
      - Sync-ClaudeSkills
      - Get-ClaudeWTProfile
      - Test-ClaudeIsolation (alias: claude-check)

.OUTPUTS
    [bool] $true if the block was written, $false if it was already present (skipped).

.EXAMPLE
    $written = Write-ProfileEntry
#>
function Write-ProfileEntry {
    [CmdletBinding()]
    param()

    $profilePath = $PROFILE
    $sentinel = "# claude-hotseat: managed block — do not edit manually"

    Write-Host "[claude-hotseat] Injecting PowerShell functions into: $profilePath" -ForegroundColor Cyan

    # Ensure the profile's parent directory exists
    $profileDir = Split-Path $profilePath -Parent
    if (-not (Test-Path -LiteralPath $profileDir)) {
        Write-Host "[claude-hotseat] Creating profile directory: $profileDir" -ForegroundColor Yellow
        try {
            New-Item -ItemType Directory -Path $profileDir -Force -ErrorAction Stop | Out-Null
        }
        catch {
            Write-Error "[claude-hotseat] Failed to create profile directory: $profileDir"
            Write-Host "  Error: $($_.Exception.Message)" -ForegroundColor Red
            throw
        }
    }

    # Create profile file if it does not exist
    if (-not (Test-Path -LiteralPath $profilePath)) {
        Write-Host "[claude-hotseat] Profile file not found — creating: $profilePath" -ForegroundColor Yellow
        try {
            New-Item -ItemType File -Path $profilePath -Force -ErrorAction Stop | Out-Null
        }
        catch {
            Write-Error "[claude-hotseat] Failed to create profile file: $profilePath"
            Write-Host "  Error: $($_.Exception.Message)" -ForegroundColor Red
            throw
        }
    }

    # Idempotency check — skip if sentinel already present
    $existingContent = Get-Content -LiteralPath $profilePath -Raw -ErrorAction SilentlyContinue
    if ($existingContent -and $existingContent.Contains($sentinel)) {
        Write-Host "[claude-hotseat] SKIP Profile already contains claude-hotseat block." -ForegroundColor Yellow
        Write-Host "  Re-run after removing the existing block to update it." -ForegroundColor DarkGray
        return $false
    }

    # The full managed block to inject
    # IMPORTANT: Sync-ClaudeMcp references $PSScriptRoot which, in profile context,
    # will be empty. The function therefore uses a fallback path resolution at call time.
    $block = @'

# claude-hotseat: managed block — do not edit manually
# Version: 1.0
# To update: re-run setup.ps1 after pulling latest

function Use-HotseatAccount {
    if (Get-Process -Name "claude" -ErrorAction SilentlyContinue) {
        Write-Warning "[claude-hotseat] A claude process is running in this session."
        Write-Host "  Changing accounts won't affect the running process." -ForegroundColor Yellow
        Write-Host "  Open a new terminal instead, or type 'y' to switch anyway." -ForegroundColor Yellow
        $confirm = Read-Host "  Continue? (y/N)"
        if ($confirm -ne 'y') { return }
    }
    $hotseatDir = Join-Path $HOME ".claude-hotseat"
    if (-not (Test-Path $hotseatDir)) {
        Write-Error "[claude-hotseat] Hotseat directory not found. Run setup.ps1 first."
        return
    }
    $env:CLAUDE_CONFIG_DIR = $hotseatDir
    $env:CLAUDE_ACCOUNT_TYPE = "hotseat"
    Write-Host ""
    Write-Host "  [claude-hotseat] Switched to company hotseat account" -ForegroundColor Magenta
    Write-Host "  Config: $env:CLAUDE_CONFIG_DIR" -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "  If you see a login prompt, this is expected on first use." -ForegroundColor Yellow
    Write-Host "  Your browser will open — wait for it to redirect back before closing it." -ForegroundColor Yellow
    Write-Host "  The terminal will continue automatically after you log in." -ForegroundColor Yellow
    Write-Host "  After login, run: Sync-ClaudeMcp" -ForegroundColor Yellow
    Write-Host ""
}

function Get-ClaudeAccount {
    if ($env:CLAUDE_ACCOUNT_TYPE -eq "hotseat") {
        Write-Host "[claude-hotseat] Active: COMPANY HOTSEAT ACCOUNT" -ForegroundColor Magenta
        Write-Host "[claude-hotseat] Path: $env:CLAUDE_CONFIG_DIR" -ForegroundColor DarkGray
    } elseif ($env:CLAUDE_CONFIG_DIR) {
        Write-Host "[claude-hotseat] Active: custom ($env:CLAUDE_CONFIG_DIR)" -ForegroundColor Yellow
    } else {
        Write-Host "[claude-hotseat] Active: your personal Claude account (~/.claude)" -ForegroundColor Cyan
    }
}

function Sync-ClaudeMcp {
    $sourcePath = Join-Path $HOME ".claude.json"
    $targetPath = Join-Path $HOME ".claude-hotseat\.claude.json"
    if (-not (Test-Path $sourcePath)) {
        Write-Error "[claude-hotseat] Primary config not found: $sourcePath"
        return
    }
    if (-not (Test-Path $targetPath)) {
        Write-Error "[claude-hotseat] Hotseat auth file not found."
        Write-Host "  Open a hotseat terminal, run 'claude', complete login, then re-run Sync-ClaudeMcp." -ForegroundColor Yellow
        return
    }
    # Inline bootstrap — profile functions can't rely on $PSScriptRoot (it's empty in profile context)
    # DO NOT log $raw, $src, or $tgt — they contain plaintext API keys
    try {
        $raw = Get-Content -LiteralPath $sourcePath -Raw -Encoding UTF8 -ErrorAction Stop
        $src = $raw | ConvertFrom-Json -ErrorAction Stop
    } catch {
        Write-Error "[claude-hotseat] Failed to parse primary config: $($_.Exception.Message)"
        return
    }
    if (-not $src.mcpServers) {
        Write-Warning "[claude-hotseat] No mcpServers found in primary config. Nothing to sync."
        return
    }
    try {
        $traw = Get-Content -LiteralPath $targetPath -Raw -Encoding UTF8 -ErrorAction Stop
        $tgt  = $traw | ConvertFrom-Json -ErrorAction Stop
    } catch {
        Write-Error "[claude-hotseat] Failed to parse hotseat config: $($_.Exception.Message)"
        return
    }
    $tgt.mcpServers = $src.mcpServers
    # CRITICAL: -Depth 20 — default PS depth=2 silently corrupts nested MCP config objects
    $tgt | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $targetPath -Encoding UTF8
    $count = $src.mcpServers.PSObject.Properties.Count
    Write-Host "[claude-hotseat] MCP sync complete — $count servers written to hotseat config" -ForegroundColor Green
}

function Sync-ClaudeSkills {
    $sourcePath = Join-Path $HOME ".claude\skills"
    $targetPath = Join-Path $HOME ".claude-hotseat\skills"
    if (-not (Test-Path $sourcePath)) {
        Write-Warning "[claude-hotseat] No skills directory found at $sourcePath. Nothing to sync."
        return
    }
    Copy-Item -Path $sourcePath -Destination (Join-Path $HOME ".claude-hotseat") -Recurse -Force
    $count = (Get-ChildItem $targetPath -Recurse -File).Count
    Write-Host "[claude-hotseat] Skills synced: $count files copied to $targetPath" -ForegroundColor Green
}

function Get-ClaudeWTProfile {
    $hotseatDir = Join-Path $HOME ".claude-hotseat"
    $escapedPath = $hotseatDir -replace '\\', '\\'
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
    Write-Host "  Windows Terminal Profile Snippet" -ForegroundColor Cyan
    Write-Host "  ================================" -ForegroundColor Cyan
    Write-Host $snippet
    Write-Host ""
    Write-Host "  Steps:" -ForegroundColor Cyan
    Write-Host "  1. Open Windows Terminal" -ForegroundColor DarkGray
    Write-Host "  2. Click the dropdown arrow next to the + button > Settings" -ForegroundColor DarkGray
    Write-Host "  3. Click 'Open JSON file' (bottom left)" -ForegroundColor DarkGray
    Write-Host "  4. Find the 'profiles' > 'list' array" -ForegroundColor DarkGray
    Write-Host "  5. Paste the snippet above as a new entry (add a comma after the previous entry)" -ForegroundColor DarkGray
    Write-Host "  6. Save and close — the profile appears in the + dropdown" -ForegroundColor DarkGray
    Write-Host ""
    try {
        $snippet | Set-Clipboard
        Write-Host "  Snippet copied to clipboard." -ForegroundColor Green
    } catch {}
}

function Test-ClaudeIsolation {
    Write-Host ""
    Write-Host "[claude-hotseat] Running isolation smoke test..." -ForegroundColor Cyan
    $pass = 0; $fail = 0
    function Assert([bool]$condition, [string]$label) {
        if ($condition) { Write-Host "  [PASS] $label" -ForegroundColor Green; $script:pass++ }
        else { Write-Host "  [FAIL] $label" -ForegroundColor Red; $script:fail++ }
    }
    $hotseatDir = Join-Path $HOME ".claude-hotseat"
    $primaryDir = Join-Path $HOME ".claude"
    Assert ($env:CLAUDE_CONFIG_DIR -ne $null -and $env:CLAUDE_CONFIG_DIR -ne '') "CLAUDE_CONFIG_DIR is set"
    Assert (Test-Path $hotseatDir) "Hotseat directory exists"
    Assert ($env:CLAUDE_CONFIG_DIR -ne $primaryDir) "CLAUDE_CONFIG_DIR does not point to primary .claude"
    # Cross-contamination test
    $testFile = Join-Path $hotseatDir ".isolation-test-$(Get-Random)"
    New-Item -ItemType File -Path $testFile -Force | Out-Null
    $primaryTest = Join-Path $primaryDir ".isolation-test-*"
    $leaked = (Get-ChildItem $primaryDir -Filter ".isolation-test-*" -ErrorAction SilentlyContinue).Count -gt 0
    Assert (-not $leaked) "Test write to hotseat did NOT appear in primary .claude dir"
    Remove-Item $testFile -Force -ErrorAction SilentlyContinue
    Assert ($env:CLAUDE_ACCOUNT_TYPE -eq "hotseat") "CLAUDE_ACCOUNT_TYPE is set to 'hotseat'"
    $claudeExists = $null -ne (Get-Command claude -ErrorAction SilentlyContinue)
    Assert $claudeExists "Claude Code binary found on PATH"
    Write-Host ""
    if ($fail -eq 0) {
        Write-Host "  All $pass tests passed. Isolation is working correctly." -ForegroundColor Green
    } else {
        Write-Host "  $fail test(s) failed. Review output above." -ForegroundColor Red
    }
    Write-Host ""
    return ($fail -eq 0)
}

Set-Alias hotseat Use-HotseatAccount
Set-Alias claude-who Get-ClaudeAccount
Set-Alias claude-check Test-ClaudeIsolation

# end claude-hotseat block
'@

    try {
        Add-Content -LiteralPath $profilePath -Value $block -Encoding UTF8 -ErrorAction Stop
    }
    catch {
        Write-Error "[claude-hotseat] Failed to write profile entry to: $profilePath"
        Write-Host "  Error: $($_.Exception.Message)" -ForegroundColor Red
        throw
    }

    Write-Host "[claude-hotseat] Profile updated: $profilePath" -ForegroundColor Green
    return $true
}
