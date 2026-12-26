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

const u = loadQmlJs("../../pkgs/nixos-shell/src/services/internal/UpdatesLib.js")

const BASE_LOCK = {
  root: "root",
  nodes: {
    root: {
      inputs: {
        nixpkgs: "nixpkgs",
        "home-manager": "home-manager",
        "flake-utils": "flake-utils",
        "my-follows": ["nixpkgs"]
      }
    },
    nixpkgs: {
      locked: {
        lastModified: 1766188800,
        narHash: "sha256-aaa",
        rev: "1111111aaaaaaaa"
      }
    },
    "home-manager": {
      inputs: { nixpkgs: ["nixpkgs"] },
      locked: {
        lastModified: 1766102400,
        narHash: "sha256-bbb",
        rev: "2222222bbbbbbbb"
      }
    },
    "flake-utils": {
      locked: {
        lastModified: 1766016000,
        narHash: "sha256-ccc",
        rev: "3333333cccccccc"
      }
    }
  }
}

const NOW_MS = Date.parse("2026-12-26T14:00:00.000Z")

// Up-to-date locks return zero outdated entries
const same = u.diffLocks(BASE_LOCK, JSON.parse(JSON.stringify(BASE_LOCK)), NOW_MS)
assert.equal(same.ok, true)
assert.equal(same.hasUpdates, false)
assert.equal(same.count, 0)
assert.deepEqual([...same.outdated], [])
assert.deepEqual([...same.outdatedNames], [])
assert.equal(same.checkedAt, NOW_MS)
assert.equal(same.checkedAtIso, "2026-12-26T14:00:00.000Z")

// Updated rev, renamed lock key, added input, and removed input
const UPDATED_LOCK = {
  root: "root",
  nodes: {
    root: {
      inputs: {
        nixpkgs: "nixpkgs_2",
        "home-manager": "home-manager",
        "new-input": "new-input",
        "my-follows": ["nixpkgs"]
      }
    },
    nixpkgs_2: {
      locked: {
        lastModified: 1766707200,
        narHash: "sha256-aaa2",
        rev: "9999999zzzzzzzz"
      }
    },
    "home-manager": {
      inputs: { nixpkgs: ["nixpkgs"] },
      locked: {
        lastModified: 1766102400,
        narHash: "sha256-bbb",
        rev: "2222222bbbbbbbb"
      }
    },
    "new-input": {
      locked: {
        lastModified: 1766620800,
        narHash: "sha256-ddd",
        rev: "4444444dddddddd"
      }
    }
  }
}

const diff = u.diffLocks(BASE_LOCK, UPDATED_LOCK, NOW_MS)
assert.equal(diff.ok, true)
assert.equal(diff.hasUpdates, true)
assert.equal(diff.count, 3)
assert.deepEqual([...diff.outdatedNames], ["flake-utils", "new-input", "nixpkgs"])

const byName = Object.fromEntries(diff.outdated.map((item) => [item.name, item]))
assert.equal(byName["nixpkgs"].change, "updated")
assert.equal(byName["nixpkgs"].oldRev, "1111111")
assert.equal(byName["nixpkgs"].newRev, "9999999")
assert.equal(byName["nixpkgs"].oldDate, "2025-12-20")
assert.equal(byName["nixpkgs"].newDate, "2025-12-26")
assert.equal(byName["new-input"].change, "added")
assert.equal(byName["new-input"].newRev, "4444444")
assert.equal(byName["flake-utils"].change, "removed")
assert.equal(byName["flake-utils"].oldRev, "3333333")

// Hash-only change (e.g. non-git tarball input with no rev)
const hashOld = { root: "root", nodes: { root: { inputs: { src: "src" } }, src: { locked: { narHash: "sha256-1" } } } }
const hashNew = { root: "root", nodes: { root: { inputs: { src: "src" } }, src: { locked: { narHash: "sha256-2" } } } }
const hashDiff = u.diffLocks(hashOld, hashNew, NOW_MS)
assert.equal(hashDiff.ok, true)
assert.equal(hashDiff.count, 1)
assert.equal(hashDiff.outdated[0].name, "src")

// Split stdout parsing
const splitOut = JSON.stringify(BASE_LOCK) + "\n" + u.LOCK_SPLIT_MARKER + "\n" + JSON.stringify(UPDATED_LOCK)
const splitRes = u.parseSplitOutput(splitOut, NOW_MS)
assert.equal(splitRes.ok, true)
assert.equal(splitRes.count, 3)

// Error handling for bad JSON / missing marker / missing nodes
assert.equal(u.parseSplitOutput("garbage", NOW_MS).ok, false)
assert.equal(u.diffLockText("{bad", "{}", NOW_MS).ok, false)
assert.equal(u.diffLockText("", "{}", NOW_MS).ok, false)
assert.equal(u.diffLocks({}, {}, NOW_MS).ok, false)

// Relative time formatting
assert.equal(u.formatRelativeTime(0, NOW_MS), "Never")
assert.equal(u.formatRelativeTime(NOW_MS - 30 * 1000, NOW_MS), "Just now")
assert.equal(u.formatRelativeTime(NOW_MS - 5 * 60 * 1000, NOW_MS), "5m ago")
assert.equal(u.formatRelativeTime(NOW_MS - 3 * 3600 * 1000, NOW_MS), "3h ago")
assert.equal(u.formatRelativeTime(NOW_MS - 2 * 86400 * 1000, NOW_MS), "2d ago")

// shortError formatting
assert.equal(u.shortError("MISSING_LOCK", 2), "flake.lock not found")
assert.equal(u.shortError("fatal: could not resolve host: github.com", 1), "Offline or host unreachable")
assert.equal(u.shortError("warning: foo\nerror: flake path missing", 1), "flake path missing")
assert.equal(u.shortError("", 1), "Update check failed")

// Terminal launch flags
assert.deepEqual([...u.terminalCommand("alacritty", "echo hi")], ["alacritty", "-e", "sh", "-c", "echo hi"])
assert.deepEqual([...u.terminalCommand("kitty", "echo hi")], ["kitty", "sh", "-c", "echo hi"])
assert.deepEqual([...u.terminalCommand("ghostty", "echo hi")], ["ghostty", "-e", "sh", "-c", "echo hi"])
assert.deepEqual([...u.terminalCommand("wezterm", "echo hi")], ["wezterm", "start", "--", "sh", "-c", "echo hi"])
assert.deepEqual([...u.terminalCommand("/usr/bin/kitty", "echo hi")], ["/usr/bin/kitty", "sh", "-c", "echo hi"])
assert.deepEqual([...u.terminalCommand("", "echo hi")], ["alacritty", "-e", "sh", "-c", "echo hi"])

// nixcli action scripts hold open with Press Enter to close and escape quotes
for (const actionId of ["update", "rebuild", "rebuild-boot", "cleanup"]) {
  const script = u.nixcliActionScript(actionId, "/home/ratul/my's nixos")
  assert.match(script, new RegExp("nixcli " + actionId))
  assert.match(script, /Press Enter to close/)
  assert.match(script, /read -r _/)
  assert.match(script, /NIXOS_DIR=/)
  assert.match(script, /NH_FLAKE=/)
  assert.ok(script.includes("'\\''"), "single quotes in repo dir must be shell-escaped")
}
assert.equal(u.nixcliActionScript("unknown", "/home/ratul/nixos"), "")

console.log("UpdatesLib tests passed")
