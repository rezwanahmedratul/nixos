.pragma library

var DEFAULT_SLOTS = 10

function parseWorkspaceState(text) {
  const map = {}
  const lines = String(text || "").split(/\r?\n/)
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i]
    if (!line) continue
    const match = line.match(/^(\d+)\t([^\t]*)\t(.+)$/)
    if (!match) continue
    const block = parseInt(match[1], 10)
    const connector = String(match[2] || "").trim()
    if (connector && !isNaN(block) && block >= 0) {
      map[connector] = block
    }
  }
  return map
}

function blockOfId(id, slots) {
  const s = (slots && slots > 0) ? slots : DEFAULT_SLOTS
  const n = Number(id)
  if (!isFinite(n) || n < 1) return 0
  return Math.floor((n - 1) / s)
}

function blockForScreen(screenName, activeWsId, stateMap, slots) {
  const name = String(screenName || "")
  if (name && stateMap && stateMap[name] !== undefined && stateMap[name] !== null) {
    const mapped = Number(stateMap[name])
    if (isFinite(mapped) && mapped >= 0) return Math.floor(mapped)
  }
  if (Number(activeWsId) > 0) {
    return blockOfId(activeWsId, slots)
  }
  return 0
}

function workspaceIdsForBlock(block, workspaces, slots, baseCount) {
  const s = (slots && slots > 0) ? slots : DEFAULT_SLOTS
  const b = (isFinite(Number(block)) && Number(block) >= 0) ? Math.floor(Number(block)) : 0
  const base = (baseCount && baseCount > 0) ? Math.min(s, Math.floor(baseCount)) : 5
  const start = b * s + 1
  const end = b * s + s
  const ids = []
  for (let i = 0; i < base; i++) {
    ids.push(start + i)
  }
  const list = Array.isArray(workspaces) ? workspaces : []
  for (let i = 0; i < list.length; i++) {
    const ws = list[i]
    if (!ws) continue
    const id = Number(ws.id)
    if (isFinite(id) && id >= start && id <= end && ids.indexOf(id) === -1) {
      ids.push(id)
    }
  }
  ids.sort(function(a, b2) { return a - b2 })
  return ids
}

function slotLabelForWorkspace(wsId, slots) {
  const s = (slots && slots > 0) ? slots : DEFAULT_SLOTS
  const n = Number(wsId)
  if (!isFinite(n) || n < 1) return String(wsId)
  const slot = ((Math.floor(n) - 1) % s) + 1
  return slot === s ? "0" : String(slot)
}
