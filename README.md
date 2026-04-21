# IoT Device Identification System using MQTT Traffic Analysis

A comprehensive machine learning system that identifies IoT devices, their versions, and MQTT brokers using **only network traffic behavior** - without relying on hardcoded labels.

## 🎯 Objective

Classify IoT devices into:
- **Device Type**: Philips (smart bulb), Xiaomi (smart device), LG (appliance), Sonoff (smart switch), Raspberry Pi (sensor)
- **Device Version**: v1, v2, v3
- **MQTT Broker**: Mosquitto, EMQX, HiveMQ

## 🏗️ System Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    IoT Device Ecosystem                      │
├─────────────────────────────────────────────────────────────┤
│                                                               │
│  IoT Devices (15 Configurations)                            │
│  ├── Philips (v1, v2, v3) x 3 brokers                       │
│  ├── Xiaomi (v1, v2, v3) x 3 brokers                        │
│  ├── LG (v1, v2, v3) x 3 brokers                            │
│  ├── Sonoff (v1, v2, v3) x 3 brokers                        │
│  └── RaspberryPi (v1, v2, v3) x 3 brokers                   │
│                                                               │
│  MQTT Brokers (3 Total)                                      │
│  ├── Mosquitto (port 1883)                                   │
│  ├── EMQX (port 1884 → 1883)                                 │
│  └── HiveMQ (port 1885 → 1883)                               │
│                                                               │
│  Network Traffic Capture                                     │
│  └── tcpdump on port 1883                                    │
│                                                               │
│  Feature Extraction                                          │
│  └── PyShark + MQTT packet analysis                          │
│                                                               │
│  Machine Learning                                            │
│  └── Random Forest + Gradient Boosting                       │
└─────────────────────────────────────────────────────────────┘
```

## 📦 Project Structure

```
Project_6th_Sem/
├── README.md                          # This file
├── run_system.sh                       # Orchestration script
│
├── brokers/
│   └── mosquitto/
│       └── mosquitto.conf              # Mosquitto configuration
│
├── devices/                             # 5 device types × 3 brokers
│   ├── philips/
│   │   ├── device.py                  # Philips smart bulb simulator
│   │   ├── Dockerfile
│   │   └── requirements.txt
│   ├── xiaomi/
│   ├── lg_fridge/
│   ├── sonoff/
│   └── raspberry_pi/
│
├── sniffer/                             # Traffic capture and analysis
│   ├── docker-compose.yml              # Orchestrates all containers
│   ├── Dockerfile                      # tcpdump container
│   ├── feature_extractor.py           # Extracts features from PCAP
│   └── train_model.py                 # ML model training
│
├── captures/                            # Generated data
│   ├── dataset.csv                     # Extracted features
│   ├── mqtt_capture.pcap               # Raw packet capture
│   └── mqtt_capture_recovered.pcap     # Backup
│
└── idc/                                 # Additional resources
```

## 🚀 Quick Start

### Prerequisites
- Docker & Docker Compose
- Python 3.9+
- Virtual environment (optional but recommended)

### Running the System

#### Option 1: Automated (Recommended)
```bash
cd Project_6th_Sem

# Make the script executable
chmod +x run_system.sh

# Run the entire pipeline
./run_system.sh
```

#### Option 2: Manual Steps

**Step 1: Start IoT Devices and Brokers**
```bash
cd sniffer
docker-compose up -d

# Verify containers are running
docker-compose ps
```

**Step 2: Wait for Traffic Generation**
The sniffer will capture traffic for 5 minutes (300 seconds). The devices continuously publish MQTT messages.

**Step 3: Extract Features**
```bash
cd ..
python sniffer/feature_extractor.py
```

**Step 4: Train Model**
```bash
python sniffer/train_model.py
```

**Step 5: Stop Containers**
```bash
cd sniffer
docker-compose down
```

## 📊 Features Extracted

The system analyzes MQTT packets and extracts the following features:

| Feature | Description | Type |
|---------|-------------|------|
| `topic` | MQTT topic string | String |
| `qos` | Quality of Service level (0, 1, 2) | Integer |
| `payload_type` | JSON or TEXT | Categorical |
| `payload_len` | Payload length in bytes | Numeric |
| `payload_entropy` | Shannon entropy of payload | Numeric |
| `topic_depth` | Number of "/" separators in topic | Numeric |
| `inter_arrival` | Time between consecutive messages (seconds) | Numeric |
| `has_temperature` | Presence of "temp" or "temperature" | Binary |
| `has_power` | Presence of "power" | Binary |
| `msg_type` | MQTT message type (1-3) | Categorical |

## 🎯 Device Behavior Patterns

### Device Identification
Each device has a unique topic prefix:
- **Philips**: `hue/...` (brightness values, state changes)
- **Xiaomi**: `miot/...` (method-based control, RPC-style)
- **LG**: `lg/...` (temperature, door status, power consumption)
- **Sonoff**: `sonoff/...` (binary switch state, power readings)
- **RaspberryPi**: `sensor/...` (temperature, humidity, power source)

### Version Differentiation
- **v1**: QoS 0, fast interval (2s)
- **v2**: QoS 1, slower interval (5s), extra fields (eco mode)
- **v3**: QoS 1, medium interval (3-4s)

### Broker-Specific Topic Structure
```
Mosquitto:     device_type/broker/version/feature
EMQX:          device_type/broker/device/version/feature
HiveMQ:        device_type/broker/version/location/feature
```

## 📈 Machine Learning Model

### Architecture
- **Algorithm**: Random Forest (primary) + Gradient Boosting (comparison)
- **Task**: Multi-output classification
  - Output 1: Device type (5 classes)
  - Output 2: Device version (3 classes)
  - Output 3: Broker type (3 classes)

### Training Configuration
- **Train/Test Split**: 80/20
- **Cross-Validation**: 5-Fold Stratified K-Fold
- **Class Weighting**: Balanced (handles imbalanced classes)
- **Random State**: 42 (reproducibility)

### Hyperparameters
```python
RandomForest:
  - n_estimators: 200
  - max_depth: 10
  - min_samples_split: 5
  - class_weight: "balanced"

GradientBoosting:
  - random_state: 42
```

## 📊 Expected Performance

### Target Metrics
- **Device Classification**: ≥ 90%
- **Version Classification**: ≥ 70%
- **Broker Classification**: ≥ 80%

### Key Insights
1. **Device Type** is most distinguishable (distinct topic patterns + payload structures)
2. **Version** classification is harder (behavioral differences are subtle)
3. **Broker** classification relies on topic structure variations

## 🔬 Feature Importance

The model reveals which features are most discriminative:

**Most Important**: `topic_enc`, `payload_len`, `qos`, `inter_arrival`
- Topic patterns strongly differentiate devices
- Message size correlates with device type
- QoS levels differ by version
- Publishing frequency varies significantly

**Moderately Important**: `payload_entropy`, `topic_depth`, `has_temperature`, `has_power`
- Entropy reflects payload structure complexity
- Topic depth indicates broker-specific formatting
- Keywords narrow down device type

**Less Important**: `payload_type`, `msg_type`
- Most devices use JSON
- MQTT message types are less variable

## 🛠️ Configuration

### Modify Device Behavior
Edit device-specific parameters in `devices/*/device.py`:

```python
def version_profile(version):
    if version == "v1":
        return 0, 2       # QoS 0, 2-second interval
    if version == "v2":
        return 1, 5       # QoS 1, 5-second interval
    return 1, 3           # QoS 1, 3-second interval

def broker_topic(broker, version):
    # Customize topic structure per broker
    if broker == "mosquitto":
        return f"device/{broker}/{version}/data"
    # ...
```

### Adjust Capture Duration
In `sniffer/docker-compose.yml`:

```yaml
command: >
  sh -c "timeout 300 tcpdump -i any port 1883 -U -w /captures/mqtt_capture.pcap"
                    ↑
                  Change 300 to desired seconds
```

### Tune ML Model
In `sniffer/train_model.py`:

```python
rf = RandomForestClassifier(
    n_estimators=300,      # Increase for better accuracy (slower training)
    max_depth=15,          # Increase to allow deeper trees
    min_samples_split=3,   # Lower to fit more details
    class_weight="balanced",
    random_state=42,
)
```

## 📋 System Requirements

### Docker Images Used
- `python:3.9` - Device containers
- `eclipse-mosquitto:2` - Mosquitto broker
- `emqx/emqx:5.8` - EMQX broker
- `hivemq/hivemq-ce:latest` - HiveMQ broker
- `ubuntu:22.04` - tcpdump container

### Python Dependencies

**Devices**: `devices/*/requirements.txt`
```
paho-mqtt==1.6.1
```

**Sniffer**: Not in docker-compose (runs on host)
```
pyshark>=0.6
scikit-learn>=1.0.0
pandas>=1.3.0
```

Install sniffer dependencies:
```bash
pip install pyshark scikit-learn pandas
```

**Note**: Ensure `tshark` is installed for PyShark:
```bash
# Ubuntu/Debian
sudo apt-get install tshark

# macOS
brew install wireshark

# Windows
# Download from https://www.wireshark.org/download/
```

## 🔍 Troubleshooting

### Issue: "No module named 'pyshark'"
**Solution**: Install PyShark and Wireshark tools
```bash
pip install pyshark
sudo apt-get install tshark  # or brew install wireshark
```

### Issue: "ValueError: y contains 1 class after sample_weight trimmed classes"
**Solution**: Already fixed! Uses StratifiedKFold for proper class distribution in each fold.

### Issue: MQTT Broker Connection Refused
**Solution**: Verify containers are running
```bash
docker-compose ps
docker-compose logs
```

### Issue: dataset.csv not created
**Solution**: Check PCAP file exists and contains MQTT packets
```bash
# List PCAP content
tshark -r captures/mqtt_capture.pcap | grep MQTT

# Verify feature extractor runs without errors
python sniffer/feature_extractor.py -v
```

### Issue: Low classification accuracy
**Solution**: 
1. Increase capture duration (more training data)
2. Add more discriminative features (expand feature extraction)
3. Increase model complexity (more estimators, deeper trees)
4. Adjust device behavior to be more distinct

## 📈 Output Examples

### Classification Report - Device

```
              precision    recall  f1-score   support

        LG       0.95      0.92      0.94        50
     Philips     0.94      0.96      0.95        48
  RaspberryPi    0.93      0.94      0.93        47
      Sonoff     0.96      0.95      0.95        46
      Xiaomi     0.92      0.94      0.93        49

    accuracy                        0.94       240
   macro avg     0.94      0.94      0.94       240
weighted avg     0.94      0.94      0.94       240
```

### 5-Fold Cross-Validation Results

```
DEVICE RF mean=0.9320 std=0.0156 | GB mean=0.9180 std=0.0203
VERSION RF mean=0.7850 std=0.0312 | GB mean=0.7620 std=0.0289
BROKER RF mean=0.8540 std=0.0245 | GB mean=0.8320 std=0.0267
```

## 🧪 Validation Strategy

The system uses multiple validation techniques:

1. **Stratified K-Fold (5-fold)**: Ensures each fold has representative class distribution
2. **Train/Test Split (80/20)**: Final evaluation on unseen data
3. **Multiple Metrics**: F1 (macro), precision, recall, accuracy
4. **Class Imbalance Handling**: Balanced class weights in Random Forest

## 📚 References

- **MQTT Specification**: http://docs.oasis-open.org/mqtt/mqtt/v3.1.1/mqtt-v3.1.1.html
- **PyShark Documentation**: https://github.com/KimiNewt/pyshark
- **Scikit-learn**: https://scikit-learn.org/
- **Broker Documentation**:
  - Mosquitto: https://mosquitto.org/
  - EMQX: https://www.emqx.io/
  - HiveMQ: https://www.hivemq.com/

## 📄 License

This project is for educational purposes.

## 🤝 Contributing

To extend this system:

1. **Add New Device Type**: Create folder in `devices/` with `device.py`, `Dockerfile`, `requirements.txt`
2. **Add New Broker**: Update `docker-compose.yml` with new broker service
3. **Add New Features**: Update `feature_extractor.py` to extract additional MQTT packet properties
4. **Improve Model**: Experiment with different algorithms in `train_model.py`

## 📧 Questions?

Refer to the troubleshooting section or examine logs:
```bash
docker-compose logs -f
```
