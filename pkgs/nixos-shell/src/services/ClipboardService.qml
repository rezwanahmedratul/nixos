pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property bool ready: true
  readonly property string _homeDir: Quickshell.env("HOME") || "/tmp"
  readonly property string _cacheHome: Quickshell.env("XDG_CACHE_HOME") || (_homeDir + "/.cache")
  readonly property string thumbDir: _cacheHome + "/nixos/cliphist-thumbs"

  property var items: []
  property int totalCount: 0
  property bool hasMore: false
  property bool loading: false
  property string error: ""
  property var thumbs: ({})
  property int revision: 0

  property string activeDecodedId: ""
  property string activeDecodedText: ""
  property bool activeDecoding: false
  property string activeDecodeError: ""
  property var _pendingDecodeItem: null
  property string _activeDecodeJobId: ""
  property string _activeDecodeStdout: ""
  property string _activeDecodeStderr: ""

  property var _validIds: ({})
  property var _decodeQueue: []
  property var _decodeActive: null
  property var _thumbFailedIds: ({})
  property var _deleteQueue: []
  property var _pendingList: []
  property int _pendingTotalCount: 0
  property string _listStderr: ""
  property bool _listStdoutDone: false
  property bool _listStderrDone: false
  property bool _listExited: false
  property int _listExitCode: 0
  property bool _pruneStdoutDone: false
  property bool _pruneExited: false
  property bool _textDecodeStdoutDone: false
  property bool _textDecodeStderrDone: false
  property bool _textDecodeExited: false
  property int _textDecodeExitCode: 0
  property bool _prunePending: false
  property var _pruneArgs: []

  signal thumbReady(string id, string path)

  function _parseEntry(line, fallbackIdx) {
    const tabIdx = line.indexOf("\t")
    const id = tabIdx >= 0 ? line.slice(0, tabIdx).trim() : String(fallbackIdx)
    const rawBody = tabIdx >= 0 ? line.slice(tabIdx + 1) : line
    const collapsed = rawBody.replace(/[\r\n\t]+/g, " ").replace(/\s+/g, " ").trim()
    const isBinary = /^\[\[\s*binary data\b/i.test(collapsed)
    let isImage = false
    let imageFormat = ""
    let imageSize = ""
    let imageDims = ""

    if (isBinary) {
      const binMatch = collapsed.match(/^\[\[\s*binary data\s+(.*?)\s*\]\]$/i)
      const meta = binMatch ? binMatch[1] : ""
      const fmtMatch = meta.match(/\b(png|jpe?g|webp|gif|bmp)\b/i)
      if (fmtMatch) {
        isImage = true
        const rawFmt = fmtMatch[1].toLowerCase()
        imageFormat = rawFmt === "jpeg" ? "jpg" : rawFmt
      }
      const sizeMatch = meta.match(/^(\d+(?:\.\d+)?\s*(?:B|KiB|MiB|GiB|KB|MB|GB))/i)
      if (sizeMatch) imageSize = sizeMatch[1].replace(/\s+/g, " ")
      const dimMatch = meta.match(/\b(\d+x\d+)\b/i)
      if (dimMatch) imageDims = dimMatch[1]
    }

    const safeId = id.replace(/[^A-Za-z0-9._-]/g, "_")
    const thumbFile = (isImage && safeId && safeId !== "." && safeId !== "..")
      ? (safeId + "." + imageFormat)
      : ""

    let subtitle = "Entry #" + id
    if (isImage) {
      const parts = [imageFormat.toUpperCase() + " image"]
      if (imageDims) parts.push(imageDims)
      if (imageSize) parts.push(imageSize)
      parts.push("#" + id)
      subtitle = parts.join(" · ")
    } else if (isBinary) {
      subtitle = "Binary · Entry #" + id
    }

    return {
      id: id,
      preview: collapsed || "(empty)",
      subtitle: subtitle,
      rawLine: line,
      isBinary: isBinary,
      isImage: isImage,
      imageFormat: imageFormat,
      imageSize: imageSize,
      imageDims: imageDims,
      thumbFile: thumbFile
    }
  }

  function _setThumb(id, url) {
    const next = Object.assign({}, thumbs)
    if (url) next[id] = url
    else delete next[id]
    thumbs = next
    revision += 1
    if (url) thumbReady(id, url)
  }

  function _pruneThumbs(list) {
    const validIds = {}
    const validFiles = []
    for (let i = 0; i < list.length; i++) {
      const it = list[i]
      validIds[it.id] = true
      if (it.isImage && it.thumbFile) validFiles.push(it.thumbFile)
    }
    _validIds = validIds

    const nextThumbs = {}
    let changed = false
    const oldKeys = Object.keys(thumbs)
    for (let i = 0; i < oldKeys.length; i++) {
      const k = oldKeys[i]
      if (validIds[k]) nextThumbs[k] = thumbs[k]
      else changed = true
    }
    if (changed) {
      thumbs = nextThumbs
      revision += 1
    }

    const nextFailed = {}
    const failKeys = Object.keys(_thumbFailedIds)
    for (let i = 0; i < failKeys.length; i++) {
      const fk = failKeys[i]
      if (validIds[fk]) nextFailed[fk] = true
    }
    _thumbFailedIds = nextFailed

    const keptQueue = []
    for (let i = 0; i < _decodeQueue.length; i++) {
      const job = _decodeQueue[i]
      if (validIds[job.id]) keptQueue.push(job)
    }
    _decodeQueue = keptQueue

    const activeTmp = _decodeActive ? (_decodeActive.thumbFile + ".tmp") : ""
    const args = [thumbDir, activeTmp].concat(validFiles)
    if (clipPruneProc.running) {
      _prunePending = true
      _pruneArgs = args
      return
    }
    _prunePending = false
    clipPruneProc.command = [
      "sh",
      "-c",
      "dir=\"$1\"; active_tmp=\"$2\"; shift 2; mkdir -p \"$dir\" || exit 0; for p in \"$dir\"/* \"$dir\"/.[!.]*; do [ -e \"$p\" ] || continue; b=\"$(basename \"$p\")\"; if [ -n \"$active_tmp\" ] && [ \"$b\" = \"$active_tmp\" ]; then continue; fi; keep=0; for want in \"$@\"; do if [ \"$b\" = \"$want\" ]; then keep=1; break; fi; done; if [ \"$keep\" -eq 0 ]; then rm -f -- \"$p\"; elif [ -s \"$p\" ]; then printf 'CACHED:%s\\n' \"$b\"; fi; done",
      "--"
    ].concat(args)
    clipPruneProc.running = true
  }

  function _enqueueMissingThumbnails(cachedFiles) {
    const nextThumbs = Object.assign({}, thumbs)
    let addedCached = false
    const newlyCached = []

    const queuedIds = {}
    if (_decodeActive) queuedIds[_decodeActive.id] = true
    for (let i = 0; i < _decodeQueue.length; i++) {
      queuedIds[_decodeQueue[i].id] = true
    }

    const nextQueue = _decodeQueue.slice()
    for (let i = 0; i < items.length; i++) {
      const it = items[i]
      if (!it.isImage || !it.thumbFile) continue
      const fullPath = thumbDir + "/" + it.thumbFile
      const fileUrl = "file://" + fullPath
      if (cachedFiles[it.thumbFile]) {
        if (nextThumbs[it.id] !== fileUrl) {
          nextThumbs[it.id] = fileUrl
          addedCached = true
          newlyCached.push({ id: it.id, url: fileUrl })
        }
        continue
      }
      if (nextThumbs[it.id] || queuedIds[it.id] || _thumbFailedIds[it.id]) continue
      nextQueue.push({
        id: it.id,
        rawLine: it.rawLine,
        thumbFile: it.thumbFile,
        outPath: fullPath
      })
      queuedIds[it.id] = true
    }

    if (addedCached) {
      thumbs = nextThumbs
      revision += 1
      for (let i = 0; i < newlyCached.length; i++) {
        thumbReady(newlyCached[i].id, newlyCached[i].url)
      }
    }

    _decodeQueue = nextQueue
    _pumpDecodeQueue()
  }

  function _pumpDecodeQueue() {
    if (clipDecodeProc.running) return
    while (_decodeQueue.length > 0) {
      const job = _decodeQueue[0]
      _decodeQueue = _decodeQueue.slice(1)
      if (!_validIds[job.id] || thumbs[job.id]) continue
      _decodeActive = job
      clipDecodeProc.command = [
        "sh",
        "-c",
        "dir=\"$(dirname \"$2\")\"; mkdir -p \"$dir\" && command -v cliphist >/dev/null 2>&1 && printf '%s\\n' \"$1\" | cliphist decode > \"$2.tmp\" && test -s \"$2.tmp\" && mv -f -- \"$2.tmp\" \"$2\" || { rm -f -- \"$2.tmp\"; exit 1; }",
        "--",
        String(job.rawLine),
        String(job.outPath)
      ]
      clipDecodeProc.running = true
      return
    }
    _decodeActive = null
  }

  function _enqueueDeleteCommand(cmd) {
    if (clipDeleteProc.running) {
      const next = _deleteQueue.slice()
      next.push(cmd)
      _deleteQueue = next
      return
    }
    clipDeleteProc.command = cmd
    clipDeleteProc.running = true
  }

  function refresh() {
    if (clipListProc.running) return
    loading = true
    error = ""
    _listStderr = ""
    _pendingList = []
    _pendingTotalCount = 0
    _listStdoutDone = false
    _listStderrDone = false
    _listExited = false
    _listExitCode = 0
    clipListProc.running = true
  }

  function thumbUrl(id) {
    const key = String(id || "")
    return (key && thumbs && thumbs[key]) ? String(thumbs[key]) : ""
  }

  function search(query) {
    const q = String(query || "").trim().toLowerCase()
    if (!q) return items
    const out = []
    for (let i = 0; i < items.length; i++) {
      const item = items[i]
      if (item.preview.toLowerCase().indexOf(q) >= 0 || item.id.toLowerCase().indexOf(q) >= 0 || item.subtitle.toLowerCase().indexOf(q) >= 0) {
        out.push(item)
      }
    }
    return out
  }

  function clearActiveDecode() {
    _pendingDecodeItem = null
    activeDecodedId = ""
    activeDecodedText = ""
    activeDecoding = false
    activeDecodeError = ""
  }

  function requestDecodeText(item) {
    if (!item || !item.rawLine || item.isBinary) {
      clearActiveDecode()
      return
    }
    const id = String(item.id || "")
    if (activeDecodedId === id && !activeDecoding && activeDecodeError === "") {
      return
    }
    _pendingDecodeItem = item
    activeDecodedId = id
    activeDecodedText = ""
    activeDecodeError = ""
    activeDecoding = true
    if (!_clipTextDecodeProc.running) {
      _startNextTextDecode()
    }
  }

  function _startNextTextDecode() {
    const item = _pendingDecodeItem
    if (!item || !item.rawLine || item.isBinary) {
      activeDecoding = false
      return
    }
    _pendingDecodeItem = null
    _activeDecodeJobId = String(item.id || "")
    _activeDecodeStdout = ""
    _activeDecodeStderr = ""
    _textDecodeStdoutDone = false
    _textDecodeStderrDone = false
    _textDecodeExited = false
    _textDecodeExitCode = 0
    _clipTextDecodeProc.command = [
      "sh",
      "-c",
      "command -v cliphist >/dev/null 2>&1 || exit 127; printf '%s\\n' \"$1\" | cliphist decode",
      "--",
      String(item.rawLine)
    ]
    _clipTextDecodeProc.running = true
  }

  function select(item) {
    if (!item || !item.rawLine) return false
    ShellState.closePopup("launcher")
    Quickshell.execDetached(["sh", "-c", "printf '%s\\n' \"$1\" | cliphist decode | wl-copy", "--", String(item.rawLine)])
    return true
  }

  function replaceEntry(item, newText) {
    if (!item || !item.rawLine || item.isBinary) return false
    const id = String(item.id || "")
    if (activeDecodedId === id) {
      clearActiveDecode()
    }
    const valid = Object.assign({}, _validIds)
    delete valid[id]
    _validIds = valid
    const nextQueue = []
    for (let i = 0; i < _decodeQueue.length; i++) {
      if (_decodeQueue[i].id !== id) nextQueue.push(_decodeQueue[i])
    }
    _decodeQueue = nextQueue
    const nextFailed = Object.assign({}, _thumbFailedIds)
    delete nextFailed[id]
    _thumbFailedIds = nextFailed
    if (thumbs[id]) _setThumb(id, "")
    const thumbPath = item.thumbFile ? (thumbDir + "/" + item.thumbFile) : ""
    ShellState.closePopup("launcher")
    _enqueueDeleteCommand([
      "sh",
      "-c",
      "if [ -n \"$3\" ]; then rm -f -- \"$3\" \"$3.tmp\"; fi; if command -v cliphist >/dev/null 2>&1; then printf '%s\\n' \"$1\" | cliphist delete >/dev/null 2>&1 || true; fi; printf '%s' \"$2\" | wl-copy",
      "--",
      String(item.rawLine),
      String(newText),
      thumbPath
    ])
    return true
  }

  function remove(item) {
    if (!item || !item.rawLine) return false
    const id = String(item.id || "")
    if (activeDecodedId === id) clearActiveDecode()
    const valid = Object.assign({}, _validIds)
    delete valid[id]
    _validIds = valid

    const nextQueue = []
    for (let i = 0; i < _decodeQueue.length; i++) {
      if (_decodeQueue[i].id !== id) nextQueue.push(_decodeQueue[i])
    }
    _decodeQueue = nextQueue

    const nextFailed = Object.assign({}, _thumbFailedIds)
    delete nextFailed[id]
    _thumbFailedIds = nextFailed

    if (thumbs[id]) _setThumb(id, "")

    const thumbPath = item.thumbFile ? (thumbDir + "/" + item.thumbFile) : ""
    _enqueueDeleteCommand([
      "sh",
      "-c",
      "if [ -n \"$2\" ]; then rm -f -- \"$2\" \"$2.tmp\"; fi; command -v cliphist >/dev/null 2>&1 || exit 127; printf '%s\\n' \"$1\" | cliphist delete",
      "--",
      String(item.rawLine),
      thumbPath
    ])
    return true
  }

  function removeById(id) {
    const target = String(id || "").trim()
    if (!target) return false
    for (let i = 0; i < items.length; i++) {
      if (String(items[i].id) === target) {
        return remove(items[i])
      }
    }
    return false
  }

  function wipe() {
    clearActiveDecode()
    _validIds = ({})
    _decodeQueue = []
    _thumbFailedIds = ({})
    thumbs = ({})
    revision += 1
    _enqueueDeleteCommand([
      "sh",
      "-c",
      "dir=\"$1\"; if [ -n \"$dir\" ] && [ -d \"$dir\" ]; then find \"$dir\" -mindepth 1 -maxdepth 1 -type f -delete; fi; command -v cliphist >/dev/null 2>&1 || exit 127; cliphist wipe",
      "--",
      thumbDir
    ])
  }

  function _finalizeList() {
    if (!root._listExited || !root._listStdoutDone || !root._listStderrDone) return
    const exitCode = root._listExitCode
    const list = root._pendingList
    const total = root._pendingTotalCount
    const err = root._listStderr
    root._listExited = false
    root._listStdoutDone = false
    root._listStderrDone = false
    root._pendingList = []
    root._pendingTotalCount = 0
    root._listStderr = ""
    root.loading = false
    if (exitCode !== 0) {
      if (list.length === 0) {
        root.items = []
        root.totalCount = 0
        root.hasMore = false
        root.thumbs = ({})
        root._validIds = ({})
        root._decodeQueue = []
        root.revision += 1
      }
      root.error = err || "Clipboard history unavailable"
      return
    }
    root.error = ""
    root.items = list
    root.totalCount = total
    root.hasMore = total > list.length
    root._pruneThumbs(root.items)
  }

  function _finalizePrune() {
    if (!root._pruneExited || !root._pruneStdoutDone) return
    root._pruneExited = false
    root._pruneStdoutDone = false
    if (root._prunePending) {
      const nextArgs = root._pruneArgs
      root._prunePending = false
      clipPruneProc._cachedMap = ({})
      clipPruneProc.command = [
        "sh",
        "-c",
        "dir=\"$1\"; active_tmp=\"$2\"; shift 2; mkdir -p \"$dir\" || exit 0; for p in \"$dir\"/* \"$dir\"/.[!.]*; do [ -e \"$p\" ] || continue; b=\"$(basename \"$p\")\"; if [ -n \"$active_tmp\" ] && [ \"$b\" = \"$active_tmp\" ]; then continue; fi; keep=0; for want in \"$@\"; do if [ \"$b\" = \"$want\" ]; then keep=1; break; fi; done; if [ \"$keep\" -eq 0 ]; then rm -f -- \"$p\"; elif [ -s \"$p\" ]; then printf 'CACHED:%s\\n' \"$b\"; fi; done",
        "--"
      ].concat(nextArgs)
      clipPruneProc.running = true
      return
    }
    root._enqueueMissingThumbnails(clipPruneProc._cachedMap)
    clipPruneProc._cachedMap = ({})
  }

  function _finalizeTextDecode() {
    if (!root._textDecodeExited || !root._textDecodeStdoutDone || !root._textDecodeStderrDone) return
    const exitCode = root._textDecodeExitCode
    const doneId = root._activeDecodeJobId
    const stdoutText = root._activeDecodeStdout
    const stderrText = root._activeDecodeStderr
    root._textDecodeExited = false
    root._textDecodeStdoutDone = false
    root._textDecodeStderrDone = false
    root._activeDecodeJobId = ""
    root._activeDecodeStdout = ""
    root._activeDecodeStderr = ""

    if (root._pendingDecodeItem) {
      root._startNextTextDecode()
      return
    }
    if (root.activeDecodedId === doneId) {
      root.activeDecoding = false
      if (exitCode === 0) {
        root.activeDecodedText = stdoutText
        root.activeDecodeError = ""
      } else {
        root.activeDecodedText = ""
        root.activeDecodeError = stderrText || "Could not decode clipboard entry"
      }
    }
  }

  readonly property Process _clipListProc: Process {
    id: clipListProc
    command: ["sh", "-c", "command -v cliphist >/dev/null 2>&1 || exit 127; cliphist list"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const lines = String(text || "").split(/\r?\n/)
        const out = []
        let total = 0
        for (let i = 0; i < lines.length; i++) {
          const line = lines[i]
          if (!line) continue
          total += 1
          if (out.length < 150) {
            out.push(root._parseEntry(line, i))
          }
        }
        root._pendingList = out
        root._pendingTotalCount = total
        root._listStdoutDone = true
        root._finalizeList()
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._listStderr = String(text || "").trim()
        root._listStderrDone = true
        root._finalizeList()
      }
    }
    onExited: function(exitCode) {
      root._listExitCode = exitCode
      root._listExited = true
      root._finalizeList()
    }
  }

  readonly property Process _clipPruneProc: Process {
    id: clipPruneProc
    property var _cachedMap: ({})
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const found = {}
        const lines = String(text || "").split(/\r?\n/)
        for (let i = 0; i < lines.length; i++) {
          const line = lines[i]
          if (line.indexOf("CACHED:") === 0) {
            const name = line.slice(7).trim()
            if (name) found[name] = true
          }
        }
        clipPruneProc._cachedMap = found
        root._pruneStdoutDone = true
        root._finalizePrune()
      }
    }
    onExited: {
      root._pruneExited = true
      root._finalizePrune()
    }
  }

  readonly property Process _clipDecodeProc: Process {
    id: clipDecodeProc
    onExited: function(exitCode) {
      const job = root._decodeActive
      root._decodeActive = null
      if (job) {
        if (exitCode === 0 && root._validIds[job.id]) {
          root._setThumb(job.id, "file://" + job.outPath)
        } else if (exitCode === 0 && !root._validIds[job.id]) {
          Quickshell.execDetached(["rm", "-f", "--", String(job.outPath)])
        } else if (root._validIds[job.id]) {
          const nextFailed = Object.assign({}, root._thumbFailedIds)
          nextFailed[job.id] = true
          root._thumbFailedIds = nextFailed
        }
      }
      root._pumpDecodeQueue()
    }
  }

  readonly property Process _clipTextDecodeProc: Process {
    id: clipTextDecodeProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._activeDecodeStdout = String(text || "")
        root._textDecodeStdoutDone = true
        root._finalizeTextDecode()
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._activeDecodeStderr = String(text || "").trim()
        root._textDecodeStderrDone = true
        root._finalizeTextDecode()
      }
    }
    onExited: function(exitCode) {
      root._textDecodeExitCode = exitCode
      root._textDecodeExited = true
      root._finalizeTextDecode()
    }
  }

  readonly property Process _clipDeleteProc: Process {
    id: clipDeleteProc
    onExited: {
      if (root._deleteQueue.length > 0) {
        const nextCmd = root._deleteQueue[0]
        root._deleteQueue = root._deleteQueue.slice(1)
        clipDeleteProc.command = nextCmd
        clipDeleteProc.running = true
        return
      }
      root.refresh()
    }
  }

  readonly property IpcHandler _clipboardIpc: IpcHandler {
    target: "clipboard"

    function status(): string {
      let imageCount = 0
      const limit = Math.min(root.items.length, 50)
      const summary = []
      for (let i = 0; i < root.items.length; i++) {
        const it = root.items[i]
        if (it.isImage) imageCount += 1
        if (i < limit) {
          summary.push({
            id: String(it.id || ""),
            isImage: Boolean(it.isImage),
            isBinary: Boolean(it.isBinary),
            thumbPath: String(root.thumbs[it.id] || ""),
            preview: String(it.preview || "").slice(0, 120)
          })
        }
      }
      return JSON.stringify({
        count: root.items.length,
        totalCount: root.totalCount,
        hasMore: root.hasMore,
        imageCount: imageCount,
        loading: root.loading,
        error: root.error,
        thumbDir: root.thumbDir,
        items: summary
      })
    }

    function refresh(): string {
      root.refresh()
      return "ok"
    }

    function remove(id: string): string {
      return root.removeById(id) ? "ok" : "missing"
    }

    function wipe(): string {
      root.wipe()
      return "ok"
    }
  }
}
