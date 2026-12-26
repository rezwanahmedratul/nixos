import json
import os
import signal
import socket
import stat
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

SRC_DIR = Path(os.environ["HOTSPOT_SRC"])
sys.path.insert(0, str(SRC_DIR))


IW_PHY_NO_IR = """\
Wiphy phy0
\tBand 1:
\t\tFrequencies:
\t\t\t* 2412.0 MHz [1] (22.0 dBm)
\t\t\t* 2437.0 MHz [6] (22.0 dBm)
\t\t\t* 2462.0 MHz [11] (22.0 dBm)
\tBand 2:
\t\tFrequencies:
\t\t\t* 5180.0 MHz [36] (22.0 dBm) (no IR)
\t\t\t* 5240.0 MHz [48] (22.0 dBm) (no IR)
\t\t\t* 5260.0 MHz [52] (22.0 dBm) (no IR, radar detection)
\tvalid interface combinations:
\t\t * #{ managed } <= 1, #{ P2P-client, P2P-GO } <= 1, #{ P2P-device } <= 1,
\t\t   total <= 3, #channels <= 2
\t\t * #{ managed } <= 1, #{ AP, P2P-client, P2P-GO } <= 1, #{ P2P-device } <= 1,
\t\t   total <= 3, #channels <= 1
"""

IW_PHY_5GHZ_OPEN = """\
Wiphy phy0
\tSupported interface modes:
\t\t * managed
\t\t * AP
\t\t * P2P-client
\t\t * P2P-GO
\t\t * P2P-device
\tBand 1:
\t\tFrequencies:
\t\t\t* 2412.0 MHz [1] (22.0 dBm)
\t\t\t* 2437.0 MHz [6] (22.0 dBm)
\t\t\t* 2462.0 MHz [11] (22.0 dBm)
\tBand 2:
\t\tFrequencies:
\t\t\t* 5180.0 MHz [36] (22.0 dBm)
\t\t\t* 5240.0 MHz [48] (22.0 dBm)
\t\t\t* 5260.0 MHz [52] (22.0 dBm) (no IR, radar detection)
\tvalid interface combinations:
\t\t * #{ managed } <= 1, #{ P2P-client, P2P-GO } <= 1, #{ P2P-device } <= 1,
\t\t   total <= 3, #channels <= 2
\t\t * #{ managed } <= 1, #{ AP, P2P-client, P2P-GO } <= 1, #{ P2P-device } <= 1,
\t\t   total <= 3, #channels <= 1
"""

IW_DEV_STA_ONLY = """\
phy#0
\tUnnamed/non-netdev interface
\t\twdev 0x17
\t\taddr e4:c7:67:52:6a:7f
\t\ttype P2P-device
\tInterface wlp0s20f3
\t\tifindex 2
\t\twdev 0x1
\t\taddr e4:c7:67:52:6a:7f
\t\tssid Ratul 5G
\t\ttype managed
\t\tchannel 48 (5240 MHz), width: 160 MHz, center1: 5250 MHz
"""

IW_DEV_DISCONNECTED = """\
phy#0
\tUnnamed/non-netdev interface
\t\twdev 0x17
\t\taddr e4:c7:67:52:6a:7f
\t\ttype P2P-device
\tInterface wlp0s20f3
\t\tifindex 2
\t\twdev 0x1
\t\taddr e4:c7:67:52:6a:7f
\t\ttype managed
"""

IW_DEV_WITH_GO = IW_DEV_STA_ONLY + """\
\tInterface p2p-wlp0s20-0
\t\tifindex 5
\t\twdev 0x18
\t\taddr e6:c7:67:52:6a:7f
\t\ttype P2P-GO
\t\tchannel 6 (2437 MHz), width: 20 MHz, center1: 2437 MHz
"""


def make_stub_bin(stub_dir: Path, state_dir: Path) -> Path:
    stub_dir.mkdir(parents=True, exist_ok=True)
    log_file = state_dir / "commands.jsonl"
    go_flag = state_dir / "go_active"

    def write_stub(name: str, body: str) -> None:
        p = stub_dir / name
        p.write_text(f"#!{sys.executable}\n" + body, encoding="utf-8")
        p.chmod(0o755)

    common = f"""
import json, os, sys
from pathlib import Path
STATE = Path({str(state_dir)!r})
LOG = Path({str(log_file)!r})
GO_FLAG = Path({str(go_flag)!r})
def log(tool, args):
    with LOG.open("a", encoding="utf-8") as f:
        f.write(json.dumps({{"tool": tool, "args": args}}) + "\\n")
"""

    write_stub(
        "busctl",
        common
        + """
args = sys.argv[1:]
log("busctl", args)
fail_mode = os.environ.get("STUB_FAIL", "")
if "get-property" in args:
    prop = args[-1]
    if prop == "Interfaces":
        ifaces = ["/fi/w1/wpa_supplicant1/Interfaces/0"]
        if GO_FLAG.exists():
            ifaces.append("/fi/w1/wpa_supplicant1/Interfaces/9")
        print(json.dumps({"type": "ao", "data": ifaces}))
        sys.exit(0)
    if prop == "Ifname":
        obj = args[args.index("fi.w1.wpa_supplicant1") + 1]
        name = "p2p-wlp0s20-0" if obj.endswith("/9") else "wlp0s20f3"
        print(json.dumps({"type": "s", "data": name}))
        sys.exit(0)
    if prop == "P2PDeviceConfig":
        print(json.dumps({"type": "a{sv}", "data": {}}))
        sys.exit(0)
if "call" in args:
    if "GetInterface" in args:
        ifname = args[-1]
        if ifname == "p2p-wlp0s20-0" and GO_FLAG.exists():
            print(json.dumps({"type": "o", "data": ["/fi/w1/wpa_supplicant1/Interfaces/9"]}))
            sys.exit(0)
        if ifname == "wlp0s20f3":
            print(json.dumps({"type": "o", "data": ["/fi/w1/wpa_supplicant1/Interfaces/0"]}))
            sys.exit(0)
        print("Unknown interface", file=sys.stderr)
        sys.exit(1)
    if "AddPersistentGroup" in args:
        if fail_mode == "add_persistent_group":
            print("stub AddPersistentGroup failure", file=sys.stderr)
            sys.exit(1)
        print(json.dumps({"type": "o", "data": ["/fi/w1/wpa_supplicant1/Interfaces/0/PersistentGroups/0"]}))
        sys.exit(0)
    if "GroupAdd" in args:
        fail_once = STATE / "fail_next_group_add"
        if fail_once.exists():
            fail_once.unlink(missing_ok=True)
            print("stub driver rejected GroupAdd", file=sys.stderr)
            sys.exit(1)
        if fail_mode == "group_add":
            print("stub GroupAdd failure", file=sys.stderr)
            sys.exit(1)
        GO_FLAG.write_text("1", encoding="utf-8")
        sys.exit(0)
    if "RemovePersistentGroup" in args:
        sys.exit(0)
    if "Disconnect" in args:
        obj = args[args.index("fi.w1.wpa_supplicant1") + 1]
        if obj.endswith("/9"):
            GO_FLAG.unlink(missing_ok=True)
            sys.exit(0)
        # Never allow disconnecting the STA interface!
        (STATE / "sta_disconnected").write_text("1", encoding="utf-8")
        print("FATAL: attempted Disconnect on STA interface!", file=sys.stderr)
        sys.exit(99)
    if "RemoveInterface" in args:
        GO_FLAG.unlink(missing_ok=True)
        sys.exit(0)
sys.exit(0)
""",
    )

    write_stub(
        "iw",
        common
        + f"""
args = sys.argv[1:]
log("iw", args)
phy_mode = os.environ.get("STUB_PHY", "no_ir")
sta_connected = os.environ.get("STUB_STA_CONNECTED", "1") == "1"
ap_flag = STATE / "ap_iface"
if args == ["list"] or args == ["phy", "phy0", "info"]:
    print({IW_PHY_5GHZ_OPEN!r} if phy_mode == "5ghz_open" else {IW_PHY_NO_IR!r})
    sys.exit(0)
if args == ["dev"]:
    base = {IW_DEV_STA_ONLY!r} if sta_connected else {IW_DEV_DISCONNECTED!r}
    if GO_FLAG.exists():
        base += \"\"\"\\tInterface p2p-wlp0s20-0
\\t\\tifindex 5
\\t\\twdev 0x18
\\t\\taddr e6:c7:67:52:6a:7f
\\t\\ttype P2P-GO
\\t\\tchannel 6 (2437 MHz), width: 20 MHz, center1: 2437 MHz
\"\"\"
    if ap_flag.exists():
        ap_name = ap_flag.read_text(encoding="utf-8").strip()
        base += f\"\"\"\\tInterface {{ap_name}}
\\t\\tifindex 6
\\t\\twdev 0x19
\\t\\taddr e6:c7:67:52:6a:70
\\t\\ttype AP
\"\"\"
    print(base)
    sys.exit(0)
if len(args) == 6 and args[0] == "dev" and args[2:4] == ["interface", "add"] and args[5] == "__ap":
    ap_flag.write_text(args[4], encoding="utf-8")
    sys.exit(0)
if len(args) == 4 and args[0] == "dev" and args[3] == "del":
    if ap_flag.exists() and ap_flag.read_text(encoding="utf-8").strip() == args[2]:
        ap_flag.unlink(missing_ok=True)
    sys.exit(0)
sys.exit(0)
""",
    )

    write_stub(
        "ip",
        common
        + """
args = sys.argv[1:]
log("ip", args)
uplink = os.environ.get("STUB_UPLINK", "wlp0s20f3")
if args == ["-j", "route", "get", "1.1.1.1"]:
    if uplink == "NONE":
        print("Network is unreachable", file=sys.stderr)
        sys.exit(2)
    print(json.dumps([{"dst": "1.1.1.1", "dev": uplink, "prefsrc": "10.0.0.222"}]))
    sys.exit(0)
if args == ["-j", "route", "show", "default"]:
    if uplink == "NONE":
        print("[]")
        sys.exit(0)
    print(json.dumps([{"dst": "default", "dev": uplink, "gateway": "10.0.0.1"}]))
    sys.exit(0)
if args == ["-j", "link", "show"]:
    print(json.dumps([
        {"ifname": "lo", "link_type": "loopback"},
        {"ifname": "wlp0s20f3", "link_type": "ether"},
        {"ifname": "CloudflareWARP", "link_type": "none"},
        {"ifname": "enp0s31f6", "link_type": "ether"},
    ]))
    sys.exit(0)
sys.exit(0)
""",
    )

    write_stub(
        "iptables",
        common
        + """
args = sys.argv[1:]
log("iptables", args)
if os.environ.get("STUB_FAIL") == "iptables" and "-A" in args:
    print("stub iptables failure", file=sys.stderr)
    sys.exit(1)
chains_file = STATE / "iptables_chains.json"
chains = json.loads(chains_file.read_text()) if chains_file.exists() else {}
table = "filter"
if len(args) >= 2 and args[0] == "-t":
    table = args[1]
    args = args[2:]
if not args:
    sys.exit(0)
op = args[0]
if op == "-N":
    chains.setdefault(f"{table}:{args[1]}", [])
elif op == "-F":
    chains[f"{table}:{args[1]}"] = []
elif op == "-X":
    key = f"{table}:{args[1]}"
    if key not in chains:
        print("iptables: No chain/target/match by that name.", file=sys.stderr)
        sys.exit(1)
    del chains[key]
elif op in ("-A", "-I"):
    ch = args[1]
    chains.setdefault(f"{table}:{ch}", []).append(args)
elif op == "-D":
    ch = args[1]
    key = f"{table}:{ch}"
    if key not in chains:
        sys.exit(1)
    chains[key] = [r for r in chains[key] if r[2:] != args[2:]]
chains_file.write_text(json.dumps(chains))
sys.exit(0)
""",
    )

    write_stub(
        "dnsmasq",
        common
        + """
import signal, time
args = sys.argv[1:]
log("dnsmasq", args)
if os.environ.get("STUB_FAIL") == "dnsmasq":
    print("stub dnsmasq failed to bind", file=sys.stderr)
    sys.exit(2)
pid_file = None
for a in args:
    if a.startswith("--pid-file="):
        pid_file = Path(a.split("=", 1)[1])
if pid_file:
    pid_file.parent.mkdir(parents=True, exist_ok=True)
    pid_file.write_text(str(os.getpid()), encoding="utf-8")
running = True
def _stop(_sig, _frame):
    global running
    running = False
signal.signal(signal.SIGTERM, _stop)
signal.signal(signal.SIGINT, _stop)
while running:
    time.sleep(0.05)
if pid_file:
    pid_file.unlink(missing_ok=True)
sys.exit(0)
""",
    )

    write_stub(
        "nmcli",
        common
        + """
args = sys.argv[1:]
log("nmcli", args)
sys.exit(0)
""",
    )

    write_stub(
        "hostapd",
        common
        + """
import signal, stat, time
args = sys.argv[1:]
log("hostapd", args)
if os.environ.get("STUB_FAIL") == "hostapd":
    print("stub hostapd initialization failed", file=sys.stderr)
    sys.exit(2)
pid_file = None
conf_path = None
i = 0
while i < len(args):
    if args[i] == "-P" and i + 1 < len(args):
        pid_file = Path(args[i + 1])
        i += 2
        continue
    if not args[i].startswith("-"):
        conf_path = Path(args[i])
    i += 1
if conf_path and conf_path.exists():
    mode = stat.S_IMODE(conf_path.stat().st_mode)
    (STATE / "hostapd_conf_mode").write_text(oct(mode), encoding="utf-8")
    (STATE / "hostapd_conf_copy").write_text(conf_path.read_text(encoding="utf-8"), encoding="utf-8")
if pid_file:
    pid_file.parent.mkdir(parents=True, exist_ok=True)
    pid_file.write_text(str(os.getpid()), encoding="utf-8")
running = True
def _stop(_sig, _frame):
    global running
    running = False
signal.signal(signal.SIGTERM, _stop)
signal.signal(signal.SIGINT, _stop)
while running:
    time.sleep(0.05)
if pid_file:
    pid_file.unlink(missing_ok=True)
sys.exit(0)
""",
    )

    return log_file


def read_logs(log_file: Path):
    if not log_file.exists():
        return []
    return [json.loads(line) for line in log_file.read_text(encoding="utf-8").splitlines() if line.strip()]


class HotspotContractTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="hotspot-contract-"))
        self.xdg_state = self.tmp / "state"
        self.run_dir = self.tmp / "run"
        self.run_dir.mkdir(parents=True, exist_ok=True)
        self.stub_dir = self.tmp / "stubs"
        self.stub_state = self.tmp / "stub_state"
        self.stub_state.mkdir(parents=True, exist_ok=True)
        self.ip_forward = self.tmp / "ip_forward"
        self.ip_forward.write_text("0\n", encoding="utf-8")
        self.log_file = make_stub_bin(self.stub_dir, self.stub_state)
        self.sock_path = self.run_dir / "control.sock"
        self.defaults_path = self.tmp / "defaults.json"
        self.defaults_path.write_text(
            json.dumps(
                {
                    "hostname": "zbook",
                    "ssid": None,
                    "security": "wpa2-psk",
                    "band": "2.4ghz",
                    "maxClients": 8,
                    "autoOffEnabled": True,
                    "autoOffSeconds": 300,
                }
            ),
            encoding="utf-8",
        )
        self.daemon_cfg_path = self.tmp / "daemon.json"
        self.daemon_cfg_path.write_text(
            json.dumps(
                {
                    "socketPath": str(self.sock_path),
                    "stateDir": str(self.run_dir),
                    "allowedUid": os.getuid(),
                    "allowedUser": "tester",
                    "ipForwardPath": str(self.ip_forward),
                    "subnet": "10.42.0.0/24",
                    "gateway": "10.42.0.1",
                    "dhcpStart": "10.42.0.10",
                    "dhcpEnd": "10.42.0.250",
                    "defaultBand": "2.4ghz",
                    "defaultMaxClients": 8,
                    "defaultAutoOffEnabled": True,
                    "defaultAutoOffSeconds": 300,
                }
            ),
            encoding="utf-8",
        )
        self.daemon_proc = None

    def tearDown(self):
        self.stop_daemon()
        import shutil
        shutil.rmtree(self.tmp, ignore_errors=True)

    def base_env(self, extra=None):
        env = {
            "PATH": f"{self.stub_dir}:{os.environ.get('PATH', '')}",
            "XDG_STATE_HOME": str(self.xdg_state),
            "NIXOS_HOTSPOT_SOCKET": str(self.sock_path),
            "NIXOS_HOTSPOT_DEFAULTS": str(self.defaults_path),
            "PYTHONDONTWRITEBYTECODE": "1",
        }
        if extra:
            env.update(extra)
        return env

    def start_daemon(self, extra_env=None, allowed_uid=None):
        if allowed_uid is not None:
            cfg = json.loads(self.daemon_cfg_path.read_text(encoding="utf-8"))
            cfg["allowedUid"] = allowed_uid
            self.daemon_cfg_path.write_text(json.dumps(cfg), encoding="utf-8")
        self.daemon_proc = subprocess.Popen(
            [sys.executable, str(SRC_DIR / "hotspot_daemon.py"), "--config", str(self.daemon_cfg_path)],
            env=self.base_env(extra_env),
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        deadline = time.time() + 5.0
        while time.time() < deadline:
            if self.sock_path.exists():
                return
            if self.daemon_proc.poll() is not None:
                out, err = self.daemon_proc.communicate()
                self.fail(f"daemon exited early: rc={self.daemon_proc.returncode}\nstdout={out}\nstderr={err}")
            time.sleep(0.05)
        self.fail("daemon socket did not appear in time")

    def stop_daemon(self):
        if self.daemon_proc is not None:
            if self.daemon_proc.poll() is None:
                self.daemon_proc.send_signal(signal.SIGTERM)
                try:
                    self.daemon_proc.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    self.daemon_proc.kill()
                    self.daemon_proc.wait(timeout=5)
            for stream in (self.daemon_proc.stdout, self.daemon_proc.stderr):
                if stream is not None:
                    stream.close()
        self.daemon_proc = None

    def run_cli(self, *args, extra_env=None, stdin_text=None):
        return subprocess.run(
            [sys.executable, str(SRC_DIR / "hotspot_cli.py"), *args],
            env=self.base_env(extra_env),
            input=stdin_text,
            capture_output=True,
            text=True,
            timeout=10,
        )

    def send_raw(self, payload: dict) -> dict:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(5)
            s.connect(str(self.sock_path))
            s.sendall((json.dumps(payload) + "\n").encode("utf-8"))
            data = b""
            while b"\n" not in data:
                chunk = s.recv(4096)
                if not chunk:
                    break
                data += chunk
        return json.loads(data.decode("utf-8"))

    # ── Slice 1: Runtime Layer seeding & 0600 permissions ───────────────────
    def test_seeds_runtime_config_with_0600_and_persists(self):
        r = self.run_cli("status")
        self.assertEqual(r.returncode, 0, r.stderr)
        cfg_path = self.xdg_state / "nixos" / "hotspot.json"
        self.assertTrue(cfg_path.exists())
        mode = stat.S_IMODE(cfg_path.stat().st_mode)
        self.assertEqual(mode, 0o600, f"expected 0600, got {oct(mode)}")

        cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
        self.assertEqual(cfg["ssid"], "zbook-hotspot")
        self.assertEqual(cfg["security"], "wpa2-psk")
        self.assertEqual(len(cfg["password"]), 12)
        self.assertTrue(cfg["password"].isalnum())
        self.assertEqual(cfg["band"], "2.4ghz")
        self.assertEqual(cfg["maxClients"], 8)
        self.assertIs(cfg["autoOffEnabled"], True)
        self.assertEqual(cfg["autoOffSeconds"], 300)

        # Does not overwrite existing user config
        cfg["ssid"] = "custom-persist"
        cfg_path.write_text(json.dumps(cfg), encoding="utf-8")
        os.chmod(cfg_path, 0o600)
        r2 = self.run_cli("status")
        self.assertEqual(r2.returncode, 0, r2.stderr)
        cfg2 = json.loads(cfg_path.read_text(encoding="utf-8"))
        self.assertEqual(cfg2["ssid"], "custom-persist")

    def test_refuses_symlink_runtime_config(self):
        cfg_dir = self.xdg_state / "nixos"
        cfg_dir.mkdir(parents=True, exist_ok=True)
        target = self.tmp / "target.json"
        target.write_text("{}", encoding="utf-8")
        (cfg_dir / "hotspot.json").symlink_to(target)
        r = self.run_cli("status")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("symlink", r.stderr.lower())

    # ── Slice 2: Strict input validation ────────────────────────────────────
    def test_rejects_invalid_configs(self):
        self.start_daemon()
        base = {
            "ssid": "valid-ap",
            "security": "wpa2-psk",
            "password": "ValidPassword1",
            "band": "2.4ghz",
            "maxClients": 8,
            "autoOffEnabled": True,
            "autoOffSeconds": 300,
        }
        bad_cases = [
            ("empty ssid", {"ssid": ""}),
            ("too long ssid", {"ssid": "a" * 33}),
            ("utf8 >32 bytes ssid", {"ssid": "é" * 17}),
            ("shell metachar ssid ;", {"ssid": "ok;rm -rf /"}),
            ("shell metachar ssid $()", {"ssid": "ok$(id)"}),
            ("shell metachar ssid backtick", {"ssid": "ok`id`"}),
            ("newline ssid", {"ssid": "ok\nline"}),
            ("short passphrase", {"password": "short"}),
            ("too long passphrase", {"password": "a" * 64}),
            ("shell metachar passphrase", {"password": "pass;word123"}),
            ("non-empty open passphrase", {"security": "open", "password": "secret123"}),
            ("invalid security enum", {"security": "wep"}),
            ("invalid band enum", {"band": "6ghz"}),
            ("maxClients 0", {"maxClients": 0}),
            ("maxClients 17", {"maxClients": 17}),
            ("maxClients bool", {"maxClients": True}),
            ("autoOffSeconds low", {"autoOffSeconds": 10}),
            ("autoOffSeconds high", {"autoOffSeconds": 9999}),
            ("autoOffSeconds bool", {"autoOffSeconds": False}),
            ("autoOffEnabled non-bool", {"autoOffEnabled": "yes"}),
            ("unknown key", {"extraField": "boom"}),
        ]
        for label, patch in bad_cases:
            with self.subTest(label=label):
                cfg = dict(base)
                cfg.update(patch)
                resp = self.send_raw({"action": "start", "config": cfg})
                self.assertFalse(resp["ok"], f"{label} should have been rejected: {resp}")
                self.assertTrue(resp.get("error"), f"{label} missing error message")

        # Verify zero subprocess side effects occurred on rejected requests
        self.assertEqual(read_logs(self.log_file), [])

    # ── Slice 3: status & capabilities JSON schemas ─────────────────────────
    def test_status_and_capabilities_schemas(self):
        self.start_daemon()
        sr = self.run_cli("status")
        self.assertEqual(sr.returncode, 0, sr.stderr)
        status = json.loads(sr.stdout)
        expected_status_keys = {
            "state",
            "active",
            "mode",
            "interface",
            "uplink",
            "uplinkType",
            "gateway",
            "subnet",
            "frequency",
            "ssid",
            "security",
            "band",
            "maxClients",
            "clientCount",
            "clients",
            "autoOffEnabled",
            "autoOffSeconds",
            "idleSecondsRemaining",
            "error",
        }
        self.assertEqual(set(status.keys()), expected_status_keys)
        self.assertNotIn("password", status)
        self.assertEqual(status["state"], "off")
        self.assertIs(status["active"], False)
        self.assertEqual(status["clients"], [])

        cr = self.run_cli("capabilities")
        self.assertEqual(cr.returncode, 0, cr.stderr)
        caps = json.loads(cr.stdout)
        self.assertTrue(caps["supported"])
        self.assertIn("p2p-go", caps["modes"])
        self.assertTrue(caps["bands"]["2.4ghz"]["available"])
        self.assertEqual(caps["bands"]["2.4ghz"]["frequency"], 2437)
        self.assertFalse(caps["bands"]["5ghz"]["available"])
        self.assertIn("no IR", caps["bands"]["5ghz"]["reason"])
        self.assertEqual(caps["uplink"]["interface"], "wlp0s20f3")
        self.assertEqual(caps["uplink"]["type"], "wifi")
        self.assertIs(caps["uplink"]["concurrentRequired"], True)
        self.assertEqual(caps["maxClientsRange"], {"min": 1, "max": 16, "default": 8})

    # ── Slice 4: Start / active / stop / toggle lifecycle with WARP uplink ──
    def test_start_toggle_stop_lifecycle_and_warp_uplink(self):
        self.start_daemon(extra_env={"STUB_UPLINK": "CloudflareWARP"})
        r_start = self.run_cli("start")
        self.assertEqual(r_start.returncode, 0, r_start.stderr)
        st = json.loads(r_start.stdout)
        self.assertEqual(st["state"], "on")
        self.assertIs(st["active"], True)
        self.assertEqual(st["mode"], "p2p-go")
        self.assertEqual(st["interface"], "p2p-wlp0s20-0")
        self.assertEqual(st["uplink"], "CloudflareWARP")
        self.assertEqual(st["uplinkType"], "vpn")
        self.assertEqual(st["frequency"], 2437)

        # Shared cross-boundary fixtures parity with checks/js/test-hotspot.js
        fixtures_dir = SRC_DIR.parents[1] / "checks" / "fixtures" / "hotspot"
        self.assertTrue(fixtures_dir.is_dir(), f"Missing shared fixtures dir: {fixtures_dir}")
        warp_fixture = json.loads((fixtures_dir / "status-warp.json").read_text(encoding="utf-8"))
        self.assertEqual(set(st.keys()), set(warp_fixture.keys()))
        self.assertEqual(st["uplinkType"], warp_fixture["uplinkType"])
        self.assertEqual(st["uplink"], warp_fixture["uplink"])

        caps_live = json.loads(self.run_cli("capabilities").stdout)
        caps_fixture = json.loads((fixtures_dir / "capabilities-p2p-no-ir.json").read_text(encoding="utf-8"))
        self.assertEqual(set(caps_live.keys()), set(caps_fixture.keys()))
        self.assertEqual(set(caps_live["security"].keys()), set(caps_fixture["security"].keys()))
        self.assertEqual(caps_live["security"]["open"]["available"], caps_fixture["security"]["open"]["available"])
        self.assertEqual(caps_live["bands"]["5ghz"]["available"], caps_fixture["bands"]["5ghz"]["available"])
        self.assertEqual(self.ip_forward.read_text(encoding="utf-8").strip(), "1")

        logs = read_logs(self.log_file)
        # Verify AddPersistentGroup used mode u 3 and GroupAdd used frequency i 2437
        add_pg = [e["args"] for e in logs if e["tool"] == "busctl" and "AddPersistentGroup" in e["args"]]
        self.assertEqual(len(add_pg), 1)
        self.assertIn("mode", add_pg[0])
        mode_idx = add_pg[0].index("mode")
        self.assertEqual(add_pg[0][mode_idx : mode_idx + 3], ["mode", "u", "3"])

        group_add = [e["args"] for e in logs if e["tool"] == "busctl" and "GroupAdd" in e["args"]]
        self.assertEqual(len(group_add), 1)
        freq_idx = group_add[0].index("frequency")
        self.assertEqual(group_add[0][freq_idx : freq_idx + 3], ["frequency", "i", "2437"])

        # Verify dnsmasq invoked with isolated flags and --dhcp-lease-max=8
        dm_calls = [e["args"] for e in logs if e["tool"] == "dnsmasq"]
        self.assertEqual(len(dm_calls), 1)
        self.assertIn("--conf-file=/dev/null", dm_calls[0])
        self.assertIn("--dhcp-lease-max=8", dm_calls[0])
        self.assertIn("--interface=p2p-wlp0s20-0", dm_calls[0])

        # Verify NAT masquerade targets CloudflareWARP
        nat_calls = [
            e["args"]
            for e in logs
            if e["tool"] == "iptables" and "MASQUERADE" in e["args"]
        ]
        self.assertTrue(any("CloudflareWARP" in a for a in nat_calls), nat_calls)

        # Toggle while active stops cleanly
        r_toggle = self.run_cli("toggle")
        self.assertEqual(r_toggle.returncode, 0, r_toggle.stderr)
        st2 = json.loads(r_toggle.stdout)
        self.assertEqual(st2["state"], "off")
        self.assertIs(st2["active"], False)
        self.assertIsNone(st2["interface"])
        self.assertEqual(self.ip_forward.read_text(encoding="utf-8").strip(), "0")
        self.assertFalse((self.stub_state / "sta_disconnected").exists())
        self.assertFalse((self.stub_state / "go_active").exists())
        chains = json.loads((self.stub_state / "iptables_chains.json").read_text(encoding="utf-8"))
        for key in list(chains.keys()):
            self.assertNotIn("nixos-hotspot-", key)

    # ── Slice 5: Startup failure rollback & cleanup ─────────────────────────
    def test_startup_failure_rolls_back_cleanly(self):
        for fail_step in ("group_add", "dnsmasq", "iptables"):
            with self.subTest(fail_step=fail_step):
                self.stop_daemon()
                (self.stub_state / "go_active").unlink(missing_ok=True)
                (self.stub_state / "iptables_chains.json").unlink(missing_ok=True)
                self.ip_forward.write_text("0\n", encoding="utf-8")
                self.start_daemon(extra_env={"STUB_FAIL": fail_step})

                r = self.run_cli("start")
                self.assertNotEqual(r.returncode, 0)
                st = json.loads(r.stdout)
                self.assertEqual(st["state"], "error")
                self.assertIs(st["active"], False)
                self.assertTrue(st["error"])
                self.assertEqual(self.ip_forward.read_text(encoding="utf-8").strip(), "0")
                self.assertFalse((self.stub_state / "go_active").exists())
                self.assertFalse((self.stub_state / "sta_disconnected").exists())
                chains_file = self.stub_state / "iptables_chains.json"
                if chains_file.exists():
                    chains = json.loads(chains_file.read_text(encoding="utf-8"))
                    for key in chains.keys():
                        self.assertNotIn("nixos-hotspot-", key)

    # ── Slice 6: Encryption mode D-Bus mapping ──────────────────────────────
    def test_encryption_mode_dbus_mapping(self):
        self.start_daemon()
        cases = [
            ("wpa2-psk", "ValidPassword1", "WPA-PSK", None, True),
            ("wpa2-wpa3-mixed", "ValidPassword1", "WPA-PSK SAE", "1", True),
            ("wpa3-sae", "ValidPassword1", "SAE", "2", True),
        ]
        for sec, pw, expected_km, expected_pmf, expect_psk in cases:
            with self.subTest(security=sec):
                self.log_file.unlink(missing_ok=True)
                cfg = {
                    "ssid": "mode-test",
                    "security": sec,
                    "password": pw,
                    "band": "2.4ghz",
                    "maxClients": 4,
                    "autoOffEnabled": True,
                    "autoOffSeconds": 300,
                }
                resp = self.send_raw({"action": "start", "config": cfg})
                self.assertTrue(resp["ok"], resp)
                logs = read_logs(self.log_file)
                add_pg = [e["args"] for e in logs if e["tool"] == "busctl" and "AddPersistentGroup" in e["args"]]
                self.assertEqual(len(add_pg), 1)
                args = add_pg[0]
                self.assertEqual(args[args.index("key_mgmt") : args.index("key_mgmt") + 3], ["key_mgmt", "s", expected_km])
                self.assertEqual("psk" in args, expect_psk)
                if expected_pmf is not None:
                    self.assertEqual(args[args.index("ieee80211w") : args.index("ieee80211w") + 3], ["ieee80211w", "u", expected_pmf])
                stop_resp = self.send_raw({"action": "stop"})
                self.assertTrue(stop_resp["ok"], stop_resp)

        # Open mode is rejected cleanly on concurrent P2P-GO (live zbook probe showed no SSID/channel beacon)
        open_cfg = {
            "ssid": "mode-open",
            "security": "open",
            "password": "",
            "band": "2.4ghz",
            "maxClients": 4,
            "autoOffEnabled": True,
            "autoOffSeconds": 300,
        }
        caps = json.loads(self.run_cli("capabilities").stdout)
        self.assertFalse(caps["security"]["open"]["available"])
        self.assertIn("P2P-GO", caps["security"]["open"]["reason"])
        open_resp = self.send_raw({"action": "start", "config": open_cfg})
        self.assertFalse(open_resp["ok"])
        self.assertIn("P2P-GO", open_resp["error"])

    # ── Slice 7: Peer UID authorization check ───────────────────────────────
    def test_rejects_unauthorized_peer_uid(self):
        self.start_daemon(allowed_uid=os.getuid() + 1000)
        resp = self.send_raw({"action": "status"})
        self.assertFalse(resp["ok"])
        self.assertIn("unauthorized", resp["error"].lower())

    # ── Slice 8: Wired Ethernet uplink selects classic AP (hostapd) ─────────
    def test_ethernet_uplink_uses_hostapd_ap_and_tears_down_cleanly(self):
        self.start_daemon(
            extra_env={
                "STUB_UPLINK": "enp0s31f6",
                "STUB_STA_CONNECTED": "0",
                "STUB_PHY": "no_ir",
            }
        )
        cr = self.run_cli("capabilities")
        self.assertEqual(cr.returncode, 0, cr.stderr)
        caps = json.loads(cr.stdout)
        self.assertEqual(caps["uplink"], {"interface": "enp0s31f6", "type": "ethernet", "concurrentRequired": False})
        self.assertIn("ap", caps["modes"])
        self.assertIn("p2p-go", caps["modes"])
        self.assertFalse(caps["bands"]["5ghz"]["available"])
        self.assertIn("no IR", caps["bands"]["5ghz"]["reason"])

        sr = self.run_cli("start")
        self.assertEqual(sr.returncode, 0, sr.stderr)
        st = json.loads(sr.stdout)
        self.assertEqual(st["state"], "on")
        self.assertEqual(st["mode"], "ap")
        self.assertEqual(st["uplink"], "enp0s31f6")
        self.assertEqual(st["uplinkType"], "ethernet")
        self.assertEqual(st["frequency"], 2437)
        self.assertTrue(st["interface"].startswith("ap-"))

        self.assertEqual((self.stub_state / "hostapd_conf_mode").read_text(encoding="utf-8"), "0o600")
        conf_txt = (self.stub_state / "hostapd_conf_copy").read_text(encoding="utf-8")
        self.assertIn("hw_mode=g", conf_txt)
        self.assertIn("channel=6", conf_txt)
        self.assertIn("max_num_sta=8", conf_txt)
        self.assertIn("wpa_key_mgmt=WPA-PSK", conf_txt)

        logs = read_logs(self.log_file)
        self.assertTrue(any(e["tool"] == "hostapd" for e in logs))
        self.assertFalse(any(e["tool"] == "busctl" and "GroupAdd" in e["args"] for e in logs))
        nat_calls = [e["args"] for e in logs if e["tool"] == "iptables" and "MASQUERADE" in e["args"]]
        self.assertTrue(any("enp0s31f6" in a for a in nat_calls), nat_calls)

        stop_r = self.run_cli("stop")
        self.assertEqual(stop_r.returncode, 0, stop_r.stderr)
        self.assertFalse((self.stub_state / "ap_iface").exists())
        self.assertFalse((self.run_dir / "hostapd.pid").exists())
        self.assertFalse((self.run_dir / "hostapd.conf").exists())
        self.assertEqual(self.ip_forward.read_text(encoding="utf-8").strip(), "0")
        chains = json.loads((self.stub_state / "iptables_chains.json").read_text(encoding="utf-8"))
        for key in chains.keys():
            self.assertNotIn("nixos-hotspot-", key)

    # ── Slice 9: Ethernet uplink falls back to P2P-GO when hostapd missing ──
    def test_ethernet_uplink_falls_back_to_p2p_go_without_hostapd(self):
        (self.stub_dir / "hostapd").unlink()
        self.start_daemon(
            extra_env={
                "STUB_UPLINK": "enp0s31f6",
                "STUB_STA_CONNECTED": "0",
                "STUB_PHY": "no_ir",
            }
        )
        cr = self.run_cli("capabilities")
        self.assertEqual(cr.returncode, 0, cr.stderr)
        caps = json.loads(cr.stdout)
        self.assertNotIn("ap", caps["modes"])
        self.assertIn("p2p-go", caps["modes"])
        self.assertEqual(caps["uplink"]["type"], "ethernet")
        self.assertIs(caps["uplink"]["concurrentRequired"], False)

        sr = self.run_cli("start")
        self.assertEqual(sr.returncode, 0, sr.stderr)
        st = json.loads(sr.stdout)
        self.assertEqual(st["mode"], "p2p-go")
        self.assertEqual(st["uplink"], "enp0s31f6")
        self.assertEqual(st["uplinkType"], "ethernet")
        self.run_cli("stop")

    # ── Slice 10: Ethernet 5 GHz succeeds when firmware allows initiation ───
    def test_ethernet_uplink_5ghz_when_not_no_ir(self):
        self.start_daemon(
            extra_env={
                "STUB_UPLINK": "enp0s31f6",
                "STUB_STA_CONNECTED": "0",
                "STUB_PHY": "5ghz_open",
            }
        )
        cr = self.run_cli("capabilities")
        self.assertEqual(cr.returncode, 0, cr.stderr)
        caps = json.loads(cr.stdout)
        self.assertTrue(caps["bands"]["5ghz"]["available"])
        self.assertEqual(caps["bands"]["5ghz"]["frequency"], 5180)
        self.assertEqual(caps["bands"]["5ghz"]["channel"], 36)
        self.assertIsNone(caps["bands"]["5ghz"]["reason"])

        cfg = {
            "ssid": "eth-5g",
            "security": "wpa3-sae",
            "password": "ValidPassword1",
            "band": "5ghz",
            "maxClients": 6,
            "autoOffEnabled": True,
            "autoOffSeconds": 300,
        }
        resp = self.send_raw({"action": "start", "config": cfg})
        self.assertTrue(resp["ok"], resp)
        self.assertEqual(resp["status"]["mode"], "ap")
        self.assertEqual(resp["status"]["frequency"], 5180)
        conf_txt = (self.stub_state / "hostapd_conf_copy").read_text(encoding="utf-8")
        self.assertIn("hw_mode=a", conf_txt)
        self.assertIn("channel=36", conf_txt)
        self.assertIn("wpa_key_mgmt=SAE", conf_txt)
        self.assertIn("ieee80211w=2", conf_txt)
        self.assertIn("sae_password=ValidPassword1", conf_txt)
        self.send_raw({"action": "stop"})

    # ── Slice 11: Missing uplink fails cleanly with no side effects ─────────
    def test_missing_uplink_reports_and_fails_cleanly(self):
        self.start_daemon(extra_env={"STUB_UPLINK": "NONE"})
        cr = self.run_cli("capabilities")
        self.assertEqual(cr.returncode, 0, cr.stderr)
        caps = json.loads(cr.stdout)
        self.assertIsNone(caps["uplink"]["interface"])
        self.assertIsNone(caps["uplink"]["type"])

        sr = self.run_cli("start")
        self.assertNotEqual(sr.returncode, 0)
        st = json.loads(sr.stdout)
        self.assertEqual(st["state"], "error")
        self.assertIn("uplink", st["error"].lower())
        self.assertFalse((self.stub_state / "go_active").exists())
        self.assertFalse((self.stub_state / "ap_iface").exists())
        self.assertFalse((self.run_dir / "dnsmasq.pid").exists())
        self.assertFalse((self.run_dir / "hostapd.pid").exists())
        self.assertEqual(self.ip_forward.read_text(encoding="utf-8").strip(), "0")

    # ── Slice 12: Unavailable band/mode fails cleanly with zero leaks ───────
    def test_unavailable_band_and_mode_fail_cleanly(self):
        self.start_daemon(extra_env={"STUB_UPLINK": "wlp0s20f3", "STUB_PHY": "no_ir"})
        cfg_5g = {
            "ssid": "nope-5g",
            "security": "wpa2-psk",
            "password": "ValidPassword1",
            "band": "5ghz",
            "maxClients": 4,
            "autoOffEnabled": True,
            "autoOffSeconds": 300,
        }
        resp_5g = self.send_raw({"action": "start", "config": cfg_5g})
        self.assertFalse(resp_5g["ok"])
        self.assertIn("no IR", resp_5g["error"])
        self.assertEqual(resp_5g["status"]["state"], "error")
        self.assertFalse((self.stub_state / "go_active").exists())
        self.assertFalse((self.stub_state / "ap_iface").exists())
        self.assertFalse((self.stub_state / "sta_disconnected").exists())

        cfg_24 = dict(cfg_5g, band="2.4ghz")
        resp_ap = self.send_raw({"action": "start", "config": cfg_24, "mode": "ap"})
        self.assertFalse(resp_ap["ok"])
        self.assertIn("unavailable", resp_ap["error"].lower())
        self.assertFalse((self.stub_state / "go_active").exists())
        self.assertFalse((self.stub_state / "ap_iface").exists())
        self.assertFalse((self.run_dir / "dnsmasq.pid").exists())
        self.assertFalse((self.run_dir / "hostapd.pid").exists())
        self.assertEqual(self.ip_forward.read_text(encoding="utf-8").strip(), "0")

    # ── Slice 13: hostapd startup failure rolls back virtual AP cleanly ─────
    def test_hostapd_failure_rolls_back_ap_iface_and_state(self):
        self.start_daemon(
            extra_env={
                "STUB_UPLINK": "enp0s31f6",
                "STUB_STA_CONNECTED": "0",
                "STUB_FAIL": "hostapd",
            }
        )
        r = self.run_cli("start")
        self.assertNotEqual(r.returncode, 0)
        st = json.loads(r.stdout)
        self.assertEqual(st["state"], "error")
        self.assertIn("hostapd", st["error"].lower())
        self.assertFalse((self.stub_state / "ap_iface").exists())
        self.assertFalse((self.run_dir / "hostapd.pid").exists())
        self.assertFalse((self.run_dir / "hostapd.conf").exists())
        self.assertEqual(self.ip_forward.read_text(encoding="utf-8").strip(), "0")

    # ── Slice 14: Client station/lease merge & CLI clients / set-auto-off ───
    def test_parses_and_merges_station_dump_and_dnsmasq_leases(self):
        import hotspot_daemon

        station_dump = """\
Station AA:BB:CC:DD:EE:01 (on p2p-wlp0s20-0)
\tinactive time:\t120 ms
\tsignal:\t\t-42 dBm
Station aa:bb:cc:dd:ee:02 (on p2p-wlp0s20-0)
\tinactive time:\t400 ms
Station aa:bb:cc:dd:ee:03 (on p2p-wlp0s20-0)
\tinactive time:\t50 ms
Station aa:bb:cc:dd:ee:01 (on p2p-wlp0s20-0)
"""
        leases_text = """\
1735250000 aa:bb:cc:dd:ee:01 10.42.0.10 pixel-9 01:aa:bb:cc:dd:ee:01
1735250000 AA:BB:CC:DD:EE:02 10.42.0.11 * *
1735250000 aa:bb:cc:dd:ee:ff 10.42.0.99 stale-laptop 01:aa:bb:cc:dd:ee:ff
"""
        macs = hotspot_daemon.parse_station_dump(station_dump)
        self.assertEqual(
            macs,
            ["aa:bb:cc:dd:ee:01", "aa:bb:cc:dd:ee:02", "aa:bb:cc:dd:ee:03"],
        )
        leases = hotspot_daemon.parse_dnsmasq_leases(leases_text)
        merged = hotspot_daemon.merge_clients(macs, leases)
        self.assertEqual(
            merged,
            [
                {"mac": "aa:bb:cc:dd:ee:01", "ip": "10.42.0.10", "hostname": "pixel-9"},
                {"mac": "aa:bb:cc:dd:ee:02", "ip": "10.42.0.11", "hostname": ""},
                {"mac": "aa:bb:cc:dd:ee:03", "ip": "", "hostname": ""},
            ],
        )

    # ── Slice 15: Idle auto-off tick, reset on join, toggle off, and expiry ─
    def test_idle_auto_off_tick_reset_toggle_and_clean_shutdown(self):
        import hotspot_daemon

        now = [100.0]
        stations = [""]
        daemon_cfg = json.loads(self.daemon_cfg_path.read_text(encoding="utf-8"))
        ctrl = hotspot_daemon.HotspotController(
            daemon_cfg,
            clock=lambda: now[0],
            station_dump_fn=lambda _iface: stations[0],
        )

        # Point PATH at stub binaries so teardown exercises real cleanup code
        old_path = os.environ.get("PATH", "")
        os.environ["PATH"] = f"{self.stub_dir}:{old_path}"
        try:
            cfg = {
                "ssid": "idle-test",
                "security": "wpa2-psk",
                "password": "ValidPassword1",
                "band": "2.4ghz",
                "maxClients": 8,
                "autoOffEnabled": True,
                "autoOffSeconds": 300,
            }
            # Simulate active hotspot via real controller start
            resp = ctrl.handle_request({"action": "start", "config": cfg})
            self.assertTrue(resp["ok"], resp)
            self.assertEqual(resp["status"]["state"], "on")
            self.assertEqual(resp["status"]["idleSecondsRemaining"], 300)
            self.assertEqual(resp["status"]["clientCount"], 0)
            self.assertEqual(self.ip_forward.read_text(encoding="utf-8").strip(), "1")

            # Advance 45s with zero clients -> countdown ticks down
            now[0] = 145.0
            self.assertFalse(ctrl.tick_idle())
            st = ctrl.handle_request({"action": "status"})["status"]
            self.assertEqual(st["idleSecondsRemaining"], 255)
            self.assertEqual(st["state"], "on")

            # Client joins (with lease) -> idle timer resets immediately
            ctrl.lease_file.write_text(
                "1735250000 aa:bb:cc:dd:ee:01 10.42.0.10 pixel-9 *\n"
                "1735250000 aa:bb:cc:dd:ee:ff 10.42.0.99 stale-device *\n",
                encoding="utf-8",
            )
            stations[0] = "Station aa:bb:cc:dd:ee:01 (on p2p-wlp0s20-0)\n"
            now[0] = 200.0
            self.assertFalse(ctrl.tick_idle())
            cl = ctrl.handle_request({"action": "clients"})
            self.assertTrue(cl["ok"])
            self.assertEqual(cl["clientCount"], 1)
            self.assertEqual(
                cl["clients"],
                [{"mac": "aa:bb:cc:dd:ee:01", "ip": "10.42.0.10", "hostname": "pixel-9"}],
            )
            self.assertIsNone(cl["idleSecondsRemaining"])

            # Client leaves -> fresh 300s countdown starts from 250.0
            stations[0] = ""
            now[0] = 250.0
            self.assertFalse(ctrl.tick_idle())
            st = ctrl.handle_request({"action": "status"})["status"]
            self.assertEqual(st["idleSecondsRemaining"], 300)

            # Toggle auto-off OFF mid-session without restarting hotspot
            off_resp = ctrl.handle_request({"action": "set-auto-off", "autoOffEnabled": False})
            self.assertTrue(off_resp["ok"])
            self.assertEqual(off_resp["status"]["state"], "on")
            self.assertIs(off_resp["status"]["autoOffEnabled"], False)
            self.assertIsNone(off_resp["status"]["idleSecondsRemaining"])

            # Advance far past timeout while auto-off is disabled -> stays on
            now[0] = 1000.0
            self.assertFalse(ctrl.tick_idle())
            self.assertEqual(ctrl.rt.state, "on")

            # Re-enable auto-off -> fresh 300s countdown starts at 1000.0
            on_resp = ctrl.handle_request({"action": "set-auto-off", "autoOffEnabled": True})
            self.assertTrue(on_resp["ok"])
            self.assertIs(on_resp["status"]["autoOffEnabled"], True)
            self.assertEqual(on_resp["status"]["idleSecondsRemaining"], 300)

            # Invalid set-auto-off payload is rejected
            bad = ctrl.handle_request({"action": "set-auto-off", "autoOffEnabled": "yes"})
            self.assertFalse(bad["ok"])

            # Advance 299s -> still on with 1s remaining
            now[0] = 1299.0
            self.assertFalse(ctrl.tick_idle())
            self.assertEqual(ctrl.rt.state, "on")
            self.assertEqual(ctrl.rt.idle_seconds_remaining, 1)

            # Advance to 300s -> cleanly stops hotspot without disturbing STA
            now[0] = 1300.0
            self.assertTrue(ctrl.tick_idle())
            st_off = ctrl.handle_request({"action": "status"})["status"]
            self.assertEqual(st_off["state"], "off")
            self.assertIs(st_off["active"], False)
            self.assertEqual(st_off["clients"], [])
            self.assertIsNone(st_off["idleSecondsRemaining"])
            self.assertEqual(self.ip_forward.read_text(encoding="utf-8").strip(), "0")
            self.assertFalse((self.stub_state / "go_active").exists())
            self.assertFalse((self.stub_state / "sta_disconnected").exists())
            chains = json.loads((self.stub_state / "iptables_chains.json").read_text(encoding="utf-8"))
            for key in chains.keys():
                self.assertNotIn("nixos-hotspot-", key)
        finally:
            ctrl.shutdown()
            os.environ["PATH"] = old_path

    # ── Slice 16: CLI set-auto-off persists atomically with 0600 ────────────
    def test_cli_set_auto_off_persists_0600_and_clients_command(self):
        # Offline persistence preserves other fields and 0600 mode
        r_seed = self.run_cli("status")
        self.assertEqual(r_seed.returncode, 0, r_seed.stderr)
        cfg_path = self.xdg_state / "nixos" / "hotspot.json"
        before = json.loads(cfg_path.read_text(encoding="utf-8"))

        r_bad = self.run_cli("set-auto-off", "maybe")
        self.assertNotEqual(r_bad.returncode, 0)

        r_off = self.run_cli("set-auto-off", "off")
        self.assertEqual(r_off.returncode, 0, r_off.stderr)
        after = json.loads(cfg_path.read_text(encoding="utf-8"))
        self.assertEqual(stat.S_IMODE(cfg_path.stat().st_mode), 0o600)
        self.assertIs(after["autoOffEnabled"], False)
        self.assertEqual(after["ssid"], before["ssid"])
        self.assertEqual(after["password"], before["password"])

        # Online CLI set-auto-off updates running daemon without restarting
        self.start_daemon()
        r_start = self.run_cli("start")
        self.assertEqual(r_start.returncode, 0, r_start.stderr)
        st_start = json.loads(r_start.stdout)
        self.assertEqual(st_start["state"], "on")
        self.assertIsNone(st_start["idleSecondsRemaining"])

        r_on = self.run_cli("set-auto-off", "on")
        self.assertEqual(r_on.returncode, 0, r_on.stderr)
        st_on = json.loads(r_on.stdout)
        self.assertEqual(st_on["state"], "on")
        self.assertIs(st_on["autoOffEnabled"], True)
        self.assertEqual(st_on["idleSecondsRemaining"], 300)

        r_clients = self.run_cli("clients")
        self.assertEqual(r_clients.returncode, 0, r_clients.stderr)
        cl = json.loads(r_clients.stdout)
        self.assertEqual(cl["clients"], [])
        self.assertEqual(cl["clientCount"], 0)
        self.assertEqual(cl["maxClients"], 8)
        self.assertEqual(cl["idleSecondsRemaining"], 300)
    # ── Slice 14: get-config seeds 0600 and returns password ────────────────
    def test_get_config_seeds_0600_and_returns_password(self):
        r = self.run_cli("get-config")
        self.assertEqual(r.returncode, 0, r.stderr)
        cfg = json.loads(r.stdout)
        self.assertEqual(cfg["ssid"], "zbook-hotspot")
        self.assertEqual(cfg["security"], "wpa2-psk")
        self.assertEqual(len(cfg["password"]), 12)
        self.assertEqual(cfg["band"], "2.4ghz")
        self.assertEqual(cfg["maxClients"], 8)
        self.assertIs(cfg["autoOffEnabled"], True)
        self.assertEqual(cfg["autoOffSeconds"], 300)

        cfg_path = self.xdg_state / "nixos" / "hotspot.json"
        self.assertTrue(cfg_path.exists())
        self.assertEqual(stat.S_IMODE(cfg_path.stat().st_mode), 0o600)

    # ── Slice 15: set-config/apply via stdin validates & preserves autoOff ──
    def test_apply_via_stdin_rejects_invalid_and_persists_valid(self):
        self.start_daemon()
        r_get = self.run_cli("get-config")
        self.assertEqual(r_get.returncode, 0, r_get.stderr)
        orig_cfg = json.loads(r_get.stdout)
        cfg_path = self.xdg_state / "nixos" / "hotspot.json"

        bad_inputs = [
            ("empty stdin", ""),
            ("invalid json", "{not-json"),
            ("empty ssid", json.dumps({"ssid": ""})),
            ("utf8 >32 bytes", json.dumps({"ssid": "é" * 17})),
            ("forbidden char ssid", json.dumps({"ssid": "bad;ssid"})),
            ("short password", json.dumps({"password": "short"})),
            ("forbidden char password", json.dumps({"password": "bad$password"})),
            ("open with non-empty password", json.dumps({"security": "open", "password": "secret123"})),
            ("invalid security", json.dumps({"security": "wep"})),
            ("invalid band", json.dumps({"band": "6ghz"})),
            ("maxClients 0", json.dumps({"maxClients": 0})),
            ("maxClients 17", json.dumps({"maxClients": 17})),
            ("unknown key", json.dumps({"bogus": 123})),
        ]
        for label, payload in bad_inputs:
            with self.subTest(label=label):
                r = self.run_cli("apply", stdin_text=payload)
                self.assertNotEqual(r.returncode, 0, f"{label} should fail: {r.stdout} {r.stderr}")
                self.assertEqual(json.loads(cfg_path.read_text(encoding="utf-8")), orig_cfg)

        # Valid partial update omits autoOffEnabled/autoOffSeconds — they must be preserved
        patch = {
            "ssid": "studio-ap",
            "security": "wpa3-sae",
            "password": "StrongPassword9",
            "maxClients": 12,
        }
        r_ok = self.run_cli("set-config", stdin_text=json.dumps(patch))
        self.assertEqual(r_ok.returncode, 0, r_ok.stderr)
        st = json.loads(r_ok.stdout)
        self.assertEqual(st["state"], "off")
        self.assertEqual(st["ssid"], "studio-ap")
        self.assertEqual(st["security"], "wpa3-sae")
        self.assertEqual(st["maxClients"], 12)

        saved = json.loads(cfg_path.read_text(encoding="utf-8"))
        self.assertEqual(stat.S_IMODE(cfg_path.stat().st_mode), 0o600)
        self.assertEqual(saved["ssid"], "studio-ap")
        self.assertEqual(saved["security"], "wpa3-sae")
        self.assertEqual(saved["password"], "StrongPassword9")
        self.assertEqual(saved["maxClients"], 12)
        self.assertIs(saved["autoOffEnabled"], True)
        self.assertEqual(saved["autoOffSeconds"], 300)

        # Open is rejected while Wi-Fi STA forces P2P-GO
        r_open_wifi = self.run_cli("apply", stdin_text=json.dumps({"security": "open"}))
        self.assertNotEqual(r_open_wifi.returncode, 0)
        self.assertIn("P2P-GO", r_open_wifi.stderr)

        # On Ethernet-only AP mode, switching to open without specifying password clears it cleanly
        self.stop_daemon()
        self.start_daemon(extra_env={"STUB_UPLINK": "enp0s31f6", "STUB_STA_CONNECTED": "0", "STUB_PHY": "no_ir"})
        r_open = self.run_cli("apply", stdin_text=json.dumps({"security": "open"}))
        self.assertEqual(r_open.returncode, 0, r_open.stderr)
        saved_open = json.loads(cfg_path.read_text(encoding="utf-8"))
        self.assertEqual(saved_open["security"], "open")
        self.assertEqual(saved_open["password"], "")

    # ── Slice 16: apply rejects unavailable band without dropping active AP ─
    def test_apply_rejects_unavailable_band_without_stopping_active_hotspot(self):
        self.start_daemon(extra_env={"STUB_UPLINK": "wlp0s20f3", "STUB_PHY": "no_ir"})
        r_start = self.run_cli("start")
        self.assertEqual(r_start.returncode, 0, r_start.stderr)
        orig_cfg = json.loads((self.xdg_state / "nixos" / "hotspot.json").read_text(encoding="utf-8"))

        r_bad = self.run_cli("apply", stdin_text=json.dumps({"band": "5ghz"}))
        self.assertNotEqual(r_bad.returncode, 0)
        self.assertIn("no IR", r_bad.stderr)
        st = json.loads(r_bad.stdout)
        self.assertEqual(st["state"], "on")
        self.assertIs(st["active"], True)
        self.assertTrue((self.stub_state / "go_active").exists())
        self.assertFalse((self.stub_state / "sta_disconnected").exists())
        self.assertEqual(
            json.loads((self.xdg_state / "nixos" / "hotspot.json").read_text(encoding="utf-8")),
            orig_cfg,
        )

    # ── Slice 17: apply restarts active hotspot cleanly with new parameters ─
    def test_apply_restarts_active_hotspot_with_new_params(self):
        self.start_daemon(extra_env={"STUB_UPLINK": "wlp0s20f3", "STUB_PHY": "no_ir"})
        r_start = self.run_cli("start")
        self.assertEqual(r_start.returncode, 0, r_start.stderr)
        self.log_file.unlink(missing_ok=True)

        patch = {
            "ssid": "restarted-ap",
            "security": "wpa2-wpa3-mixed",
            "password": "NewPassword123",
            "maxClients": 5,
        }
        r_apply = self.run_cli("apply", stdin_text=json.dumps(patch))
        self.assertEqual(r_apply.returncode, 0, r_apply.stderr)
        st = json.loads(r_apply.stdout)
        self.assertEqual(st["state"], "on")
        self.assertIs(st["active"], True)
        self.assertEqual(st["ssid"], "restarted-ap")
        self.assertEqual(st["security"], "wpa2-wpa3-mixed")
        self.assertEqual(st["maxClients"], 5)
        self.assertFalse((self.stub_state / "sta_disconnected").exists())

        logs = read_logs(self.log_file)
        add_pg = [e["args"] for e in logs if e["tool"] == "busctl" and "AddPersistentGroup" in e["args"]]
        self.assertEqual(len(add_pg), 1)
        self.assertEqual(add_pg[0][add_pg[0].index("ssid") : add_pg[0].index("ssid") + 3], ["ssid", "s", "restarted-ap"])
        self.assertEqual(add_pg[0][add_pg[0].index("key_mgmt") : add_pg[0].index("key_mgmt") + 3], ["key_mgmt", "s", "WPA-PSK SAE"])
        dm_calls = [e["args"] for e in logs if e["tool"] == "dnsmasq"]
        self.assertEqual(len(dm_calls), 1)
        self.assertIn("--dhcp-lease-max=5", dm_calls[0])

        saved = json.loads((self.xdg_state / "nixos" / "hotspot.json").read_text(encoding="utf-8"))
        self.assertEqual(saved["ssid"], "restarted-ap")
        self.assertEqual(saved["maxClients"], 5)

    # ── Slice 18: apply failure rolls back active hotspot without dropping STA
    def test_apply_failure_rolls_back_and_preserves_uplink(self):
        self.start_daemon(extra_env={"STUB_UPLINK": "wlp0s20f3", "STUB_PHY": "no_ir"})
        r_start = self.run_cli("start")
        self.assertEqual(r_start.returncode, 0, r_start.stderr)
        orig_cfg = json.loads((self.xdg_state / "nixos" / "hotspot.json").read_text(encoding="utf-8"))

        # Next GroupAdd (for the new config) fails once; rollback GroupAdd succeeds.
        (self.stub_state / "fail_next_group_add").write_text("1", encoding="utf-8")
        r_apply = self.run_cli("apply", stdin_text=json.dumps({"ssid": "broken-ap"}))
        self.assertNotEqual(r_apply.returncode, 0)
        self.assertIn("GroupAdd", r_apply.stderr)
        st = json.loads(r_apply.stdout)
        self.assertEqual(st["state"], "on")
        self.assertIs(st["active"], True)
        self.assertIsNone(st["error"])
        self.assertEqual(st["ssid"], orig_cfg["ssid"])
        self.assertTrue((self.stub_state / "go_active").exists())
        self.assertFalse((self.stub_state / "sta_disconnected").exists())
        self.assertEqual(
            json.loads((self.xdg_state / "nixos" / "hotspot.json").read_text(encoding="utf-8")),
            orig_cfg,
        )

    def test_stop_clears_stale_dnsmasq_leases_and_logs(self):
        self.start_daemon()
        r_start = self.run_cli("start")
        self.assertEqual(r_start.returncode, 0, r_start.stderr)
        lease_file = self.run_dir / "dnsmasq.leases"
        lease_file.write_text("1735260000 aa:bb:cc:dd:ee:01 10.42.0.10 phone *\n", encoding="utf-8")
        self.assertTrue((self.run_dir / "dnsmasq.log").exists())

        r_stop = self.run_cli("stop")
        self.assertEqual(r_stop.returncode, 0, r_stop.stderr)
        self.assertFalse(lease_file.exists())
        self.assertFalse((self.run_dir / "dnsmasq.log").exists())

    def test_mid_session_dnsmasq_crash_transitions_to_error(self):
        self.start_daemon()
        r_start = self.run_cli("start")
        self.assertEqual(r_start.returncode, 0, r_start.stderr)
        pid_file = self.run_dir / "dnsmasq.pid"
        dm_pid = int(pid_file.read_text(encoding="utf-8").strip())
        os.kill(dm_pid, signal.SIGKILL)
        deadline = time.time() + 3.0
        st = {}
        while time.time() < deadline:
            r_status = self.run_cli("status")
            self.assertEqual(r_status.returncode, 0, r_status.stderr)
            st = json.loads(r_status.stdout)
            if st["state"] == "error":
                break
            time.sleep(0.1)
        self.assertEqual(st.get("state"), "error")
        self.assertIn("dnsmasq exited unexpectedly", st.get("error") or "")
        self.assertFalse((self.stub_state / "go_active").exists())


if __name__ == "__main__":
    unittest.main()
