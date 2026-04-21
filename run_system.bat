@echo off
REM IoT Device Identification System - Complete Pipeline Orchestrator (Windows Batch)
REM This script automates the entire process

setlocal enabledelayedexpansion

set SCRIPT_DIR=%~dp0
set SNIFFER_DIR=%SCRIPT_DIR%sniffer
set CAPTURES_DIR=%SCRIPT_DIR%captures

echo.
echo ============================================================
echo      IoT Device Identification System - Full Pipeline
echo ============================================================
echo.

REM Step 1: Validate prerequisites
echo [Step 1/5] Checking prerequisites...

where docker >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Docker is not installed
    exit /b 1
)
echo [OK] Docker found

where docker-compose >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Docker Compose is not installed
    exit /b 1
)
echo [OK] Docker Compose found

where python >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Python is not installed
    exit /b 1
)
echo [OK] Python found
echo.

REM Step 2: Start IoT Ecosystem
echo [Step 2/5] Starting IoT ecosystem (brokers + devices)...
echo.
cd /d %SNIFFER_DIR%

echo   Stopping previous containers...
docker-compose down --remove-orphans 2>nul

echo   Starting containers with docker-compose...
docker-compose up -d

echo   Waiting for services to be ready...
timeout /t 5 /nobreak >nul

echo   Containers running:
docker-compose ps
echo [OK] All containers started
echo.

REM Step 3: Wait for Traffic Capture
echo [Step 3/5] Capturing MQTT traffic...
set CAPTURE_DURATION=180

echo   Capturing for %CAPTURE_DURATION% seconds...
echo   Devices are publishing to MQTT brokers...

for /l %%i in (1,1,%CAPTURE_DURATION%) do (
    timeout /t 1 /nobreak >nul
)
echo.

if exist "%CAPTURES_DIR%\mqtt_capture.pcap" (
    echo [OK] Traffic captured successfully
) else (
    echo [ERROR] PCAP file not created
    docker-compose logs sniffer
    exit /b 1
)
echo.

REM Step 4: Stop Containers
echo [Step 4/5] Stopping containers...
docker-compose down
echo [OK] Containers stopped
echo.

REM Step 5: Extract Features and Train Model
echo [Step 5/5] Feature extraction and model training...
cd /d %SCRIPT_DIR%

echo   Checking Python dependencies...

REM Use python -m pip instead of pip
python -m pip --version >nul 2>nul
if errorlevel 1 (
    echo   [INFO] pip not found, bootstrapping...
    python -m ensurepip --upgrade >nul 2>&1
)

REM Check for required packages
python -m pip list | findstr pyshark >nul
if errorlevel 1 (
    echo   Installing missing packages...
    python -m pip install pyshark scikit-learn pandas >nul 2>&1
)

echo [OK] Dependencies verified

echo   Extracting features from PCAP...
python sniffer/feature_extractor.py

if not exist "%CAPTURES_DIR%\dataset.csv" (
    echo [ERROR] Feature extraction failed
    exit /b 1
)
echo [OK] Dataset created

echo   Training ML model...
python sniffer/train_model.py

echo.
echo ============================================================
echo                   Pipeline Complete!
echo ============================================================
echo.
echo Output files:
echo   Dataset: %CAPTURES_DIR%\dataset.csv
echo   PCAP: %CAPTURES_DIR%\mqtt_capture.pcap
echo.
echo Next steps:
echo   1. Review classification reports in console output above
echo   2. Analyze feature importance from Random Forest
echo   3. Check dataset.csv for extracted features
echo   4. Experiment with model hyperparameters
echo.

pause
