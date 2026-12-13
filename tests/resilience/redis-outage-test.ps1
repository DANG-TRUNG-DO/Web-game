# Failure Injection Script: Redis Outage Graceful Fallback Test
# Requires: webplatform/docker-compose.yml running + Platform Backend running on localhost:8080

param(
    [string]$BaseUrl = "http://localhost:8080"
)

$ErrorActionPreference = "Stop"

Write-Host "1. Warming Catalog cache with Redis UP..."
$warm = Invoke-RestMethod -Uri "$BaseUrl/api/v1/games" -TimeoutSec 5
Write-Host "   OK: $($warm.items.Count) games returned."

Write-Host "2. Injecting failure: stopping arcadia-redis..."
docker stop arcadia-redis | Out-Null

Write-Host "3. Verifying Catalog API falls back gracefully to PostgreSQL..."
$fallback = Invoke-RestMethod -Uri "$BaseUrl/api/v1/games" -TimeoutSec 5
if ($fallback.items.Count -ne $warm.items.Count) {
    throw "Catalog fallback item count mismatch!"
}
Write-Host "   OK: Catalog API still returned $($fallback.items.Count) games with Redis DOWN."

Write-Host "4. Restoring arcadia-redis..."
docker start arcadia-redis | Out-Null
Start-Sleep -Seconds 2

$recovered = Invoke-RestMethod -Uri "$BaseUrl/api/v1/games" -TimeoutSec 5
Write-Host "   OK: Recovered with $($recovered.items.Count) games."
