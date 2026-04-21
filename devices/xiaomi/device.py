
import json
import os
import random
import time

import paho.mqtt.client as mqtt


BROKER = os.getenv("BROKER", "emqx")
DEVICE_VERSION = os.getenv("DEVICE_VERSION", "v1")


def version_profile(version):
    if version == "v1":
        return 0, 2
    if version == "v2":
        return 1, 5
    return 1, 4


def broker_topic(broker, version):
    if broker == "mosquitto":
        return f"miot/{broker}/{version}/device/control"
    if broker == "emqx":
        return f"miot/{broker}/device/{version}/control"
    if broker == "hivemq":
        return f"miot/{broker}/{version}/home/device/control"
    return f"miot/unknown/{version}/device/control"


def connect_with_retry(client, broker, port=1883, retries=30, retry_delay=2):
    for attempt in range(1, retries + 1):
        try:
            client.connect(broker, port, 60)
            return
        except Exception as exc:
            print(
                f"[WARN] Xiaomi connect to {broker}:{port} failed (attempt {attempt}/{retries}): {exc}"
            )
            time.sleep(retry_delay)

    raise RuntimeError(f"Unable to connect to broker {broker}:{port} after {retries} attempts")


qos, delay = version_profile(DEVICE_VERSION)
client_id = f"xiaomi_{BROKER}_{DEVICE_VERSION}"
client = mqtt.Client(client_id=client_id, protocol=mqtt.MQTTv311)
connect_with_retry(client, BROKER)
client.loop_start()

try:
    while True:
        payload = {
            "state": "ON",
            "id": random.randint(1000, 9999),
            "method": "set_power",
            "params": [random.choice(["on", "off"])],
            "device_version": DEVICE_VERSION,
            "broker": BROKER,
        }
        
        if DEVICE_VERSION == "v2":
            payload["mode"] = "eco"

        topic = broker_topic(BROKER, DEVICE_VERSION)
        client.publish(topic, json.dumps(payload), qos=qos)
        print(f"Xiaomi[{DEVICE_VERSION}] -> {BROKER} qos={qos} delay={delay}:", payload)
        time.sleep(delay)
except KeyboardInterrupt:
    print("Shutting down...")
    client.loop_stop()
    client.disconnect()