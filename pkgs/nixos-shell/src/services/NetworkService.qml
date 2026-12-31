pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import "internal/NetworkHelpers.js" as NetHelpers

QtObject {
  id: root

  readonly property string qrencodeBin: Quickshell.env("NIXOS_QRENCODE_BIN") || "qrencode"
  readonly property string curlBin: Quickshell.env("NIXOS_CURL_BIN") || "curl"

  // Live network telemetry (polled while WifiMenu is open)
  property string networkIface: ""
  property string networkType: ""
  property string activeConnectionName: ""
  property string activeConnectionUuid: ""
  property string ipAddress: ""
  property string gateway: ""
  property string linkSpeed: ""
  property string networkFreq: ""
  property real rxBytes: 0
  property real txBytes: 0
  property bool hasTransferStats: false
  property real _prevRxBytes: 0
  property real _prevTxBytes: 0
  property real _prevSampleTime: 0
  property string _prevIface: ""
  property real downloadRate: 0
  property real uploadRate: 0

  // Lightweight on-hover telemetry (no ICMP pings; polled only while hovering Wi-Fi item)
  readonly property bool hoverTelemetryActive: TooltipService.hoverKey === "wifi"
  property bool hoverHasRate: false
  property real hoverDownloadRate: 0
  property real hoverUploadRate: 0
  property real _hoverPrevRx: -1
  property real _hoverPrevTx: -1
  property real _hoverPrevTs: 0
  property string _hoverPrevIface: ""

  onHoverTelemetryActiveChanged: {
    if (hoverTelemetryActive) {
      _hoverPrevRx = -1
      _hoverPrevTx = -1
      _hoverPrevTs = 0
      _hoverPrevIface = ""
      hoverHasRate = false
      hoverDownloadRate = 0
      hoverUploadRate = 0
      refreshHoverNetworkDetails()
    }
  }

  property string _pingIface: ""
  property var _routerPingSamples: []
  property var _internetPingSamples: []
  property real routerPingLatency: -1
  property real internetPingLatency: -1
  property int internetPingPacketLoss: 0
  readonly property int _pingHistoryWindow: 24
  readonly property int _pingAverageWindow: 5
  readonly property bool hasInternetPing: NetHelpers.internetPingReadable(_internetPingSamples, connectivity)

  // Captive portal / connectivity state (native NetworkManager + multi-NIC promotion)
  readonly property var _connectivityStates: ({
    Portal: NetworkConnectivity.Portal,
    Limited: NetworkConnectivity.Limited,
    Full: NetworkConnectivity.Full,
    None: NetworkConnectivity.None
  })
  readonly property var _failReasons: ({
    NoSecrets: ConnectionFailReason.NoSecrets,
    WifiAuthTimeout: ConnectionFailReason.WifiAuthTimeout,
    WifiNetworkLost: ConnectionFailReason.WifiNetworkLost,
    WifiClientDisconnected: ConnectionFailReason.WifiClientDisconnected,
    WifiClientFailed: ConnectionFailReason.WifiClientFailed
  })
  readonly property bool connectivityChecksEnabled: networkManagerAvailable
    && Networking.canCheckConnectivity && Networking.connectivityCheckEnabled
  readonly property bool nativeLimited: Networking.connectivity === NetworkConnectivity.Limited
  readonly property bool nativeFull: Networking.connectivity === NetworkConnectivity.Full
  property bool limitedSettled: false
  property string portalIface: ""
  property int _detailsGen: 0
  property int _detailsReq: -1
  property int _hoverNetReq: -1
  property int _pwGen: 0
  property int _pwTargetGen: -1
  property bool _pwStdoutDone: false
  property bool _pwExited: false
  property int _pwExitCode: 0
  property string _pwStdoutBuf: ""
  property bool _entStderrDone: false
  property bool _entExited: false
  property int _entExitCode: 0
  property string _entStderrBuf: ""
  property bool _dnsStderrDone: false
  property bool _dnsExited: false
  property int _dnsExitCode: 0
  property string _dnsStderrBuf: ""
  property bool _speedStdoutDone: false
  property bool _speedExited: false
  property int _speedExitCode: 0
  property string _speedStdoutBuf: ""

  readonly property string connectionKind: {
    if (ethernetConnected) return "ethernet"
    if (wifiConnected) return "wifi"
    return "disconnected"
  }
  readonly property string connectedLinksKey: {
    const list = devices || []
    const names = []
    for (let i = 0; i < list.length; i++) {
      const d = list[i]
      if (d && d.connected && d.name) names.push(d.name)
    }
    return names.sort().join(",")
  }
  readonly property string connectionKey: connectionKind === "wifi" && wifiDevice
    ? ("wifi:" + wifiDevice.name)
    : (connectionKind === "ethernet" ? ("ethernet:" + connectedLinksKey) : "")

  readonly property string connectivity: NetHelpers.connectivityState(
    connectionKind !== "disconnected",
    Networking.connectivity,
    _connectivityStates,
    connectivityChecksEnabled,
    limitedSettled,
    portalIface
  )
  readonly property bool hasCaptivePortal: connectivity === "portal"
  readonly property bool isRestricted: hasCaptivePortal || connectivity === "limited"

  onNativeLimitedChanged: if (!nativeLimited) limitedSettled = false
  onNativeFullChanged: if (nativeFull) _resetPortalIface()
  onConnectedLinksKeyChanged: _resetPortalIface()
  onConnectionKeyChanged: {
    _resetPortalIface()
    Qt.callLater(checkConnectivity)
  }
  onConnectivityChecksEnabledChanged: {
    if (!connectivityChecksEnabled) _resetPortalIface()
    Qt.callLater(checkConnectivity)
  }

  function _resetPortalIface() {
    _detailsGen += 1
    const gen = _detailsGen
    Qt.callLater(function() {
      if (root._detailsGen === gen && root.portalIface !== "") root.portalIface = ""
    })
  }

  function checkConnectivity() {
    if (connectivityChecksEnabled && connectionKind !== "disconnected") {
      Networking.checkConnectivity()
    }
  }

  function openCaptivePortal() {
    if (!hasCaptivePortal) return false
    const url = NetHelpers.CAPTIVE_PORTAL_URL
    const script = [
      "url=\"$1\"",
      "if command -v chromium >/dev/null 2>&1; then",
      "  profile=$(mktemp -d \"${XDG_RUNTIME_DIR:-/tmp}/nixos-captive-portal.XXXXXX\")",
      "  ( chromium --app=\"$url\" --class=nixos-captive-portal --user-data-dir=\"$profile\" \\",
      "      --no-proxy-server --disable-extensions --no-first-run --no-default-browser-check \\",
      "      --password-store=basic \\",
      "      --disable-features=HttpsUpgrades,HttpsFirstBalancedMode,HttpsFirstModeV2,HttpsFirstModeV2ForEngagedSites,HttpsFirstModeV2ForTypicallySecureUsers \\",
      "      >/dev/null 2>&1; rm -rf \"$profile\" ) &",
      "else",
      "  xdg-open \"$url\" >/dev/null 2>&1 &",
      "fi"
    ].join("\n")
    Quickshell.execDetached(["sh", "-c", script, "nixos-captive-portal", url])
    return true
  }

  // OWE transition-mode active-AP signal fallback
  property int activeApSignal: -1
  property int _activeApGen: 0
  property int _activeApReq: -1
  readonly property bool needsActiveApSignal: connectionKind === "wifi"
    && !(connectedWifi && (connectedWifi.signalStrength || 0) > 0)
  readonly property int connectedSignalPercent: connectionKind === "wifi"
    ? NetHelpers.connectedSignalStrength(connectedWifi ? connectedWifi.signalStrength : 0, activeApSignal)
    : -1

  onConnectionKindChanged: {
    if (connectionKind !== "wifi") _resetActiveApSignal()
  }

  function _resetActiveApSignal() {
    activeApSignal = -1
    _activeApGen += 1
  }

  function pollActiveApSignal() {
    if (_activeApProc.running || !wifiDevice || !wifiDevice.name) return
    _activeApReq = _activeApGen
    _activeApProc.command = [
      "nmcli", "-t", "-f", "IN-USE,SIGNAL", "device", "wifi", "list",
      "ifname", wifiDevice.name, "--rescan", "no"
    ]
    _activeApProc.running = true
  }

  // Wi-Fi band state
  property string bandCurrent: ""
  property string bandSelected: "auto"
  property var bandAvailable: []
  property string pendingBand: ""

  // Active Wi-Fi password reveal (cleared on menu close)
  property string activeWifiPassword: ""
  property string passwordFetchError: ""
  property bool passwordFetching: false
  property bool _pwCancelled: false

  // Active Wi-Fi QR share state (temp file deleted on hide/close)
  property string qrImagePath: ""
  property string qrError: ""
  property bool qrGenerating: false
  property int _qrGen: 0
  property bool _qrCancelled: false
  property bool _qrPendingAfterPw: false
  property string _qrPayload: ""
  property string _qrTargetPath: ""
  property int _qrTargetGen: -1

  // DNS provider state (loaded/edited inside collapsed Advanced section)
  readonly property var dnsProviders: NetHelpers.DNS_PROVIDERS
  property string dnsProvider: "DHCP"
  property string pendingDnsProvider: ""
  property string _dnsTargetProvider: ""
  property string dnsCustomValue: ""
  property string dnsError: ""
  readonly property string dnsEffective: pendingDnsProvider !== "" ? pendingDnsProvider : dnsProvider
  readonly property bool dnsBusy: pendingDnsProvider !== "" || _dnsApplyProc.running

  // Lightweight curl speed test state (inside collapsed Advanced section)
  property string speedTestState: "idle" // "idle" | "download" | "upload" | "done" | "error"
  property string speedTestDown: ""
  property string speedTestUp: ""
  property string speedTestError: ""
  readonly property bool speedTestRunning: speedTestState === "download" || speedTestState === "upload"
  property int _speedGen: 0
  property int _speedTargetGen: -1
  property string _speedPhase: "download"

  // Deferred failure metadata (gives NM connectionFailed a short head start)
  property string _failDelaySsid: ""
  property int _failDelayReason: -1
  property string _failDelayMsg: ""
  property string _enterpriseSecret: ""

  // Clipboard feedback
  property string copiedField: ""

  // Per-row Wi-Fi action state
  property string networkActionSsid: ""
  property string networkActionKind: "" // "connect" | "disconnect" | "forget"
  property bool _actionIsEnterprise: false
  property bool _actionNeedsCreds: false
  property string _actionIdentity: ""
  property var _actionNetworkObj: null
  property string networkFailureSsid: ""
  property string networkFailureKind: ""
  property string networkFailureReason: ""
  readonly property bool networkBusy: networkActionKind !== ""

  signal repromptRequested(string ssid, string reason, bool enterprise, string identity)

  // Multi-monitor scan ownership (matches BluetoothService pattern)
  property var _scanOwners: ({})
  readonly property bool hasScanOwners: Object.keys(_scanOwners).length > 0
  property bool _manualScanPaused: false
  property bool _manualScanOverride: false
  property var _scannerDevice: null

  function registerScanOwner(ownerId) {
    const id = String(ownerId || "").trim()
    if (!id) return
    const next = Object.assign({}, _scanOwners)
    next[id] = true
    _scanOwners = next
    _manualScanPaused = false
    _syncScannerState()
  }

  function unregisterScanOwner(ownerId) {
    const id = String(ownerId || "").trim()
    if (!id || !_scanOwners[id]) return
    const next = Object.assign({}, _scanOwners)
    delete next[id]
    _scanOwners = next
    if (Object.keys(next).length === 0) _manualScanOverride = false
    _syncScannerState()
  }

  function toggleManualScan() {
    if (!wifiDevice || !wifiEnabled) return false
    if (wifiScanning) {
      _manualScanPaused = true
      _manualScanOverride = false
    } else {
      _manualScanPaused = false
      _manualScanOverride = true
    }
    _syncScannerState()
    return true
  }

  function _syncScannerState() {
    const dev = wifiDevice
    if (_scannerDevice && _scannerDevice !== dev) {
      _scannerDevice.scannerEnabled = false
    }
    _scannerDevice = dev
    if (!dev) return
    const want = wifiEnabled && ((hasScanOwners && !_manualScanPaused) || _manualScanOverride)
    if (dev.scannerEnabled !== want) {
      dev.scannerEnabled = want
    }
  }

  function setWifiScanning(enabled) {
    if (!wifiDevice) return false
    if (enabled) {
      _manualScanPaused = false
      _manualScanOverride = true
    } else {
      _manualScanPaused = true
      _manualScanOverride = false
    }
    _syncScannerState()
    return true
  }

  // Sealed formatting helpers (keeps internal/NetworkHelpers.js private to services/)
  function formatRate(bytesPerSec) { return NetHelpers.formatRate(bytesPerSec) }
  function formatBytes(bytes) { return NetHelpers.formatBytes(bytes) }
  function formatPingLatency(ms, hasSamples) { return NetHelpers.formatPingLatency(ms, hasSamples) }
  function formatPacketLoss(lossPct, hasSamples) { return NetHelpers.formatPacketLoss(lossPct, hasSamples) }
  function formatFreq(freqMhz) { return NetHelpers.freqToBand(freqMhz) }
  function bandSectionTitle(effective, current) { return NetHelpers.bandSectionTitle(effective, current) }
  function bandLabel(band) { return NetHelpers.bandLabel(band) }
  function wifiSectionTitle(rows, index) { return NetHelpers.wifiSectionTitle(rows, index) }
  function wifiIcon(strength) { return NetHelpers.wifiIcon(strength) }
  function wifiRowActions(row) { return NetHelpers.wifiRowActions(row) }
  function clampActionIndex(index, actions) { return NetHelpers.clampActionIndex(index, actions) }
  function sortWifiRows(rows, held) { return NetHelpers.sortWifiRows(rows, held) }

  function networkIcon() {
    const strength = connectionKind === "wifi" ? (connectedSignalPercent / 100) : 1.0
    return NetHelpers.connectionIcon(connectionKind, strength, connectivity)
  }

  function resetNetworkTelemetry() {
    _prevSampleTime = 0
    _prevIface = ""
    downloadRate = 0
    uploadRate = 0
    _pingIface = ""
    _routerPingSamples = []
    _internetPingSamples = []
    routerPingLatency = -1
    internetPingLatency = -1
    internetPingPacketLoss = 0
    copiedField = ""
  }

  function refreshNetworkDetails() {
    if (_netInfoProc.running) return
    _detailsReq = _detailsGen
    _netInfoProc.command = [
      "sh", "-c",
      "portal_iface=$(nmcli -t -f DEVICE,TYPE,STATE,IP4-CONNECTIVITY,IP6-CONNECTIVITY device status 2>/dev/null "
      + "| awk -F: '$2!=\"loopback\" && $2!=\"wifi-p2p\" && $3==\"connected\" && ($4==\"portal\" || $5==\"portal\"){print $1; exit}'); "
      + "iface=$(ip -o -4 route show default 2>/dev/null | awk '{print $5; exit}'); "
      + "[ -n \"$iface\" ] || iface=$(ip -o -6 route show default 2>/dev/null | awk '{print $5; exit}'); "
      + "if [ -z \"$iface\" ]; then printf 'portal_iface\\t%s\\n' \"$portal_iface\"; exit 0; fi; "
      + "nm_type=$(nmcli -t -g GENERAL.TYPE device show \"$iface\" 2>/dev/null | head -n1); "
      + "con=$(nmcli -t -g GENERAL.CONNECTION device show \"$iface\" 2>/dev/null | head -n1); "
      + "uuid=$(nmcli -t -g GENERAL.CON-UUID device show \"$iface\" 2>/dev/null | head -n1); "
      + "case \"$nm_type\" in wifi|802-11-wireless) kind=wifi ;; ethernet|802-3-ethernet) kind=ethernet ;; *) kind=\"$nm_type\" ;; esac; "
      + "addr=$(ip -o -4 addr show dev \"$iface\" scope global 2>/dev/null | awk '{print $4; exit}'); "
      + "[ -n \"$addr\" ] || addr=$(ip -o -6 addr show dev \"$iface\" scope global 2>/dev/null | awk '{print $4; exit}'); "
      + "ip_addr=${addr%%/*}; "
      + "gw=$(ip -o route show default dev \"$iface\" 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i==\"via\"){print $(i+1); exit}}'); "
      + "rx=$(cat \"/sys/class/net/$iface/statistics/rx_bytes\" 2>/dev/null || echo 0); "
      + "tx=$(cat \"/sys/class/net/$iface/statistics/tx_bytes\" 2>/dev/null || echo 0); "
      + "spd=''; freq=''; "
      + "if [ \"$kind\" = wifi ]; then "
      + "  line=$(nmcli -t -f IN-USE,FREQ,RATE device wifi list ifname \"$iface\" --rescan no 2>/dev/null | awk -F: '$1==\"*\"{print; exit}'); "
      + "  freq=$(printf '%s' \"$line\" | cut -d: -f2 | tr -dc '0-9'); "
      + "  spd=$(printf '%s' \"$line\" | cut -d: -f3); "
      + "  if command -v iw >/dev/null 2>&1; then "
      + "    iw_out=$(iw dev \"$iface\" link 2>/dev/null); "
      + "    iw_spd=$(printf '%s\\n' \"$iw_out\" | awk '/tx bitrate:/{tx=$3} /rx bitrate:/{rx=$3} END{v=(tx != \"\" ? tx : rx); if (v+0 > 0) printf \"%.0f Mbit/s\", v}'); "
      + "    [ -n \"$iw_spd\" ] && spd=\"$iw_spd\"; "
      + "  fi; "
      + "else "
      + "  s=$(cat \"/sys/class/net/$iface/speed\" 2>/dev/null); "
      + "  [ \"${s:-0}\" -gt 0 ] 2>/dev/null && spd=\"${s} Mbit/s\"; "
      + "fi; "
      + "tmp=$(mktemp -d) || tmp=''; r_ms=-1; i_ms=-1; "
      + "if [ -n \"$tmp\" ]; then "
      + "  ( [ -n \"$gw\" ] && m=$(ping -n -c1 -W1 -I \"$iface\" \"$gw\" 2>/dev/null | sed -n 's/.*time=\\([0-9.]*\\).*/\\1/p' | head -n1); printf '%s' \"${m:--1}\" >\"$tmp/r\" ) & "
      + "  ( m=$(ping -n -c1 -W1 -I \"$iface\" 1.1.1.1 2>/dev/null | sed -n 's/.*time=\\([0-9.]*\\).*/\\1/p' | head -n1); printf '%s' \"${m:--1}\" >\"$tmp/i\" ) & "
      + "  wait; r_ms=$(cat \"$tmp/r\" 2>/dev/null); i_ms=$(cat \"$tmp/i\" 2>/dev/null); rm -rf \"$tmp\"; "
      + "fi; "
      + "printf 'iface\\t%s\\ntype\\t%s\\ncon\\t%s\\nuuid\\t%s\\nip\\t%s\\ngateway\\t%s\\nspeed\\t%s\\nfreq\\t%s\\nrx_bytes\\t%s\\ntx_bytes\\t%s\\nrouter_ping_ms\\t%s\\ninternet_ping_ms\\t%s\\nportal_iface\\t%s\\n' "
      + "  \"$iface\" \"$kind\" \"$con\" \"$uuid\" \"$ip_addr\" \"$gw\" \"$spd\" \"$freq\" \"$rx\" \"$tx\" \"$r_ms\" \"$i_ms\" \"$portal_iface\""
    ]
    _netInfoProc.running = true
  }

  function refreshHoverNetworkDetails() {
    if (_hoverNetProc.running) return
    _hoverNetReq = _detailsGen
    _hoverNetProc.command = [
      "sh", "-c",
      "portal_iface=$(nmcli -t -f DEVICE,TYPE,STATE,IP4-CONNECTIVITY,IP6-CONNECTIVITY device status 2>/dev/null "
      + "| awk -F: '$2!=\"loopback\" && $2!=\"wifi-p2p\" && $3==\"connected\" && ($4==\"portal\" || $5==\"portal\"){print $1; exit}'); "
      + "iface=$(ip -o -4 route show default 2>/dev/null | awk '{print $5; exit}'); "
      + "[ -n \"$iface\" ] || iface=$(ip -o -6 route show default 2>/dev/null | awk '{print $5; exit}'); "
      + "if [ -z \"$iface\" ]; then printf 'portal_iface\\t%s\\n' \"$portal_iface\"; exit 0; fi; "
      + "nm_type=$(nmcli -t -g GENERAL.TYPE device show \"$iface\" 2>/dev/null | head -n1); "
      + "case \"$nm_type\" in wifi|802-11-wireless) kind=wifi ;; ethernet|802-3-ethernet) kind=ethernet ;; *) kind=\"$nm_type\" ;; esac; "
      + "addr=$(ip -o -4 addr show dev \"$iface\" scope global 2>/dev/null | awk '{print $4; exit}'); "
      + "[ -n \"$addr\" ] || addr=$(ip -o -6 addr show dev \"$iface\" scope global 2>/dev/null | awk '{print $4; exit}'); "
      + "ip_addr=${addr%%/*}; "
      + "rx=$(cat \"/sys/class/net/$iface/statistics/rx_bytes\" 2>/dev/null || echo 0); "
      + "tx=$(cat \"/sys/class/net/$iface/statistics/tx_bytes\" 2>/dev/null || echo 0); "
      + "spd=''; freq=''; "
      + "if [ \"$kind\" = wifi ]; then "
      + "  line=$(nmcli -t -f IN-USE,FREQ,RATE device wifi list ifname \"$iface\" --rescan no 2>/dev/null | awk -F: '$1==\"*\"{print; exit}'); "
      + "  freq=$(printf '%s' \"$line\" | cut -d: -f2 | tr -dc '0-9'); "
      + "  spd=$(printf '%s' \"$line\" | cut -d: -f3); "
      + "  if command -v iw >/dev/null 2>&1; then "
      + "    iw_out=$(iw dev \"$iface\" link 2>/dev/null); "
      + "    iw_spd=$(printf '%s\\n' \"$iw_out\" | awk '/tx bitrate:/{tx=$3} /rx bitrate:/{rx=$3} END{v=(tx != \"\" ? tx : rx); if (v+0 > 0) printf \"%.0f Mbit/s\", v}'); "
      + "    [ -n \"$iw_spd\" ] && spd=\"$iw_spd\"; "
      + "  fi; "
      + "else "
      + "  s=$(cat \"/sys/class/net/$iface/speed\" 2>/dev/null); "
      + "  [ \"${s:-0}\" -gt 0 ] 2>/dev/null && spd=\"${s} Mbit/s\"; "
      + "fi; "
      + "printf 'iface\\t%s\\ntype\\t%s\\nip\\t%s\\nspeed\\t%s\\nfreq\\t%s\\nrx_bytes\\t%s\\ntx_bytes\\t%s\\nportal_iface\\t%s\\n' "
      + "  \"$iface\" \"$kind\" \"$ip_addr\" \"$spd\" \"$freq\" \"$rx\" \"$tx\" \"$portal_iface\""
    ]
    _hoverNetProc.running = true
  }

  function _updateHoverTelemetry(raw) {
    if (_hoverNetReq !== _detailsGen) return
    const next = NetHelpers.parseKeyValue(raw)
    if (connectivityChecksEnabled && connectionKind !== "disconnected" && !nativeFull) {
      portalIface = next.portal_iface || ""
    }
    if (!next.iface) {
      hoverHasRate = false
      return
    }
    networkIface = next.iface || ""
    networkType = next.type || ""
    ipAddress = next.ip || ""
    linkSpeed = next.speed || ""
    networkFreq = next.freq || ""
    const rx = parseFloat(next.rx_bytes || "0")
    const tx = parseFloat(next.tx_bytes || "0")
    const now = Date.now() / 1000
    if (isFinite(rx) && isFinite(tx)) {
      if (_hoverPrevIface === networkIface && _hoverPrevRx >= 0 && _hoverPrevTs > 0 && now > _hoverPrevTs) {
        const dt = now - _hoverPrevTs
        hoverDownloadRate = Math.max(0, (rx - _hoverPrevRx) / dt)
        hoverUploadRate = Math.max(0, (tx - _hoverPrevTx) / dt)
        hoverHasRate = true
      }
      _hoverPrevIface = networkIface
      _hoverPrevRx = rx
      _hoverPrevTx = tx
      _hoverPrevTs = now
    }
  }

  function refreshWifiBand() {
    if (_bandProc.running) return
    _bandProc.command = [
      "sh", "-c",
      "iface=$(nmcli -t -f DEVICE,TYPE,STATE device status 2>/dev/null | awk -F: '$2==\"wifi\" && $3==\"connected\"{print $1; exit}'); "
      + "[ -n \"$iface\" ] || exit 0; "
      + "con=$(nmcli -t -g GENERAL.CONNECTION device show \"$iface\" 2>/dev/null | head -n1); "
      + "[ -n \"$con\" ] || exit 0; "
      + "cur_freq=$(nmcli -t -f IN-USE,FREQ device wifi list ifname \"$iface\" --rescan no 2>/dev/null | awk -F: '$1==\"*\"{print $2; exit}' | tr -dc '0-9'); "
      + "sel_tok=$(nmcli -t -g 802-11-wireless.band connection show \"$con\" 2>/dev/null | head -n1); "
      + "case \"$sel_tok\" in bg) sel=2.4 ;; a) sel=5 ;; *) sel=auto ;; esac; "
      + "avail=$(nmcli -t -f FREQ device wifi list ifname \"$iface\" --rescan no 2>/dev/null | tr -dc '0-9\\n' | awk '$1>=2400 && $1<2500{print \"2.4\"} $1>=4900 && $1<5925{print \"5\"} $1>=5925 && $1<7125{print \"6\"}' | sort -u | tr '\\n' ' ' | sed 's/ *$//'); "
      + "printf 'freq\\t%s\\nselected\\t%s\\navailable\\t%s\\n' \"$cur_freq\" \"$sel\" \"$avail\""
    ]
    _bandProc.running = true
  }

  function setWifiBand(band) {
    if (!band || _bandActionProc.running) return false
    const con = activeConnectionName
    if (!con) return false
    pendingBand = band
    _bandActionProc.command = [
      "sh", "-c",
      "con=\"$1\"; action=\"$2\"; "
      + "case \"$action\" in 2.4) new_tok=bg ;; 5|6) new_tok=a ;; *) new_tok='' ;; esac; "
      + "old_tok=$(nmcli -t -g 802-11-wireless.band connection show \"$con\" 2>/dev/null | head -n1); "
      + "nmcli connection modify \"$con\" 802-11-wireless.band \"$new_tok\" >/dev/null 2>&1 || exit 1; "
      + "if nmcli connection up \"$con\" >/dev/null 2>&1; then exit 0; fi; "
      + "nmcli connection modify \"$con\" 802-11-wireless.band \"$old_tok\" >/dev/null 2>&1; "
      + "nmcli connection up \"$con\" >/dev/null 2>&1; exit 1",
      "nixos-band", con, String(band)
    ]
    _bandActionProc.running = true
    return true
  }

  function fetchActiveWifiPassword() {
    if (_pwProc.running || !networkIface) return false
    _pwGen += 1
    _pwTargetGen = _pwGen
    _pwCancelled = false
    _pwStdoutDone = false
    _pwExited = false
    _pwExitCode = 0
    _pwStdoutBuf = ""
    passwordFetchError = ""
    passwordFetching = true
    _pwProc.command = [
      "sh", "-c",
      "con=$(nmcli -t -g GENERAL.CONNECTION device show \"$1\" 2>/dev/null | head -n1); "
      + "[ -n \"$con\" ] || exit 1; "
      + "psk=$(nmcli -s -g 802-11-wireless-security.psk connection show \"$con\" 2>/dev/null | head -n1); "
      + "[ -n \"$psk\" ] || exit 1; "
      + "printf '%s' \"$psk\"",
      "nixos-pw", networkIface
    ]
    _pwProc.running = true
    return true
  }

  function clearActiveWifiPassword() {
    _pwGen += 1
    if (_pwProc.running) {
      _pwCancelled = true
      _pwProc.running = false
    }
    _pwStdoutDone = false
    _pwExited = false
    _pwStdoutBuf = ""
    activeWifiPassword = ""
    passwordFetchError = ""
    passwordFetching = false
  }

  function _qrSecurityType() {
    if (!connectedWifi) return "WPA"
    const s = connectedWifi.security
    if (s === WifiSecurityType.Open || s === WifiSecurityType.Owe) return "nopass"
    if (s === WifiSecurityType.StaticWep || s === WifiSecurityType.DynamicWep) return "WEP"
    return "WPA"
  }

  function _runQrEncode(payload) {
    if (!payload) {
      qrGenerating = false
      qrError = "Unable to build QR payload"
      return
    }
    _qrGen += 1
    const gen = _qrGen
    const oldPath = qrImagePath
    if (oldPath) {
      qrImagePath = ""
      Quickshell.execDetached(["rm", "-f", oldPath])
    }
    const baseDir = Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    const outPath = baseDir + "/nixos-wifi-qr-" + gen + "-" + Math.floor(Math.random() * 1000000) + ".png"
    _qrCancelled = false
    qrError = ""
    qrGenerating = true
    _qrPayload = payload
    _qrTargetPath = outPath
    _qrTargetGen = gen
    _qrProc.command = [
      "sh", "-c",
      "umask 077; bin=\"$1\"; out=\"$2\"; "
      + "command -v \"$bin\" >/dev/null 2>&1 || exit 127; "
      + "payload=$(cat; printf x); payload=${payload%x}; payload=${payload%$'\\n'}; "
      + "[ -n \"$payload\" ] || exit 1; "
      + "printf '%s' \"$payload\" | \"$bin\" -t PNG -l M -s 8 -m 2 -o \"$out\"",
      "nixos-qr", root.qrencodeBin, outPath
    ]
    _qrProc.running = true
  }

  function generateActiveWifiQr() {
    if (!wifiConnected || !connectedWifi) {
      qrError = "No active Wi-Fi network"
      return false
    }
    const ssid = connectedWifi.name || ""
    if (!ssid) {
      qrError = "Hidden SSID cannot be shared"
      return false
    }
    const secType = _qrSecurityType()
    if (secType === "nopass") {
      const payload = NetHelpers.formatWifiQrPayload(ssid, "", "nopass", false)
      _runQrEncode(payload)
      return true
    }
    if (activeWifiPassword !== "") {
      const payload = NetHelpers.formatWifiQrPayload(ssid, activeWifiPassword, secType, false)
      _runQrEncode(payload)
      return true
    }
    qrError = ""
    qrGenerating = true
    _qrPendingAfterPw = true
    if (!_pwProc.running) {
      if (!fetchActiveWifiPassword()) {
        _qrPendingAfterPw = false
        qrGenerating = false
        qrError = "No active interface"
        return false
      }
    }
    return true
  }

  function clearActiveWifiQr() {
    _qrPendingAfterPw = false
    _qrGen += 1
    if (_qrProc.running) {
      _qrCancelled = true
      _qrProc.running = false
    }
    const oldPath = qrImagePath
    qrImagePath = ""
    qrError = ""
    qrGenerating = false
    _qrPayload = ""
    if (oldPath) {
      Quickshell.execDetached(["rm", "-f", oldPath])
    }
  }

  // DNS provider read & switch (active connection via nmcli)
  function refreshDnsProvider() {
    if (_dnsReadProc.running) return
    _dnsReadProc.command = [
      "sh", "-c",
      "uuid=\"$1\"; "
      + "if [ -z \"$uuid\" ]; then "
      + "  iface=$(ip -o -4 route show default 2>/dev/null | awk '{print $5; exit}'); "
      + "  [ -n \"$iface\" ] || iface=$(ip -o -6 route show default 2>/dev/null | awk '{print $5; exit}'); "
      + "  [ -n \"$iface\" ] && uuid=$(nmcli -t -g GENERAL.CON-UUID device show \"$iface\" 2>/dev/null | head -n1); "
      + "fi; "
      + "[ -n \"$uuid\" ] || exit 0; "
      + "ig4=$(nmcli -t -g ipv4.ignore-auto-dns connection show uuid \"$uuid\" 2>/dev/null | head -n1); "
      + "dns4=$(nmcli -t -g ipv4.dns connection show uuid \"$uuid\" 2>/dev/null | head -n1); "
      + "dns6=$(nmcli -t -g ipv6.dns connection show uuid \"$uuid\" 2>/dev/null | head -n1); "
      + "printf 'ignore\\t%s\\ndns\\t%s %s\\n' \"$ig4\" \"$dns4\" \"$dns6\"",
      "nixos-dns-read", activeConnectionUuid
    ]
    _dnsReadProc.running = true
  }

  function setDnsProvider(provider, customInput) {
    if (dnsBusy) return false
    const target = String(provider || "").trim()
    if (dnsProviders.indexOf(target) < 0) return false
    let ignoreAuto = false
    let ipv4 = ""
    let ipv6 = ""
    if (target === "Custom") {
      const parsed = NetHelpers.parseCustomDnsServers(customInput)
      if (!parsed.valid) {
        dnsError = parsed.invalid.length > 0
          ? ("Invalid DNS: " + parsed.invalid[0])
          : "Enter one or more DNS IPs"
        return false
      }
      ignoreAuto = true
      ipv4 = parsed.ipv4
      ipv6 = parsed.ipv6
      dnsCustomValue = String(customInput || "").trim()
    } else {
      const preset = NetHelpers.dnsPresetServers(target)
      ignoreAuto = preset.ignoreAuto
      ipv4 = preset.ipv4
      ipv6 = preset.ipv6
    }

    dnsError = ""
    pendingDnsProvider = target
    _dnsTargetProvider = target
    _dnsStderrDone = false
    _dnsExited = false
    _dnsExitCode = 0
    _dnsStderrBuf = ""
    _dnsApplyProc.command = [
      "sh", "-c",
      "uuid=\"$1\"; iface=\"$2\"; ig=\"$3\"; d4=\"$4\"; d6=\"$5\"; "
      + "if [ -z \"$iface\" ]; then "
      + "  iface=$(ip -o -4 route show default 2>/dev/null | awk '{print $5; exit}'); "
      + "  [ -n \"$iface\" ] || iface=$(ip -o -6 route show default 2>/dev/null | awk '{print $5; exit}'); "
      + "fi; "
      + "if [ -z \"$uuid\" ] && [ -n \"$iface\" ]; then "
      + "  uuid=$(nmcli -t -g GENERAL.CON-UUID device show \"$iface\" 2>/dev/null | head -n1); "
      + "fi; "
      + "[ -n \"$uuid\" ] || { echo 'No active connection' >&2; exit 1; }; "
      + "nmcli connection modify uuid \"$uuid\" "
      + "  ipv4.ignore-auto-dns \"$ig\" ipv4.dns \"$d4\" "
      + "  ipv6.ignore-auto-dns \"$ig\" ipv6.dns \"$d6\" || exit 1; "
      + "if [ -n \"$iface\" ]; then "
      + "  nmcli device reapply \"$iface\" >/dev/null 2>&1 || nmcli connection up uuid \"$uuid\" >/dev/null 2>&1 || exit 1; "
      + "fi",
      "nixos-dns-set",
      activeConnectionUuid,
      networkIface,
      ignoreAuto ? "yes" : "no",
      ipv4,
      ipv6
    ]
    _dnsApplyProc.running = true
    return true
  }

  // Lightweight curl speed test (download -> upload)
  function runSpeedTest() {
    if (speedTestRunning) return false
    _speedGen += 1
    speedTestDown = ""
    speedTestUp = ""
    speedTestError = ""
    speedTestState = "download"
    _speedTargetGen = _speedGen
    _speedPhase = "download"
    _speedStdoutDone = false
    _speedExited = false
    _speedExitCode = 0
    _speedStdoutBuf = ""
    _speedProc.command = [
      "sh", "-c",
      "bin=\"$1\"; command -v \"$bin\" >/dev/null 2>&1 || exit 127; "
      + "\"$bin\" -sS -o /dev/null --max-time 12 -w '%{speed_download}' 'https://speed.cloudflare.com/__down?bytes=25000000'",
      "nixos-speed-down", root.curlBin
    ]
    _speedProc.running = true
    return true
  }

  function cancelSpeedTest() {
    _speedGen += 1
    if (_speedProc.running) _speedProc.running = false
    if (speedTestRunning) {
      speedTestState = "idle"
      speedTestError = ""
    }
  }

  function copyText(value, fieldName) {
    const str = String(value || "")
    if (!str) return false
    if (_copyProc.running) _copyProc.running = false
    _copyProc.command = ["sh", "-c", "printf '%s' \"$1\" | wl-copy", "nixos-copy", str]
    _copyProc.running = true
    if (fieldName) {
      copiedField = fieldName
      _copiedResetTimer.restart()
    }
    return true
  }

  function copyIp() {
    return copyText(ipAddress, "ip")
  }

  // Safer forget: match exact SSID strictly across 802-11-wireless profiles and delete by UUID.
  function forgetWifiNetwork(ssid) {
    const name = String(ssid || "")
    if (!name.trim() || networkBusy || _forgetProc.running) return false
    networkActionSsid = name
    networkActionKind = "forget"
    _actionNeedsCreds = false
    _actionIsEnterprise = false
    _actionIdentity = ""
    _actionNetworkObj = networkForSsid(name)
    networkFailureSsid = ""
    networkFailureKind = ""
    networkFailureReason = ""
    _actionTimeoutTimer.restart()
    _forgetProc.command = [
      "bash", "-c",
      "target=\"$1\"; found=0; rc=0; "
      + "while IFS=: read -r uuid type; do "
      + "  [ -n \"$uuid\" ] && [ \"$type\" = \"802-11-wireless\" ] || continue; "
      + "  prof_ssid=$(nmcli -g 802-11-wireless.ssid connection show uuid \"$uuid\" 2>/dev/null | head -n1); "
      + "  if [ \"$prof_ssid\" = \"$target\" ]; then "
      + "    found=1; "
      + "    nmcli connection delete uuid \"$uuid\" >/dev/null 2>&1 || rc=1; "
      + "  fi; "
      + "done < <(nmcli -t -f UUID,TYPE connection show 2>/dev/null); "
      + "if [ \"$found\" -eq 0 ]; then exit 2; fi; exit \"$rc\"",
      "nixos-forget", name
    ]
    _forgetProc.running = true
    return true
  }

  function _updateTelemetry(raw) {
    const next = NetHelpers.parseKeyValue(raw)
    if (_detailsReq === _detailsGen && connectivityChecksEnabled && connectionKind !== "disconnected" && !nativeFull) {
      portalIface = next.portal_iface || ""
    }
    if (pendingBand !== "" && !next.iface) return
    if (!next.iface) {
      networkIface = ""
      networkType = ""
      activeConnectionName = ""
      activeConnectionUuid = ""
      ipAddress = ""
      gateway = ""
      linkSpeed = ""
      networkFreq = ""
      rxBytes = 0
      txBytes = 0
      hasTransferStats = false
      resetNetworkTelemetry()
      return
    }

    networkIface = next.iface || ""
    networkType = next.type || ""
    activeConnectionName = next.con || ""
    activeConnectionUuid = next.uuid || ""
    ipAddress = next.ip || ""
    gateway = next.gateway || ""
    linkSpeed = next.speed || ""
    networkFreq = next.freq || ""

    const rx = parseFloat(next.rx_bytes || "0")
    const tx = parseFloat(next.tx_bytes || "0")
    const now = Date.now() / 1000
    rxBytes = isFinite(rx) ? rx : 0
    txBytes = isFinite(tx) ? tx : 0
    hasTransferStats = next.rx_bytes !== undefined

    if (networkIface !== _prevIface || _prevSampleTime === 0) {
      _prevIface = networkIface
      _prevRxBytes = rxBytes
      _prevTxBytes = txBytes
      _prevSampleTime = now
      downloadRate = 0
      uploadRate = 0
    } else {
      const dt = now - _prevSampleTime
      if (dt > 0) {
        downloadRate = Math.max(0, (rxBytes - _prevRxBytes) / dt)
        uploadRate = Math.max(0, (txBytes - _prevTxBytes) / dt)
      }
      _prevRxBytes = rxBytes
      _prevTxBytes = txBytes
      _prevSampleTime = now
    }

    const resetPing = networkIface !== _pingIface
    _pingIface = networkIface
    const rSamples = resetPing ? [] : _routerPingSamples
    const iSamples = resetPing ? [] : _internetPingSamples
    _routerPingSamples = next.router_ping_ms === undefined
      ? []
      : NetHelpers.appendPingSample(rSamples, next.router_ping_ms, _pingHistoryWindow)
    _internetPingSamples = next.internet_ping_ms === undefined
      ? []
      : NetHelpers.appendPingSample(iSamples, next.internet_ping_ms, _pingHistoryWindow)
    routerPingLatency = NetHelpers.averagePingLatency(_routerPingSamples, _pingAverageWindow)
    internetPingLatency = NetHelpers.averagePingLatency(_internetPingSamples, _pingAverageWindow)
    internetPingPacketLoss = NetHelpers.pingPacketLossPercent(_internetPingSamples)
  }

  function _clearNetworkAction() {
    _actionTimeoutTimer.stop()
    _failDelayTimer.stop()
    networkActionSsid = ""
    networkActionKind = ""
    _actionIsEnterprise = false
    _actionNeedsCreds = false
    _actionIdentity = ""
    _actionNetworkObj = null
    networkFailureSsid = ""
    networkFailureKind = ""
    networkFailureReason = ""
    refreshNetworkDetails()
  }

  function _failNetworkAction(reasonEnum, overrideMessage) {
    if (!networkActionKind) return
    _actionTimeoutTimer.stop()
    _failDelayTimer.stop()
    const ssid = networkActionSsid
    const kind = networkActionKind
    const needsCreds = _actionNeedsCreds
    const isEnterprise = _actionIsEnterprise
    const ident = _actionIdentity
    const msg = overrideMessage || NetHelpers.networkFailureReason(reasonEnum, needsCreds, _failReasons)
    const shouldReprompt = kind === "connect"
      && NetHelpers.shouldRepromptPassphrase(reasonEnum, needsCreds, _failReasons)

    networkFailureSsid = ssid
    networkFailureKind = kind
    networkFailureReason = msg
    networkActionSsid = ""
    networkActionKind = ""
    _actionIsEnterprise = false
    _actionNeedsCreds = false
    _actionIdentity = ""
    _actionNetworkObj = null
    refreshNetworkDetails()

    if (shouldReprompt && ssid !== "") {
      repromptRequested(ssid, msg, isEnterprise, ident)
    }
  }

  readonly property Connections _actionNetConn: Connections {
    target: root._actionNetworkObj
    ignoreUnknownSignals: true
    function onConnectionFailed(reason) {
      if (!root.networkActionKind || root.networkActionKind !== "connect") return
      root._failNetworkAction(reason, "")
    }
  }

  readonly property Timer _limitedSettleTimer: Timer {
    interval: 3000
    repeat: false
    running: root.nativeLimited
    onTriggered: root.limitedSettled = true
  }

  readonly property Timer _connectivityPollTimer: Timer {
    interval: 10000
    repeat: true
    running: root.isRestricted && root.connectivityChecksEnabled
    onTriggered: root.checkConnectivity()
  }

  readonly property Timer _activeApSignalTimer: Timer {
    interval: 3000
    repeat: true
    triggeredOnStart: true
    running: root.needsActiveApSignal
    onTriggered: root.pollActiveApSignal()
  }

  readonly property Timer _copiedResetTimer: Timer {
    interval: 1600
    repeat: false
    onTriggered: root.copiedField = ""
  }

  readonly property Timer _actionTimeoutTimer: Timer {
    interval: 30000
    repeat: false
    onTriggered: {
      if (!root.networkActionKind) return
      if (root._enterpriseProc.running) root._enterpriseProc.running = false
      if (root._forgetProc.running) root._forgetProc.running = false
      const msg = root.networkActionKind === "connect"
        ? "Timed out connecting"
        : (root.networkActionKind === "disconnect" ? "Timed out disconnecting" : "Timed out forgetting")
      root._failNetworkAction(-1, msg)
    }
  }

  readonly property Timer _failDelayTimer: Timer {
    interval: 750
    repeat: false
    onTriggered: {
      if (!root.networkActionKind || root.networkActionSsid !== root._failDelaySsid) return
      root._failNetworkAction(root._failDelayReason, root._failDelayMsg)
    }
  }

  readonly property Process _activeApProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (root._activeApReq !== root._activeApGen) {
          if (root.needsActiveApSignal) root._activeApSignalTimer.restart()
          return
        }
        root.activeApSignal = NetHelpers.parseActiveApSignal(text)
      }
    }
  }

  readonly property Process _copyProc: Process {}

  readonly property Process _forgetProc: Process {
    onExited: function(exitCode) {
      if (root.networkActionKind !== "forget") return
      if (exitCode === 0) {
        root._clearNetworkAction()
      } else {
        const msg = exitCode === 2 ? "Saved profile not found" : "Failed to forget"
        root._failNetworkAction(-1, msg)
      }
    }
  }

  function _finalizeEnterprise() {
    if (!root._entExited || !root._entStderrDone) return
    const exitCode = root._entExitCode
    const err = root._entStderrBuf
    root._entExited = false
    root._entStderrDone = false
    root._entStderrBuf = ""
    if (root.networkActionKind !== "connect") return
    if (exitCode === 0) {
      root._clearNetworkAction()
      return
    }
    root._failDelaySsid = root.networkActionSsid
    if (err.indexOf("Secrets were required") >= 0) {
      root._failDelayReason = root._failReasons.NoSecrets
      root._failDelayMsg = ""
    } else {
      root._failDelayReason = root._failReasons.WifiAuthTimeout
      root._failDelayMsg = "Authentication failed"
    }
    root._failDelayTimer.restart()
  }

  readonly property Process _enterpriseProc: Process {
    stdinEnabled: true
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._entStderrBuf = String(text || "")
        root._entStderrDone = true
        root._finalizeEnterprise()
      }
    }
    onStarted: {
      write(root._enterpriseSecret + "\n")
      root._enterpriseSecret = ""
    }
    onExited: function(exitCode) {
      root._entExitCode = exitCode
      root._entExited = true
      root._finalizeEnterprise()
    }
  }

  readonly property Timer _hoverNetTimer: Timer {
    interval: 1000
    repeat: true
    running: root.hoverTelemetryActive
    onTriggered: root.refreshHoverNetworkDetails()
  }

  readonly property Process _hoverNetProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._updateHoverTelemetry(text)
    }
  }

  readonly property Process _netInfoProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._updateTelemetry(text)
    }
  }

  readonly property Process _bandProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const kv = NetHelpers.parseKeyValue(text)
        const availTokens = String(kv.available || "").split(" ")
        const avail = []
        for (let i = 0; i < availTokens.length; i++) {
          if (availTokens[i]) avail.push(availTokens[i])
        }
        if (root.pendingBand !== "" && avail.length === 0) return
        root.bandCurrent = NetHelpers.freqToBand(kv.freq || "")
        root.bandSelected = kv.selected || "auto"
        root.bandAvailable = avail
      }
    }
  }

  readonly property Process _bandActionProc: Process {
    onExited: function(exitCode) {
      if (exitCode === 0 && root.pendingBand !== "") {
        root.bandSelected = root.pendingBand
      }
      root.pendingBand = ""
      root.refreshNetworkDetails()
      root.refreshWifiBand()
    }
  }

  readonly property Timer _actionPollTimer: Timer {
    interval: 250
    repeat: true
    running: root.networkBusy
    onTriggered: {
      const net = root.networkForSsid(root.networkActionSsid)
      if (net) root.checkNetworkActionCompletion(net)
    }
  }

  function _finalizePw() {
    if (!root._pwExited || !root._pwStdoutDone) return
    const exitCode = root._pwExitCode
    const raw = root._pwStdoutBuf
    const gen = root._pwTargetGen
    root._pwExited = false
    root._pwStdoutDone = false
    root._pwStdoutBuf = ""
    root.passwordFetching = false
    if (root._pwCancelled || gen !== root._pwGen) {
      root._pwCancelled = false
      root._qrPendingAfterPw = false
      return
    }
    root.activeWifiPassword = raw.replace(/\r?\n$/, "")
    if (exitCode !== 0 || !root.activeWifiPassword) {
      root.passwordFetchError = "No stored password"
      if (root._qrPendingAfterPw) {
        root._qrPendingAfterPw = false
        root.qrGenerating = false
        root.qrError = "No stored password"
      }
    } else if (root._qrPendingAfterPw) {
      root._qrPendingAfterPw = false
      const ssid = root.connectedWifi ? (root.connectedWifi.name || "") : ""
      const payload = NetHelpers.formatWifiQrPayload(ssid, root.activeWifiPassword, root._qrSecurityType(), false)
      root._runQrEncode(payload)
    }
  }

  readonly property Process _pwProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._pwStdoutBuf = String(text || "")
        root._pwStdoutDone = true
        root._finalizePw()
      }
    }
    onExited: function(exitCode) {
      root._pwExitCode = exitCode
      root._pwExited = true
      root._finalizePw()
    }
  }

  readonly property Process _qrProc: Process {
    stdinEnabled: true
    onStarted: {
      write(root._qrPayload + "\n")
      root._qrPayload = ""
    }
    onExited: function(exitCode) {
      const path = root._qrTargetPath
      const gen = root._qrTargetGen
      root._qrTargetPath = ""
      if (root._qrCancelled || gen !== root._qrGen) {
        root._qrCancelled = false
        if (path) Quickshell.execDetached(["rm", "-f", path])
        return
      }
      root.qrGenerating = false
      if (exitCode === 0 && path) {
        root.qrImagePath = path
        root.qrError = ""
      } else {
        if (path) Quickshell.execDetached(["rm", "-f", path])
        root.qrImagePath = ""
        root.qrError = exitCode === 127 ? "qrencode unavailable" : "Failed to generate QR code"
      }
    }
  }

  readonly property Process _dnsReadProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const kv = NetHelpers.parseKeyValue(text)
        const ignore = kv.ignore || ""
        const dns = kv.dns || ""
        const parsed = NetHelpers.parseDnsProvider(ignore, dns)
        root.dnsProvider = parsed
        if (parsed === "Custom" && String(dns).trim() !== "") {
          root.dnsCustomValue = String(dns).trim()
        }
      }
    }
  }

  function _finalizeDnsApply() {
    if (!root._dnsExited || !root._dnsStderrDone) return
    const exitCode = root._dnsExitCode
    const errText = root._dnsStderrBuf
    const applied = root._dnsTargetProvider
    root._dnsExited = false
    root._dnsStderrDone = false
    root._dnsStderrBuf = ""
    root.pendingDnsProvider = ""
    root._dnsTargetProvider = ""
    if (exitCode === 0) {
      root.dnsProvider = applied
      root.dnsError = ""
    } else {
      root.dnsError = errText !== "" ? errText.split("\n")[0] : "Failed to update DNS"
    }
    root.refreshDnsProvider()
    root.refreshNetworkDetails()
  }

  function _finalizeSpeed() {
    if (!root._speedExited || !root._speedStdoutDone) return
    const exitCode = root._speedExitCode
    const raw = root._speedStdoutBuf
    root._speedExited = false
    root._speedStdoutDone = false
    root._speedStdoutBuf = ""
    if (root._speedTargetGen !== root._speedGen) return
    const bps = parseFloat(raw)
    if (exitCode !== 0 || !isFinite(bps) || bps <= 0) {
      root.speedTestState = "error"
      root.speedTestError = exitCode === 127 ? "curl unavailable" : "Speed test failed"
      return
    }
    if (root._speedPhase === "download") {
      root.speedTestDown = NetHelpers.formatSpeedMbps(bps)
      root.speedTestState = "upload"
      root._speedPhase = "upload"
      root._speedStdoutDone = false
      root._speedExited = false
      root._speedExitCode = 0
      root._speedStdoutBuf = ""
      _speedProc.command = [
        "sh", "-c",
        "bin=\"$1\"; head -c 5000000 /dev/zero | \"$bin\" -sS -o /dev/null --max-time 12 --data-binary @- -w '%{speed_upload}' 'https://speed.cloudflare.com/__up'",
        "nixos-speed-up", root.curlBin
      ]
      _speedProc.running = true
    } else {
      root.speedTestUp = NetHelpers.formatSpeedMbps(bps)
      root.speedTestState = "done"
      root.speedTestError = ""
    }
  }

  readonly property Process _dnsApplyProc: Process {
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._dnsStderrBuf = String(text || "").trim()
        root._dnsStderrDone = true
        root._finalizeDnsApply()
      }
    }
    onExited: function(exitCode) {
      root._dnsExitCode = exitCode
      root._dnsExited = true
      root._finalizeDnsApply()
    }
  }

  readonly property Process _speedProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._speedStdoutBuf = String(text || "").trim()
        root._speedStdoutDone = true
        root._finalizeSpeed()
      }
    }
    onExited: function(exitCode) {
      root._speedExitCode = exitCode
      root._speedExited = true
      root._finalizeSpeed()
    }
  }

  // Network via Quickshell.Networking
  readonly property bool networkManagerAvailable: Networking.backend === NetworkBackendType.NetworkManager
  readonly property bool wifiEnabled: !!Networking.wifiEnabled
  readonly property var devices: Networking.devices ? Networking.devices.values : []
  readonly property var wifiDevice: findDevice(DeviceType.Wifi)
  readonly property bool wifiAvailable: !!wifiDevice
  readonly property bool wifiScanning: wifiDevice ? !!wifiDevice.scannerEnabled : false
  readonly property var ethernetDevice: findDevice(DeviceType.None)

  onWifiDeviceChanged: _syncScannerState()
  onWifiEnabledChanged: _syncScannerState()

  readonly property bool ethernetConnected: {
    for (let i = 0; i < devices.length; i++) {
      const d = devices[i]
      if (d && d.type !== DeviceType.Wifi && d.connected) return true
    }
    return false
  }

  readonly property var connectedWifi: {
    if (!wifiDevice || !wifiDevice.networks) return null
    const nets = wifiDevice.networks.values
    for (let i = 0; i < nets.length; i++) {
      const n = nets[i]
      if (n && n.connected) return n
    }
    return null
  }

  readonly property var _rawWifiNetworks: (wifiDevice && wifiDevice.networks) ? wifiDevice.networks.values : []
  readonly property string wifiStateKey: NetHelpers.wifiStateKey(_rawWifiNetworks)

  readonly property var wifiNetworks: {
    const raw = _rawWifiNetworks
    const seen = ({})
    const list = []
    for (let i = 0; i < raw.length; i++) {
      const n = raw[i]
      if (!n) continue
      if (!n.connected && (n.signalStrength || 0) <= 0) continue
      const key = n.name || ("hidden:" + String(n.security) + ":" + String(n.connected))
      if (seen[key]) continue
      seen[key] = true
      list.push(n)
    }
    list.sort(function(a, b) {
      if (!!a.connected !== !!b.connected) return a.connected ? -1 : 1
      if (!!a.known !== !!b.known) return a.known ? -1 : 1
      return (b.signalStrength || 0) - (a.signalStrength || 0)
    })
    return list
  }

  // Primitive-only snapshots (includes hidden SSIDs rendered as "Hidden").
  readonly property var wifiNetworkRows: {
    const rows = NetHelpers.buildWifiRows(_rawWifiNetworks, {
      openSecurity: WifiSecurityType.Open,
      oweSecurity: WifiSecurityType.Owe,
      wpa2Eap: WifiSecurityType.Wpa2Eap,
      wpaEap: WifiSecurityType.WpaEap,
      activeApSignal: activeApSignal
    })
    return NetHelpers.sortWifiRows(rows, null)
  }

  onWifiNetworksChanged: {
    if (!networkActionKind || !networkActionSsid) return
    const net = networkForSsid(networkActionSsid)
    if (net) checkNetworkActionCompletion(net)
    else if (networkActionKind === "forget") _clearNetworkAction()
  }

  onConnectedWifiChanged: {
    if (!networkActionKind || !networkActionSsid) return
    const net = networkForSsid(networkActionSsid)
    if (net) checkNetworkActionCompletion(net)
  }

  readonly property bool wifiConnected: !!connectedWifi || (!!wifiDevice && wifiDevice.connected)
  readonly property bool connectedWifiSecured: {
    if (!connectedWifi) return false
    return connectedWifi.security !== WifiSecurityType.Open
      && connectedWifi.security !== WifiSecurityType.Owe
      && connectedWifi.security !== WifiSecurityType.Wpa2Eap
      && connectedWifi.security !== WifiSecurityType.WpaEap
  }
  readonly property bool canShareWifiQr: {
    if (!wifiConnected || !connectedWifi) return false
    if (!(connectedWifi.name && connectedWifi.name.trim() !== "")) return false
    return connectedWifi.security !== WifiSecurityType.Wpa2Eap
      && connectedWifi.security !== WifiSecurityType.WpaEap
  }
  readonly property string networkName: connectedWifi
    ? NetHelpers.ssidDisplayName(connectedWifi.name)
    : (ethernetConnected ? "Wired" : (wifiEnabled ? "Disconnected" : "Offline"))

  function findDevice(deviceType) {
    for (let i = 0; i < devices.length; i++) {
      const d = devices[i]
      if (d && d.type === deviceType) return d
    }
    return null
  }

  function networkForSsid(ssid) {
    if (!wifiDevice || !wifiDevice.networks) return null
    const raw = wifiDevice.networks.values
    for (let i = 0; i < raw.length; i++) {
      const n = raw[i]
      if (n && String(n.name || "") === String(ssid || "")) return n
    }
    return null
  }

  function checkNetworkActionCompletion(network) {
    if (!network || !networkActionKind || networkActionSsid !== String(network.name || "")) return
    if (networkActionKind === "connect" && network.connected) _clearNetworkAction()
    else if (networkActionKind === "disconnect" && !network.connected && !network.stateChanging) _clearNetworkAction()
    else if (networkActionKind === "forget" && !network.known && !network.stateChanging) _clearNetworkAction()
  }

  function toggleWifi() {
    if (!networkManagerAvailable) return false
    Networking.wifiEnabled = !Networking.wifiEnabled
    return true
  }

  function networkNeedsPsk(network) {
    if (!network || network.known || network.connected) return false
    return NetHelpers.requiresCredentials(network.security, WifiSecurityType.Open, WifiSecurityType.Owe)
  }

  function toggleWifiNetwork(network) {
    const net = (typeof network === "string") ? networkForSsid(network) : network
    if (!net || networkBusy) return false
    networkActionSsid = String(net.name || "")
    _actionNetworkObj = net
    _actionNeedsCreds = NetHelpers.requiresCredentials(net.security, WifiSecurityType.Open, WifiSecurityType.Owe)
    _actionIsEnterprise = NetHelpers.isEnterpriseSecurity(net.security, WifiSecurityType.Wpa2Eap, WifiSecurityType.WpaEap)
    _actionIdentity = ""
    networkFailureSsid = ""
    networkFailureKind = ""
    networkFailureReason = ""
    if (net.connected) {
      networkActionKind = "disconnect"
      _actionTimeoutTimer.restart()
      net.disconnect()
      return true
    }
    networkActionKind = "connect"
    _actionTimeoutTimer.restart()
    net.connect()
    return true
  }

  function connectWifiWithPsk(network, psk) {
    const net = (typeof network === "string") ? networkForSsid(network) : network
    if (!net || networkBusy) return false
    networkActionSsid = String(net.name || "")
    _actionNetworkObj = net
    _actionNeedsCreds = NetHelpers.requiresCredentials(net.security, WifiSecurityType.Open, WifiSecurityType.Owe)
    _actionIsEnterprise = false
    _actionIdentity = ""
    networkActionKind = "connect"
    networkFailureSsid = ""
    networkFailureKind = ""
    networkFailureReason = ""
    _actionTimeoutTimer.restart()
    net.connectWithPsk(String(psk || ""))
    return true
  }

  function connectWifiEnterprise(ssid, identity, password) {
    const name = String(ssid || "").trim()
    if (!name || !identity || !password || networkBusy || _enterpriseProc.running) return false
    networkActionSsid = name
    _actionNetworkObj = networkForSsid(name)
    _actionNeedsCreds = true
    _actionIsEnterprise = true
    _actionIdentity = String(identity)
    networkActionKind = "connect"
    networkFailureSsid = ""
    networkFailureKind = ""
    networkFailureReason = ""
    _actionTimeoutTimer.restart()
    _enterpriseSecret = String(password)
    _entStderrDone = false
    _entExited = false
    _entExitCode = 0
    _entStderrBuf = ""
    _enterpriseProc.command = [
      "bash", "-c",
      "u=$(uuidgen); pw=$(cat; printf x); pw=${pw%x}; pw=${pw%$'\\n'}; "
      + "case \"$pw\" in *$'\\n'*|*$'\r'*) echo 'Invalid password control character' >&2; exit 1 ;; esac; "
      + "pw_esc=${pw//\\\\/\\\\\\\\}; pw_esc=${pw_esc//\\\"/\\\\\\\"}; "
      + "nmcli connection add type wifi con-name \"$1\" ssid \"$1\" connection.uuid \"$u\" "
      + "wifi-sec.key-mgmt wpa-eap 802-1x.eap peap 802-1x.phase2-auth mschapv2 "
      + "802-1x.identity \"$2\" 802-1x.auth-timeout 8 >/dev/null "
      + "&& printf 'set 802-1x.password \"%s\"\\nsave\\nquit\\n' \"$pw_esc\" | nmcli connection edit uuid \"$u\" >/dev/null "
      + "&& nmcli connection up uuid \"$u\" "
      + "|| { nmcli connection delete uuid \"$u\" >/dev/null 2>&1; false; }",
      "nmcli-eap", name, String(identity)
    ]
    _enterpriseProc.running = true
    return true
  }

  Component.onDestruction: clearActiveWifiQr()
}
