# IoT Device Identification System - Complete Pipeline Orchestrator (Windows)
# This script automates the entire process:
# 1. Starts MQTT brokers and IoT device simulators
# 2. Captures network traffic
# 3. Extracts features
# 4. Trains ML model
# 5. Generates classification reports

$ErrorActionPreference = "Stop"

$SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path
$SNIFFER_DIR = Join-Path $SCRIPT_DIR "sniffer"
$CAPTURES_DIR = Join-Path $SCRIPT_DIR "captures"

Write-Host ""
Write-Host "╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║      IoT Device Identification System - Full Pipeline      ║" -ForegroundColor Cyan
Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

# Colors
$Green = "Green"
$Red = "Red"
$Yellow = "Yellow"
$Blue = "Cyan"

# Step 1: Validate prerequisites
Write-Host "[Step 1/5] Checking prerequisites..." -ForegroundColor $Blue

try {
    docker --version | Out-Null
    Write-Host "✓ Docker found" -ForegroundColor $Green
} catch {
    Write-Host "✗ Docker is not installed" -ForegroundColor $Red
    exit 1
}

try {
    docker-compose --version | Out-Null
    Write-Host "✓ Docker Compose found" -ForegroundColor $Green
} catch {
    Write-Host "✗ Docker Compose is not installed" -ForegroundColor $Red
    exit 1
}

try {
    python --version | Out-Null
    Write-Host "✓ Python found" -ForegroundColor $Green
} catch {
    Write-Host "✗ Python is not installed" -ForegroundColor $Red
    exit 1
}

Write-Host ""

# Step 2: Start IoT Ecosystem
Write-Host "[Step 2/5] Starting IoT ecosystem (brokers + devices)..." -ForegroundColor $Blue
Write-Host "  → Stopping previous containers..." -ForegroundColor $Blue

Push-Location $SNIFFER_DIR
docker-compose down --remove-orphans 2>$null

Write-Host "  → Starting containers with docker-compose..." -ForegroundColor $Blue
docker-compose up -d

Write-Host "  → Waiting for services to be ready..." -ForegroundColor $Blue
Start-Sleep -Seconds 5

Write-Host "  → Containers running:" -ForegroundColor $Blue
docker-compose ps

Write-Host "✓ All containers started successfully" -ForegroundColor $Green
Write-Host ""

# Step 3: Wait for Traffic Capture
Write-Host "[Step 3/5] Capturing MQTT traffic..." -ForegroundColor $Blue
$CAPTURE_DURATION = 180

Write-Host "  → Capturing for $CAPTURE_DURATION seconds..." -ForegroundColor $Blue
Write-Host "  → Devices are publishing to MQTT brokers..." -ForegroundColor $Blue

for ($i = 1; $i -le $CAPTURE_DURATION; $i++) {
    $PERCENT = [math]::Floor($i * 100 / $CAPTURE_DURATION)
    $BAR_LENGTH = 50
    $FILLED = [math]::Floor($PERCENT * $BAR_LENGTH / 100)
    $EMPTY = $BAR_LENGTH - $FILLED
    $BAR = ("=" * $FILLED) + ("-" * $EMPTY)
    Write-Host -NoNewline "`r  → Progress: [$BAR] $PERCENT%"
    Start-Sleep -Seconds 1
}
Write-Host ""

# Verify PCAP file was created
if (Test-Path "$CAPTURES_DIR/mqtt_capture.pcap") {
    $PCAP_SIZE = (Get-Item "$CAPTURES_DIR/mqtt_capture.pcap").Length / 1KB
    Write-Host "✓ Traffic captured successfully (${PCAP_SIZE}KB)" -ForegroundColor $Green
} else {
    Write-Host "✗ PCAP file not created" -ForegroundColor $Red
    docker-compose logs sniffer | Select-Object -Last 20
    exit 1
}
Write-Host ""

# Step 4: Stop Containers
Write-Host "[Step 4/5] Stopping containers..." -ForegroundColor $Blue
docker-compose down
Write-Host "✓ Containers stopped" -ForegroundColor $Green
Write-Host ""

Pop-Location

# Step 5: Extract Features and Train Model
Write-Host "[Step 5/5] Feature extraction and model training..." -ForegroundColor $Blue

Push-Location $SCRIPT_DIR

Write-Host "  → Checking Python dependencies..." -ForegroundColor $Blue
$packages = @("pandas", "sklearn", "pyshark")
$missing = @()

foreach ($package in $packages) {
    try {
        python -c "import $package" 2>$null
    } catch {
        $missing += $package
    }
}

if ($missing.Count -gt 0) {
    Write-Host "  → Installing missing packages: $($missing -join ', ')" -ForegroundColor $Yellow
    pip install pyshark scikit-learn pandas | Out-Null
}

Write-Host "✓ Dependencies verified" -ForegroundColor $Green

# Run feature extraction
Write-Host "  → Extracting features from PCAP..." -ForegroundColor $Blue
python sniffer/feature_extractor.py

# Check if dataset was created
if (-not (Test-Path "$CAPTURES_DIR/dataset.csv")) {
    Write-Host "✗ Feature extraction failed" -ForegroundColor $Red
    exit 1
}

$DATASET_SIZE = @(Get-Content "$CAPTURES_DIR/dataset.csv").Count
Write-Host "✓ Dataset created with $($DATASET_SIZE - 1) samples" -ForegroundColor $Green

# Run model training
Write-Host "  → Training ML model..." -ForegroundColor $Blue
python sniffer/train_model.py

Pop-Location

Write-Host ""
Write-Host "╔════════════════════════════════════════════════════════════╗" -ForegroundColor $Blue
Write-Host "║                   Pipeline Complete!                       ║" -ForegroundColor $Blue
Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor $Blue
Write-Host ""
Write-Host "Output files:" -ForegroundColor $Green
Write-Host "  📊 Dataset: $CAPTURES_DIR/dataset.csv" -ForegroundColor $Green
Write-Host "  📡 PCAP: $CAPTURES_DIR/mqtt_capture.pcap" -ForegroundColor $Green
Write-Host ""
Write-Host "Next steps:" -ForegroundColor $Blue
Write-Host "  1. Review classification reports in console output above"
Write-Host "  2. Analyze feature importance from Random Forest"
Write-Host "  3. Check dataset.csv for extracted features"
Write-Host "  4. Experiment with model hyperparameters"
Write-Host ""
