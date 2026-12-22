pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "AppSearch.js" as AppSearch
import "EmojiData.js" as EmojiData

QtObject {
  id: root

  readonly property bool ready: true
  readonly property string _homeDir: Quickshell.env("HOME") || "/tmp"
  readonly property string _cacheHome: Quickshell.env("XDG_CACHE_HOME") || (_homeDir + "/.cache")
  readonly property string clipboardThumbDir: _cacheHome + "/nixos-desktop/cliphist-thumbs"

  property var clipboardItems: []
  property bool clipboardLoading: false
  property string clipboardError: ""
  property var clipboardThumbs: ({})
  property int clipboardRevision: 0
  property string lastCopiedEmoji: ""
  property int _appRevision: 0

  property var _clipValidIds: ({})
  property var _clipDecodeQueue: []
  property var _clipDecodeActive: null
  property var _clipThumbFailedIds: ({})
  property var _clipDeleteQueue: []
  property var _clipPendingList: []
  property string _clipListStderr: ""
  property bool _clipPrunePending: false
  property var _clipPruneArgs: []

  signal clipboardThumbReady(string id, string path)

  readonly property var powerActions: [
    {
      id: "lock",
      name: "Lock Screen",
      subtitle: "Lock the active Wayland session",
      icon: "lock",
      keywords: "lock screen session security"
    },
    {
      id: "suspend",
      name: "Suspend",
      subtitle: "Lock session and suspend to RAM",
      icon: "bedtime",
      keywords: "suspend sleep standby"
    },
    {
      id: "reboot",
      name: "Reboot",
      subtitle: "Restart the system",
      icon: "restart_alt",
      keywords: "reboot restart"
    },
    {
      id: "poweroff",
      name: "Power Off",
      subtitle: "Shut down the system",
      icon: "power_settings_new",
      keywords: "poweroff shutdown halt off"
    },
    {
      id: "logout",
      name: "Logout",
      subtitle: "Exit Hyprland session cleanly",
      icon: "logout",
      keywords: "logout exit hyprland session"
    },
    {
      id: "settings",
      name: "Desktop Settings",
      subtitle: "Appearance, bar, wallpaper, weather, and Hyprland options",
      icon: "settings",
      keywords: "settings preferences config theme bar wallpaper"
    }
  ]

  function resolveIcon(iconName) {
    const val = String(iconName || "").trim()
    if (!val) return Quickshell.iconPath("application-x-executable", true)
    if (val.indexOf("file://") === 0 || val.indexOf("image://") === 0) return val
    if (val.charAt(0) === "/") return "file://" + val
    const themed = Quickshell.iconPath(val, true)
    if (themed.length > 0) return themed
    return Quickshell.iconPath("application-x-executable", true)
  }

  function searchApps(query) {
    void _appRevision
    const values = (DesktopEntries.applications && DesktopEntries.applications.values)
      ? DesktopEntries.applications.values
      : []
    const rows = AppSearch.sortedEntries(values, query)
    for (let i = 0; i < rows.length; i++) {
      rows[i].iconSource = resolveIcon(rows[i].icon)
    }
    return rows
  }

  function launchApp(row) {
    if (!row) return false
    const entry = row.entry || row
    ShellState.launcherOpen = false
    if (entry && typeof entry.execute === "function") {
      entry.execute()
      return true
    }
    const id = String((entry && entry.id) || row.id || "").trim()
    if (id) {
      const desktopId = id.slice(-8) === ".desktop" ? id : (id + ".desktop")
      Quickshell.execDetached(["gtk-launch", desktopId])
      return true
    }
    return false
  }

  function searchPowerActions(query) {
    const q = String(query || "").trim().toLowerCase()
    const out = []
    for (let i = 0; i < powerActions.length; i++) {
      const act = powerActions[i]
      if (!q || (act.name + " " + act.subtitle + " " + act.keywords).toLowerCase().indexOf(q) >= 0) {
        out.push(act)
      }
    }
    return out
  }

  function executePowerAction(action) {
    if (!action || !action.id) return false
    ShellState.closeTransientPopups("")
    if (action.id === "lock") {
      return LockService.beginLock()
    }
    if (action.id === "suspend") {
      // Trigger logind sleep directly; lock-before-sleep inhibits until LockService is secure.
      Quickshell.execDetached(["systemctl", "suspend"])
      return true
    }
    if (action.id === "reboot") {
      Quickshell.execDetached(["systemctl", "reboot"])
      return true
    }
    if (action.id === "poweroff") {
      Quickshell.execDetached(["systemctl", "poweroff"])
      return true
    }
    if (action.id === "logout") {
      HyprlandService.exitSession()
      return true
    }
    if (action.id === "settings") {
      ShellState.settingsOpen = true
      return true
    }
    return false
  }

  function _parseClipboardEntry(line, fallbackIdx) {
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

  function _setClipboardThumb(id, url) {
    const next = Object.assign({}, clipboardThumbs)
    if (url) next[id] = url
    else delete next[id]
    clipboardThumbs = next
    clipboardRevision += 1
    if (url) clipboardThumbReady(id, url)
  }

  function _pruneClipboardThumbs(items) {
    const validIds = {}
    const validFiles = []
    for (let i = 0; i < items.length; i++) {
      const it = items[i]
      validIds[it.id] = true
      if (it.isImage && it.thumbFile) {
        validFiles.push(it.thumbFile)
      }
    }
    _clipValidIds = validIds

    // Drop in-memory thumbnail URLs for removed entries
    const nextThumbs = {}
    let changed = false
    const oldKeys = Object.keys(clipboardThumbs)
    for (let i = 0; i < oldKeys.length; i++) {
      const k = oldKeys[i]
      if (validIds[k]) nextThumbs[k] = clipboardThumbs[k]
      else changed = true
    }
    if (changed) {
      clipboardThumbs = nextThumbs
      clipboardRevision += 1
    }

    // Drop failed-id entries that no longer exist
    const nextFailed = {}
    const failKeys = Object.keys(_clipThumbFailedIds)
    for (let i = 0; i < failKeys.length; i++) {
      const fk = failKeys[i]
      if (validIds[fk]) nextFailed[fk] = true
    }
    _clipThumbFailedIds = nextFailed

    // Filter queued decode jobs to still-valid items
    const keptQueue = []
    for (let i = 0; i < _clipDecodeQueue.length; i++) {
      const job = _clipDecodeQueue[i]
      if (validIds[job.id]) keptQueue.push(job)
    }
    _clipDecodeQueue = keptQueue

    const activeTmp = _clipDecodeActive ? (_clipDecodeActive.thumbFile + ".tmp") : ""
    const args = [clipboardThumbDir, activeTmp].concat(validFiles)
    if (clipPruneProc.running) {
      _clipPrunePending = true
      _clipPruneArgs = args
      return
    }
    _clipPrunePending = false
    clipPruneProc.command = [
      "sh",
      "-c",
      "dir=\"$1\"; active_tmp=\"$2\"; shift 2; mkdir -p \"$dir\" || exit 0; for p in \"$dir\"/* \"$dir\"/.[!.]*; do [ -e \"$p\" ] || continue; b=\"$(basename \"$p\")\"; if [ -n \"$active_tmp\" ] && [ \"$b\" = \"$active_tmp\" ]; then continue; fi; keep=0; for want in \"$@\"; do if [ \"$b\" = \"$want\" ]; then keep=1; break; fi; done; if [ \"$keep\" -eq 0 ]; then rm -f -- \"$p\"; elif [ -s \"$p\" ]; then printf 'CACHED:%s\\n' \"$b\"; fi; done",
      "--"
    ].concat(args)
    clipPruneProc.running = true
  }

  function _enqueueMissingThumbnails(cachedFiles) {
    const nextThumbs = Object.assign({}, clipboardThumbs)
    let addedCached = false
    const newlyCached = []

    const queuedIds = {}
    if (_clipDecodeActive) queuedIds[_clipDecodeActive.id] = true
    for (let i = 0; i < _clipDecodeQueue.length; i++) {
      queuedIds[_clipDecodeQueue[i].id] = true
    }

    const nextQueue = _clipDecodeQueue.slice()
    for (let i = 0; i < clipboardItems.length; i++) {
      const it = clipboardItems[i]
      if (!it.isImage || !it.thumbFile) continue
      const fullPath = clipboardThumbDir + "/" + it.thumbFile
      const fileUrl = "file://" + fullPath
      if (cachedFiles[it.thumbFile]) {
        if (nextThumbs[it.id] !== fileUrl) {
          nextThumbs[it.id] = fileUrl
          addedCached = true
          newlyCached.push({ id: it.id, url: fileUrl })
        }
        continue
      }
      if (nextThumbs[it.id] || queuedIds[it.id] || _clipThumbFailedIds[it.id]) continue
      nextQueue.push({
        id: it.id,
        rawLine: it.rawLine,
        thumbFile: it.thumbFile,
        outPath: fullPath
      })
      queuedIds[it.id] = true
    }

    if (addedCached) {
      clipboardThumbs = nextThumbs
      clipboardRevision += 1
      for (let i = 0; i < newlyCached.length; i++) {
        clipboardThumbReady(newlyCached[i].id, newlyCached[i].url)
      }
    }

    _clipDecodeQueue = nextQueue
    _pumpDecodeQueue()
  }

  function _pumpDecodeQueue() {
    if (clipDecodeProc.running) return
    while (_clipDecodeQueue.length > 0) {
      const job = _clipDecodeQueue[0]
      _clipDecodeQueue = _clipDecodeQueue.slice(1)
      if (!_clipValidIds[job.id] || clipboardThumbs[job.id]) continue
      _clipDecodeActive = job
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
    _clipDecodeActive = null
  }

  function _enqueueDeleteCommand(cmd) {
    if (clipDeleteProc.running) {
      const next = _clipDeleteQueue.slice()
      next.push(cmd)
      _clipDeleteQueue = next
      return
    }
    clipDeleteProc.command = cmd
    clipDeleteProc.running = true
  }

  function refreshClipboard() {
    if (clipListProc.running) return
    clipboardLoading = true
    clipboardError = ""
    _clipListStderr = ""
    _clipPendingList = []
    clipListProc.running = true
  }

  function clipboardThumbUrl(id) {
    const key = String(id || "")
    return (key && clipboardThumbs && clipboardThumbs[key]) ? String(clipboardThumbs[key]) : ""
  }

  function searchClipboard(query) {
    const q = String(query || "").trim().toLowerCase()
    if (!q) return clipboardItems
    const out = []
    for (let i = 0; i < clipboardItems.length; i++) {
      const item = clipboardItems[i]
      if (item.preview.toLowerCase().indexOf(q) >= 0 || item.id.toLowerCase().indexOf(q) >= 0 || item.subtitle.toLowerCase().indexOf(q) >= 0) {
        out.push(item)
      }
    }
    return out
  }

  function selectClipboardItem(item) {
    if (!item || !item.rawLine) return false
    ShellState.launcherOpen = false
    Quickshell.execDetached(["sh", "-c", "printf '%s\\n' \"$1\" | cliphist decode | wl-copy", "--", String(item.rawLine)])
    return true
  }

  function deleteClipboardItem(item) {
    if (!item || !item.rawLine) return false
    const id = String(item.id || "")
    const valid = Object.assign({}, _clipValidIds)
    delete valid[id]
    _clipValidIds = valid

    const nextQueue = []
    for (let i = 0; i < _clipDecodeQueue.length; i++) {
      if (_clipDecodeQueue[i].id !== id) nextQueue.push(_clipDecodeQueue[i])
    }
    _clipDecodeQueue = nextQueue

    const nextFailed = Object.assign({}, _clipThumbFailedIds)
    delete nextFailed[id]
    _clipThumbFailedIds = nextFailed

    if (clipboardThumbs[id]) _setClipboardThumb(id, "")

    const thumbPath = item.thumbFile ? (clipboardThumbDir + "/" + item.thumbFile) : ""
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

  function deleteClipboardById(id) {
    const target = String(id || "").trim()
    if (!target) return false
    for (let i = 0; i < clipboardItems.length; i++) {
      if (String(clipboardItems[i].id) === target) {
        return deleteClipboardItem(clipboardItems[i])
      }
    }
    return false
  }

  function wipeClipboard() {
    _clipValidIds = ({})
    _clipDecodeQueue = []
    _clipThumbFailedIds = ({})
    clipboardThumbs = ({})
    clipboardRevision += 1
    _enqueueDeleteCommand([
      "sh",
      "-c",
      "dir=\"$1\"; if [ -n \"$dir\" ] && [ -d \"$dir\" ]; then find \"$dir\" -mindepth 1 -maxdepth 1 -type f -delete; fi; command -v cliphist >/dev/null 2>&1 || exit 127; cliphist wipe",
      "--",
      clipboardThumbDir
    ])
  }

  function searchEmojis(query) {
    return EmojiData.filterEmojis(query, 200)
  }

  function selectEmoji(item) {
    const glyph = item && item.e ? String(item.e) : ""
    if (!glyph) return false
    lastCopiedEmoji = glyph
    ShellState.launcherOpen = false
    Quickshell.execDetached(["wl-copy", "--", glyph])
    return true
  }

  readonly property Connections _appsConn: Connections {
    target: DesktopEntries.applications
    function onValuesChanged() {
      root._appRevision += 1
    }
  }

  readonly property Process _clipListProc: Process {
    id: clipListProc
    command: ["sh", "-c", "command -v cliphist >/dev/null 2>&1 || exit 127; cliphist list"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const lines = String(text || "").split(/\r?\n/)
        const items = []
        for (let i = 0; i < lines.length; i++) {
          const line = lines[i]
          if (!line) continue
          items.push(root._parseClipboardEntry(line, i))
          if (items.length >= 150) break
        }
        root._clipPendingList = items
      }
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root._clipListStderr = String(text || "").trim()
      }
    }
    onExited: function(exitCode) {
      root.clipboardLoading = false
      if (exitCode !== 0) {
        if (root._clipPendingList.length === 0) {
          root.clipboardItems = []
          root.clipboardThumbs = ({})
          root._clipValidIds = ({})
          root._clipDecodeQueue = []
          root.clipboardRevision += 1
        }
        root.clipboardError = root._clipListStderr || "Clipboard history unavailable"
        return
      }
      root.clipboardError = ""
      root.clipboardItems = root._clipPendingList
      root._pruneClipboardThumbs(root.clipboardItems)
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
      }
    }
    onExited: {
      if (root._clipPrunePending) {
        const nextArgs = root._clipPruneArgs
        root._clipPrunePending = false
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
  }

  readonly property Process _clipDecodeProc: Process {
    id: clipDecodeProc
    onExited: function(exitCode) {
      const job = root._clipDecodeActive
      root._clipDecodeActive = null
      if (job) {
        if (exitCode === 0 && root._clipValidIds[job.id]) {
          root._setClipboardThumb(job.id, "file://" + job.outPath)
        } else if (exitCode === 0 && !root._clipValidIds[job.id]) {
          Quickshell.execDetached(["rm", "-f", "--", String(job.outPath)])
        } else if (root._clipValidIds[job.id]) {
          const nextFailed = Object.assign({}, root._clipThumbFailedIds)
          nextFailed[job.id] = true
          root._clipThumbFailedIds = nextFailed
        }
      }
      root._pumpDecodeQueue()
    }
  }

  readonly property Process _clipDeleteProc: Process {
    id: clipDeleteProc
    onExited: {
      if (root._clipDeleteQueue.length > 0) {
        const nextCmd = root._clipDeleteQueue[0]
        root._clipDeleteQueue = root._clipDeleteQueue.slice(1)
        clipDeleteProc.command = nextCmd
        clipDeleteProc.running = true
        return
      }
      root.refreshClipboard()
    }
  }

  readonly property IpcHandler _clipboardIpc: IpcHandler {
    target: "clipboard"

    function status(): string {
      let imageCount = 0
      const limit = Math.min(root.clipboardItems.length, 50)
      const summary = []
      for (let i = 0; i < root.clipboardItems.length; i++) {
        const it = root.clipboardItems[i]
        if (it.isImage) imageCount += 1
        if (i < limit) {
          summary.push({
            id: String(it.id || ""),
            isImage: Boolean(it.isImage),
            isBinary: Boolean(it.isBinary),
            thumbPath: String(root.clipboardThumbs[it.id] || ""),
            preview: String(it.preview || "").slice(0, 120)
          })
        }
      }
      return JSON.stringify({
        count: root.clipboardItems.length,
        imageCount: imageCount,
        loading: root.clipboardLoading,
        error: root.clipboardError,
        thumbDir: root.clipboardThumbDir,
        items: summary
      })
    }

    function refresh(): string {
      root.refreshClipboard()
      return "ok"
    }

    function remove(id: string): string {
      return root.deleteClipboardById(id) ? "ok" : "missing"
    }

    function wipe(): string {
      root.wipeClipboard()
      return "ok"
    }
  }
}
