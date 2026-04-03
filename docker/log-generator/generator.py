"""Trulieve facility network and POS telemetry generator.

Each container instance represents one facility and generates telemetry
for N network devices and M POS terminals. POS terminals are linked to
MX gateway devices, establishing causal relationships between network
issues and transaction failures.

Logs are structured JSON printed to stdout -- the Observe Agent DaemonSet
collects them automatically.
"""

import asyncio
import hashlib
import json
import os
import random
import time
from datetime import datetime, timezone

# ---------------------------------------------------------------------------
# Environment
# ---------------------------------------------------------------------------
FACILITY_ID = os.environ["FACILITY_ID"]
FACILITY_NAME = os.environ["FACILITY_NAME"]
FACILITY_TYPE = os.environ["FACILITY_TYPE"]
FACILITY_REGION = os.environ["FACILITY_REGION"]
FACILITY_LATITUDE = float(os.environ.get("FACILITY_LATITUDE", "0"))
FACILITY_LONGITUDE = float(os.environ.get("FACILITY_LONGITUDE", "0"))
DEVICE_COUNT = int(os.environ["DEVICE_COUNT"])
POS_COUNT = int(os.environ.get("POS_COUNT", "0"))
FAULT_CONFIG_PATH = "/config/fault-state.json"
START_TIME = time.time()

# ---------------------------------------------------------------------------
# Device type definitions
# ---------------------------------------------------------------------------
DEVICE_TYPES = {
    "MX": {
        "models": ["MX68", "MX85", "MX105"],
        "firmware_versions": ["v18.107", "v18.106"],
        "role": "gateway",
    },
    "MR": {
        "models": ["MR46", "MR56", "MR78"],
        "firmware_versions": ["v30.7", "v30.6"],
        "role": "wireless",
    },
    "MS": {
        "models": ["MS120-8", "MS225-24", "MS350-48"],
        "firmware_versions": ["v15.21", "v15.20"],
        "role": "switch",
    },
    "MV": {
        "models": ["MV12", "MV22", "MV72"],
        "firmware_versions": ["v4.22", "v4.21"],
        "role": "camera",
    },
}

POS_MODELS = ["Dutchie POS", "Treez Terminal", "Flowhub Pad"]

# Healthy syslog event templates (Meraki non-RFC format)
HEALTHY_SYSLOG_TEMPLATES = [
    "type=vpn_connectivity_change vpn_type='site-to-site' peer_contact='{peer}:4500' connectivity='true'",
    "type=dhcp_offer mac={mac} ip=10.0.{subnet}.{host}",
    "type=flow_start src=10.0.{subnet}.{host} dst=203.0.113.{dst} protocol=tcp sport={sport} dport=443",
    "type=arp_resp src=10.0.{subnet}.1 mac=00:18:0A:{oui}",
]

# Degraded MX syslog event templates
DEGRADED_SYSLOG_TEMPLATES = [
    "type=vpn_connectivity_change vpn_type='site-to-site' peer_contact='{peer}:4500' connectivity='false'",
    "type=failover_event from='WAN1' to='WAN2' reason='gateway_unreachable'",
    "type=failover_event from='WAN2' to='WAN1' reason='primary_recovered'",
    "type=wan_status interface='WAN1' status='active' latency_ms={latency} loss_pct={loss}",
    "type=ip_conflict ip=10.0.{subnet}.1 mac=00:18:0A:{oui}",
]

# Transaction counter
_txn_counter = 0
_txn_counter_lock = asyncio.Lock()

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _hash_int(s: str) -> int:
    return int(hashlib.md5(s.encode()).hexdigest(), 16)


def _now_iso() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def _epoch() -> str:
    return f"{time.time():.9f}"


def _rand_mac() -> str:
    return ":".join(f"{random.randint(0, 255):02X}" for _ in range(6))


def _rand_oui() -> str:
    return ":".join(f"{random.randint(0, 255):02X}" for _ in range(3))


def _rand_ip_octet() -> int:
    return random.randint(2, 254)


def _base_event() -> dict:
    return {
        "timestamp": _now_iso(),
        "service": "trulieve-facility-health",
        "facility.id": FACILITY_ID,
        "facility.name": FACILITY_NAME,
        "facility.type": FACILITY_TYPE,
        "facility.region": FACILITY_REGION,
        "facility.latitude": FACILITY_LATITUDE,
        "facility.longitude": FACILITY_LONGITUDE,
    }


def emit(event: dict):
    print(json.dumps(event), flush=True)


def weighted_choice(choices: list[tuple[str, int]]) -> str:
    items, weights = zip(*choices)
    return random.choices(items, weights=weights, k=1)[0]


async def next_txn_id() -> str:
    global _txn_counter
    async with _txn_counter_lock:
        _txn_counter += 1
        counter = _txn_counter
    date_str = datetime.now(timezone.utc).strftime("%Y%m%d")
    return f"TXN-{FACILITY_ID}-{date_str}-{counter:05d}"


# ---------------------------------------------------------------------------
# Fault state
# ---------------------------------------------------------------------------

_fault_cache: dict = {}
_fault_cache_mtime: float = 0


def read_fault_config() -> dict:
    """Read fault config from ConfigMap volume, with caching."""
    global _fault_cache, _fault_cache_mtime
    try:
        mtime = os.path.getmtime(FAULT_CONFIG_PATH)
        if mtime != _fault_cache_mtime:
            with open(FAULT_CONFIG_PATH) as f:
                _fault_cache = json.load(f)
            _fault_cache_mtime = mtime
    except (FileNotFoundError, json.JSONDecodeError):
        _fault_cache = {
            "degraded_facilities": [],
            "fault_mode": "none",
            "affected_firmware": "",
            "flap_interval_seconds": 0,
            "affected_pos_pct": 0,
        }
    return _fault_cache


def is_facility_degraded() -> bool:
    cfg = read_fault_config()
    return FACILITY_ID in cfg.get("degraded_facilities", [])


def is_device_affected(device: dict) -> bool:
    """A device is affected when: facility degraded, device is MX, firmware matches."""
    if not is_facility_degraded():
        return False
    if device["device_type"] != "MX":
        return False
    cfg = read_fault_config()
    return device["firmware_version"] == cfg.get("affected_firmware", "")


def is_pos_affected(pos: dict, devices_by_id: dict) -> bool:
    """A POS terminal is affected when its gateway MX is affected."""
    gateway = devices_by_id.get(pos["gateway_device_id"])
    if not gateway:
        return False
    if not is_device_affected(gateway):
        return False
    cfg = read_fault_config()
    return random.random() < cfg.get("affected_pos_pct", 0.70)


def is_camera_gateway_affected(device: dict, mx_devices: list) -> bool:
    """Check if any MX gateway at this facility is affected (for cameras)."""
    if not is_facility_degraded():
        return False
    # Cameras behind affected MX show degradation
    # Use device hash to deterministically assign camera to an MX
    if not mx_devices:
        return False
    h = _hash_int(device["device_id"])
    assigned_mx = mx_devices[h % len(mx_devices)]
    return is_device_affected(assigned_mx)


# ---------------------------------------------------------------------------
# Device generation
# ---------------------------------------------------------------------------

def generate_devices(facility_id: str, device_count: int, pos_count: int):
    devices = []
    mx_count = max(1, device_count // 5)

    for i in range(device_count):
        device_id = f"MRK-{facility_id}-{i + 1:03d}"
        h = _hash_int(device_id)

        if i < mx_count:
            dtype = "MX"
        else:
            dtype = random.Random(h).choices(
                ["MR", "MS", "MV"], weights=[40, 30, 30], k=1
            )[0]

        info = DEVICE_TYPES[dtype]
        model = info["models"][h % len(info["models"])]

        if dtype == "MX":
            firmware = "v18.107" if (h % 10) < 6 else "v18.106"
        else:
            firmware = info["firmware_versions"][h % 2]

        devices.append({
            "device_id": device_id,
            "device_type": dtype,
            "model": model,
            "firmware_version": firmware,
            "role": info["role"],
        })

    # Generate POS terminals, each assigned to an MX gateway (round-robin)
    mx_devices = [d for d in devices if d["device_type"] == "MX"]
    pos_terminals = []
    for i in range(pos_count):
        pos_id = f"POS-{facility_id}-{i + 1:02d}"
        gateway = mx_devices[i % len(mx_devices)]
        h = _hash_int(pos_id)
        pos_terminals.append({
            "pos_id": pos_id,
            "gateway_device_id": gateway["device_id"],
            "gateway_firmware": gateway["firmware_version"],
            "model": POS_MODELS[h % len(POS_MODELS)],
        })

    return devices, pos_terminals


# ---------------------------------------------------------------------------
# Syslog emitters
# ---------------------------------------------------------------------------

def _fill_syslog_template(template: str) -> str:
    return template.format(
        peer=f"{random.randint(1,223)}.{random.randint(0,255)}.{random.randint(0,255)}.{random.randint(1,254)}",
        mac=_rand_mac(),
        subnet=random.randint(1, 10),
        host=_rand_ip_octet(),
        dst=random.randint(1, 254),
        sport=random.randint(30000, 65000),
        oui=_rand_oui(),
        latency=random.randint(300, 1200),
        loss=round(random.uniform(5.0, 25.0), 1),
    )


def emit_syslog(device: dict, affected: bool):
    templates = DEGRADED_SYSLOG_TEMPLATES if affected else HEALTHY_SYSLOG_TEMPLATES
    template = random.choice(templates)
    raw_msg = _fill_syslog_template(template)
    # Meraki non-RFC syslog format: epoch device_id events key=value...
    syslog_raw = f"{_epoch()} {device['device_id']} events {raw_msg}"

    # Parse event type from raw message
    event_type = ""
    for part in raw_msg.split():
        if part.startswith("type="):
            event_type = part.split("=", 1)[1]
            break

    # Parse key=value pairs
    parsed = {}
    for part in raw_msg.split():
        if "=" in part:
            k, v = part.split("=", 1)
            if k != "type":
                parsed[k] = v.strip("'")

    severity = "WARN" if affected else "INFO"
    event = _base_event()
    event.update({
        "event.type": "device.syslog",
        "device.id": device["device_id"],
        "device.type": device["device_type"],
        "device.model": device["model"],
        "device.firmware": device["firmware_version"],
        "device.role": device["role"],
        "syslog.raw": syslog_raw,
        "syslog.event_type": event_type,
        "syslog.parsed": parsed,
        "severity": severity,
    })
    emit(event)


# ---------------------------------------------------------------------------
# Device health emitters
# ---------------------------------------------------------------------------

def emit_device_health(device: dict, affected: bool):
    uptime = int(time.time() - START_TIME) + random.randint(80000, 900000)

    if affected:
        status = random.choice(["online", "alerting"])
        cpu_pct = round(random.uniform(75, 95), 1)
        memory_pct = round(random.uniform(60, 85), 1)
        wan1_status = random.choice(["active", "failed"])
        wan1_latency = random.randint(300, 1200)
        wan1_loss = round(random.uniform(5.0, 25.0), 1)
        wan1_bw = random.randint(5000, 30000)
    else:
        status = "online"
        cpu_pct = round(random.uniform(10, 45), 1)
        memory_pct = round(random.uniform(30, 60), 1)
        wan1_status = "active"
        wan1_latency = random.randint(5, 30)
        wan1_loss = round(random.uniform(0.0, 0.5), 1)
        wan1_bw = random.randint(80000, 100000)

    event = _base_event()
    event.update({
        "event.type": "device.health",
        "device.id": device["device_id"],
        "device.type": device["device_type"],
        "device.model": device["model"],
        "device.firmware": device["firmware_version"],
        "device.role": device["role"],
        "device.status": status,
        "device.uptime_seconds": uptime,
        "device.cpu_pct": cpu_pct,
        "device.memory_pct": memory_pct,
        "network.wan1_status": wan1_status,
        "network.wan1_latency_ms": wan1_latency,
        "network.wan1_loss_pct": wan1_loss,
        "network.wan1_bandwidth_kbps": wan1_bw,
        "network.wan2_status": "ready",
        "network.lan_clients": random.randint(10, 50),
        "severity": "WARN" if affected else "INFO",
    })
    emit(event)


# ---------------------------------------------------------------------------
# WAN failover emitter
# ---------------------------------------------------------------------------

def emit_wan_failover(device: dict):
    event = _base_event()
    event.update({
        "event.type": "facility.wan_failover",
        "device.id": device["device_id"],
        "device.type": device["device_type"],
        "device.firmware": device["firmware_version"],
        "failover.from_interface": "WAN1",
        "failover.to_interface": "WAN2",
        "failover.reason": "gateway_unreachable",
        "failover.duration_ms": random.randint(8000, 20000),
        "failover.affected_clients": random.randint(10, 40),
        "severity": "CRITICAL",
    })
    emit(event)


# ---------------------------------------------------------------------------
# POS transaction emitters
# ---------------------------------------------------------------------------

async def emit_transaction_success(pos: dict):
    txn_id = await next_txn_id()
    payment_method = weighted_choice([
        ("debit", 60), ("cash", 25), ("canpay", 15),
    ])
    items_count = random.randint(1, 6)
    subtotal = random.randint(1500, 25000)
    processing_ms = random.randint(400, 2500)

    # Emit pos.transaction
    event = _base_event()
    event.update({
        "event.type": "pos.transaction",
        "pos.id": pos["pos_id"],
        "pos.model": pos["model"],
        "pos.gateway_device_id": pos["gateway_device_id"],
        "transaction.id": txn_id,
        "transaction.type": "sale",
        "transaction.items_count": items_count,
        "transaction.subtotal_cents": subtotal,
        "transaction.payment_method": payment_method,
        "transaction.status": "completed",
        "transaction.processing_ms": processing_ms,
        "severity": "INFO",
    })
    emit(event)

    # Emit pos.payment_authorized after short delay
    if payment_method != "cash":
        await asyncio.sleep(random.uniform(1, 3))
        tax = int(subtotal * 0.08)
        total = subtotal + tax
        pay_event = _base_event()
        pay_event.update({
            "event.type": "pos.payment_authorized",
            "pos.id": pos["pos_id"],
            "pos.gateway_device_id": pos["gateway_device_id"],
            "transaction.id": txn_id,
            "payment.id": txn_id.replace("TXN-", "PAY-"),
            "payment.method": payment_method,
            "payment.amount_cents": total,
            "payment.tip_cents": 0,
            "payment.processor": "Hypur",
            "payment.processor_response_ms": random.randint(200, 800),
            "payment.status": "authorized",
            "severity": "INFO",
        })
        emit(pay_event)


async def emit_transaction_failed(pos: dict):
    txn_id = await next_txn_id()
    payment_method = weighted_choice([
        ("debit", 60), ("cash", 25), ("canpay", 15),
    ])
    # Cash transactions don't fail from gateway issues
    if payment_method == "cash":
        await emit_transaction_success(pos)
        return

    items_count = random.randint(1, 6)
    subtotal = random.randint(1500, 25000)

    event = _base_event()
    event.update({
        "event.type": "pos.transaction_failed",
        "pos.id": pos["pos_id"],
        "pos.model": pos["model"],
        "pos.gateway_device_id": pos["gateway_device_id"],
        "transaction.id": txn_id,
        "transaction.type": "sale",
        "transaction.items_count": items_count,
        "transaction.subtotal_cents": subtotal,
        "transaction.payment_method": payment_method,
        "transaction.status": "timeout",
        "transaction.error_code": "GATEWAY_TIMEOUT",
        "transaction.error_message": (
            f"Payment processor unreachable - gateway {pos['gateway_device_id']} "
            "WAN interface flapping, 3 retries exhausted"
        ),
        "transaction.processing_ms": 30000,
        "transaction.retry_count": 3,
        "severity": "ERROR",
    })
    emit(event)


# ---------------------------------------------------------------------------
# Camera heartbeat emitter
# ---------------------------------------------------------------------------

def emit_camera_heartbeat(device: dict, gateway_affected: bool):
    if gateway_affected:
        status = "reconnecting"
        bitrate = 0
    else:
        status = "recording"
        bitrate = random.randint(1500, 4000)

    event = _base_event()
    event.update({
        "event.type": "camera.heartbeat",
        "device.id": device["device_id"],
        "device.type": device["device_type"],
        "device.model": device["model"],
        "camera.status": status,
        "camera.stream_bitrate_kbps": bitrate,
        "camera.storage_pct": round(random.uniform(10, 80), 1),
        "camera.motion_detected": random.random() < 0.15,
        "severity": "WARN" if gateway_affected else "INFO",
    })
    emit(event)


# ---------------------------------------------------------------------------
# Async device loops
# ---------------------------------------------------------------------------

async def network_device_loop(device: dict, mx_devices: list):
    """Main loop for a single network device."""
    was_affected = False
    syslog_interval = random.uniform(30, 60)
    health_interval = 60
    syslog_timer = 0.0
    health_timer = 0.0

    while True:
        await asyncio.sleep(1)
        syslog_timer += 1
        health_timer += 1

        affected = is_device_affected(device)

        # Emit WAN failover on fault transition
        if affected and not was_affected:
            emit_wan_failover(device)
        was_affected = affected

        # Syslog events
        if syslog_timer >= syslog_interval:
            syslog_timer = 0.0
            syslog_interval = random.uniform(30, 60)
            if device["device_type"] == "MX":
                emit_syslog(device, affected)
            else:
                emit_syslog(device, False)

        # Health poll
        if health_timer >= health_interval:
            health_timer = 0.0
            if device["device_type"] == "MV":
                gw_affected = is_camera_gateway_affected(device, mx_devices)
                emit_camera_heartbeat(device, gw_affected)
            else:
                emit_device_health(device, affected)


async def pos_terminal_loop(pos: dict, devices_by_id: dict):
    """Main loop for a single POS terminal."""
    while True:
        await asyncio.sleep(1)
        # ~2% chance of transaction per tick
        if random.random() < 0.02:
            if is_pos_affected(pos, devices_by_id):
                asyncio.create_task(emit_transaction_failed(pos))
            else:
                asyncio.create_task(emit_transaction_success(pos))


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

async def main():
    print(json.dumps({
        "timestamp": _now_iso(),
        "service": "trulieve-facility-health",
        "event.type": "generator.startup",
        "facility.id": FACILITY_ID,
        "facility.name": FACILITY_NAME,
        "facility.type": FACILITY_TYPE,
        "facility.region": FACILITY_REGION,
        "device_count": DEVICE_COUNT,
        "pos_count": POS_COUNT,
        "severity": "INFO",
    }), flush=True)

    devices, pos_terminals = generate_devices(FACILITY_ID, DEVICE_COUNT, POS_COUNT)
    devices_by_id = {d["device_id"]: d for d in devices}
    mx_devices = [d for d in devices if d["device_type"] == "MX"]

    # Log device inventory
    for d in devices:
        print(json.dumps({
            "timestamp": _now_iso(),
            "service": "trulieve-facility-health",
            "event.type": "generator.device_registered",
            "facility.id": FACILITY_ID,
            "device.id": d["device_id"],
            "device.type": d["device_type"],
            "device.model": d["model"],
            "device.firmware": d["firmware_version"],
            "device.role": d["role"],
            "severity": "INFO",
        }), flush=True)

    # Log POS gateway assignments
    for p in pos_terminals:
        print(json.dumps({
            "timestamp": _now_iso(),
            "service": "trulieve-facility-health",
            "event.type": "generator.pos_assigned",
            "facility.id": FACILITY_ID,
            "pos.id": p["pos_id"],
            "pos.model": p["model"],
            "pos.gateway_device_id": p["gateway_device_id"],
            "pos.gateway_firmware": p["gateway_firmware"],
            "severity": "INFO",
        }), flush=True)

    # Start all loops
    tasks = []
    for device in devices:
        tasks.append(asyncio.create_task(
            network_device_loop(device, mx_devices)
        ))
    for pos in pos_terminals:
        tasks.append(asyncio.create_task(
            pos_terminal_loop(pos, devices_by_id)
        ))

    await asyncio.gather(*tasks)


if __name__ == "__main__":
    asyncio.run(main())
