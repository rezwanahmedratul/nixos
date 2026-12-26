.pragma library

var LOCK_SPLIT_MARKER = "<<<NIXOS_FLAKE_LOCK_SPLIT>>>"

var ACTIONS = [
  { id: "update", label: "Update", subtitle: "Update flake and rebuild", icon: "system_update_alt", command: "nixcli update" },
  { id: "rebuild", label: "Rebuild", subtitle: "Rebuild and switch system", icon: "build", command: "nixcli rebuild" },
  { id: "rebuild-boot", label: "Rebuild Boot", subtitle: "Set next boot default", icon: "restart_alt", command: "nixcli rebuild-boot" },
  { id: "cleanup", label: "Cleanup", subtitle: "Remove old generations", icon: "cleaning_services", command: "nixcli cleanup" }
]

function actionMeta(actionId) {
  const id = String(actionId || "").trim()
  for (let i = 0; i < ACTIONS.length; i++) {
    if (ACTIONS[i].id === id) return ACTIONS[i]
  }
  return null
}

function shellQuote(value) {
  return "'" + String(value || "").replace(/'/g, "'\\''") + "'"
}

function shortRev(rev) {
  const s = String(rev || "").trim()
  if (s === "") return ""
  return s.length > 7 ? s.slice(0, 7) : s
}

function formatIsoDate(epochSeconds) {
  const n = Number(epochSeconds)
  if (!isFinite(n) || n <= 0) return ""
  const d = new Date(n * 1000)
  if (isNaN(d.getTime())) return ""
  return d.toISOString().slice(0, 10)
}

function _isObject(val) {
  return !!val && typeof val === "object" && !Array.isArray(val)
}

function _extractRootInputs(lock) {
  if (!_isObject(lock) || !_isObject(lock.nodes)) return null
  const rootName = (typeof lock.root === "string" && lock.root !== "") ? lock.root : "root"
  const rootNode = lock.nodes[rootName]
  if (!_isObject(rootNode)) return null
  const inputs = _isObject(rootNode.inputs) ? rootNode.inputs : {}
  const out = {}
  const keys = Object.keys(inputs)
  for (let i = 0; i < keys.length; i++) {
    const name = keys[i]
    const target = inputs[name]
    // Skip `follows` references (arrays) since they do not have an independent locked node.
    if (typeof target !== "string" || target === "") continue
    const node = lock.nodes[target]
    if (!_isObject(node)) continue
    out[name] = _isObject(node.locked) ? node.locked : {}
  }
  return out
}

function _lockedChanged(oldLocked, newLocked) {
  const a = oldLocked || {}
  const b = newLocked || {}
  const oldRev = String(a.rev || "")
  const newRev = String(b.rev || "")
  if (oldRev !== "" || newRev !== "") {
    if (oldRev !== newRev) return true
  }
  const oldHash = String(a.narHash || "")
  const newHash = String(b.narHash || "")
  if (oldHash !== "" || newHash !== "") {
    if (oldHash !== newHash) return true
  }
  const oldMod = Number(a.lastModified || 0)
  const newMod = Number(b.lastModified || 0)
  if (oldMod !== newMod) return true
  return false
}

function _errorResult(message, nowMs) {
  return {
    ok: false,
    error: String(message || "Update check failed"),
    outdated: [],
    outdatedNames: [],
    count: 0,
    hasUpdates: false,
    checkedAt: 0,
    checkedAtIso: "",
    attemptedAt: isFinite(Number(nowMs)) && Number(nowMs) > 0 ? Math.floor(Number(nowMs)) : 0
  }
}

function diffLocks(oldLock, newLock, nowMs) {
  const oldInputs = _extractRootInputs(oldLock)
  const newInputs = _extractRootInputs(newLock)
  if (!oldInputs || !newInputs) {
    return _errorResult("Invalid flake.lock format", nowMs)
  }

  const nameSet = {}
  const oldNames = Object.keys(oldInputs)
  const newNames = Object.keys(newInputs)
  for (let i = 0; i < oldNames.length; i++) nameSet[oldNames[i]] = true
  for (let i = 0; i < newNames.length; i++) nameSet[newNames[i]] = true

  const allNames = Object.keys(nameSet).sort()
  const outdated = []

  for (let i = 0; i < allNames.length; i++) {
    const name = allNames[i]
    const hasOld = Object.prototype.hasOwnProperty.call(oldInputs, name)
    const hasNew = Object.prototype.hasOwnProperty.call(newInputs, name)
    const oldLocked = hasOld ? oldInputs[name] : null
    const newLocked = hasNew ? newInputs[name] : null

    if (hasOld && hasNew) {
      if (!_lockedChanged(oldLocked, newLocked)) continue
      outdated.push({
        name: name,
        oldRev: shortRev(oldLocked.rev),
        newRev: shortRev(newLocked.rev),
        oldDate: formatIsoDate(oldLocked.lastModified),
        newDate: formatIsoDate(newLocked.lastModified),
        change: "updated"
      })
    } else if (!hasOld && hasNew) {
      outdated.push({
        name: name,
        oldRev: "",
        newRev: shortRev(newLocked.rev),
        oldDate: "",
        newDate: formatIsoDate(newLocked.lastModified),
        change: "added"
      })
    } else if (hasOld && !hasNew) {
      outdated.push({
        name: name,
        oldRev: shortRev(oldLocked.rev),
        newRev: "",
        oldDate: formatIsoDate(oldLocked.lastModified),
        newDate: "",
        change: "removed"
      })
    }
  }

  const ts = isFinite(Number(nowMs)) && Number(nowMs) > 0 ? Math.floor(Number(nowMs)) : 0
  const outdatedNames = []
  for (let i = 0; i < outdated.length; i++) outdatedNames.push(outdated[i].name)

  return {
    ok: true,
    error: "",
    outdated: outdated,
    outdatedNames: outdatedNames,
    count: outdated.length,
    hasUpdates: outdated.length > 0,
    checkedAt: ts,
    checkedAtIso: ts > 0 ? new Date(ts).toISOString() : "",
    attemptedAt: ts
  }
}

function diffLockText(oldText, newText, nowMs) {
  const oldStr = String(oldText || "").trim()
  const newStr = String(newText || "").trim()
  if (oldStr === "" || newStr === "") {
    return _errorResult("Empty flake.lock output", nowMs)
  }
  let oldObj
  let newObj
  try {
    oldObj = JSON.parse(oldStr)
    newObj = JSON.parse(newStr)
  } catch (e) {
    return _errorResult("Failed to parse flake.lock JSON", nowMs)
  }
  return diffLocks(oldObj, newObj, nowMs)
}

function parseSplitOutput(stdout, nowMs) {
  const raw = String(stdout || "")
  const idx = raw.indexOf(LOCK_SPLIT_MARKER)
  if (idx < 0) {
    return _errorResult("Unexpected update check output", nowMs)
  }
  const oldPart = raw.slice(0, idx)
  const newPart = raw.slice(idx + LOCK_SPLIT_MARKER.length)
  return diffLockText(oldPart, newPart, nowMs)
}

function shortError(stderr, exitCode) {
  const raw = String(stderr || "").trim()
  if (raw === "") {
    return exitCode === 2 ? "flake.lock not found" : "Update check failed"
  }
  if (/MISSING_LOCK/.test(raw)) return "flake.lock not found"
  if (/could not resolve|failed to connect|network is unreachable|temporary failure|timed out|unable to download/i.test(raw)) {
    return "Offline or host unreachable"
  }
  const lines = raw.split(/\r?\n/)
  for (let i = lines.length - 1; i >= 0; i--) {
    const line = lines[i].trim()
    if (line === "") continue
    const cleaned = line.replace(/^error:\s*/i, "")
    if (cleaned !== "") return cleaned.length > 96 ? (cleaned.slice(0, 93) + "...") : cleaned
  }
  return "Update check failed"
}

function formatRelativeTime(checkedAtMs, nowMs) {
  const ts = Number(checkedAtMs)
  if (!isFinite(ts) || ts <= 0) return "Never"
  const now = isFinite(Number(nowMs)) && Number(nowMs) > 0 ? Number(nowMs) : ts
  const diffSec = Math.max(0, Math.floor((now - ts) / 1000))
  if (diffSec < 60) return "Just now"
  const diffMin = Math.floor(diffSec / 60)
  if (diffMin < 60) return diffMin + "m ago"
  const diffHr = Math.floor(diffMin / 60)
  if (diffHr < 24) return diffHr + "h ago"
  const diffDay = Math.floor(diffHr / 24)
  return diffDay + "d ago"
}

function terminalCommand(terminal, script) {
  const term = String(terminal || "").trim() || "alacritty"
  const cmdScript = String(script || "")
  const base = term.split("/").pop().toLowerCase()
  if (base === "kitty") {
    return [term, "sh", "-c", cmdScript]
  }
  if (base === "wezterm") {
    return [term, "start", "--", "sh", "-c", cmdScript]
  }
  // alacritty, ghostty, foot, xterm, etc.
  return [term, "-e", "sh", "-c", cmdScript]
}

function nixcliActionScript(actionId, repoDir) {
  const meta = actionMeta(actionId)
  if (!meta) return ""
  const dir = String(repoDir || "").trim()
  const envPrefix = dir !== ""
    ? ("NIXOS_DIR=" + shellQuote(dir) + " NH_FLAKE=" + shellQuote(dir) + " ")
    : ""
  return "printf '=== %s ===\\n\\n' " + shellQuote(meta.command)
    + "; " + envPrefix + meta.command
    + "; rc=$?"
    + "; if [ \"$rc\" -eq 0 ]; then"
    + " printf '\\nDone. Press Enter to close...';"
    + " else"
    + " printf '\\nFailed (exit %s). Press Enter to close...' \"$rc\";"
    + " fi"
    + "; read -r _"
}
