@echo off
setlocal
cd /d "%~dp0"

echo === Restarting Arcadia Services (Dev Mode) ===
call "%~dp0stop-all.bat" --keep-docker --no-pause
timeout /t 2 /nobreak >nul
call "%~dp0start-all.bat"
endlocal
