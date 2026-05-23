@echo off
setlocal enabledelayedexpansion

echo ====================================
echo   SuperBizAgent Stop Script
echo ====================================
echo.

REM Stop services by port (more reliable than window title)
echo Stopping services on ports 8003, 8004, 9900...
echo.

set STOPPED=0

for %%p in (8003 8004 9900) do (
    set FOUND=0
    for /f "tokens=5" %%a in ('netstat -ano ^| findstr ":%%p " ^| findstr "LISTENING"') do (
        echo [INFO] Stopping process %%a on port %%p
        taskkill /F /PID %%a >nul 2>&1
        set FOUND=1
        set /a STOPPED+=1
    )
    if "!FOUND!"=="0" (
        echo [INFO] Port %%p - no process running
    )
)

echo.
if %STOPPED% GTR 0 (
    echo [OK] Stopped %STOPPED% process(es)
) else (
    echo [INFO] No services were running
)

echo.

REM Ask about Docker containers
set /p STOP_DOCKER=Stop Milvus Docker containers? [y/N]:
if /i "%STOP_DOCKER%"=="y" (
    echo.
    echo Stopping Milvus containers...
    docker ps --format "{{.Names}}" 2>nul | findstr "milvus" >nul 2>&1
    if not errorlevel 1 (
        docker compose -f vector-database.yml down
        echo [OK] Milvus containers stopped
    ) else (
        echo [INFO] Milvus containers not running
    )
)

echo.
echo ====================================
echo   Done!
echo ====================================
echo.
pause
