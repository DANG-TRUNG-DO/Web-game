@echo off
setlocal EnableDelayedExpansion
cd /d "%~dp0"

set "KEEP_DOCKER=0"
set "NO_PAUSE=0"
for %%A in (%*) do (
    if /I "%%~A"=="--keep-docker" set "KEEP_DOCKER=1"
    if /I "%%~A"=="--no-pause" set "NO_PAUSE=1"
)

echo [1/3] Stopping local backend/frontend processes (ports 8080, 8081, 5173, 3000)...
powershell -NoProfile -Command ^
  "$ports = @(8080, 8081, 5173, 3000); " ^
  "$pids = Get-NetTCPConnection -LocalPort $ports -State Listen -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique; " ^
  "foreach ($procId in $pids) { " ^
  "  if ($procId -gt 4) { " ^
  "    Write-Host ('  Stopping PID ' + $procId + '...'); " ^
  "    cmd /c ('taskkill /F /T /PID ' + $procId) | Out-Null " ^
  "  } " ^
  "}"

echo [2/3] Closing Arcadia terminal windows...
taskkill /FI "WINDOWTITLE eq Arcadia -*" /T /F >nul 2>&1

if "%KEEP_DOCKER%"=="1" (
    echo [3/3] Keeping Arcadia Docker containers running (--keep-docker).
) else (
    echo [3/3] Stopping Arcadia Docker containers...
    docker info >nul 2>&1
    if errorlevel 1 (
        echo [WARN] Docker Desktop is not running. Skipping Docker stop.
    ) else (
        docker stop arcadia-cardwar-web arcadia-mock-platform-host arcadia-mock-platform-api arcadia-cardwar-redis arcadia-cardwar-postgres arcadia-mock-game arcadia-kafka arcadia-redis arcadia-keycloak arcadia-platform-postgres >nul 2>&1
        echo   Docker containers stopped.
    )
)

echo.
echo All Arcadia services stopped!
if "%NO_PAUSE%"=="0" pause
endlocal
