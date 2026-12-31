"""Privileged root-owned Hotspot controller daemon (nixos-hotspotd)."""

from __future__ import annotations

import argparse
import json
import math
import os
import pwd
import re
import shutil
import signal
import socket
import struct
import subprocess
import sys
import threading
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

sys.path.insert(0, str(Path(__file__).resolve().parent))

from hotspot_common import (  # noqa: E402
    DEFAULT_DHCP_END,
    DEFAULT_DHCP_START,
    DEFAULT_GATEWAY,
    DEFAULT_IP_FORWARD_PATH,
    DEFAULT_SOCKET_PATH,
    DEFAULT_STATE_DIR,
    DEFAULT_SUBNET,
    ValidationError,
    build_status,
    validate_config,
)

WPA_BUS = "fi.w1.wpa_supplicant1"
WPA_ROOT = "/fi/w1/wpa_supplicant1"
WPA_IFACE = "fi.w1.wpa_supplicant1.Interface"
WPA_P2P = "fi.w1.wpa_supplicant1.Interface.P2PDevice"

CHAIN_IN = "nixos-hotspot-in"
CHAIN_FWD = "nixos-hotspot-fwd"
CHAIN_NAT = "nixos-hotspot-nat"
VALID_MODES = ("p2p-go", "ap")


class HotspotError(RuntimeError):
    """Raised when a Hotspot backend operation fails."""


@dataclass
class HotspotState:
    state: str = "off"
    config: dict[str, Any] = field(default_factory=dict)
    mode: str | None = None
    go_iface: str | None = None
    ap_iface: str | None = None
    go_obj_path: str | None = None
    p2p_parent_path: str | None = None
    sta_iface: str | None = None
    pg_path: str | None = None
    uplink: str | None = None
    uplink_type: str | None = None
    frequency: int | None = None
    dnsmasq_proc: subprocess.Popen[str] | None = None
    hostapd_proc: subprocess.Popen[str] | None = None
    hostapd_conf_path: Path | None = None
    iptables_applied: bool = False
    saved_ip_forward: str | None = None
    clients: list[dict[str, Any]] = field(default_factory=list)
    idle_since: float | None = None
    idle_seconds_remaining: int | None = None
    error: str | None = None


def _run(
    cmd: list[str],
    *,
    check: bool = True,
    timeout: float = 15.0,
) -> subprocess.CompletedProcess[str]:
    try:
        proc = subprocess.run(
            cmd,
            shell=False,
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
    except OSError as exc:
        if check:
            raise HotspotError(f"Failed to execute {cmd[0]}: {exc}") from exc
        return subprocess.CompletedProcess(cmd, 127, "", str(exc))
    if check and proc.returncode != 0:
        msg = (proc.stderr or proc.stdout or f"exit {proc.returncode}").strip()
        raise HotspotError(f"{cmd[0]} failed: {msg}")
    return proc


def _busctl_json(args: list[str], *, check: bool = True) -> Any:
    proc = _run(["busctl", "--json=short", *args], check=check)
    if proc.returncode != 0:
        return None
    out = proc.stdout.strip()
    if not out:
        return None
    return json.loads(out)


def _busctl_call_value(res: Any) -> str | None:
    """Extract the first scalar output value from `busctl --json=short call`."""
    if not isinstance(res, dict) or "data" not in res:
        return None
    data = res["data"]
    if isinstance(data, list):
        return str(data[0]) if data else None
    return str(data) if data is not None else None


def _parse_iw_dev() -> list[dict[str, str]]:
    proc = _run(["iw", "dev"], check=False)
    if proc.returncode != 0:
        return []
    items: list[dict[str, str]] = []
    cur: dict[str, str] | None = None
    for raw in proc.stdout.splitlines():
        line = raw.strip()
        if line.startswith("Interface "):
            if cur:
                items.append(cur)
            cur = {"ifname": line.split()[1]}
        elif line.startswith("Unnamed/non-netdev interface"):
            if cur:
                items.append(cur)
            cur = {"ifname": ""}
        elif cur is not None:
            if line.startswith("addr "):
                cur["addr"] = line.split()[1]
            elif line.startswith("type "):
                cur["type"] = line.split()[1]
            elif line.startswith("ssid "):
                cur["ssid"] = line[5:].strip()
    if cur:
        items.append(cur)
    return items


def _find_sta_and_p2p_mac(devs: list[dict[str, str]]) -> tuple[str | None, str | None]:
    sta_iface = None
    p2p_mac = None
    sta_mac = None
    for d in devs:
        dtype = d.get("type", "")
        if dtype == "P2P-device" and d.get("addr"):
            p2p_mac = d["addr"]
        elif dtype == "managed" and d.get("ifname"):
            sta_iface = d["ifname"]
            if d.get("addr"):
                sta_mac = d["addr"]
    return sta_iface, (p2p_mac or sta_mac)


def _classify_uplink(ifname: str | None, sta_iface: str | None) -> str | None:
    if not ifname:
        return None
    lower = ifname.lower()
    if lower == "cloudflarewarp" or lower.startswith(("tun", "wg", "warp")):
        return "vpn"
    if (sta_iface and ifname == sta_iface) or lower.startswith("wl"):
        return "wifi"
    if lower.startswith(("en", "eth")):
        return "ethernet"
    return "other"


def detect_uplink(sta_iface: str | None = None) -> tuple[str | None, str | None]:
    proc = _run(["ip", "-j", "route", "get", "1.1.1.1"], check=False)
    if proc.returncode == 0 and proc.stdout.strip():
        try:
            routes = json.loads(proc.stdout)
            if isinstance(routes, list) and routes and routes[0].get("dev"):
                dev = str(routes[0]["dev"])
                return dev, _classify_uplink(dev, sta_iface)
        except json.JSONDecodeError:
            pass
    proc2 = _run(["ip", "-j", "route", "show", "default"], check=False)
    if proc2.returncode == 0 and proc2.stdout.strip():
        try:
            routes = json.loads(proc2.stdout)
            if isinstance(routes, list) and routes and routes[0].get("dev"):
                dev = str(routes[0]["dev"])
                return dev, _classify_uplink(dev, sta_iface)
        except json.JSONDecodeError:
            pass
    return None, None


def parse_station_dump(text: str) -> list[str]:
    macs: list[str] = []
    seen: set[str] = set()
    for raw in text.splitlines():
        m = re.match(r"^\s*Station\s+([0-9a-fA-F:]{17})\b", raw)
        if not m:
            continue
        mac = m.group(1).lower()
        if mac not in seen:
            seen.add(mac)
            macs.append(mac)
    return macs


def parse_dnsmasq_leases(text: str) -> dict[str, dict[str, str]]:
    leases: dict[str, dict[str, str]] = {}
    for raw in text.splitlines():
        parts = raw.split()
        if len(parts) < 4:
            continue
        mac = parts[1].lower()
        ip = parts[2]
        hostname = "" if parts[3] == "*" else parts[3]
        leases[mac] = {"ip": ip, "hostname": hostname}
    return leases


def merge_clients(
    station_macs: list[str],
    leases: dict[str, dict[str, str]],
) -> list[dict[str, str]]:
    clients: list[dict[str, str]] = []
    seen: set[str] = set()
    for raw_mac in station_macs:
        mac = raw_mac.lower()
        if mac in seen:
            continue
        seen.add(mac)
        lease = leases.get(mac, {})
        clients.append(
            {
                "mac": mac,
                "ip": lease.get("ip", ""),
                "hostname": lease.get("hostname", ""),
            }
        )
    return clients


def _parse_iw_list(iw_text: str) -> dict[str, Any]:
    band1_freqs: list[tuple[int, int, str]] = []
    band2_freqs: list[tuple[int, int, str]] = []
    supported_modes: set[str] = set()
    combinations: list[dict[str, Any]] = []

    section = ""
    current_band = 0
    current_combo_lines: list[str] = []
    freq_re = re.compile(r"\*\s+(\d+)(?:\.\d+)?\s+MHz\s+\[(\d+)\](.*)")
    chan_limit_re = re.compile(r"#channels\s*<=\s*(\d+)")
    group_re = re.compile(r"#\{\s*([^}]+)\s*\}")

    def _flush_combo() -> None:
        if not current_combo_lines:
            return
        text = " ".join(current_combo_lines)
        current_combo_lines.clear()
        types: set[str] = set()
        for grp in group_re.findall(text):
            for item in grp.split(","):
                tok = item.strip()
                if tok:
                    types.add(tok)
        m_ch = chan_limit_re.search(text)
        max_channels = int(m_ch.group(1)) if m_ch else 1
        if types:
            combinations.append({"types": types, "maxChannels": max_channels})

    for raw in iw_text.splitlines():
        stripped = raw.strip()
        if not stripped:
            continue
        if stripped.startswith("Supported interface modes:"):
            _flush_combo()
            section = "modes"
            current_band = 0
            continue
        if stripped.startswith("Band 1:"):
            _flush_combo()
            section = "band"
            current_band = 1
            continue
        if stripped.startswith("Band 2:"):
            _flush_combo()
            section = "band"
            current_band = 2
            continue
        if stripped.startswith("Band 4:"):
            _flush_combo()
            section = "other"
            current_band = 0
            continue
        if stripped.startswith("valid interface combinations:"):
            _flush_combo()
            section = "combos"
            current_band = 0
            continue
        if section == "modes":
            if stripped.startswith("* "):
                supported_modes.add(stripped[2:].strip())
            else:
                section = ""
            continue
        if section == "band" and current_band in (1, 2):
            m = freq_re.match(stripped)
            if m:
                entry = (int(m.group(1)), int(m.group(2)), m.group(3))
                if current_band == 1:
                    band1_freqs.append(entry)
                else:
                    band2_freqs.append(entry)
            continue
        if section == "combos":
            if stripped.startswith("* #"):
                _flush_combo()
                current_combo_lines.append(stripped)
            elif current_combo_lines and (
                raw.startswith(("\t\t   ", "\t\t\t", "    ")) or "total" in stripped or "#channels" in stripped
            ):
                current_combo_lines.append(stripped)
            else:
                _flush_combo()
                section = ""

    _flush_combo()
    return {
        "band1": band1_freqs,
        "band2": band2_freqs,
        "supportedModes": supported_modes,
        "combinations": combinations,
    }


def probe_capabilities(default_max_clients: int = 8) -> dict[str, Any]:
    devs = _parse_iw_dev()
    sta_iface, _ = _find_sta_and_p2p_mac(devs)
    uplink, uplink_type = detect_uplink(sta_iface)
    sta_connected = sta_iface is not None and any(
        bool(d.get("ssid")) for d in devs if d.get("ifname") == sta_iface
    )
    concurrent_required = sta_connected or (uplink_type == "wifi")

    proc = _run(["iw", "list"], check=False)
    iw_text = proc.stdout if proc.returncode == 0 else ""
    parsed = _parse_iw_list(iw_text)
    band1_freqs = parsed["band1"]
    band2_freqs = parsed["band2"]
    supported_modes: set[str] = parsed["supportedModes"]
    combinations: list[dict[str, Any]] = parsed["combinations"]

    def _pick_usable(entries: list[tuple[int, int, str]], prefer_chan: int) -> tuple[int, int] | None:
        usable = [
            (f, c)
            for (f, c, flags) in entries
            if "disabled" not in flags and "no IR" not in flags and "radar detection" not in flags
        ]
        for f, c in usable:
            if c == prefer_chan:
                return f, c
        return usable[0] if usable else None

    b24 = _pick_usable(band1_freqs, 6)
    b5 = _pick_usable(band2_freqs, 36)

    if b24:
        band24_cap = {"available": True, "frequency": b24[0], "channel": b24[1], "reason": None}
    else:
        band24_cap = {
            "available": False,
            "frequency": None,
            "channel": None,
            "reason": "No usable 2.4 GHz channel available for hotspot operation.",
        }

    if b5:
        band5_cap = {"available": True, "frequency": b5[0], "channel": b5[1], "reason": None}
    elif band2_freqs and all("no IR" in fl or "disabled" in fl for _, _, fl in band2_freqs):
        band5_cap = {
            "available": False,
            "frequency": None,
            "channel": None,
            "reason": "5 GHz hotspot unavailable: all channels are marked 'no IR' by firmware regulatory policy.",
        }
    elif band2_freqs and any("no IR" in fl for _, _, fl in band2_freqs):
        band5_cap = {
            "available": False,
            "frequency": None,
            "channel": None,
            "reason": "5 GHz hotspot unavailable: channels are marked 'no IR' by firmware regulatory policy.",
        }
    else:
        band5_cap = {
            "available": False,
            "frequency": None,
            "channel": None,
            "reason": "5 GHz hotspot unavailable on this wireless adapter.",
        }

    combo_types = set().union(*(c["types"] for c in combinations)) if combinations else set()
    has_p2p_go = ("P2P-GO" in supported_modes) or ("P2P-GO" in combo_types)
    has_ap = ("AP" in supported_modes) or ("AP" in combo_types)
    hostapd_available = shutil.which("hostapd") is not None

    if combinations:
        concurrent_p2p_ok = any("managed" in c["types"] and "P2P-GO" in c["types"] for c in combinations)
    else:
        concurrent_p2p_ok = has_p2p_go

    modes: list[str] = []
    if concurrent_required:
        if has_p2p_go and concurrent_p2p_ok:
            modes.append("p2p-go")
    else:
        if has_ap and hostapd_available:
            modes.append("ap")
        if has_p2p_go:
            modes.append("p2p-go")

    supported = bool(modes) and band24_cap["available"]
    open_ok = "ap" in modes
    open_cap = (
        {"available": True, "reason": None}
        if open_ok
        else {
            "available": False,
            "reason": "Open mode is unavailable with Wi-Fi Direct (P2P-GO); disconnect Wi-Fi for Ethernet AP or use WPA2/WPA3.",
        }
    )

    return {
        "supported": supported,
        "modes": modes,
        "bands": {
            "2.4ghz": band24_cap,
            "5ghz": band5_cap,
        },
        "security": {
            "wpa2-psk": {"available": True, "reason": None},
            "wpa2-wpa3-mixed": {"available": True, "reason": None},
            "wpa3-sae": {"available": True, "reason": None},
            "open": open_cap,
        },
        "uplink": {
            "interface": uplink,
            "type": uplink_type,
            "concurrentRequired": concurrent_required,
        },
        "maxClientsRange": {"min": 1, "max": 16, "default": default_max_clients},
    }


def select_mode(caps: dict[str, Any], requested_mode: str | None = None) -> str:
    modes: list[str] = list(caps.get("modes") or [])
    concurrent = bool((caps.get("uplink") or {}).get("concurrentRequired"))
    if requested_mode is not None:
        if requested_mode not in VALID_MODES:
            raise HotspotError(f"Invalid hotspot mode: {requested_mode!r}.")
        if requested_mode not in modes:
            avail = ", ".join(modes) if modes else "none"
            raise HotspotError(f"Mode '{requested_mode}' is unavailable (available: {avail}).")
        return requested_mode
    if not modes:
        raise HotspotError("No supported wireless hotspot mode available on this adapter.")
    if concurrent:
        if "p2p-go" in modes:
            return "p2p-go"
        raise HotspotError("Concurrent Wi-Fi hotspot requires P2P-GO, which is unavailable on this adapter.")
    return "ap" if "ap" in modes else modes[0]


def _build_hostapd_config(cfg: dict[str, Any], ap_iface: str, channel: int) -> str:
    hw_mode = "a" if cfg["band"] == "5ghz" else "g"
    lines = [
        f"interface={ap_iface}",
        "driver=nl80211",
        f"ssid={cfg['ssid']}",
        f"hw_mode={hw_mode}",
        f"channel={channel}",
        "ieee80211n=1",
        "wmm_enabled=1",
        f"max_num_sta={cfg['maxClients']}",
        "auth_algs=1",
    ]
    sec = cfg["security"]
    if sec == "wpa2-psk":
        lines.extend(
            [
                "wpa=2",
                "wpa_key_mgmt=WPA-PSK",
                "rsn_pairwise=CCMP",
                f"wpa_passphrase={cfg['password']}",
            ]
        )
    elif sec == "wpa2-wpa3-mixed":
        lines.extend(
            [
                "wpa=2",
                "wpa_key_mgmt=WPA-PSK SAE",
                "rsn_pairwise=CCMP",
                "ieee80211w=1",
                f"wpa_passphrase={cfg['password']}",
            ]
        )
    elif sec == "wpa3-sae":
        lines.extend(
            [
                "wpa=2",
                "wpa_key_mgmt=SAE",
                "rsn_pairwise=CCMP",
                "ieee80211w=2",
                f"sae_password={cfg['password']}",
            ]
        )
    return "\n".join(lines) + "\n"


def _write_secret_file(path: Path, content: str) -> None:
    if path.is_symlink():
        raise HotspotError(f"Refusing to write symlink file: {path}")
    fd = os.open(str(path), os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    try:
        os.fchmod(fd, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(content)
            f.flush()
    except Exception:
        path.unlink(missing_ok=True)
        raise


def _find_p2p_parent_path(sta_iface: str | None) -> str:
    data = _busctl_json(["get-property", WPA_BUS, WPA_ROOT, WPA_BUS, "Interfaces"])
    ifaces = data.get("data", []) if isinstance(data, dict) else []
    fallback = None
    for obj in ifaces:
        info = _busctl_json(["get-property", WPA_BUS, obj, WPA_IFACE, "Ifname"], check=False)
        ifname = info.get("data", "") if isinstance(info, dict) else ""
        if ifname.startswith("p2p-dev-"):
            return obj
        if sta_iface and ifname == sta_iface:
            fallback = obj
        elif fallback is None and ifname and not ifname.startswith("p2p-"):
            fallback = obj
    if fallback:
        return fallback
    raise HotspotError("No suitable wpa_supplicant P2P interface found.")


def _build_persistent_group_args(cfg: dict[str, Any], bssid: str) -> list[str]:
    entries: list[tuple[str, str, str]] = [
        ("ssid", "s", cfg["ssid"]),
        ("bssid", "s", bssid),
        ("mode", "u", "3"),
    ]
    sec = cfg["security"]
    if sec == "wpa2-psk":
        entries.extend(
            [
                ("key_mgmt", "s", "WPA-PSK"),
                ("proto", "s", "RSN"),
                ("psk", "s", cfg["password"]),
            ]
        )
    elif sec == "wpa2-wpa3-mixed":
        entries.extend(
            [
                ("key_mgmt", "s", "WPA-PSK SAE"),
                ("proto", "s", "RSN"),
                ("ieee80211w", "u", "1"),
                ("psk", "s", cfg["password"]),
            ]
        )
    elif sec == "wpa3-sae":
        entries.extend(
            [
                ("key_mgmt", "s", "SAE"),
                ("proto", "s", "RSN"),
                ("ieee80211w", "u", "2"),
                ("psk", "s", cfg["password"]),
            ]
        )
    elif sec == "open":
        entries.append(("key_mgmt", "s", "NONE"))

    args: list[str] = ["a{sv}", str(len(entries))]
    for key, sig, val in entries:
        args.extend([key, sig, val])
    return args


class HotspotController:
    def __init__(
        self,
        daemon_cfg: dict[str, Any],
        *,
        clock: Any = None,
        idle_poll_interval: float | None = None,
        station_dump_fn: Any = None,
    ) -> None:
        self.cfg = daemon_cfg
        self.state_dir = Path(daemon_cfg.get("stateDir", DEFAULT_STATE_DIR))
        self.lease_file = self.state_dir / "dnsmasq.leases"
        self.ip_forward_path = Path(daemon_cfg.get("ipForwardPath", DEFAULT_IP_FORWARD_PATH))
        self.subnet = str(daemon_cfg.get("subnet", DEFAULT_SUBNET))
        self.gateway = str(daemon_cfg.get("gateway", DEFAULT_GATEWAY))
        self.dhcp_start = str(daemon_cfg.get("dhcpStart", DEFAULT_DHCP_START))
        self.dhcp_end = str(daemon_cfg.get("dhcpEnd", DEFAULT_DHCP_END))
        self.default_max_clients = int(daemon_cfg.get("defaultMaxClients", 8))
        self.clock = clock or time.monotonic
        self.idle_poll_interval = (
            float(idle_poll_interval)
            if idle_poll_interval is not None
            else float(daemon_cfg.get("idlePollInterval", 1.0))
        )
        self.station_dump_fn = station_dump_fn
        self.lock = threading.Lock()
        self.rt = HotspotState()
        self._stop_monitor = threading.Event()
        self._monitor_thread: threading.Thread | None = None
        self.state_dir.mkdir(parents=True, exist_ok=True)

    def _read_clients_locked(self) -> list[dict[str, str]]:
        iface = self.rt.ap_iface or self.rt.go_iface
        if not iface:
            return []
        if self.station_dump_fn is not None:
            station_text = self.station_dump_fn(iface)
        else:
            proc = _run(["iw", "dev", iface, "station", "dump"], check=False)
            station_text = proc.stdout if proc.returncode == 0 else ""
        station_macs = parse_station_dump(station_text)
        lease_text = ""
        if self.lease_file.is_file():
            try:
                lease_text = self.lease_file.read_text(encoding="utf-8")
            except OSError:
                lease_text = ""
        leases = parse_dnsmasq_leases(lease_text)
        return merge_clients(station_macs, leases)

    def _open_log_file(self, name: str):
        path = self.state_dir / name
        self.state_dir.mkdir(parents=True, exist_ok=True)
        fd = os.open(str(path), os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        return os.fdopen(fd, "w", encoding="utf-8"), path

    @staticmethod
    def _read_log_tail(path: Path, max_bytes: int = 4096) -> str:
        try:
            if not path.is_file():
                return ""
            data = path.read_bytes()
            return data[-max_bytes:].decode("utf-8", errors="replace").strip()
        except OSError:
            return ""

    def _refresh_clients_and_idle_locked(self) -> bool:
        if self.rt.state != "on":
            self.rt.clients = []
            self.rt.idle_since = None
            self.rt.idle_seconds_remaining = None
            return False

        # Detect unexpected mid-session child exit instead of silently staying "on"
        for label, proc, log_name in (
            ("dnsmasq", self.rt.dnsmasq_proc, "dnsmasq.log"),
            ("hostapd", self.rt.hostapd_proc, "hostapd.log"),
        ):
            if proc is not None and proc.poll() is not None:
                detail = self._read_log_tail(self.state_dir / log_name) or f"exit {proc.returncode}"
                self._teardown_locked()
                self.rt.state = "error"
                self.rt.error = f"{label} exited unexpectedly: {detail}"
                self.rt.clients = []
                self.rt.idle_since = None
                self.rt.idle_seconds_remaining = None
                return False

        clients = self._read_clients_locked()
        self.rt.clients = clients
        auto_off_enabled = bool(self.rt.config.get("autoOffEnabled", True))
        auto_off_seconds = int(self.rt.config.get("autoOffSeconds", 300))

        if clients or not auto_off_enabled:
            self.rt.idle_since = None
            self.rt.idle_seconds_remaining = None
            return False

        now = float(self.clock())
        if self.rt.idle_since is None:
            self.rt.idle_since = now
        elapsed = max(0.0, now - self.rt.idle_since)
        if elapsed >= auto_off_seconds:
            self.rt.idle_seconds_remaining = 0
            return True
        self.rt.idle_seconds_remaining = max(1, int(math.ceil(auto_off_seconds - elapsed)))
        return False

    def tick_idle(self) -> bool:
        with self.lock:
            should_stop = self._refresh_clients_and_idle_locked()
            if not should_stop:
                return False
            self.rt.state = "stopping"
            self._teardown_locked()
            self.rt.state = "off"
            self.rt.error = None
            return True

    def _monitor_loop(self) -> None:
        interval = max(0.05, self.idle_poll_interval)
        while not self._stop_monitor.wait(interval):
            try:
                self.tick_idle()
            except Exception:
                pass

    def start_monitor(self) -> None:
        if self._monitor_thread is not None and self._monitor_thread.is_alive():
            return
        self._stop_monitor.clear()
        self._monitor_thread = threading.Thread(
            target=self._monitor_loop,
            name="hotspot-idle-monitor",
            daemon=True,
        )
        self._monitor_thread.start()

    def stop_monitor(self) -> None:
        self._stop_monitor.set()
        thread = self._monitor_thread
        if thread is not None and thread.is_alive():
            thread.join(timeout=2.0)
        self._monitor_thread = None

    def _status_dict(self, cfg_override: dict[str, Any] | None = None) -> dict[str, Any]:
        cfg = self.rt.config or cfg_override or {}
        return build_status(
            state=self.rt.state,
            config=cfg,
            mode=self.rt.mode,
            interface=self.rt.ap_iface or self.rt.go_iface,
            uplink=self.rt.uplink,
            uplink_type=self.rt.uplink_type,
            gateway=self.gateway,
            subnet=self.subnet,
            frequency=self.rt.frequency,
            clients=list(self.rt.clients),
            idle_seconds_remaining=self.rt.idle_seconds_remaining,
            error=self.rt.error,
        )

    def _cleanup_iptables(self) -> None:
        # Remove jump rules first, then flush & delete chains (ignore missing).
        for table, parent, chain in (
            ("filter", "INPUT", CHAIN_IN),
            ("filter", "FORWARD", CHAIN_FWD),
            ("nat", "POSTROUTING", CHAIN_NAT),
        ):
            base = ["iptables"] + (["-t", table] if table != "filter" else [])
            _run([*base, "-D", parent, "-j", chain], check=False)
            _run([*base, "-F", chain], check=False)
            _run([*base, "-X", chain], check=False)
        self.rt.iptables_applied = False

    def _apply_iptables(self, go_iface: str, uplink: str) -> None:
        self._cleanup_iptables()
        cmds = [
            ["iptables", "-N", CHAIN_IN],
            ["iptables", "-A", CHAIN_IN, "-i", go_iface, "-p", "udp", "--dport", "67", "-j", "ACCEPT"],
            ["iptables", "-A", CHAIN_IN, "-i", go_iface, "-p", "udp", "--dport", "53", "-j", "ACCEPT"],
            ["iptables", "-A", CHAIN_IN, "-i", go_iface, "-p", "tcp", "--dport", "53", "-j", "ACCEPT"],
            ["iptables", "-I", "INPUT", "1", "-j", CHAIN_IN],
            ["iptables", "-N", CHAIN_FWD],
            ["iptables", "-A", CHAIN_FWD, "-i", go_iface, "-o", uplink, "-j", "ACCEPT"],
            [
                "iptables",
                "-A",
                CHAIN_FWD,
                "-i",
                uplink,
                "-o",
                go_iface,
                "-m",
                "conntrack",
                "--ctstate",
                "ESTABLISHED,RELATED",
                "-j",
                "ACCEPT",
            ],
            ["iptables", "-I", "FORWARD", "1", "-j", CHAIN_FWD],
            ["iptables", "-t", "nat", "-N", CHAIN_NAT],
            [
                "iptables",
                "-t",
                "nat",
                "-A",
                CHAIN_NAT,
                "-s",
                self.subnet,
                "-o",
                uplink,
                "-j",
                "MASQUERADE",
            ],
            ["iptables", "-t", "nat", "-I", "POSTROUTING", "1", "-j", CHAIN_NAT],
        ]
        self.rt.iptables_applied = True
        for cmd in cmds:
            _run(cmd, check=True)

    def _teardown_locked(self) -> None:
        # 1. Stop dnsmasq
        proc = self.rt.dnsmasq_proc
        self.rt.dnsmasq_proc = None
        if proc is not None:
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=4)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait(timeout=2)
            if proc.stderr is not None:
                proc.stderr.close()
        (self.state_dir / "dnsmasq.pid").unlink(missing_ok=True)
        (self.state_dir / "dnsmasq.log").unlink(missing_ok=True)
        self.lease_file.unlink(missing_ok=True)

        # 2. Stop hostapd and remove secret config
        hproc = self.rt.hostapd_proc
        self.rt.hostapd_proc = None
        if hproc is not None:
            if hproc.poll() is None:
                hproc.terminate()
                try:
                    hproc.wait(timeout=4)
                except subprocess.TimeoutExpired:
                    hproc.kill()
                    hproc.wait(timeout=2)
            if hproc.stderr is not None:
                hproc.stderr.close()
        (self.state_dir / "hostapd.pid").unlink(missing_ok=True)
        (self.state_dir / "hostapd.log").unlink(missing_ok=True)
        if self.rt.hostapd_conf_path is not None:
            self.rt.hostapd_conf_path.unlink(missing_ok=True)
            self.rt.hostapd_conf_path = None
        (self.state_dir / "hostapd.conf").unlink(missing_ok=True)

        # 3. Remove iptables chains
        self._cleanup_iptables()

        # 4. Restore ip_forward
        if self.rt.saved_ip_forward is not None:
            try:
                self.ip_forward_path.write_text(f"{self.rt.saved_ip_forward}\n", encoding="utf-8")
            except OSError:
                pass
            self.rt.saved_ip_forward = None

        # 5. Tear down virtual AP interface (NEVER touch STA interface!)
        ap_iface = self.rt.ap_iface
        sta_iface = self.rt.sta_iface
        if ap_iface and ap_iface != sta_iface:
            _run(["iw", "dev", ap_iface, "del"], check=False)
        self.rt.ap_iface = None

        # 6. Tear down P2P-GO interface (NEVER touch STA interface!)
        go_iface = self.rt.go_iface
        go_obj = self.rt.go_obj_path
        if go_iface and go_iface != sta_iface and go_iface.startswith("p2p-"):
            if not go_obj:
                res = _busctl_json(
                    ["call", WPA_BUS, WPA_ROOT, WPA_BUS, "GetInterface", "s", go_iface],
                    check=False,
                )
                go_obj = _busctl_call_value(res)
            if go_obj:
                _busctl_json(["call", WPA_BUS, go_obj, WPA_P2P, "Disconnect"], check=False)
                _run(["busctl", "call", WPA_BUS, WPA_ROOT, WPA_BUS, "RemoveInterface", "o", go_obj], check=False)
        self.rt.go_iface = None
        self.rt.go_obj_path = None

        # 7. Remove persistent group we created
        if self.rt.pg_path and self.rt.p2p_parent_path:
            _run(
                [
                    "busctl",
                    "call",
                    WPA_BUS,
                    self.rt.p2p_parent_path,
                    WPA_P2P,
                    "RemovePersistentGroup",
                    "o",
                    self.rt.pg_path,
                ],
                check=False,
            )
        self.rt.pg_path = None
        self.rt.p2p_parent_path = None
        self.rt.mode = None
        self.rt.frequency = None
        self.rt.uplink = None
        self.rt.uplink_type = None
        self.rt.clients = []
        self.rt.idle_since = None
        self.rt.idle_seconds_remaining = None

    def _start_p2p_go_locked(
        self,
        cfg: dict[str, Any],
        before_ifaces: set[str],
        sta_iface: str | None,
        bssid: str | None,
        freq: int,
    ) -> str:
        if not bssid:
            raise HotspotError("Unable to determine wireless P2P device MAC address.")
        parent_path = _find_p2p_parent_path(sta_iface)
        self.rt.p2p_parent_path = parent_path

        pg_args = _build_persistent_group_args(cfg, bssid)
        pg_res = _busctl_json(
            ["call", WPA_BUS, parent_path, WPA_P2P, "AddPersistentGroup", *pg_args],
            check=True,
        )
        pg_path = _busctl_call_value(pg_res)
        if not pg_path:
            raise HotspotError("wpa_supplicant AddPersistentGroup returned no object path.")
        self.rt.pg_path = pg_path

        _run(
            [
                "busctl",
                "call",
                WPA_BUS,
                parent_path,
                WPA_P2P,
                "GroupAdd",
                "a{sv}",
                "2",
                "persistent_group_object",
                "o",
                self.rt.pg_path,
                "frequency",
                "i",
                str(freq),
            ],
            check=True,
        )

        go_iface = None
        deadline = time.time() + 10.0
        while time.time() < deadline:
            devs_now = _parse_iw_dev()
            for d in devs_now:
                name = d.get("ifname", "")
                if name and name not in before_ifaces and d.get("type") == "P2P-GO":
                    go_iface = name
                    break
            if go_iface:
                break
            time.sleep(0.1)

        if not go_iface:
            raise HotspotError("Timed out waiting for P2P-GO virtual interface.")
        self.rt.go_iface = go_iface
        self.rt.mode = "p2p-go"
        self.rt.frequency = freq

        go_res = _busctl_json(
            ["call", WPA_BUS, WPA_ROOT, WPA_BUS, "GetInterface", "s", go_iface],
            check=False,
        )
        self.rt.go_obj_path = _busctl_call_value(go_res)
        return go_iface

    def _start_hostapd_locked(
        self,
        cfg: dict[str, Any],
        sta_iface: str | None,
        freq: int,
        channel: int,
    ) -> str:
        if not sta_iface:
            raise HotspotError("No wireless interface available to create classic AP.")
        ap_iface = f"ap-{sta_iface}"[:15]
        _run(["iw", "dev", sta_iface, "interface", "add", ap_iface, "type", "__ap"], check=True)
        self.rt.ap_iface = ap_iface
        self.rt.mode = "ap"
        self.rt.frequency = freq

        if shutil.which("nmcli"):
            _run(["nmcli", "device", "set", ap_iface, "managed", "no"], check=False)

        conf_path = self.state_dir / "hostapd.conf"
        pid_file = self.state_dir / "hostapd.pid"
        _write_secret_file(conf_path, _build_hostapd_config(cfg, ap_iface, channel))
        self.rt.hostapd_conf_path = conf_path

        hlog_file, hlog_path = self._open_log_file("hostapd.log")
        try:
            proc = subprocess.Popen(
                ["hostapd", "-P", str(pid_file), str(conf_path)],
                shell=False,
                stdout=subprocess.DEVNULL,
                stderr=hlog_file,
            )
        except OSError as exc:
            hlog_file.close()
            raise HotspotError(f"Failed to execute hostapd: {exc}") from exc
        finally:
            if not hlog_file.closed:
                hlog_file.close()
        self.rt.hostapd_proc = proc
        time.sleep(0.2)
        if proc.poll() is not None:
            err_txt = self._read_log_tail(hlog_path)
            raise HotspotError(f"hostapd failed to start: {err_txt or f'exit {proc.returncode}'}")
        return ap_iface

    def _start_locked(self, cfg: dict[str, Any], requested_mode: str | None = None) -> dict[str, Any]:
        if self.rt.state == "on":
            return {"ok": True, "status": self._status_dict(cfg)}

        self.rt.state = "starting"
        self.rt.error = None
        self.rt.config = cfg

        try:
            caps = probe_capabilities(self.default_max_clients)
            band_info = caps["bands"].get(cfg["band"])
            if not band_info or not band_info["available"]:
                reason = band_info["reason"] if band_info else f"Band {cfg['band']} unavailable."
                raise HotspotError(reason)
            freq = int(band_info["frequency"])
            channel = int(band_info["channel"])

            mode = select_mode(caps, requested_mode)
            if mode == "p2p-go" and cfg["security"] == "open":
                sec_info = (caps.get("security") or {}).get("open") or {}
                raise HotspotError(
                    sec_info.get("reason")
                    or "Open mode is unavailable with Wi-Fi Direct (P2P-GO); use WPA2/WPA3."
                )

            devs_before = _parse_iw_dev()
            before_ifaces = {d["ifname"] for d in devs_before if d.get("ifname")}
            sta_iface, bssid = _find_sta_and_p2p_mac(devs_before)
            self.rt.sta_iface = sta_iface

            uplink, uplink_type = detect_uplink(sta_iface)
            if not uplink:
                raise HotspotError("No active uplink route detected.")
            self.rt.uplink = uplink
            self.rt.uplink_type = uplink_type

            if mode == "ap":
                ap_iface = self._start_hostapd_locked(cfg, sta_iface, freq, channel)
            else:
                ap_iface = self._start_p2p_go_locked(cfg, before_ifaces, sta_iface, bssid, freq)
                if shutil.which("nmcli"):
                    _run(["nmcli", "device", "set", ap_iface, "managed", "no"], check=False)

            _run(["ip", "addr", "flush", "dev", ap_iface], check=True)
            _run(["ip", "addr", "add", f"{self.gateway}/24", "dev", ap_iface], check=True)
            _run(["ip", "link", "set", ap_iface, "up"], check=True)

            # Save & enable IPv4 forwarding
            try:
                prev = self.ip_forward_path.read_text(encoding="utf-8").strip()
            except OSError:
                prev = "0"
            self.rt.saved_ip_forward = prev
            self.ip_forward_path.write_text("1\n", encoding="utf-8")

            # Apply firewall + NAT rules
            self._apply_iptables(ap_iface, uplink)

            # Start isolated dnsmasq
            lease_file = self.lease_file
            pid_file = self.state_dir / "dnsmasq.pid"
            lease_file.touch(exist_ok=True)
            os.chmod(lease_file, 0o644)
            if os.geteuid() == 0:
                try:
                    nobody = pwd.getpwnam("nobody")
                    os.chown(lease_file, nobody.pw_uid, nobody.pw_gid)
                    if (self.state_dir.stat().st_mode & 0o111) == 0:
                        os.chmod(self.state_dir, 0o755)
                except (KeyError, OSError):
                    pass

            dm_cmd = [
                "dnsmasq",
                "--keep-in-foreground",
                "--conf-file=/dev/null",
                "--user=nobody",
                f"--interface={ap_iface}",
                "--bind-dynamic",
                "--except-interface=lo",
                f"--listen-address={self.gateway}",
                f"--dhcp-range={self.dhcp_start},{self.dhcp_end},255.255.255.0,12h",
                f"--dhcp-leasefile={lease_file}",
                f"--dhcp-lease-max={cfg['maxClients']}",
                f"--dhcp-option=option:router,{self.gateway}",
                f"--dhcp-option=option:dns-server,{self.gateway}",
                f"--pid-file={pid_file}",
                "--no-hosts",
                "--local-service",
                "--domain=hotspot.local",
                "--log-facility=-",
            ]
            dlog_file, dlog_path = self._open_log_file("dnsmasq.log")
            try:
                proc = subprocess.Popen(
                    dm_cmd,
                    shell=False,
                    stdout=subprocess.DEVNULL,
                    stderr=dlog_file,
                )
            finally:
                if not dlog_file.closed:
                    dlog_file.close()
            self.rt.dnsmasq_proc = proc
            time.sleep(0.2)
            if proc.poll() is not None:
                err_txt = self._read_log_tail(dlog_path)
                raise HotspotError(f"dnsmasq failed to start: {err_txt or f'exit {proc.returncode}'}")

            self.rt.state = "on"
            self.rt.error = None
            self.rt.clients = []
            self.rt.idle_since = None
            self.rt.idle_seconds_remaining = None
            self._refresh_clients_and_idle_locked()
            return {"ok": True, "status": self._status_dict(cfg)}
        except Exception as exc:
            self._teardown_locked()
            self.rt.state = "error"
            self.rt.error = str(exc)
            return {"ok": False, "error": str(exc), "status": self._status_dict(cfg)}

    def _validate_capabilities_for_config(self, cfg: dict[str, Any]) -> None:
        caps = probe_capabilities(self.default_max_clients)
        band_info = (caps.get("bands") or {}).get(cfg["band"])
        if not band_info or not band_info.get("available"):
            reason = (
                band_info.get("reason")
                if band_info and band_info.get("reason")
                else f"Band {cfg['band']} unavailable."
            )
            raise HotspotError(reason)
        sec_info = (caps.get("security") or {}).get(cfg["security"])
        if sec_info is not None and not sec_info.get("available", True):
            reason = (
                sec_info.get("reason")
                if sec_info.get("reason")
                else f"Security mode '{cfg['security']}' unavailable."
            )
            raise HotspotError(reason)

    def handle_request(self, req: dict[str, Any]) -> dict[str, Any]:
        action = req.get("action")
        if action not in (
            "start",
            "stop",
            "toggle",
            "status",
            "capabilities",
            "clients",
            "set-auto-off",
            "apply",
        ):
            return {"ok": False, "error": f"Unknown action: {action!r}"}

        requested_mode = req.get("mode")
        if requested_mode is not None and requested_mode not in VALID_MODES:
            return {"ok": False, "error": f"Invalid mode: {requested_mode!r}", "status": self._status_dict()}

        # Keep status/clients responsive while start/apply waits on slow P2P-GO bring-up.
        if action in ("status", "clients"):
            acquired = self.lock.acquire(timeout=0.05)
            try:
                cfg_override: dict[str, Any] | None = None
                if "config" in req and req["config"] is not None:
                    try:
                        cfg_override = validate_config(req["config"])
                    except ValidationError as exc:
                        return {"ok": False, "error": str(exc), "status": self._status_dict()}
                if acquired and self.rt.state == "on":
                    self._refresh_clients_and_idle_locked()
                status = self._status_dict(cfg_override)
                if action == "status":
                    return {"ok": True, "status": status}
                return {
                    "ok": True,
                    "clients": list(self.rt.clients),
                    "clientCount": len(self.rt.clients),
                    "maxClients": status.get("maxClients"),
                    "idleSecondsRemaining": self.rt.idle_seconds_remaining,
                    "status": status,
                }
            finally:
                if acquired:
                    self.lock.release()

        with self.lock:
            if action == "capabilities":
                return {"ok": True, "capabilities": probe_capabilities(self.default_max_clients)}

            cfg_override = None
            if "config" in req and req["config"] is not None:
                try:
                    cfg_override = validate_config(req["config"])
                except ValidationError as exc:
                    return {"ok": False, "error": str(exc), "status": self._status_dict()}

            if action == "set-auto-off":
                raw_enabled = req.get("autoOffEnabled", req.get("enabled"))
                if not isinstance(raw_enabled, bool):
                    return {
                        "ok": False,
                        "error": "autoOffEnabled must be a boolean.",
                        "status": self._status_dict(cfg_override),
                    }
                if self.rt.config:
                    updated = dict(self.rt.config)
                    updated["autoOffEnabled"] = raw_enabled
                    self.rt.config = updated
                elif cfg_override is not None:
                    updated = dict(cfg_override)
                    updated["autoOffEnabled"] = raw_enabled
                    self.rt.config = updated
                if not raw_enabled:
                    self.rt.idle_since = None
                    self.rt.idle_seconds_remaining = None
                elif self.rt.state == "on":
                    self._refresh_clients_and_idle_locked()
                return {"ok": True, "status": self._status_dict(cfg_override)}

            if action == "apply":
                if cfg_override is None:
                    return {"ok": False, "error": "Missing config for apply.", "status": self._status_dict()}
                try:
                    self._validate_capabilities_for_config(cfg_override)
                except HotspotError as exc:
                    return {"ok": False, "error": str(exc), "status": self._status_dict()}

                if self.rt.state == "on":
                    prev_cfg = dict(self.rt.config)
                    prev_mode = self.rt.mode
                    self.rt.state = "stopping"
                    self._teardown_locked()
                    self.rt.state = "off"
                    start_res = self._start_locked(cfg_override, requested_mode)
                    if start_res.get("ok"):
                        return start_res
                    err_msg = str(start_res.get("error") or "Failed to apply hotspot configuration.")
                    if prev_cfg:
                        rollback_res = self._start_locked(prev_cfg, prev_mode)
                        if rollback_res.get("ok"):
                            # Keep rolled-back active status healthy (error returned in apply response)
                            self.rt.error = None
                            return {
                                "ok": False,
                                "error": err_msg,
                                "rolledBack": True,
                                "status": self._status_dict(),
                            }
                    return {
                        "ok": False,
                        "error": err_msg,
                        "rolledBack": False,
                        "status": self._status_dict(prev_cfg),
                    }

                self.rt.config = cfg_override
                return {"ok": True, "status": self._status_dict(cfg_override)}

            if action == "stop":
                self.rt.state = "stopping"
                self._teardown_locked()
                self.rt.state = "off"
                self.rt.error = None
                return {"ok": True, "status": self._status_dict(cfg_override)}

            if action == "toggle":
                if self.rt.state in ("on", "starting"):
                    self.rt.state = "stopping"
                    self._teardown_locked()
                    self.rt.state = "off"
                    self.rt.error = None
                    return {"ok": True, "status": self._status_dict(cfg_override)}
                if cfg_override is None:
                    return {"ok": False, "error": "Missing config for start/toggle."}
                return self._start_locked(cfg_override, requested_mode)

            # action == "start"
            if cfg_override is None:
                return {"ok": False, "error": "Missing config for start."}
            return self._start_locked(cfg_override, requested_mode)

    def shutdown(self) -> None:
        self.stop_monitor()
        with self.lock:
            self._teardown_locked()
            self.rt.state = "off"
            self.rt.error = None


def _resolve_allowed_uid(daemon_cfg: dict[str, Any]) -> int:
    if "allowedUid" in daemon_cfg and daemon_cfg["allowedUid"] is not None:
        return int(daemon_cfg["allowedUid"])
    user = str(daemon_cfg.get("allowedUser", ""))
    if user:
        return pwd.getpwnam(user).pw_uid
    return 0


def _get_listen_socket(socket_path: Path) -> tuple[socket.socket, bool]:
    listen_fds = int(os.environ.get("LISTEN_FDS", "0"))
    listen_pid = int(os.environ.get("LISTEN_PID", "0"))
    if listen_fds >= 1 and listen_pid == os.getpid():
        sock = socket.socket(fileno=3)
        sock.settimeout(0.5)
        return sock, False

    socket_path.parent.mkdir(parents=True, exist_ok=True)
    socket_path.unlink(missing_ok=True)
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    sock.bind(str(socket_path))
    os.chmod(socket_path, 0o660)
    sock.listen(16)
    sock.settimeout(0.5)
    return sock, True


def _peer_uid(conn: socket.socket) -> int:
    creds = conn.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, struct.calcsize("3i"))
    _pid, uid, _gid = struct.unpack("3i", creds)
    return uid


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="nixos-hotspotd")
    parser.add_argument("--config", required=True, help="Path to daemon JSON config.")
    args = parser.parse_args(argv)

    daemon_cfg = json.loads(Path(args.config).read_text(encoding="utf-8"))
    allowed_uid = _resolve_allowed_uid(daemon_cfg)
    socket_path = Path(daemon_cfg.get("socketPath", DEFAULT_SOCKET_PATH))
    controller = HotspotController(daemon_cfg)

    stop_event = threading.Event()

    def _on_signal(_signum: int, _frame: Any) -> None:
        stop_event.set()

    signal.signal(signal.SIGTERM, _on_signal)
    signal.signal(signal.SIGINT, _on_signal)

    MAX_REQUEST_BYTES = 65536

    def _handle_conn(conn: socket.socket) -> None:
        with conn:
            try:
                uid = _peer_uid(conn)
                if uid != 0 and uid != allowed_uid:
                    resp = {"ok": False, "error": f"Unauthorized peer UID {uid}."}
                else:
                    conn.settimeout(5.0)
                    data = b""
                    oversized = False
                    while b"\n" not in data:
                        chunk = conn.recv(4096)
                        if not chunk:
                            break
                        data += chunk
                        if len(data) > MAX_REQUEST_BYTES and b"\n" not in data:
                            oversized = True
                            break
                    if oversized:
                        resp = {"ok": False, "error": f"Request payload exceeds {MAX_REQUEST_BYTES} bytes."}
                    else:
                        line_bytes = data.split(b"\n", 1)[0]
                        if len(line_bytes) > MAX_REQUEST_BYTES:
                            resp = {"ok": False, "error": f"Request payload exceeds {MAX_REQUEST_BYTES} bytes."}
                        else:
                            req = json.loads(line_bytes.decode("utf-8"))
                            if not isinstance(req, dict):
                                resp = {"ok": False, "error": "Request must be a JSON object."}
                            else:
                                resp = controller.handle_request(req)
            except Exception as exc:
                resp = {"ok": False, "error": str(exc)}
            try:
                conn.sendall((json.dumps(resp) + "\n").encode("utf-8"))
            except OSError:
                pass

    server, owns_socket = _get_listen_socket(socket_path)
    controller.start_monitor()
    workers: list[threading.Thread] = []
    try:
        while not stop_event.is_set():
            try:
                conn, _ = server.accept()
            except socket.timeout:
                continue
            except OSError:
                if stop_event.is_set():
                    break
                raise
            t = threading.Thread(target=_handle_conn, args=(conn,), daemon=True)
            t.start()
            workers = [w for w in workers if w.is_alive()]
            workers.append(t)
    finally:
        for w in workers:
            w.join(timeout=1.0)
        controller.shutdown()
        server.close()
        if owns_socket:
            socket_path.unlink(missing_ok=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
