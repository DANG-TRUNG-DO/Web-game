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
docker start arcadia-platform-postgres arcadia-keycloak arcadia-mock-game arcadia-redis arcadia-kafka arcadia-cardwar-postgres arcadia-mock-platform-api arcadia-mock-platform-host arcadia-cardwar-web
if errorlevel 1 (
    echo [WARN] Some containers could not be started with 'docker start'. Trying docker compose...
    docker compose -f webplatform\docker-compose.yml up -d
    docker compose -f games\card-war\docker-compose.yml up -d
)

echo [3/4] Launching Platform Backend (port 8080)...
start "Arcadia - Platform Backend (8080)" /D "%~dp0webplatform\backend" cmd /k "mvn.cmd spring-boot:run"

echo [4/4] Launching Platform Frontend (port 5173) and Card War Backend (port 8081)...
start "Arcadia - Platform Frontend (5173)" /D "%~dp0webplatform\frontend" cmd /k "(if not exist node_modules call npm.cmd install) && call npm.cmd run dev"
start "Arcadia - Card War Backend (8081)" /D "%~dp0games\card-war\backend" cmd /k "mvn.cmd spring-boot:run"

echo.
echo All services have been launched!
echo   - Web Platform:       http://localhost:5173/
echo   - Platform Backend:   http://localhost:8080/
echo   - Card War Web:       http://localhost:3001/
echo   - Card War Backend:   http://localhost:8081/
echo   - Keycloak Admin:     http://localhost:8180/
echo.
pause
