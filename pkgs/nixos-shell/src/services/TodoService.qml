pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property string homeDir: Quickshell.env("HOME") || "/tmp"
  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (homeDir + "/.local/state")
  readonly property string stateRoot: stateHome + "/nixos-desktop"
  readonly property string todoPath: stateRoot + "/todo.json"

  property var items: []
  property int nextId: 1
  property string lastError: ""

  readonly property int count: items.length
  readonly property int doneCount: {
    let c = 0
    for (let i = 0; i < items.length; i++) {
      if (items[i] && items[i].done) c += 1
    }
    return c
  }
  readonly property int pendingCount: Math.max(0, count - doneCount)

  property bool _writeDirty: false

  function _normalizeItems(rawItems, rawNextId) {
    const out = []
    let maxId = 0
    const seenIds = {}
    let fallbackId = 1

    for (let i = 0; i < rawItems.length; i++) {
      const entry = rawItems[i]
      if (!entry || typeof entry !== "object") continue
      const textVal = String(entry.text === undefined || entry.text === null ? "" : entry.text).trim()
      if (!textVal) continue

      let itemId = Number(entry.id)
      if (!isFinite(itemId) || Math.floor(itemId) !== itemId || itemId <= 0 || seenIds[itemId]) {
        while (seenIds[fallbackId]) fallbackId += 1
        itemId = fallbackId
      }
      seenIds[itemId] = true
      if (itemId > maxId) maxId = itemId

      const createdAt = typeof entry.createdAt === "string" ? entry.createdAt : ""
      out.push({
        id: itemId,
        text: textVal,
        done: !!entry.done,
        createdAt: createdAt
      })
    }

    const parsedNext = Number(rawNextId)
    const computedNext = (isFinite(parsedNext) && Math.floor(parsedNext) === parsedNext && parsedNext > maxId)
      ? parsedNext
      : (maxId + 1)

    return {
      items: out,
      nextId: Math.max(1, computedNext)
    }
  }

  function _parseTodoJson(rawText) {
    if (writeProc.running || _writeDirty) return
    const text = String(rawText || "").trim()
    if (!text) {
      items = []
      nextId = 1
      lastError = ""
      return
    }
    try {
      const parsed = JSON.parse(text)
      if (Array.isArray(parsed)) {
        const normalized = _normalizeItems(parsed, 1)
        items = normalized.items
        nextId = normalized.nextId
        lastError = ""
      } else if (parsed && typeof parsed === "object" && Array.isArray(parsed.items)) {
        const normalized = _normalizeItems(parsed.items, parsed.nextId)
        items = normalized.items
        nextId = normalized.nextId
        lastError = ""
      } else {
        items = []
        nextId = 1
        lastError = "todo.json invalid schema"
      }
    } catch (e) {
      items = []
      nextId = 1
      lastError = "todo.json parse error: " + e
    }
  }

  function _schedulePersist() {
    if (writeProc.running) {
      _writeDirty = true
      return
    }
    _writeDirty = false
    const payload = JSON.stringify({
      version: 1,
      nextId: nextId,
      items: items
    }, null, 2) + "\n"
    const script = [
      "set -eu",
      "dir=\"$1\"",
      "target=\"$2\"",
      "payload=\"$3\"",
      "mkdir -p \"$dir\"",
      "tmp=\"$(mktemp \"$dir/.todo.json.XXXXXX\")\"",
      "trap 'rm -f \"$tmp\"' EXIT",
      "printf '%s' \"$payload\" > \"$tmp\"",
      "chmod 0644 \"$tmp\"",
      "mv -f \"$tmp\" \"$target\""
    ].join("\n")
    writeProc.command = ["sh", "-c", script, "_", stateRoot, todoPath, payload]
    writeProc.running = true
  }

  function addTask(rawText) {
    const trimmed = String(rawText || "").trim()
    if (!trimmed) return -1
    const newId = Math.max(1, nextId)
    nextId = newId + 1
    const task = {
      id: newId,
      text: trimmed,
      done: false,
      createdAt: new Date().toISOString()
    }
    items = items.concat([task])
    lastError = ""
    _schedulePersist()
    return newId
  }

  function toggleTask(taskId) {
    const target = Number(taskId)
    let found = false
    const next = []
    for (let i = 0; i < items.length; i++) {
      const entry = items[i]
      if (entry && entry.id === target) {
        found = true
        next.push({
          id: entry.id,
          text: entry.text,
          done: !entry.done,
          createdAt: entry.createdAt
        })
      } else {
        next.push(entry)
      }
    }
    if (!found) return false
    items = next
    lastError = ""
    _schedulePersist()
    return true
  }

  function removeTask(taskId) {
    const target = Number(taskId)
    const next = []
    let found = false
    for (let i = 0; i < items.length; i++) {
      const entry = items[i]
      if (entry && entry.id === target) {
        found = true
      } else {
        next.push(entry)
      }
    }
    if (!found) return false
    items = next
    lastError = ""
    _schedulePersist()
    return true
  }

  function clearCompleted() {
    const next = []
    let removed = 0
    for (let i = 0; i < items.length; i++) {
      const entry = items[i]
      if (entry && entry.done) {
        removed += 1
      } else {
        next.push(entry)
      }
    }
    if (removed === 0) return 0
    items = next
    lastError = ""
    _schedulePersist()
    return removed
  }

  function reload() {
    todoFile.reload()
    return statusJson()
  }

  function statusJson() {
    return JSON.stringify({
      path: todoPath,
      count: count,
      pendingCount: pendingCount,
      doneCount: doneCount,
      lastError: lastError,
      items: items
    })
  }

  readonly property Process _writeProc: Process {
    id: writeProc
    stderr: StdioCollector {
      onStreamFinished: {
        const err = String(text || "").trim()
        if (err) root.lastError = err
      }
    }
    onExited: function(exitCode) {
      if (exitCode !== 0 && !root.lastError) {
        root.lastError = "todo.json write exited with code " + exitCode
      } else if (exitCode === 0) {
        root.lastError = ""
      }

      if (root._writeDirty) {
        root._writeDirty = false
        root._schedulePersist()
      } else {
        todoFile.reload()
      }
    }
  }

  readonly property FileView _todoFile: FileView {
    id: todoFile
    path: root.todoPath
    preload: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root._parseTodoJson(text())
    onLoadFailed: {
      if (writeProc.running || root._writeDirty) return
      root.items = []
      root.nextId = 1
      root.lastError = "todo.json not found"
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "todo"

    function status(): string { return root.statusJson() }
    function add(text: string): int { return root.addTask(text) }
    function toggle(id: int): bool { return root.toggleTask(id) }
    function remove(id: int): bool { return root.removeTask(id) }
    function clearDone(): int { return root.clearCompleted() }
    function reload(): string { return root.reload() }
  }
}
