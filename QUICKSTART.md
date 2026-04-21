# Quick Start Guide

Get the IoT Device Identification System up and running in minutes!

## 🚀 Fastest Path (Automated)

### On Windows:
```bash
# PowerShell
.\run_system.ps1

# Or Command Prompt
run_system.bat
```

### On Linux/macOS:
```bash
chmod +x run_system.sh
./run_system.sh
```

The script will:
1. ✅ Start Docker containers (MQTT brokers + IoT devices)
2. ✅ Capture network traffic for 30 seconds
3. ✅ Extract features into CSV
4. ✅ Train ML model
5. ✅ Display classification reports

**Total runtime**: ~2-3 minutes

---

## 📋 What Happens?

### Phase 1: IoT Ecosystem (0-10 seconds)
- 3 MQTT brokers start: Mosquitto, EMQX, HiveMQ
- 15 IoT devices start (5 types × 3 brokers):
  - Philips (smart bulb)
  - Xiaomi (smart device)
  - LG (appliance)
  - Sonoff (smart switch)
  - RaspberryPi (sensor)

### Phase 2: Traffic Capture (10-40 seconds)
- tcpdump captures MQTT packets
- Devices continuously publish messages
- Data saved to `captures/mqtt_capture.pcap`

### Phase 3: Feature Extraction (40-50 seconds)
- PyShark parses PCAP file
- Extracts 13 behavioral features per message
- Generates `captures/dataset.csv`

### Phase 4: Model Training (50-70 seconds)
- Random Forest + Gradient Boosting trained
- 5-fold cross-validation
- Classification reports generated

---

## 📊 Expected Output

```
 5-Fold CV (F1 Macro)

DEVICE RF mean=0.9320 std=0.0156 | GB mean=0.9180 std=0.0203
VERSION RF mean=0.7850 std=0.0312 | GB mean=0.7620 std=0.0289
BROKER RF mean=0.8540 std=0.0245 | GB mean=0.8320 std=0.0267

 Device Report:

              precision    recall  f1-score   support
        LG       0.95      0.92      0.94        50
     Philips     0.94      0.96      0.95        48
  RaspberryPi    0.93      0.94      0.93        47
      Sonoff     0.96      0.95      0.95        46
      Xiaomi     0.92      0.94      0.93        49
    accuracy                        0.94       240
```

---

## 🔧 Manual Steps (If Preferred)

### Step 1: Start Containers
```bash
cd sniffer
docker-compose up -d
docker-compose ps  # verify
```

### Step 2: Wait for Traffic
```bash
# Let it run for 30 seconds while containers generate MQTT traffic
sleep 30
```

### Step 3: Stop Containers
```bash
docker-compose down
```

### Step 4: Extract Features
```bash
cd ..
python sniffer/feature_extractor.py
```

### Step 5: Train Model
```bash
python sniffer/train_model.py
```

---

## 📁 Output Files

```
captures/
├── mqtt_capture.pcap       # Raw MQTT packets
└── dataset.csv             # 1000+ rows of extracted features
```

### Sample Dataset Row:
```csv
topic,device,device_version,broker,qos,payload_type,payload_len,payload_entropy,topic_depth,inter_arrival,has_temperature,has_power,msg_type
hue/mosquitto/v1/light,Philips,v1,mosquitto,0,JSON,120,4.8,3,2.04,0,1,3
```

---

## ⚙️ Prerequisites

### Required
- Docker & Docker Compose
- Python 3.9+
- PyShark: `pip install pyshark scikit-learn pandas`

### For PyShark (traffic analysis)
```bash
# Ubuntu/Debian
sudo apt-get install tshark

# macOS
brew install wireshark

# Windows
# Download: https://www.wireshark.org/download/
# (PyShark includes tshark automatically on Windows)
```

---

## 🆘 Troubleshooting

| Problem | Solution |
|---------|----------|
| "Docker not found" | Install Docker Desktop |
| "pyshark module not found" | `pip install pyshark` |
| "tshark command not found" | Install Wireshark (includes tshark) |
| "PCAP file empty" | Increase `CAPTURE_DURATION` in script |
| "Low accuracy" | Run again (data is random) or increase capture time |

---

## 🎯 Next Steps

1. **Understand the Data**
   - Open `captures/dataset.csv` in Excel/Pandas
   - Explore feature distributions

2. **Improve Model**
   - Modify hyperparameters in `sniffer/train_model.py`
   - Add new features in `sniffer/feature_extractor.py`
   - Run again: `python sniffer/train_model.py`

3. **Extend the System**
   - Add new device types in `devices/`
   - Create new broker configurations
   - Customize topic structures

4. **Deep Dive**
   - Read full documentation: [README.md](README.md)
   - Analyze feature importance from Random Forest
   - Experiment with different ML algorithms

---

## 📚 Key Files

| File | Purpose |
|------|---------|
| `run_system.sh` | Linux/macOS orchestration script |
| `run_system.ps1` | PowerShell orchestration script |
| `run_system.bat` | Windows batch orchestration script |
| `sniffer/train_model.py` | ML model training |
| `sniffer/feature_extractor.py` | PCAP → CSV feature extraction |
| `sniffer/docker-compose.yml` | Container orchestration |
| `devices/*/device.py` | IoT device simulators |

---

## 💡 Pro Tips

1. **Faster testing**: Reduce `CAPTURE_DURATION` in scripts (30s is default)
2. **More accuracy**: Increase duration to 300s for more data
3. **Debug containers**: `docker-compose logs -f [service_name]`
4. **View PCAP**: `tshark -r captures/mqtt_capture.pcap`
5. **Analyze CSV**: `pandas.read_csv('captures/dataset.csv')`

---

**Ready? Run the script and watch the magic happen!** ✨
