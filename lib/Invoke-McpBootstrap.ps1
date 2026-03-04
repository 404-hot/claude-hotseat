<#
.SYNOPSIS
    Copies the mcpServers block from the primary ~/.claude.json into the hotseat .claude.json.

.DESCRIPTION
    Internal function called by Sync-ClaudeMcp (installed in $PROFILE by Write-ProfileEntry.ps1).
    Performs a full mirror of the mcpServers key — no exclusions, no filtering.
    Preserves oauthAccount and all other keys in the target file untouched.

    SECURITY NOTES:
      - $raw, $sourceConfig, and $targetConfig are NEVER logged (contain plaintext API keys).
      - ConvertTo-Json -Depth 20 is MANDATORY. PS default depth=2 causes silent data corruption
        on nested MCP config objects (truncates at depth 3+ without any warning or error).

.PARAMETER SourcePath
    Path to the primary ~/.claude.json (personal account config, source of mcpServers).

.PARAMETER TargetPath
    Path to ~/.claude-hotseat/.claude.json (hotseat account config, receives mcpServers).
    Must already exist — created by Claude Code on first hotseat login.
    This script will NOT create it; doing so would break auth.

.EXAMPLE
    .\Invoke-McpBootstrap.ps1 -SourcePath "$HOME\.claude.json" -TargetPath "$HOME\.claude-hotseat\.claude.json"
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$SourcePath,

    [Parameter(Mandatory = $true)]
    [string]$TargetPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ── Step 1: Validate source path exists ─────────────────────────────────────
if (-not (Test-Path -LiteralPath $SourcePath)) {
    Write-Error "[claude-hotseat] Source config not found: $SourcePath"
    Write-Host "  Ensure ~/.claude.json exists before running Sync-ClaudeMcp." -ForegroundColor Yellow
    exit 1
}

# ── Step 2: Read and parse source — DO NOT log $raw or $sourceConfig ─────────
# These variables contain plaintext API keys. Never Write-Host, Write-Verbose,
# or otherwise output their contents.
try {
    $raw = Get-Content -LiteralPath $SourcePath -Raw -Encoding UTF8 -ErrorAction Stop
    $sourceConfig = $raw | ConvertFrom-Json -ErrorAction Stop
}
catch {
    Write-Error "[claude-hotseat] Failed to parse source config: $SourcePath"
    Write-Host "  Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "  Validate ~/.claude.json with a JSON linter, then re-run Sync-ClaudeMcp." -ForegroundColor Yellow
    exit 1
}

# ── Step 3: Validate source has mcpServers ───────────────────────────────────
if (-not $sourceConfig.mcpServers) {
    Write-Warning "[claude-hotseat] No mcpServers found in primary config. Nothing to sync."
    Write-Host "  If MCP tools are configured, check that mcpServers exists in: $SourcePath" -ForegroundColor Yellow
    exit 0
}

# ── Step 4: Validate target path exists ─────────────────────────────────────
# Target must exist — it is created by Claude Code on first hotseat login.
# Never pre-create it here; doing so causes auth failures.
if (-not (Test-Path -LiteralPath $TargetPath)) {
    Write-Error "[claude-hotseat] Hotseat auth file not found: $TargetPath"
    Write-Host "  You must log in to the hotseat account at least once before syncing MCP config." -ForegroundColor Yellow
    Write-Host "  Steps:" -ForegroundColor Yellow
    Write-Host "    1. Open a hotseat terminal (or run: hotseat)" -ForegroundColor DarkGray
    Write-Host "    2. Run: claude" -ForegroundColor DarkGray
    Write-Host "    3. Complete login in the browser when prompted" -ForegroundColor DarkGray
    Write-Host "    4. Re-run: Sync-ClaudeMcp" -ForegroundColor DarkGray
    exit 1
}

# ── Step 5: Read and parse target — DO NOT log $targetConfig ─────────────────
try {
    $targetRaw = Get-Content -LiteralPath $TargetPath -Raw -Encoding UTF8 -ErrorAction Stop
    $targetConfig = $targetRaw | ConvertFrom-Json -ErrorAction Stop
}
catch {
    Write-Error "[claude-hotseat] Failed to parse hotseat config: $TargetPath"
    Write-Host "  Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "  The hotseat .claude.json may be malformed. Re-authenticate and try again." -ForegroundColor Yellow
    exit 1
}

# ── Step 6: Replace ONLY mcpServers — preserve oauthAccount and all other keys
$targetConfig.mcpServers = $sourceConfig.mcpServers

# ── Step 7: Write back ────────────────────────────────────────────────────────
# CRITICAL: -Depth 20 is mandatory.
# PS default depth=2 silently truncates nested objects at depth 3+ with NO warning.
# MCP config objects are commonly nested 3-4 levels deep.
# This is SILENT DATA CORRUPTION — PS will not tell you it happened.
try {
    $targetConfig | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $TargetPath -Encoding UTF8 -ErrorAction Stop
}
catch {
    Write-Error "[claude-hotseat] Failed to write hotseat config: $TargetPath"
    Write-Host "  Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "  The target file was NOT modified. Resolve the error and re-run Sync-ClaudeMcp." -ForegroundColor Yellow
    exit 1
}

# ── Step 8: Report ────────────────────────────────────────────────────────────
$count = $sourceConfig.mcpServers.PSObject.Properties.Count
Write-Host "[claude-hotseat] MCP sync complete" -ForegroundColor Green
Write-Host "[claude-hotseat] $count MCP servers written to $TargetPath" -ForegroundColor Green
Write-Host "[claude-hotseat] Hotseat is now in sync with your primary config" -ForegroundColor Green
