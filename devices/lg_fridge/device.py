
import json
import os
import random
import time

import paho.mqtt.client as mqtt


BROKER = os.getenv("BROKER", "hivemq")
DEVICE_VERSION = os.getenv("DEVICE_VERSION", "v1")

def version_profile(version):
    if version == "v1":
        return 0, 2
    if version == "v2":
        return 1, 5
    return 1, 4


def broker_topic(broker, version):
    if broker == "mosquitto":
        return f"lg/{broker}/{version}/fridge/status"
    if broker == "emqx":
        return f"lg/{broker}/device/{version}/fridge/status"
    if broker == "hivemq":
        return f"lg/{broker}/{version}/kitchen/fridge/status"
    return f"lg/unknown/{version}/fridge/status"


def connect_with_retry(client, broker, port=1883, retries=30, retry_delay=2):
    for attempt in range(1, retries + 1):
        try:
            client.connect(broker, port, 60)
            return
        except Exception as exc:
            print(
                f"[WARN] LG connect to {broker}:{port} failed (attempt {attempt}/{retries}): {exc}"
            )
            time.sleep(retry_delay)

    raise RuntimeError(f"Unable to connect to broker {broker}:{port} after {retries} attempts")


qos, delay = version_profile(DEVICE_VERSION)
client_id = f"lg_{BROKER}_{DEVICE_VERSION}"
client = mqtt.Client(client_id=client_id, protocol=mqtt.MQTTv311)
connect_with_retry(client, BROKER)
client.loop_start()

try:
    while True:
        payload = {
            "state": "ON",
            "temp": random.randint(2, 8),
            "door": random.choice(["open", "closed"]),
            "status": "running",
            "power": random.choice(["low", "normal"]),
            "device_version": DEVICE_VERSION,
            "broker": BROKER,
        }
        
        if DEVICE_VERSION == "v2":
            payload["mode"] = "eco"

        topic = broker_topic(BROKER, DEVICE_VERSION)
        client.publish(topic, json.dumps(payload), qos=qos)
        print(f"LG[{DEVICE_VERSION}] -> {BROKER} qos={qos} delay={delay}:", payload)
        time.sleep(delay)
except KeyboardInterrupt:
    print("Shutting down...")
    client.loop_stop()
    client.disconnect()