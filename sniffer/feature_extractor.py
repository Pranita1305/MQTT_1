import csv
import json
import math
import os
import re

import pyshark

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
pcap_path = os.path.join(BASE_DIR, "captures", "mqtt_capture.pcap")

capture = pyshark.FileCapture(pcap_path, display_filter="mqtt")
dataset = []
last_timestamp = None
reserved_mqtt_fields = {
    "topic",
    "qos",
    "msgtype",
    "retain",
    "dup",
    "clientid",
    "username",
    "password",
    "length",
    "msgid",
}


def extract_layer_value(layer, field_name):
    if hasattr(layer, field_name):
        value = str(getattr(layer, field_name))
        if value and value != "None":
            return value
    return ""


def parse_int(value, default=0):
    if value is None:
        return default

    if isinstance(value, bool):
        return int(value)

    text = str(value).strip()
    if not text:
        return default

    lowered = text.lower()
    if lowered == "true":
        return 1
    if lowered == "false":
        return 0

    try:
        return int(text)
    except Exception:
        match = re.search(r"\d+", text)
        if match:
            try:
                return int(match.group(0))
            except Exception:
                return default
    return default


def extract_payload(mqtt_layer):
    for field_name in ("msg", "payload", "value", "data", "text"):
        value = extract_layer_value(mqtt_layer, field_name)
        if value:
            return value

    for field_name in getattr(mqtt_layer, "field_names", []):
        if field_name not in reserved_mqtt_fields:
            value = extract_layer_value(mqtt_layer, field_name)
            if value:
                return value

    return ""


def decode_payload(payload):
    if not payload:
        return ""

    text = payload.strip()

    if text.startswith("0x"):
        text = text[2:]

    compact_hex = re.sub(r"[^0-9a-fA-F]", "", text)
    if compact_hex and len(compact_hex) % 2 == 0 and len(compact_hex) >= 8:
        try:
            decoded = bytes.fromhex(compact_hex).decode("utf-8", errors="ignore").strip("\x00")
            if decoded and ("{" in decoded or "\"" in decoded or "device_version" in decoded):
                return decoded
        except Exception:
            pass

    return payload


def extract_from_payload(payload, key):
    if not payload:
        return "unknown"

    try:
        data = json.loads(payload)
        value = data.get(key, "unknown")
        return str(value) if value is not None else "unknown"
    except Exception:
        match = re.search(rf'"{key}"\s*:\s*"([^"]+)"', payload)
        if match:
            return match.group(1)

        match = re.search(rf"'{key}'\s*:\s*'([^']+)'", payload)
        if match:
            return match.group(1)

    return "unknown"


def extract_version(topic, payload):
    value = extract_from_payload(payload, "device_version")
    if value != "unknown":
        return value

    topic_match = re.search(r"/(v\d+)(?:/|$)", topic.lower())
    if topic_match:
        return topic_match.group(1)

    return "unknown"


def detect_device(topic, payload):
    topic = topic.lower()
    payload = payload.lower()

    if "hue" in topic or '"device":"philips"' in payload:
        return "Philips"
    if "lg" in topic or '"device":"lg"' in payload:
        return "LG"
    if "miot" in topic or '"device":"xiaomi"' in payload:
        return "Xiaomi"
    if "sonoff" in topic or '"device":"sonoff"' in payload:
        return "Sonoff"
    if "sensor" in topic or '"device":"raspberrypi"' in payload:
        return "RaspberryPi"
    return "Unknown"


def extract_broker(topic, payload):
    parts = topic.split("/")
    if len(parts) > 1:
        return parts[1]

    return extract_from_payload(payload, "broker")


def payload_type(payload):
    try:
        json.loads(payload)
        return "JSON"
    except Exception:
        return "TEXT"
    
   
def entropy(value):
    if not value:
        return 0.0

    probabilities = [float(value.count(c)) / len(value) for c in dict.fromkeys(list(value))]
    return -sum(p * math.log(p, 2) for p in probabilities if p > 0)  
    
for packet in capture:
    try:
        mqtt = packet.mqtt

        # Parse message type first so control packets can be skipped before
        # touching publish-specific fields like qos/payload.
        msg_type = parse_int(getattr(mqtt, "msgtype", None), default=-1)
        if msg_type != 3:
            continue

        topic = str(mqtt.topic) if hasattr(mqtt, "topic") else ""
        qos = parse_int(getattr(mqtt, "qos", 0), default=0)
        payload = decode_payload(extract_payload(mqtt))
        payload_str = payload.lower()
        retain = parse_int(getattr(mqtt, "retain", 0), default=0)

        if not topic and not payload:
            continue

        timestamp = float(packet.sniff_timestamp)
        inter_arrival = 0.0 if last_timestamp is None else (timestamp - last_timestamp)
        last_timestamp = timestamp

        row = {
            "topic": topic,
            "device": detect_device(topic, payload),
            "device_version": extract_version(topic, payload),
            "broker": extract_broker(topic, payload),
            "qos": qos,
            "retain": retain,
            "payload_type": payload_type(payload),
            "payload_len": len(payload),
            "payload_entropy": entropy(payload),
            "topic_depth": len(topic.split("/")) if topic else 0,
            "inter_arrival": inter_arrival,
            "has_temperature": int("temp" in payload_str or "temperature" in payload_str),
            "has_power": int("power" in payload_str),
            "msg_type": msg_type,
        }

        dataset.append(row)
        
    except Exception:
        continue
    
csv_path = os.path.join(BASE_DIR, "captures", "dataset.csv")
fieldnames = [
    "topic",
    "device",
    "device_version",
    "broker",
    "qos",
    "retain",
    "payload_type",
    "payload_len",
    "payload_entropy",
    "topic_depth",
    "inter_arrival",
    "has_temperature",
    "has_power",
    "msg_type",
]
    
with open(csv_path, "w", newline="") as f:
    writer = csv.DictWriter(f, fieldnames=fieldnames)
    writer.writeheader()
    writer.writerows(dataset)

print(f"Dataset created at {csv_path} with {len(dataset)} rows")

