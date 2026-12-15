param(
    [ValidateSet("auto", "full", "cardwar")]
    [string]$Stack = "auto",
    [switch]$SkipWebExport
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot

Write-Host "=== Arcadia Local Deploy (Stack: $Stack) ===" -ForegroundColor Cyan

# 1. Export Card War Godot HTML5
if (-not $SkipWebExport) {
    $exportScript = Join-Path $RepoRoot "games\card-war\export-web.ps1"
    & pwsh -NoProfile -ExecutionPolicy Bypass -File $exportScript
    if ($LASTEXITCODE -ne 0) {
        throw "Godot web export failed with exit code $LASTEXITCODE"
    }

    # Sync web-export -> client/build/web so both compose files serve the latest export
    $srcWeb = Join-Path $RepoRoot "games\card-war\web-export"
    $dstWeb = Join-Path $RepoRoot "games\card-war\client\build\web"
    New-Item -ItemType Directory -Force -Path $dstWeb | Out-Null
    Copy-Item -Path (Join-Path $srcWeb "*") -Destination $dstWeb -Recurse -Force
    Write-Host "Synced HTML5 export to $dstWeb" -ForegroundColor Green
}

# 2. Detect active stack if auto
if ($Stack -eq "auto") {
    $running = docker ps --format "{{.Names}}" 2>$null
    if ($running -match "arcadia-full-") {
        $Stack = "full"
    } else {
        $Stack = "cardwar"
    }
    Write-Host "Auto-detected active stack: $Stack" -ForegroundColor Yellow
}

# 3. Rebuild & restart Docker containers
if ($Stack -eq "full") {
    $composeFile = Join-Path $RepoRoot "infrastructure\docker-compose.full.yml"
    docker compose -f $composeFile --profile cardwar up -d --build platform-backend platform-frontend cardwar-backend cardwar-web redis
    if ($LASTEXITCODE -ne 0) {
        throw "docker compose up failed for full stack"
    }
} else {
    $composeFile = Join-Path $RepoRoot "games\card-war\docker-compose.yml"
    docker compose -f $composeFile up -d --build
    if ($LASTEXITCODE -ne 0) {
        throw "docker compose up failed for cardwar stack"
    }
}

Write-Host "=== Local Deploy Complete ===" -ForegroundColor Green
