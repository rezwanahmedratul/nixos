const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

function loadQmlJs(relPath) {
  const abs = path.resolve(__dirname, relPath)
  const src = fs.readFileSync(abs, "utf8").replace(/^\s*\.pragma\s+library\s*\n/, "")
  const ctx = {}
  vm.createContext(ctx)
  vm.runInContext(src, ctx, { filename: abs })
  return ctx
}

const mw = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/MonitorWorkspaces.js")

// parseWorkspaceState
const parsed = mw.parseWorkspaceState([
  "0\teDP-1\tChimei Innolux Corporation 0x1433",
  "1\t\tDell Inc. DELL U2723QE ABC123",
  "2\tHDMI-A-1\tEpson Projector 001",
  "",
  "malformed-line",
].join("\n"))
assert.deepEqual(JSON.parse(JSON.stringify(parsed)), {
  "eDP-1": 0,
  "HDMI-A-1": 2,
})

// blockForScreen prefers state map over activeWsId fallback
assert.equal(mw.blockForScreen("eDP-1", 12, parsed), 0)
assert.equal(mw.blockForScreen("HDMI-A-1", 1, parsed), 2)
assert.equal(mw.blockForScreen("DP-3", 14, parsed), 1)
assert.equal(mw.blockForScreen("DP-3", -1, parsed), 0)
assert.equal(mw.blockForScreen("", 21, {}), 2)

// workspaceIdsForBlock returns base 1..5 in block plus occupied/existing 6..10
assert.deepEqual(
  JSON.parse(JSON.stringify(mw.workspaceIdsForBlock(0, [{ id: 7 }, { id: 12 }, { id: -99 }]))),
  [1, 2, 3, 4, 5, 7],
)
assert.deepEqual(
  JSON.parse(JSON.stringify(mw.workspaceIdsForBlock(1, [{ id: 11 }, { id: 16 }, { id: 20 }, { id: 3 }]))),
  [11, 12, 13, 14, 15, 16, 20],
)

// slotLabelForWorkspace maps each block's 10 slots to 1..9, 0
assert.equal(mw.slotLabelForWorkspace(1), "1")
assert.equal(mw.slotLabelForWorkspace(10), "0")
assert.equal(mw.slotLabelForWorkspace(11), "1")
assert.equal(mw.slotLabelForWorkspace(19), "9")
assert.equal(mw.slotLabelForWorkspace(20), "0")
assert.equal(mw.slotLabelForWorkspace(23), "3")

console.log("MonitorWorkspaces tests passed")