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

const appSearch = loadQmlJs("../../pkgs/nixos-shell/src/services/AppSearch.js")

const APPS = [
  { id: "firefox.desktop", name: "Firefox", genericName: "Web Browser", comment: "Browse the web", keywords: ["internet", "browser"], icon: "firefox", noDisplay: false },
  { id: "org.gnome.Files.desktop", name: "Files", genericName: "File Manager", comment: "Access files", keywords: ["nautilus", "folder"], icon: "system-file-manager", noDisplay: false },
  { id: "kitty.desktop", name: "Kitty", genericName: "Terminal Emulator", comment: "GPU terminal", keywords: ["shell", "cli"], icon: "kitty", noDisplay: false },
  { id: "code.desktop", name: "Visual Studio Code", genericName: "Code Editor", comment: "Edit source code", keywords: ["vscode", "ide"], icon: "vscode", noDisplay: false },
  { id: "hidden.desktop", name: "Hidden App", genericName: "Secret", comment: "", keywords: [], icon: "", noDisplay: true },
  { id: "gimp.desktop", name: "", genericName: "Image Editor", comment: "", keywords: [], icon: "gimp", noDisplay: false }
]

// Basic filtering excludes noDisplay entries
const allRows = appSearch.sortedEntries(APPS, "")
assert.equal(allRows.length, 5)
assert.equal(allRows.some((r) => r.id === "hidden.desktop"), false)

// Direct prefix outranks substring and subsequence
const prefixRows = appSearch.sortedEntries(APPS, "fire")
assert.equal(prefixRows.length, 1)
assert.equal(prefixRows[0].id, "firefox.desktop")
assert.ok(prefixRows[0].score > 9000)

// Acronym matching works (e.g. "vsc" -> Visual Studio Code)
const acronymRows = appSearch.sortedEntries(APPS, "vsc")
assert.ok(acronymRows.length >= 1)
assert.equal(acronymRows[0].id, "code.desktop")

// Subsequence fuzzy matching works (e.g. "ffx" -> Firefox, "kty" -> Kitty, "fmg" -> Files)
assert.ok(appSearch.subsequenceScore("firefox", "ffx") > 0)
assert.equal(appSearch.subsequenceScore("firefox", "zxy"), -1)
assert.ok(appSearch.subsequenceScore("visual studio code", "vsc") > appSearch.subsequenceScore("visual studio code", "isc"))

const subRows = appSearch.sortedEntries(APPS, "ffx")
assert.equal(subRows.length, 1)
assert.equal(subRows[0].id, "firefox.desktop")

const kittySub = appSearch.sortedEntries(APPS, "kty")
assert.equal(kittySub.length, 1)
assert.equal(kittySub[0].id, "kitty.desktop")

// Multi-term matching across fields
const multiRows = appSearch.sortedEntries(APPS, "gpu term")
assert.equal(multiRows.length, 1)
assert.equal(multiRows[0].id, "kitty.desktop")

// Frecency boosts recently & frequently launched apps cleanly
const now = 1766700000000
const frecency = {
  "kitty.desktop": { count: 25, lastUsedMs: now - 1000 * 60 * 10 },
  "firefox.desktop": { count: 1, lastUsedMs: now - 1000 * 60 * 60 * 24 * 30 }
}
const bonusKitty = appSearch.frecencyBonus(APPS[2], frecency, now)
const bonusFirefox = appSearch.frecencyBonus(APPS[0], frecency, now)
assert.ok(bonusKitty > bonusFirefox)
assert.ok(bonusKitty <= 1500)
assert.equal(appSearch.frecencyBonus(APPS[1], frecency, now), 0)

// Empty query ranks by frecency first, then alphabetically
const rankedEmpty = appSearch.sortedEntries(APPS, "", frecency, now)
assert.equal(rankedEmpty[0].id, "kitty.desktop")
assert.equal(rankedEmpty[1].id, "firefox.desktop")

// Missing name falls back to id
assert.equal(appSearch.entryName({ id: "gimp.desktop" }), "gimp.desktop")

// Empty / no matches
assert.deepEqual(JSON.parse(JSON.stringify(appSearch.sortedEntries(APPS, "zzzznotanapp"))), [])
assert.deepEqual(JSON.parse(JSON.stringify(appSearch.sortedEntries([], "fire"))), [])

console.log("AppSearch tests passed")
