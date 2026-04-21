#!/bin/bash
# IoT Device Identification System - Complete Pipeline Orchestrator
# This script automates the entire process:
# 1. Starts MQTT brokers and IoT device simulators
# 2. Captures network traffic
# 3. Extracts features
# 4. Trains ML model
# 5. Generates classification reports

set -e  # Exit on error

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SNIFFER_DIR="$SCRIPT_DIR/sniffer"
CAPTURES_DIR="$SCRIPT_DIR/captures"

echo "╔════════════════════════════════════════════════════════════╗"
echo "║      IoT Device Identification System - Full Pipeline      ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Step 1: Validate prerequisites
echo -e "${BLUE}[Step 1/5]${NC} Checking prerequisites..."
if ! command -v docker &> /dev/null; then
    echo -e "${RED}✗ Docker is not installed${NC}"
    exit 1
fi

if ! command -v docker-compose &> /dev/null; then
    echo -e "${RED}✗ Docker Compose is not installed${NC}"
    exit 1
fi

if ! command -v python3 &> /dev/null; then
    echo -e "${RED}✗ Python 3 is not installed${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Docker, Docker Compose, and Python 3 found${NC}"
echo ""

# Step 2: Start IoT Ecosystem
echo -e "${BLUE}[Step 2/5]${NC} Starting IoT ecosystem (brokers + devices)..."
cd "$SNIFFER_DIR"

echo "  → Starting containers with docker-compose..."
docker-compose down --remove-orphans 2>/dev/null || true
docker-compose up -d

# Wait for all services to be healthy
echo "  → Waiting for services to be ready..."
sleep 5

# Verify containers started
EXPECTED_CONTAINERS=34  # 3 brokers + 30 devices + 1 sniffer
RUNNING_CONTAINERS=$(docker-compose ps --services --filter "status=running" | wc -l)

if [ "$RUNNING_CONTAINERS" -lt "$EXPECTED_CONTAINERS" ]; then
    echo -e "${YELLOW}⚠ Warning: Only $RUNNING_CONTAINERS/$EXPECTED_CONTAINERS containers running${NC}"
    echo "  → Check Docker logs:"
    docker-compose logs | tail -20
else
    echo -e "${GREEN}✓ All containers started successfully${NC}"
fi

echo "  → Containers running:"
docker-compose ps --format "table {{.Service}}\t{{.Status}}"
echo ""

# Step 3: Wait for Traffic Capture
echo -e "${BLUE}[Step 3/5]${NC} Capturing MQTT traffic..."
CAPTURE_DURATION=180

echo "  → Capturing for $CAPTURE_DURATION seconds..."
echo "  → Devices are publishing to MQTT brokers..."

# Monitor capture progress
for i in $(seq 1 $CAPTURE_DURATION); do
    ELAPSED=$((i))
    PERCENT=$((ELAPSED * 100 / CAPTURE_DURATION))
    echo -ne "  → Progress: [$(printf '%*s' $PERCENT | tr ' ' '=')$(printf '%*s' $((100-PERCENT)) | tr ' ' '-')] ${PERCENT}%\r"
    sleep 1
done
echo -ne "\n"

# Verify PCAP file was created
if [ -f "$CAPTURES_DIR/mqtt_capture.pcap" ]; then
    PCAP_SIZE=$(du -h "$CAPTURES_DIR/mqtt_capture.pcap" | cut -f1)
    echo -e "${GREEN}✓ Traffic captured successfully ($PCAP_SIZE)${NC}"
else
    echo -e "${RED}✗ PCAP file not created${NC}"
    docker-compose logs sniffer | tail -20
    exit 1
fi
echo ""

# Step 4: Stop Containers
echo -e "${BLUE}[Step 4/5]${NC} Stopping containers..."
docker-compose down
echo -e "${GREEN}✓ Containers stopped${NC}"
echo ""

# Step 5: Extract Features and Train Model
echo -e "${BLUE}[Step 5/5]${NC} Feature extraction and model training..."

cd "$SCRIPT_DIR"

# Check dependencies
echo "  → Checking Python dependencies..."
REQUIRED_PACKAGES=("pandas" "sklearn" "pyshark")
MISSING_PACKAGES=()

for package in "${REQUIRED_PACKAGES[@]}"; do
    python3 -c "import $package" 2>/dev/null || MISSING_PACKAGES+=("$package")
done

if [ ${#MISSING_PACKAGES[@]} -gt 0 ]; then
    echo "  → Installing missing packages: ${MISSING_PACKAGES[@]}"
    pip3 install pyshark scikit-learn pandas > /dev/null 2>&1
fi

echo -e "${GREEN}✓ Dependencies verified${NC}"

# Run feature extraction
echo "  → Extracting features from PCAP..."
python3 sniffer/feature_extractor.py

# Check if dataset was created
if [ ! -f "$CAPTURES_DIR/dataset.csv" ]; then
    echo -e "${RED}✗ Feature extraction failed${NC}"
    exit 1
fi

DATASET_SIZE=$(wc -l < "$CAPTURES_DIR/dataset.csv")
echo -e "${GREEN}✓ Dataset created with $((DATASET_SIZE-1)) samples${NC}"

# Run model training
echo "  → Training ML model..."
python3 sniffer/train_model.py

echo ""
echo "╔════════════════════════════════════════════════════════════╗"
echo "║                   Pipeline Complete!                       ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""
echo "Output files:"
echo "  📊 Dataset: $CAPTURES_DIR/dataset.csv"
echo "  📡 PCAP: $CAPTURES_DIR/mqtt_capture.pcap"
echo ""
echo "Next steps:"
echo "  1. Review classification reports in console output above"
echo "  2. Analyze feature importance from Random Forest"
echo "  3. Check dataset.csv for extracted features"
echo "  4. Experiment with model hyperparameters"
echo ""
