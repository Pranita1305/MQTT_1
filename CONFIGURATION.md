# Configuration Guide

Customize the IoT Device Identification System to your needs.

## 📱 Device Behavior Configuration

### Location: `devices/*/device.py`

Each device has two main configuration functions:

### 1. Version Profile (Publishing Behavior)

```python
def version_profile(version):
    if version == "v1":
        return 0, 2       # QoS 0, 2-second interval
    if version == "v2":
        return 1, 5       # QoS 1, 5-second interval
    return 1, 3           # QoS 1, 3-second interval
```

**Parameters:**
- **QoS**: 0 (at most once), 1 (at least once), 2 (exactly once)
- **Interval**: Seconds between messages

**Customize** by device type:
```python
def version_profile(version):
    if version == "v1":
        return 0, 1       # Very fast, no guarantee
    if version == "v2":
        return 2, 10      # Slow, guaranteed delivery
    return 1, 5
```

### 2. Topic Structure (Identification Pattern)

```python
def broker_topic(broker, version):
    if broker == "mosquitto":
        return f"hue/{broker}/{version}/light"
    if broker == "emqx":
        return f"hue/{broker}/device/{version}/light"
    if broker == "hivemq":
        return f"hue/{broker}/{version}/zone/livingroom/light"
    return f"hue/unknown/{version}/light"
```

**Format patterns:**
- `mosquitto`: `device/broker/version/sensor`
- `emqx`: `device/broker/device/version/sensor`
- `hivemq`: `device/broker/version/location/sensor`

**Example: Custom topic**
```python
return f"mydevice/{broker}/v{version}/data/stream"
```

### 3. Payload Structure

Each device publishes unique payload:

**Philips** (smart bulb):
```python
payload = {
    "state": "ON",
    "brightness": random.randint(0, 100),
    "device_version": DEVICE_VERSION,
    "broker": BROKER,
}
if DEVICE_VERSION == "v2":
    payload["mode"] = "eco"
```

**Customize** by adding fields:
```python
payload = {
    "state": "ON",
    "brightness": random.randint(0, 100),
    "color_temp": random.randint(2000, 6500),  # NEW: Color temperature
    "power_draw": random.randint(5, 20),       # NEW: Power consumption
    "device_version": DEVICE_VERSION,
    "broker": BROKER,
}
```

---

## 🔧 ML Model Configuration

### Location: `sniffer/train_model.py`

### Random Forest Hyperparameters

```python
rf = RandomForestClassifier(
    n_estimators=200,           # Number of trees
    max_depth=10,               # Maximum tree depth
    min_samples_split=5,        # Min samples to split
    class_weight="balanced",    # Handle imbalanced data
    random_state=42,
)
```

**Tuning Guide:**

| Parameter | Effect | Guidance |
|-----------|--------|----------|
| `n_estimators` | Accuracy ↑ Runtime ↑ | Start with 100-200, increase for better accuracy |
| `max_depth` | Overfitting ↑ | Increase if underfitting, decrease if overfitting |
| `min_samples_split` | Overfitting ↓ | Lower = more flexible, higher = simpler |

**Aggressive Learning**:
```python
rf = RandomForestClassifier(
    n_estimators=500,      # More trees
    max_depth=20,          # Deeper trees
    min_samples_split=2,   # More flexible
    class_weight="balanced",
    random_state=42,
)
```

**Conservative Learning**:
```python
rf = RandomForestClassifier(
    n_estimators=50,       # Fewer trees
    max_depth=5,           # Shallow trees
    min_samples_split=10,  # Less flexible
    class_weight="balanced",
    random_state=42,
)
```

### Cross-Validation

```python
skf = StratifiedKFold(n_splits=5, shuffle=True, random_state=42)
```

**Options:**
- `n_splits=3`: Faster, less reliable
- `n_splits=5`: Balanced (recommended)
- `n_splits=10`: More reliable, slower

---

## 📊 Feature Extraction Configuration

### Location: `sniffer/feature_extractor.py`

### Current Features

```python
feature_cols = [
    "topic_enc",           # MQTT topic (encoded)
    "qos",                 # Quality of Service
    "payload_enc",         # Payload type (encoded)
    "payload_len",         # Message size
    "payload_entropy",     # Payload complexity
    "topic_depth",         # Topic hierarchy level
    "inter_arrival",       # Time between messages
    "has_temperature",     # Contains "temperature"
    "has_power",           # Contains "power"
    "msg_type",            # MQTT message type
]
```

### Add New Features

**Example: Topic Keyword Detection**

```python
def has_topic_keyword(topic, keyword):
    return int(keyword.lower() in topic.lower())

# In packet processing loop:
row = {
    # ... existing features ...
    "has_device_keyword": has_topic_keyword(topic, "device"),
    "has_status_keyword": has_topic_keyword(topic, "status"),
    "has_control_keyword": has_topic_keyword(topic, "control"),
}
```

**Example: Payload Field Detection**

```python
def extract_max_value_in_payload(payload):
    try:
        data = json.loads(payload)
        numbers = [v for v in data.values() if isinstance(v, (int, float))]
        return max(numbers) if numbers else 0
    except:
        return 0

# In packet processing loop:
row = {
    # ... existing features ...
    "max_payload_value": extract_max_value_in_payload(payload),
}
```

**Example: Time-based Features**

```python
import time
from datetime import datetime

packet_times = []

# In processing loop:
if packet_times:
    current_time = float(packet.sniff_timestamp)
    time_since_start = current_time - packet_times[0]
    row["time_since_start"] = time_since_start
    
    row["avg_inter_arrival"] = time_since_start / len(packet_times)

packet_times.append(float(packet.sniff_timestamp))
```

### Update Feature List

After adding new features, update the fieldnames:

```python
fieldnames = [
    "topic",
    "device",
    "device_version",
    "broker",
    "qos",
    "payload_type",
    "payload_len",
    "payload_entropy",
    "topic_depth",
    "inter_arrival",
    "has_temperature",
    "has_power",
    "msg_type",
    "has_device_keyword",      # NEW
    "has_status_keyword",      # NEW
    "has_control_keyword",     # NEW
    "max_payload_value",       # NEW
]
```

---

## 🐳 Docker Container Configuration

### Location: `sniffer/docker-compose.yml`

### Modify Capture Duration

```yaml
sniffer:
    command: >
      sh -c "timeout 300 tcpdump -i any port 1883 -U -w /captures/mqtt_capture.pcap"
                      ↑
                Change this (seconds)
```

For different durations:
- `60`: Quick test (1 minute)
- `300`: Standard (5 minutes) - **Recommended**
- `900`: Extended (15 minutes) - **For best accuracy**

### Add New Device Configuration

```yaml
# Add to docker-compose.yml:
mydevice_mosquitto:
  build: ../devices/mydevice
  environment:
    - BROKER=mosquitto
    - DEVICE_VERSION=v1
  depends_on:
    - mosquitto
```

### Modify Broker Ports

```yaml
mosquitto:
  ports:
    - "1883:1883"  # Host Port : Container Port

emqx:
  ports:
    - "1884:1883"  # Change external port if needed

hivemq:
  ports:
    - "1885:1883"  # Change external port if needed
```

**Note:** Device code connects via service name (not port), so this doesn't affect devices.

---

## 🎯 Device Identification Strategy

### Current Approach: Topic + Payload Pattern

Each device identifies itself through:
1. **Topic prefix** (e.g., "hue/" for Philips)
2. **Payload fields** (e.g., "brightness" for Philips)
3. **Topic structure** (e.g., depth, broker name)

### Customize for Better Discrimination

**Option 1: Unique keywords**
```python
# In Philips device:
if DEVICE_VERSION == "v2":
    payload["light_mode"] = "warm"  # Unique identifier

# In feature extractor:
row["has_light_keyword"] = int("light" in payload_str)
```

**Option 2: Distinct QoS patterns**
```python
# In device.py
def version_profile(version):
    if version == "v1":
        return 0, random.uniform(1, 3)   # Random intervals
    if version == "v2":
        return 2, 5                        # Fixed interval, QoS 2
```

**Option 3: Payload encoding**
```python
# In device:
payload = {
    "type": "DEVICE_PHILIPS_V2",  # Device type encoded
    "data": {...}
}
```

---

## 📈 Performance Tuning

### Improve Accuracy

**Short term (quick wins):**
1. Increase `n_estimators` from 200 to 500
2. Add more features (see examples above)
3. Run for longer capture duration (5+ minutes)

**Medium term:**
1. Add device-specific payload variations
2. Create more distinct topic structures
3. Increase version behavioral differences (different QoS, intervals)

**Long term:**
1. Use advanced features (packet timing patterns, statistical features)
2. Implement neural networks (TensorFlow/PyTorch)
3. Use ensemble methods (stacking, boosting)

### Improve Speed

**Reduce capture time** (less data):
```bash
# In run_system.sh, change:
CAPTURE_DURATION=10  # From 30
```

**Use fewer cross-validation folds**:
```python
skf = StratifiedKFold(n_splits=3, shuffle=True, random_state=42)  # From 5
```

**Reduce model complexity**:
```python
rf = RandomForestClassifier(
    n_estimators=50,   # From 200
    max_depth=5,       # From 10
    ...
)
```

---

## 🔍 Debugging Tips

### Check Device Payload Format

```bash
# View MQTT messages:
docker-compose logs -f philips_mosquitto

# Or use MQTT client:
docker run -it --network host eclipse-mosquitto \
  mosquitto_sub -h localhost -t "hue/#" -v
```

### Verify Feature Extraction

```python
# Add debug output to feature_extractor.py:
if len(dataset) % 100 == 0:
    print(f"Processed {len(dataset)} packets...")
    print(f"Last sample: {dataset[-1]}")
```

### Analyze Model Performance

```python
# Add to train_model.py:
from sklearn.inspection import permutation_importance

importances = permutation_importance(
    model.estimators_[0],  # First base estimator
    X_test, 
    y_test,
    n_repeats=10
)

for feature, importance in zip(feature_cols, importances.importances_mean):
    print(f"{feature}: {importance:.4f}")
```

---

## 💡 Common Customizations

### Use Different ML Algorithm

```python
# In train_model.py:
from sklearn.svm import SVC
from sklearn.ensemble import AdaBoostClassifier

# Replace RandomForest:
model = MultiOutputClassifier(
    AdaBoostClassifier(n_estimators=50, random_state=42)
)
```

### Add Different Encoding

```python
# In train_model.py:
from sklearn.preprocessing import StandardScaler

X = df[feature_cols]
scaler = StandardScaler()
X = scaler.fit_transform(X)

# Now train with scaled features
rf.fit(X, y_train)
```

### Custom Stratification

```python
# Stratify by multiple columns:
X_train, X_test, y_train, y_test = train_test_split(
    X, y, 
    test_size=0.2, 
    random_state=42, 
    stratify=y[["device_enc", "version_enc"]]  # Multiple targets
)
```

---

## 📚 Next Steps

1. **Try easy changes**: Adjust capture duration, model hyperparameters
2. **Add features**: Implement new feature extraction
3. **Modify devices**: Change payload structure, topic format
4. **Experiment**: Test different ML algorithms
5. **Optimize**: Use the debugging tips to understand model behavior

**Happy experimenting!** 🚀
