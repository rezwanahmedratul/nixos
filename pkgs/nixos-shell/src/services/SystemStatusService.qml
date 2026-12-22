pragma Singleton
import QtQuick
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import "internal/NetworkHelpers.js" as NetHelpers

QtObject {
  id: root

  property bool _audioInitialized: false
  property int _lastObservedVol: -1
  property bool _lastObservedMuted: false

  // Live network telemetry (polled while WifiMenu is open)
  property string networkIface: ""
  property string networkType: ""
  property string activeConnectionName: ""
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

  property string _pingIface: ""
  property var _routerPingSamples: []
  property var _internetPingSamples: []
  property real routerPingLatency: -1
  property real internetPingLatency: -1
  property int internetPingPacketLoss: 0
  readonly property int _pingHistoryWindow: 24
  readonly property int _pingAverageWindow: 5
  readonly property bool hasInternetPing: _internetPingSamples.length > 0

  // Wi-Fi band state
  property string bandCurrent: ""
  property string bandSelected: "auto"
  property var bandAvailable: []
  property string pendingBand: ""

  // DNS provider state
  property string dnsProvider: "DHCP"
  property string pendingDnsProvider: ""

  // Active Wi-Fi password reveal (cleared on menu close)
  property string activeWifiPassword: ""
  property string passwordFetchError: ""
  property bool passwordFetching: false

  // Clipboard feedback
  property string copiedField: ""

  // Per-row Wi-Fi action state
  property string networkActionSsid: ""
  property string networkActionKind: "" // "connect" | "disconnect" | "forget"
  property string networkFailureSsid: ""
  property string networkFailureReason: ""
  readonly property bool networkBusy: networkActionKind !== ""

  signal volumeOsdRequested(int percent, bool muted)

  // Audio via Pipewire
  readonly property var nodes: Pipewire.nodes ? Pipewire.nodes.values : []
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var sinkAudio: sink ? sink.audio : null
  readonly property bool hasAudio: !!sinkAudio
  readonly property bool muted: sinkAudio ? !!sinkAudio.muted : false
  readonly property real volume: sinkAudio && !isNaN(sinkAudio.volume) ? Math.max(0.0, Math.min(1.5, sinkAudio.volume)) : 0.0
  readonly property int volumePercent: Math.round(volume * 100)

  readonly property var source: Pipewire.defaultAudioSource
  readonly property var sourceAudio: source ? source.audio : null
  readonly property bool hasMic: !!sourceAudio
  readonly property bool micMuted: sourceAudio ? !!sourceAudio.muted : false
  readonly property real micVolume: sourceAudio && !isNaN(sourceAudio.volume) ? Math.max(0.0, Math.min(1.0, sourceAudio.volume)) : 0.0
  readonly property int micVolumePercent: Math.round(micVolume * 100)

  readonly property var outputSinks: {
    const list = []
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i]
      if (n && n.isSink && !n.isStream && n.audio) list.push(n)
    }
    return list
  }

  readonly property bool micInUse: {
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i]
      if (!n || !n.isStream || n.isSink) continue
      if (n.audio && n.audio.muted) continue
      return true
    }
    return false
  }

  onVolumePercentChanged: _maybeEmitVolumeOsd()
  onMutedChanged: _maybeEmitVolumeOsd()

  function _maybeEmitVolumeOsd() {
    if (!_audioInitialized || !hasAudio) {
      _lastObservedVol = volumePercent
      _lastObservedMuted = muted
      return
    }
    if (_lastObservedVol === volumePercent && _lastObservedMuted === muted) return
    _lastObservedVol = volumePercent
    _lastObservedMuted = muted
    volumeOsdRequested(volumePercent, muted)
  }

  readonly property Timer _audioGraceTimer: Timer {
    interval: 800
    running: true
    repeat: false
    onTriggered: {
      root._lastObservedVol = root.volumePercent
      root._lastObservedMuted = root.muted
      root._audioInitialized = true
    }
  }

  readonly property PwObjectTracker _sinkTracker: PwObjectTracker {
    objects: {
      const list = []
      if (root.sink) list.push(root.sink)
      if (root.source) list.push(root.source)
      return list
    }
  }

  function sinkLabel(node) {
    if (!node) return ""
    const props = node.properties
    if (props && typeof props === "object") {
      if (props["node.description"]) return String(props["node.description"])
      if (props["device.description"]) return String(props["device.description"])
    }
    return String(node.description || node.nickname || node.name || "")
  }

  function setDefaultSink(node) {
    if (!node || !node.id) return false
    _wpctlProc.command = ["wpctl", "set-default", String(node.id)]
    _wpctlProc.running = true
    return true
  }

  function toggleMicMute() {
    if (!sourceAudio) return
    sourceAudio.muted = !sourceAudio.muted
  }

  function setMicVolume(nextVal) {
    if (!sourceAudio) return
    const clamped = Math.max(0.0, Math.min(1.0, Number(nextVal)))
    sourceAudio.volume = clamped
    if (clamped > 0 && sourceAudio.muted) sourceAudio.muted = false
  }

  function micIcon() {
    if (!hasMic || micMuted || micVolumePercent === 0) return "mic_off"
    return "mic"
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
    _netInfoProc.command = [
      "sh", "-c",
      "iface=$(ip -o -4 route show default 2>/dev/null | awk '{print $5; exit}'); "
      + "[ -n \"$iface\" ] || iface=$(ip -o -6 route show default 2>/dev/null | awk '{print $5; exit}'); "
      + "[ -n \"$iface\" ] || exit 0; "
      + "nm_type=$(nmcli -t -g GENERAL.TYPE device show \"$iface\" 2>/dev/null | head -n1); "
      + "con=$(nmcli -t -g GENERAL.CONNECTION device show \"$iface\" 2>/dev/null | head -n1); "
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
      + "printf 'iface\\t%s\\ntype\\t%s\\ncon\\t%s\\nip\\t%s\\ngateway\\t%s\\nspeed\\t%s\\nfreq\\t%s\\nrx_bytes\\t%s\\ntx_bytes\\t%s\\nrouter_ping_ms\\t%s\\ninternet_ping_ms\\t%s\\n' "
      + "  \"$iface\" \"$kind\" \"$con\" \"$ip_addr\" \"$gw\" \"$spd\" \"$freq\" \"$rx\" \"$tx\" \"$r_ms\" \"$i_ms\""
    ]
    _netInfoProc.running = true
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

  function refreshDnsProvider() {
    if (_dnsProc.running) return
    _dnsProc.command = [
      "sh", "-c",
      "iface=$(ip -o -4 route show default 2>/dev/null | awk '{print $5; exit}'); "
      + "[ -n \"$iface\" ] || exit 0; "
      + "con=$(nmcli -t -g GENERAL.CONNECTION device show \"$iface\" 2>/dev/null | head -n1); "
      + "[ -n \"$con\" ] || exit 0; "
      + "ignore=$(nmcli -t -g ipv4.ignore-auto-dns connection show \"$con\" 2>/dev/null | head -n1); "
      + "dns=$(nmcli -t -g ipv4.dns connection show \"$con\" 2>/dev/null | head -n1); "
      + "printf 'ignore\\t%s\\ndns\\t%s\\n' \"$ignore\" \"$dns\""
    ]
    _dnsProc.running = true
  }

  function setDnsProvider(provider) {
    if (!provider || _dnsActionProc.running) return false
    const con = activeConnectionName
    const iface = networkIface
    if (!con || !iface) return false
    pendingDnsProvider = provider
    _dnsActionProc.command = [
      "sh", "-c",
      "con=\"$1\"; iface=\"$2\"; prov=\"$3\"; "
      + "case \"$prov\" in "
      + "  DHCP) nmcli connection modify \"$con\" ipv4.ignore-auto-dns no ipv4.dns \"\" >/dev/null 2>&1 || exit 1 ;; "
      + "  Cloudflare) nmcli connection modify \"$con\" ipv4.ignore-auto-dns yes ipv4.dns \"1.1.1.1 1.0.0.1\" >/dev/null 2>&1 || exit 1 ;; "
      + "  Google) nmcli connection modify \"$con\" ipv4.ignore-auto-dns yes ipv4.dns \"8.8.8.8 8.8.4.4\" >/dev/null 2>&1 || exit 1 ;; "
      + "  *) exit 1 ;; "
      + "esac; "
      + "nmcli device reapply \"$iface\" >/dev/null 2>&1 || nmcli connection up \"$con\" >/dev/null 2>&1",
      "nixos-dns", con, iface, String(provider)
    ]
    _dnsActionProc.running = true
    return true
  }

  function fetchActiveWifiPassword() {
    if (_pwProc.running || !networkIface) return false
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
    if (_pwProc.running) _pwProc.running = false
    activeWifiPassword = ""
    passwordFetchError = ""
    passwordFetching = false
  }

  function copyText(value, fieldName) {
    const str = String(value || "")
    if (!str) return false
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

  function forgetWifiNetwork(ssid) {
    const name = String(ssid || "").trim()
    if (!name) return false
    networkActionSsid = name
    networkActionKind = "forget"
    networkFailureSsid = ""
    networkFailureReason = ""
    _actionTimeoutTimer.restart()
    _forgetProc.command = ["nmcli", "connection", "delete", "id", name]
    _forgetProc.running = true
    return true
  }

  function _updateTelemetry(raw) {
    const next = NetHelpers.parseKeyValue(raw)
    if (pendingBand !== "" && !next.iface) return
    if (!next.iface) return

    networkIface = next.iface || ""
    networkType = next.type || ""
    activeConnectionName = next.con || ""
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
    networkActionSsid = ""
    networkActionKind = ""
    networkFailureSsid = ""
    networkFailureReason = ""
    refreshNetworkDetails()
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
      root.networkFailureSsid = root.networkActionSsid
      root.networkFailureReason = root.networkActionKind === "connect"
        ? "Timed out connecting"
        : (root.networkActionKind === "disconnect" ? "Timed out disconnecting" : "Timed out forgetting")
      root.networkActionSsid = ""
      root.networkActionKind = ""
    }
  }

  readonly property Process _wpctlProc: Process {}
  readonly property Process _copyProc: Process {}
  readonly property Process _forgetProc: Process {
    onExited: function(exitCode) {
      if (root.networkActionKind === "forget") {
        if (exitCode === 0) root._clearNetworkAction()
        else {
          root._actionTimeoutTimer.stop()
          root.networkFailureSsid = root.networkActionSsid
          root.networkFailureReason = "Failed to forget"
          root.networkActionSsid = ""
          root.networkActionKind = ""
        }
      }
    }
  }
  readonly property Process _enterpriseProc: Process {
    property string secret: ""
    stdinEnabled: true
    onStarted: {
      write(secret + "\n")
      secret = ""
    }
    onExited: function(exitCode) {
      if (exitCode === 0) root._clearNetworkAction()
      else {
        root._actionTimeoutTimer.stop()
        root.networkFailureSsid = root.networkActionSsid
        root.networkFailureReason = "Connection failed"
        root.networkActionSsid = ""
        root.networkActionKind = ""
      }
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
  readonly property Process _dnsProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const kv = NetHelpers.parseKeyValue(text)
        root.dnsProvider = NetHelpers.parseDnsProvider(kv.ignore, kv.dns)
      }
    }
  }
  readonly property Process _dnsActionProc: Process {
    onExited: function(exitCode) {
      if (exitCode === 0 && root.pendingDnsProvider !== "") {
        root.dnsProvider = root.pendingDnsProvider
      }
      root.pendingDnsProvider = ""
      root.refreshDnsProvider()
    }
  }
  readonly property Process _pwProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.activeWifiPassword = String(text || "").trim()
    }
    onExited: function(exitCode) {
      root.passwordFetching = false
      if (exitCode !== 0 || !root.activeWifiPassword) {
        root.passwordFetchError = "No stored password"
      }
    }
  }

  function toggleMute() {
    if (!sinkAudio) return
    sinkAudio.muted = !sinkAudio.muted
  }

  function setVolume(nextVal) {
    if (!sinkAudio) return
    const clamped = Math.max(0.0, Math.min(1.0, Number(nextVal)))
    sinkAudio.volume = clamped
    if (clamped > 0 && sinkAudio.muted) sinkAudio.muted = false
  }

  function adjustVolume(delta) {
    if (!sinkAudio) return
    setVolume(volume + delta)
  }

  function audioIcon() {
    if (!hasAudio || muted || volumePercent === 0) return "volume_off"
    if (volumePercent < 35) return "volume_mute"
    if (volumePercent < 70) return "volume_down"
    return "volume_up"
  }

  // Network via Quickshell.Networking
  readonly property bool networkManagerAvailable: Networking.backend === NetworkBackendType.NetworkManager
  readonly property bool wifiEnabled: !!Networking.wifiEnabled
  readonly property var devices: Networking.devices ? Networking.devices.values : []
  readonly property var wifiDevice: findDevice(DeviceType.Wifi)
  readonly property bool wifiAvailable: !!wifiDevice
  readonly property bool wifiScanning: wifiDevice ? !!wifiDevice.scannerEnabled : false
  readonly property var ethernetDevice: findDevice(DeviceType.None)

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

  readonly property var wifiNetworks: {
    if (!wifiDevice || !wifiDevice.networks) return []
    const raw = wifiDevice.networks.values
    const seen = ({})
    const list = []
    for (let i = 0; i < raw.length; i++) {
      const n = raw[i]
      if (!n || !n.name) continue
      checkNetworkActionCompletion(n)
      if (seen[n.name]) continue
      seen[n.name] = true
      list.push(n)
    }
    list.sort(function(a, b) {
      if (!!a.connected !== !!b.connected) return a.connected ? -1 : 1
      if (!!a.known !== !!b.known) return a.known ? -1 : 1
      return (b.signalStrength || 0) - (a.signalStrength || 0)
    })
    return list
  }

  // Primitive-only snapshots so UI delegates never retain live WifiNetwork QObject
  // wrappers across scan churn.
  readonly property var wifiNetworkRows: {
    const nets = wifiNetworks
    const rows = []
    for (let i = 0; i < nets.length; i++) {
      const n = nets[i]
      if (!n) continue
      rows.push({
        ssid: n.name || "",
        connected: !!n.connected,
        known: !!n.known,
        signalStrength: n.signalStrength || 0,
        signal: Math.round((n.signalStrength || 0) * 100),
        security: n.security,
        needsPsk: !n.known && !n.connected && n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe,
        isEnterprise: n.security === WifiSecurityType.Wpa2Eap || n.security === WifiSecurityType.WpaEap
      })
    }
    return rows
  }

  readonly property bool wifiConnected: !!connectedWifi || (!!wifiDevice && wifiDevice.connected)
  readonly property bool connectedWifiSecured: {
    if (!connectedWifi) return false
    return connectedWifi.security !== WifiSecurityType.Open
      && connectedWifi.security !== WifiSecurityType.Owe
      && connectedWifi.security !== WifiSecurityType.Wpa2Eap
      && connectedWifi.security !== WifiSecurityType.WpaEap
  }
  readonly property string networkName: connectedWifi ? (connectedWifi.name || "Wi-Fi") : (ethernetConnected ? "Wired" : (wifiEnabled ? "Disconnected" : "Offline"))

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
      if (n && n.name === ssid) return n
    }
    return null
  }

  function checkNetworkActionCompletion(network) {
    if (!network || !networkActionKind || networkActionSsid !== (network.name || "")) return
    if (networkActionKind === "connect" && network.connected) _clearNetworkAction()
    else if (networkActionKind === "disconnect" && !network.connected && !network.stateChanging) _clearNetworkAction()
    else if (networkActionKind === "forget" && !network.known && !network.stateChanging) _clearNetworkAction()
  }

  function toggleWifi() {
    if (!networkManagerAvailable) return false
    Networking.wifiEnabled = !Networking.wifiEnabled
    return true
  }

  function setWifiScanning(enabled) {
    if (!wifiDevice) return false
    wifiDevice.scannerEnabled = !!enabled
    return true
  }

  function networkNeedsPsk(network) {
    if (!network || network.known || network.connected) return false
    return network.security !== WifiSecurityType.Open && network.security !== WifiSecurityType.Owe
  }

  function toggleWifiNetwork(network) {
    const net = (typeof network === "string") ? networkForSsid(network) : network
    if (!net || networkBusy) return false
    networkActionSsid = net.name || ""
    networkFailureSsid = ""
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
    networkActionSsid = net.name || ""
    networkActionKind = "connect"
    networkFailureSsid = ""
    networkFailureReason = ""
    _actionTimeoutTimer.restart()
    net.connectWithPsk(String(psk || ""))
    return true
  }

  function connectWifiEnterprise(ssid, identity, password) {
    const name = String(ssid || "").trim()
    if (!name || !identity || !password || networkBusy) return false
    networkActionSsid = name
    networkActionKind = "connect"
    networkFailureSsid = ""
    networkFailureReason = ""
    _actionTimeoutTimer.restart()
    _enterpriseProc.secret = String(password)
    _enterpriseProc.command = [
      "bash", "-c",
      "u=$(uuidgen); IFS= read -r pw; "
      + "nmcli connection add type wifi con-name \"$1\" ssid \"$1\" connection.uuid \"$u\" "
      + "wifi-sec.key-mgmt wpa-eap 802-1x.eap peap 802-1x.phase2-auth mschapv2 "
      + "802-1x.identity \"$2\" 802-1x.auth-timeout 8 >/dev/null "
      + "&& printf 'set 802-1x.password %s\\nsave\\nquit\\n' \"$pw\" | nmcli connection edit uuid \"$u\" >/dev/null "
      + "&& nmcli connection up uuid \"$u\" "
      + "|| { nmcli connection delete uuid \"$u\" >/dev/null 2>&1; false; }",
      "nmcli-eap", name, String(identity)
    ]
    _enterpriseProc.running = true
    return true
  }

  function wifiNerdGlyph(strength) {
    return NetHelpers.wifiNerdGlyph(strength)
  }

  function networkNerdGlyph() {
    if (ethernetConnected) return "󰈀"
    if (wifiConnected) {
      return NetHelpers.wifiNerdGlyph(connectedWifi ? connectedWifi.signalStrength : 1.0)
    }
    return "󰤮"
  }

  function networkIcon() {
    if (ethernetConnected) return "lan"
    if (wifiConnected) return "wifi"
    if (wifiEnabled) return "wifi_find"
    return "wifi_off"
  }
}
