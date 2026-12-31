pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// LucidShot-inspired screenshot & capture coordinator.
// Freezes the focused output via `grim -o <output> -l 0`, loads Hyprland window
// geometry for click-to-snap, and executes region/window/screen shots, Satty
// markup, Tesseract OCR, color picking, or screen recording.
QtObject {
  id: root

  readonly property string homeDir: Quickshell.env("HOME") || "/tmp"
  readonly property string runtimeDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/nixos-capture"
  readonly property string shotsDir: homeDir + "/Pictures/Screenshots"

  property bool open: false
  property bool countdownActive: false
  property int countdownRemaining: 0
  property string mode: "shot"       // "shot" | "record" | "text" | "qr" | "colour"
  property string target: "region"   // "region" | "window"
  property string format: "hex"      // "hex" | "rgb" | "hsl"
  property bool markup: false
  property int timerSeconds: 0       // 0 | 3 | 5 | 10

  property string recordAudioMode: "system" // "system" | "mic_and_system" | "mic" | "none"
  property string recordMicDevice: "default_input"
  property bool recordWebcam: false
  property var availableMics: [{ id: "default_input", label: "System Default" }]

  property string freezePath: ""
  property string outputName: ""
  property real outputX: 0
  property real outputY: 0
  property real outputScale: 1.0
  property var windows: []

  // Stored request while settling/counting down before live grim capture
  property var _pendingAction: null
  property bool _busyFreeze: false
  property bool _wantWholeOnShow: false
  property bool _freezeDone: false
  property bool _windowsDone: false
  property bool _freezeFailed: false
  property int _freezeGen: 0
  property int _activeFreezeGen: -1
  property bool _winStdoutDone: false
  property bool _winExited: false
  property string _winStdoutBuf: ""
  property bool _shotStderrDone: false
  property bool _shotExited: false
  property int _shotExitCode: 0
  property string _shotStderrBuf: ""
  property bool _ocrStdoutDone: false
  property bool _ocrStderrDone: false
  property bool _ocrExited: false
  property int _ocrExitCode: 0
  property string _ocrStdoutBuf: ""
  property string _ocrStderrBuf: ""
  property bool _qrStderrDone: false
  property bool _qrExited: false
  property int _qrExitCode: 0
  property string _qrStderrBuf: ""
  property string _shotFilename: ""
  property bool _shotMarkup: false

  function _stamp() {
    return Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss")
  }

  function cycleTimer() {
    const seq = [0, 3, 5, 10]
    let idx = seq.indexOf(root.timerSeconds)
    idx = (idx + 1) % seq.length
    root.timerSeconds = seq[idx]
    return root.timerSeconds
  }

  function setMode(nextMode) {
    const m = String(nextMode || "shot")
    if (["shot", "record", "text", "qr", "colour"].indexOf(m) >= 0) {
      root.mode = m
      if (m === "record") root.refreshMics()
    }
  }

  function refreshMics() {
    if (_micsProc.running) return
    _micsProc.running = true
  }

  function _parseMics(rawText) {
    const out = [{ id: "default_input", label: "System Default" }]
    const lines = String(rawText || "").trim().split(/\r?\n/)
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i].trim()
      if (line === "") continue
      const sep = line.indexOf("|")
      const dev = sep >= 0 ? line.slice(0, sep).trim() : line
      const desc = sep >= 0 ? line.slice(sep + 1).trim() : dev
      if (dev === "" || dev === "default_input" || dev === "default_output") continue
      out.push({ id: dev, label: desc !== "" ? desc : dev })
    }
    root.availableMics = out
    let found = false
    for (let j = 0; j < out.length; j++) {
      if (out[j].id === root.recordMicDevice) { found = true; break }
    }
    if (!found) root.recordMicDevice = "default_input"
  }

  function toggleRecord() {
    if (SystemStatsService.recording) {
      Quickshell.execDetached(["nixos-record", "--stop-recording"])
      return false
    }
    return root.begin("record", "region")
  }

  function captureQr() {
    return root.begin("qr", "region")
  }

  function setTarget(nextTarget) {
    const t = String(nextTarget || "region")
    if (t === "region" || t === "window") {
      root.target = t
    }
  }

  function toggle() {
    if (root.open || root.countdownActive) {
      root.cancel()
      return false
    }
    root.begin("shot", "region")
    return true
  }

  function begin(nextMode, nextTarget) {
    if (root._busyFreeze || root.countdownActive) return false
    ShellState.closeTransientPopups("")

    if (nextMode) root.setMode(nextMode)
    if (nextTarget === "screen") {
      root._wantWholeOnShow = true
      root.target = "region"
    } else {
      root._wantWholeOnShow = false
      if (nextTarget) root.setTarget(nextTarget)
    }

    const focused = HyprlandService.focusedOutput
    root.outputName = focused ? String(focused.name || "") : ""
    root.outputX = focused ? Number(focused.x || 0) : 0
    root.outputY = focused ? Number(focused.y || 0) : 0
    root.outputScale = 1.0
    root._busyFreeze = true
    root._freezeGen += 1
    root._activeFreezeGen = root._freezeGen
    root.freezePath = root.runtimeDir + "/freeze-" + Date.now() + ".png"

    _settleBeforeFreeze.restart()
    return true
  }

  function _clearFreezeFile() {
    const path = root.freezePath
    if (path !== "") {
      root.freezePath = ""
      Quickshell.execDetached(["rm", "-f", "--", path])
    }
  }

  function cancel() {
    root._freezeGen += 1
    root._activeFreezeGen = -1
    _settleBeforeFreeze.stop()
    _countdownTimer.stop()
    _captureSettleTimer.stop()
    if (_freezeProc.running) _freezeProc.running = false
    if (_windowsProc.running) _windowsProc.running = false
    root.countdownActive = false
    root.countdownRemaining = 0
    root._pendingAction = null
    root._busyFreeze = false
    root._wantWholeOnShow = false
    root._freezeDone = false
    root._windowsDone = false
    root._freezeFailed = false
    root._winStdoutDone = false
    root._winExited = false
    root._winStdoutBuf = ""
    root.open = false
    root._clearFreezeFile()
  }

  function _startFreeze() {
    if (root._activeFreezeGen !== root._freezeGen) return
    root._freezeDone = false
    root._windowsDone = false
    root._freezeFailed = false
    root._winStdoutDone = false
    root._winExited = false
    root._winStdoutBuf = ""
    const outArg = root.outputName !== "" ? ("-o " + _shellQuote(root.outputName) + " ") : ""
    _freezeProc.command = [
      "sh", "-c",
      "mkdir -p \"$1\" && chmod 700 \"$1\" && rm -f \"$1\"/freeze-*.png && grim " + outArg + "-l 0 \"$2\"",
      "sh", root.runtimeDir, root.freezePath
    ]
    if (!_freezeProc.running) _freezeProc.running = true
    if (!_windowsProc.running) _windowsProc.running = true
  }

  function _maybeFinishFreeze() {
    if (root._activeFreezeGen !== root._freezeGen) return
    if (!root._freezeDone || !root._windowsDone) return
    root._busyFreeze = false
    if (root._freezeFailed) {
      root._clearFreezeFile()
      NotificationService.pushSynthetic("Capture failed", "Could not freeze display with grim.", "Capture")
      return
    }
    if (root._wantWholeOnShow) {
      root._wantWholeOnShow = false
      root.submitRect(null)
      return
    }
    root.open = true
  }

  function _shellQuote(s) {
    return "'" + String(s || "").replace(/'/g, "'\\''") + "'"
  }

  function _parseWindows(rawJson) {
    let data = null
    try {
      data = JSON.parse(String(rawJson || ""))
    } catch (e) {
      root.windows = []
      return
    }
    const mons = Array.isArray(data.monitors) ? data.monitors : []
    let mon = null
    for (let i = 0; i < mons.length; i++) {
      if (mons[i] && String(mons[i].name || "") === root.outputName) {
        mon = mons[i]
        break
      }
    }
    if (!mon && mons.length > 0) mon = mons[0]
    if (!mon) {
      root.windows = []
      return
    }

    const scale = Number(mon.scale || 1.0)
    root.outputScale = (isFinite(scale) && scale > 0) ? scale : 1.0
    const mx = Number(mon.x || 0)
    const my = Number(mon.y || 0)
    const mw = Math.round(Number(mon.width || 0) / root.outputScale)
    const mh = Math.round(Number(mon.height || 0) / root.outputScale)
    const activeWs = mon.activeWorkspace ? Number(mon.activeWorkspace.id) : -999
    const specialWs = mon.specialWorkspace ? Number(mon.specialWorkspace.id) : 0

    const clients = Array.isArray(data.clients) ? data.clients : []
    const list = []
    for (let j = 0; j < clients.length; j++) {
      const c = clients[j]
      if (!c || c.hidden || !c.mapped) continue
      const wsId = c.workspace ? Number(c.workspace.id) : -999
      if (specialWs !== 0) {
        if (wsId !== specialWs && wsId !== activeWs) continue
      } else if (wsId !== activeWs) {
        continue
      }
      const at = c.at || [0, 0]
      const sz = c.size || [0, 0]
      let x = Number(at[0] || 0) - mx
      let y = Number(at[1] || 0) - my
      let w = Number(sz[0] || 0)
      let h = Number(sz[1] || 0)
      if (w < 8 || h < 8) continue
      if (mw > 0 && mh > 0) {
        const x1 = Math.max(0, x)
        const y1 = Math.max(0, y)
        const x2 = Math.min(mw, x + w)
        const y2 = Math.min(mh, y + h)
        if (x2 - x1 < 8 || y2 - y1 < 8) continue
        x = x1
        y = y1
        w = x2 - x1
        h = y2 - y1
      }
      list.push({
        x: x,
        y: y,
        w: w,
        h: h,
        title: String(c.title || ""),
        cls: String(c["class"] || ""),
        floating: !!c.floating,
        special: wsId === specialWs && specialWs !== 0,
        focus: Number(c.focusHistoryID !== undefined ? c.focusHistoryID : 999)
      })
    }

    list.sort(function(a, b) {
      if (a.special !== b.special) return a.special ? -1 : 1
      if (a.floating !== b.floating) return a.floating ? -1 : 1
      return a.focus - b.focus
    })
    root.windows = list
  }

  function _geometryFor(rect) {
    if (!rect || rect.w < 2 || rect.h < 2) {
      return ""
    }
    const gx = Math.round(root.outputX + rect.x)
    const gy = Math.round(root.outputY + rect.y)
    const gw = Math.max(2, Math.round(rect.w))
    const gh = Math.max(2, Math.round(rect.h))
    return gx + "," + gy + " " + gw + "x" + gh
  }

  function submitRect(rect) {
    const geom = root._geometryFor(rect)
    const useMode = root.mode
    if (useMode === "record") {
      root.open = false
      root._clearFreezeFile()
      const cmd = ["nixos-record", "--audio=" + root.recordAudioMode]
      if (root.recordAudioMode === "mic" || root.recordAudioMode === "mic_and_system") {
        cmd.push("--mic-device=" + (root.recordMicDevice || "default_input"))
      }
      if (root.recordWebcam) cmd.push("--with-webcam")
      if (rect && rect.w >= 2 && rect.h >= 2) {
        const rx = Math.round(root.outputX + rect.x)
        const ry = Math.round(root.outputY + rect.y)
        const rw = Math.max(2, Math.round(rect.w))
        const rh = Math.max(2, Math.round(rect.h))
        cmd.push("--region=" + rw + "x" + rh + "+" + rx + "+" + ry)
      }
      Quickshell.execDetached(cmd)
      return
    }

    root._pendingAction = {
      mode: useMode,
      geom: geom,
      outputName: root.outputName,
      markup: root.markup
    }

    if (useMode === "shot" && root.timerSeconds > 0) {
      root.open = false
      root._clearFreezeFile()
      root.countdownRemaining = root.timerSeconds
      root.countdownActive = true
      _countdownTimer.restart()
    } else {
      root.open = false
      root._clearFreezeFile()
      _captureSettleTimer.restart()
    }
  }

  function copyColor(formatted, rawHex) {
    root.open = false
    root._clearFreezeFile()
    Quickshell.execDetached(["wl-copy", "--", String(formatted || rawHex || "")])
    NotificationService.pushSynthetic("Colour copied", String(formatted || rawHex || ""), "Capture")
  }

  function _executePending() {
    const act = root._pendingAction
    root._pendingAction = null
    root.countdownActive = false
    if (!act) return

    const targetArg = act.geom !== ""
      ? ("-g " + _shellQuote(act.geom))
      : (act.outputName !== "" ? ("-o " + _shellQuote(act.outputName)) : "")

    if (act.mode === "qr") {
      if (_qrProc.running) {
        NotificationService.pushSynthetic("QR scan busy", "Wait for the previous QR scan to finish.", "Capture")
        return
      }
      const qrCmd = ["nixos-capture-qr"]
      if (act.geom !== "") {
        qrCmd.push("--geometry", act.geom)
      } else if (act.outputName !== "") {
        qrCmd.push("--output", act.outputName)
      }
      root._qrStderrDone = false
      root._qrExited = false
      root._qrExitCode = 0
      root._qrStderrBuf = ""
      _qrProc.command = qrCmd
      _qrProc.running = true
      return
    }

    if (act.mode === "text") {
      if (_ocrProc.running) {
        NotificationService.pushSynthetic("OCR busy", "Wait for the previous OCR scan to finish.", "Capture")
        return
      }
      root._ocrStdoutDone = false
      root._ocrStderrDone = false
      root._ocrExited = false
      root._ocrExitCode = 0
      root._ocrStdoutBuf = ""
      root._ocrStderrBuf = ""
      _ocrProc.command = [
        "sh", "-c",
        "set -o pipefail; "
        + "command -v tesseract >/dev/null 2>&1 || { echo 'tesseract not installed' >&2; exit 127; }; "
        + "txt=\"$(grim " + targetArg + " - | tesseract - - | sed -e 's/[[:space:]]*$//')\" || exit $?; "
        + "if [ -n \"$txt\" ]; then printf '%s' \"$txt\" | wl-copy; printf '%s' \"$txt\"; fi"
      ]
      _ocrProc.running = true
      return
    }

    if (_shotProc.running) {
      NotificationService.pushSynthetic("Capture busy", "Wait for the previous screenshot to finish.", "Capture")
      return
    }

    const filename = root.shotsDir + "/screenshot_" + root._stamp() + ".png"
    root._shotFilename = filename
    root._shotMarkup = !!act.markup
    root._shotStderrDone = false
    root._shotExited = false
    root._shotExitCode = 0
    root._shotStderrBuf = ""
    _shotProc.command = [
      "sh", "-c",
      "mkdir -p " + _shellQuote(root.shotsDir)
      + " && grim " + targetArg + " " + _shellQuote(filename)
      + " && wl-copy --type image/png < " + _shellQuote(filename)
    ]
    _shotProc.running = true
  }

  readonly property Timer _settleBeforeFreeze: Timer {
    interval: 140
    repeat: false
    onTriggered: root._startFreeze()
  }

  readonly property Timer _captureSettleTimer: Timer {
    interval: 160
    repeat: false
    onTriggered: root._executePending()
  }

  readonly property Timer _countdownTimer: Timer {
    interval: 1000
    repeat: true
    onTriggered: {
      root.countdownRemaining -= 1
      if (root.countdownRemaining <= 0) {
        root._countdownTimer.stop()
        root._captureSettleTimer.restart()
      }
    }
  }

  function _finalizeWindows() {
    if (!root._winExited || !root._winStdoutDone) return
    const raw = root._winStdoutBuf
    root._winExited = false
    root._winStdoutDone = false
    root._winStdoutBuf = ""
    if (root._activeFreezeGen !== root._freezeGen) return
    root._parseWindows(raw)
    root._windowsDone = true
    root._maybeFinishFreeze()
  }

  function _finalizeShot() {
    if (!root._shotExited || !root._shotStderrDone) return
    const exitCode = root._shotExitCode
    const err = root._shotStderrBuf
    const filename = root._shotFilename
    const openSatty = root._shotMarkup
    root._shotExited = false
    root._shotStderrDone = false
    root._shotStderrBuf = ""
    root._shotFilename = ""
    root._shotMarkup = false
    if (exitCode !== 0) {
      NotificationService.pushSynthetic("Capture failed", err !== "" ? err : "Could not save screenshot.", "Capture")
      return
    }
    if (openSatty && filename !== "") {
      Quickshell.execDetached(["satty", "-f", filename])
    }
    NotificationService.pushSynthetic(
      openSatty ? "Opening in Satty" : "Screenshot saved",
      "Copied to clipboard · " + filename.split("/").pop(),
      "Capture"
    )
  }

  function _finalizeOcr() {
    if (!root._ocrExited || !root._ocrStdoutDone || !root._ocrStderrDone) return
    const exitCode = root._ocrExitCode
    const txt = root._ocrStdoutBuf
    const err = root._ocrStderrBuf
    root._ocrExited = false
    root._ocrStdoutDone = false
    root._ocrStderrDone = false
    root._ocrStdoutBuf = ""
    root._ocrStderrBuf = ""
    if (exitCode !== 0) {
      NotificationService.pushSynthetic("OCR failed", err !== "" ? err.split("\n")[0] : ("OCR exited with code " + exitCode), "Capture")
      return
    }
    if (txt !== "") {
      const preview = txt.length > 80 ? (txt.slice(0, 77) + "...") : txt
      NotificationService.pushSynthetic("Text copied", preview, "Capture")
    } else {
      NotificationService.pushSynthetic("OCR", "No text detected in selected region.", "Capture")
    }
  }

  function _finalizeQr() {
    if (!root._qrExited || !root._qrStderrDone) return
    const exitCode = root._qrExitCode
    const err = root._qrStderrBuf
    root._qrExited = false
    root._qrStderrDone = false
    root._qrStderrBuf = ""
    if (exitCode !== 0) {
      NotificationService.pushSynthetic("QR scan failed", err !== "" ? err.split("\n")[0] : ("QR scan exited with code " + exitCode), "Capture")
    }
  }

  readonly property Process _freezeProc: Process {
    onExited: function(exitCode) {
      if (root._activeFreezeGen !== root._freezeGen) return
      root._freezeFailed = exitCode !== 0
      root._freezeDone = true
      root._maybeFinishFreeze()
    }
  }

  readonly property Process _windowsProc: Process {
    command: ["sh", "-c", "printf '{\"monitors\":%s,\"clients\":%s}' \"$(hyprctl -j monitors 2>/dev/null || echo '[]')\" \"$(hyprctl -j clients 2>/dev/null || echo '[]')\""]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._winStdoutBuf = String(text || "")
        root._winStdoutDone = true
        root._finalizeWindows()
      }
    }
    onExited: function() {
      root._winExited = true
      root._finalizeWindows()
    }
  }

  readonly property Process _shotProc: Process {
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._shotStderrBuf = String(text || "").trim()
        root._shotStderrDone = true
        root._finalizeShot()
      }
    }
    onExited: function(exitCode) {
      root._shotExitCode = exitCode
      root._shotExited = true
      root._finalizeShot()
    }
  }

  readonly property Process _ocrProc: Process {
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._ocrStdoutBuf = String(text || "").trim()
        root._ocrStdoutDone = true
        root._finalizeOcr()
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._ocrStderrBuf = String(text || "").trim()
        root._ocrStderrDone = true
        root._finalizeOcr()
      }
    }
    onExited: function(exitCode) {
      root._ocrExitCode = exitCode
      root._ocrExited = true
      root._finalizeOcr()
    }
  }

  readonly property Process _qrProc: Process {
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._qrStderrBuf = String(text || "").trim()
        root._qrStderrDone = true
        root._finalizeQr()
      }
    }
    onExited: function(exitCode) {
      root._qrExitCode = exitCode
      root._qrExited = true
      root._finalizeQr()
    }
  }

  readonly property Process _micsProc: Process {
    command: ["nixos-record", "--list-mics"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._parseMics(text)
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "capture"

    function toggle(): bool { return root.toggle() }
    function record(): bool { return root.toggleRecord() }
    function region(): bool { return root.begin("shot", "region") }
    function window(): bool { return root.begin("shot", "window") }
    function screen(): bool { return root.begin("shot", "screen") }
    function text(): bool { return root.begin("text", "region") }
    function color(): bool { return root.begin("colour", "region") }
    function qr(): bool { return root.captureQr() }
    function open(mode: string, target: string): bool { return root.begin(mode, target) }
    function close(): bool {
      root.cancel()
      return false
    }
    function status(): string {
      return JSON.stringify({
        open: root.open,
        mode: root.mode,
        target: root.target,
        markup: root.markup,
        timerSeconds: root.timerSeconds
      })
    }
  }
}
