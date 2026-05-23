@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion

REM Switch to script directory (required for double-click)
cd /d "%~dp0"

echo ====================================
echo   SuperBizAgent Launcher
echo ====================================
echo.

REM ============================================================
REM Detect Python environment
REM ============================================================
echo [1/5] Detecting Python...

set CONDA_PYTHON=D:\Software\miniconda3\envs\oncall\python.exe
if exist "%CONDA_PYTHON%" (
    set PYTHON_CMD=%CONDA_PYTHON%
    echo [OK] Using conda oncall environment
    goto :python_found
)

if exist .venv\Scripts\python.exe (
    set PYTHON_CMD=.venv\Scripts\python.exe
    echo [OK] Using .venv virtual environment
    goto :python_found
)

where python >nul 2>&1
if not errorlevel 1 (
    set PYTHON_CMD=python
    echo [WARN] Using system Python
    goto :python_found
)

echo [ERROR] Python not found. Please create conda env first:
echo   conda create -n oncall python=3.13
echo   conda activate oncall
echo   pip install -e .
pause
exit /b 1

:python_found
echo [INFO] Python: %PYTHON_CMD%
echo.

REM ============================================================
REM Free occupied ports
REM ============================================================
echo [2/5] Checking ports...

for /f "tokens=5" %%a in ('netstat -ano ^| findstr ":8003 " ^| findstr "LISTENING"') do (
    echo [INFO] Killing process %%a on port 8003
    taskkill /F /PID %%a >nul 2>&1
)
for /f "tokens=5" %%a in ('netstat -ano ^| findstr ":8004 " ^| findstr "LISTENING"') do (
    echo [INFO] Killing process %%a on port 8004
    taskkill /F /PID %%a >nul 2>&1
)
for /f "tokens=5" %%a in ('netstat -ano ^| findstr ":9900 " ^| findstr "LISTENING"') do (
    echo [INFO] Killing process %%a on port 9900
    taskkill /F /PID %%a >nul 2>&1
)
timeout /t 2 /nobreak >nul
echo [OK] Ports 8003/8004/9900 are ready
echo.

REM ============================================================
REM Start Docker / Milvus
REM ============================================================
echo [3/5] Checking Milvus...

docker ps --format "{{.Names}}" 2>nul | findstr "milvus-standalone" >nul 2>&1
if not errorlevel 1 (
    echo [OK] Milvus is already running
    goto :milvus_ready
)

echo [INFO] Starting Milvus...
docker compose -f vector-database.yml up -d
if errorlevel 1 (
    echo [ERROR] Docker failed. Please start Docker Desktop first.
    pause
    exit /b 1
)
echo [INFO] Waiting for Milvus (15s)...
timeout /t 15 /nobreak >nul

:milvus_ready
echo.

REM ============================================================
REM Start MCP servers
REM ============================================================
echo [4/5] Starting MCP servers...

start "CLS MCP" /min %PYTHON_CMD% mcp_servers\cls_server.py
start "Monitor MCP" /min %PYTHON_CMD% mcp_servers\monitor_server.py
timeout /t 3 /nobreak >nul
echo [OK] CLS MCP (8003) and Monitor MCP (8004) started
echo.

REM ============================================================
REM Start FastAPI
REM ============================================================
echo [5/5] Starting FastAPI...

start "SuperBizAgent API" %PYTHON_CMD% -m uvicorn app.main:app --host 0.0.0.0 --port 9900
echo [INFO] Waiting for FastAPI (10s)...
timeout /t 10 /nobreak >nul

REM Health check
curl -s http://localhost:9900/ >nul 2>&1
if errorlevel 1 (
    echo [WARN] FastAPI may still be starting, please wait...
) else (
    echo [OK] FastAPI is running

    REM Upload knowledge docs
    echo [INFO] Uploading knowledge docs...
    for %%f in (aiops-docs\*.md) do (
        echo   Uploading: %%~nxf
        curl -s -X POST http://localhost:9900/api/upload -F "file=@%%f" >nul 2>&1
    )
    echo [OK] Docs uploaded
)

echo.
echo ====================================
echo   All services started!
echo ====================================
echo   Web UI  : http://localhost:9900
echo   API Docs: http://localhost:9900/docs
echo.
echo   Stop: stop-windows.bat
echo ====================================
echo.
pause
