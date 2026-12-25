@echo off
setlocal
cd /d "%~dp0"

echo [1/4] Checking Docker Desktop...
docker info >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Docker Desktop is not running. Please open Docker Desktop first and try again.
    pause
    exit /b 1
)

echo [2/4] Starting Arcadia Docker containers...
docker start arcadia-platform-postgres arcadia-keycloak arcadia-mock-game arcadia-redis arcadia-kafka arcadia-cardwar-postgres arcadia-cardwar-redis arcadia-mock-platform-api arcadia-mock-platform-host arcadia-cardwar-web
if errorlevel 1 (
    echo [WARN] Some containers could not be started with 'docker start'. Trying docker compose...
    docker compose -f webplatform\docker-compose.yml up -d
    docker compose -f games\card-war\docker-compose.yml up -d
)

echo [3/4] Launching Platform Backend (8080), Platform Frontend (5173), and Card War Backend (8081, Real Platform Auth)...
where wt >nul 2>&1
if errorlevel 1 goto :fallback_cmd

echo [4/4] Opening 1 Windows Terminal window with 3 tabs...
wt -w new ^
    new-tab --title "Arcadia - Platform Backend (8080)" -d "%~dp0webplatform\backend" cmd /k "mvn.cmd spring-boot:run" ; ^
    new-tab --title "Arcadia - Platform Frontend (5173)" -d "%~dp0webplatform\frontend" cmd /k "(if not exist node_modules call npm.cmd install) && call npm.cmd run dev" ; ^
    new-tab --title "Arcadia - Card War Backend (8081 - Admin)" -d "%~dp0games\card-war\backend" cmd /k "set SPRING_PROFILES_ACTIVE=dev&& set PLATFORM_INTERNAL_API_URL=http://localhost:8080&& set PLATFORM_SERVICE_API_KEY=card-war-dev-api-key&& set CARDWAR_PVP_REDIS_ENABLED=true&& set CARDWAR_REDIS_PORT=6380&& mvn.cmd spring-boot:run"
goto :after_launch

:fallback_cmd
echo [WARN] Windows Terminal (wt.exe) not found. Falling back to separate cmd windows...
start "Arcadia - Platform Backend (8080)" /D "%~dp0webplatform\backend" cmd /k "mvn.cmd spring-boot:run"
echo [4/4] Launching Platform Frontend (port 5173) and Card War Backend (port 8081, Real Platform Auth)...
start "Arcadia - Platform Frontend (5173)" /D "%~dp0webplatform\frontend" cmd /k "(if not exist node_modules call npm.cmd install) && call npm.cmd run dev"
start "Arcadia - Card War Backend (8081 - Admin)" /D "%~dp0games\card-war\backend" cmd /k "set "SPRING_PROFILES_ACTIVE=dev" && set "PLATFORM_INTERNAL_API_URL=http://localhost:8080" && set "PLATFORM_SERVICE_API_KEY=card-war-dev-api-key" && set "CARDWAR_PVP_REDIS_ENABLED=true" && set "CARDWAR_REDIS_PORT=6380" && mvn.cmd spring-boot:run"

:after_launch

echo.
echo All services have been launched (Card War linked to Real Platform Backend :8080)!
echo   - Web Platform:       http://localhost:5173/ (login: admin1 / admin123)
echo   - Platform Backend:   http://localhost:8080/
echo   - Card War Web:       http://localhost:3001/
echo   - Card War Backend:   http://localhost:8081/
echo   - Keycloak Admin:     http://localhost:8180/
echo.
pause
