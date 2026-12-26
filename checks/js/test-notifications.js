const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

const BASE = path.resolve(__dirname, "../../pkgs/nixos-shell/src/services/internal")

function loadQmlJs(filename, cache = {}) {
  const abs = path.join(BASE, filename)
  if (cache[abs]) return cache[abs]
  const raw = fs.readFileSync(abs, "utf8")
  const ctx = {}
  const lines = raw.split(/\r?\n/)
  const body = []
  for (const line of lines) {
    if (/^\s*\.pragma\s+library\s*$/.test(line)) continue
    const imp = line.match(/^\s*\.import\s+"([^"]+)"\s+as\s+([A-Za-z_][A-Za-z0-9_]*)\s*$/)
    if (imp) {
      ctx[imp[2]] = loadQmlJs(imp[1], cache)
      continue
    }
    body.push(line)
  }
  vm.createContext(ctx)
  vm.runInContext(body.join("\n"), ctx, { filename: abs })
  cache[abs] = ctx
  return ctx
}

const Security = loadQmlJs("NotificationSecurity.js")
const Markup = loadQmlJs("NotificationMarkup.js")
const Detect = loadQmlJs("NotificationDetect.js")
const Layout = loadQmlJs("NotificationLayout.js")
const Logic = loadQmlJs("NotificationLogic.js")

// ------------------------------------------------------------ Security tests
assert.equal(Security.safeHttpUrl("https://Example.COM/path?a=1#frag"), "https://example.com/path?a=1#frag")
assert.equal(Security.safeHttpUrl("http://sub.domain.org"), "http://sub.domain.org/")
assert.equal(Security.safeHttpUrl("https://example.com:8443/ok"), "https://example.com:8443/ok")
assert.equal(Security.safeHttpUrl("javascript:alert(1)"), "")
assert.equal(Security.safeHttpUrl("data:text/html,<script>alert(1)</script>"), "")
assert.equal(Security.safeHttpUrl("file:///etc/passwd"), "")
assert.equal(Security.safeHttpUrl("https://user:pass@example.com/"), "")
assert.equal(Security.safeHttpUrl("https://127.0.0.1/"), "")
assert.equal(Security.safeHttpUrl("https://0x7f.0x0.0x0.0x1/"), "")
assert.equal(Security.safeHttpUrl("https://example.com:99999/"), "")
assert.equal(Security.safeHttpUrl("https://example.com/%252f"), "")
assert.equal(Security.safeHttpUrl("https://example.com/%0a"), "")
assert.equal(Security.safeHttpUrl("https://example.com/bad%ZZ"), "")
assert.equal(Security.safeHttpUrl("https://example.com/\nfoo"), "")
assert.equal(Security.safeHttpUrl("https://example.com/<script>"), "")

assert.equal(Security.safeMailtoUrl("mailto:Alice@Example.COM"), "mailto:Alice@example.com")
assert.equal(Security.safeMailtoUrl("mailto:alice@example.com?subject=evil"), "")
assert.equal(Security.safeMailtoUrl("mailto:alice@127.0.0.1"), "")
assert.equal(Security.safeExternalUrl("https://nixos.org"), "https://nixos.org/")
assert.equal(Security.safeExternalUrl("mailto:dev@nixos.org"), "mailto:dev@nixos.org")
assert.equal(Security.safeExternalUrl("ftp://nixos.org"), "")
assert.equal(Security.hostOf("https://github.com/rezwanahmedratul/nixos"), "github.com")

assert.equal(Security.localImagePath("/tmp/icon.png"), "/tmp/icon.png")
assert.equal(Security.localImagePath("image://icon//tmp/icon.png"), "/tmp/icon.png")
assert.equal(Security.localImagePath("file:///tmp/my%20icon.png"), "/tmp/my icon.png")
assert.equal(Security.localImagePath("/run/user/1000/shot.png"), "/run/user/1000/shot.png")
assert.equal(Security.localImagePath("/proc/self/environ"), "")
assert.equal(Security.localImagePath("/sys/class/net"), "")
assert.equal(Security.localImagePath("/dev/zero"), "")
assert.equal(Security.localImagePath("/run/dbus/system_bus_socket"), "")
assert.equal(Security.localImagePath("/tmp/../etc/passwd"), "")
assert.equal(Security.localImagePath("/tmp/./x.png"), "")
assert.equal(Security.localImagePath("/tmp//x.png"), "")
assert.equal(Security.localImageUrl("/tmp/a b.png"), "file:///tmp/a%20b.png")

// ------------------------------------------------------------ Markup tests
assert.equal(Markup.decodeEntities("Tom &amp;amp; Jerry"), "Tom & Jerry")
assert.equal(Markup.decodeEntities("&#x41;&#66;"), "AB")
assert.equal(Markup.render("<b>Hi</b> <em>there</em> <script>x()</script> <3"),
  "<b>Hi</b> <i>there</i> &lt;script&gt;x()&lt;/script&gt; &lt;3")
assert.equal(Markup.render('<a href="https://example.com/a">Open</a>'),
  '<a href="https://example.com/a">Open</a>')
assert.equal(Markup.render('<a href="javascript:alert(1)">Click me</a>'), "Click me")
assert.equal(Markup.render("Visit https://nixos.org."),
  'Visit <a href="https://nixos.org/">https://nixos.org</a>.')
assert.equal(Markup.render("Line 1\nLine 2"), "Line 1<br/>Line 2")
assert.equal(Markup.oneLine("<b>Hello</b>\n<i>world</i> <3"), "Hello world <3")

const browserId = Markup.identify({
  app: "Zen Browser",
  summary: "PR merged",
  body: '<a href="https://github.com">github.com</a>\nCheck it out'
})
assert.equal(browserId.source, "github.com")
assert.equal(browserId.body, "Check it out")

const nonBrowserId = Markup.identify({
  app: "Slack",
  summary: "Link",
  body: '<a href="https://github.com">github.com</a> details'
})
assert.equal(nonBrowserId.source, "Slack")
assert.ok(nonBrowserId.body.includes("github.com"))

assert.equal(Markup.regroup({ app: "Zen Browser", source: "github.com", notifId: 1 }), "web:github.com")
assert.equal(Markup.regroup({ app: "Slack", source: "Slack", notifId: 2 }), "app:slack")
assert.equal(Markup.regroup({ app: "notify-send", source: "notify-send", notifId: 7 }), "toast:7")
assert.equal(Markup.regroup({ app: "notify-send", source: "notify-send", notifId: 8 }), "toast:8")

// ------------------------------------------------------------ Detect (OTP) tests
assert.deepEqual(Array.from(Detect.codes("Your verification code is 482913")), ["482913"])
assert.deepEqual(Array.from(Detect.codes("Use OTP 482 913 to sign in")), ["482913"])
assert.deepEqual(Array.from(Detect.codes("Login passcode: 84-2139")), ["842139"])
assert.deepEqual(Array.from(Detect.codes("Google verification code is G-123456")), ["123456"])
assert.deepEqual(Array.from(Detect.codes("Your 2FA code is A9F3K2")), ["A9F3K2"])
assert.deepEqual(Array.from(Detect.codes("412 passed, 0 failed")), [])
assert.deepEqual(Array.from(Detect.codes("Claude Code build 12345 finished")), [])
assert.deepEqual(Array.from(Detect.codes("VS Code released version 1984")), [])
assert.deepEqual(Array.from(Detect.codes("Your confirmation for year 2026")), [])
assert.deepEqual(Array.from(Detect.links("Check https://example.com/ok, thanks!")), ["https://example.com/ok"])

const scanned = Detect.scan("Sign in", "Enter code 654321 at https://auth.example.com.")
assert.equal(scanned.code, "654321")
assert.equal(scanned.codes, "654321")
assert.equal(scanned.link, "https://auth.example.com/")

// ------------------------------------------------------------ Logic tests
assert.equal(Logic.progressOf({ value: 42.6 }), 43)
assert.equal(Logic.progressOf({ value: 150 }), 100)
assert.equal(Logic.progressOf({ value: -5 }), 0)
assert.equal(Logic.progressOf({}), -1)

assert.equal(Logic.isOrphanedProgress({ value: 50, "progress-update": true }, false), true)
assert.equal(Logic.isOrphanedProgress({ value: 50, "nixos-progress-update": true }, false), true)
assert.equal(Logic.isOrphanedProgress({ value: 50, "omarchy-progress-update": true }, false), true)
assert.equal(Logic.isOrphanedProgress({ value: 50, "progress-update": true }, true), false)
assert.equal(Logic.isOrphanedProgress({ value: 50 }, false), false)
assert.equal(Logic.isOrphanedProgress({ "progress-update": true }, false), false)

const t0 = 1000000
const base = { appName: "Slack", source: "Slack", summary: "Ping", body: "Hello", timestamp: t0 }
assert.equal(Logic.isDuplicate({ ...base, timestamp: t0 + 1500 }, [base]), true)
assert.equal(Logic.isDuplicate({ ...base, timestamp: t0 + 2500 }, [base]), false)
assert.equal(Logic.isDuplicate({ ...base, summary: "Different", timestamp: t0 + 100 }, [base]), false)
assert.equal(Logic.isDuplicate({ ...base, image: "/tmp/other.png", timestamp: t0 + 100 }, [base]), true)

const capInput = Array.from({ length: 105 }, (_, i) => i)
const capped = Logic.enforceLiveCap(capInput, 100)
assert.equal(capped.kept.length, 100)
assert.equal(capped.evicted.length, 5)
assert.equal(capped.kept[0], 0)
assert.equal(capped.evicted[0], 100)

assert.equal(Logic.hasTrueFullscreen([{ lastIpcObject: { fullscreen: 0 } }]), false)
assert.equal(Logic.hasTrueFullscreen([{ lastIpcObject: { fullscreen: 1 } }]), false) // maximized only
assert.equal(Logic.hasTrueFullscreen([{ lastIpcObject: { fullscreen: 2 } }]), true)  // true fullscreen
assert.equal(Logic.hasTrueFullscreen([{ lastIpcObject: { fullscreen: 3 } }]), true)  // both bits

const monNormal = { activeWorkspace: { hasFullscreen: true }, lastIpcObject: {} }
assert.equal(Logic.isFullscreenOnMonitor(monNormal, [{ lastIpcObject: { fullscreen: 1 } }], []), false)
assert.equal(Logic.isFullscreenOnMonitor(monNormal, [{ lastIpcObject: { fullscreen: 2 } }], []), true)

const monSpecial = { activeWorkspace: { hasFullscreen: true }, lastIpcObject: { specialWorkspace: { name: "special:magic" } } }
assert.equal(Logic.isFullscreenOnMonitor(monSpecial, [{ lastIpcObject: { fullscreen: 2 } }], [
  { workspace: { name: "special:magic" }, lastIpcObject: { fullscreen: 0 } }
]), false)
assert.equal(Logic.isFullscreenOnMonitor(monSpecial, [], [
  { workspace: { name: "special:magic" }, lastIpcObject: { fullscreen: 2 } }
]), true)

const deeds = Logic.deedsFor({ codes: "123456 654321" }, [{ identifier: "open", text: "Open" }])
assert.equal(deeds.length, 3)
assert.equal(deeds[0].kind, "code")
assert.equal(deeds[0].value, "123456")
assert.equal(deeds[1].kind, "code")
assert.equal(deeds[1].value, "654321")
assert.equal(deeds[2].kind, "action")
assert.equal(deeds[2].value, "open")

assert.deepEqual({ ...Logic.parseDndState(Logic.serializeDndState(true)) }, { dnd: true })
assert.deepEqual({ ...Logic.parseDndState(Logic.serializeDndState(false)) }, { dnd: false })
assert.equal(Logic.parseDndState("not json"), null)
assert.equal(Logic.parseDndState("[]"), null)

assert.equal(Logic.nextKeyboardIndex(0, 3, 1), 1)
assert.equal(Logic.nextKeyboardIndex(2, 3, 1), 0)
assert.equal(Logic.nextKeyboardIndex(0, 3, -1), 2)
assert.equal(Logic.nextKeyboardIndex(-1, 3, 1), 0)
assert.equal(Logic.nextKeyboardIndex(0, 0, 1), -1)

// ------------------------------------------------------------ Layout tests
const rows = [
  { key: "1", groupKey: "app:slack" },
  { key: "2", groupKey: "app:slack" },
  { key: "3", groupKey: "app:slack" },
  { key: "4", groupKey: "app:slack" },
  { key: "5", groupKey: "app:mail" }
]
const rowsCopy = JSON.stringify(rows)
const heights = { "1": 100, "2": 80, "3": 70, "4": 60, "5": 90 }
const collapsed = Layout.compute(rows, {
  expanded: false,
  gap: 6,
  deckGap: 12,
  heightOf: k => heights[k]
})
assert.equal(JSON.stringify(rows), rowsCopy) // non-mutating
assert.equal(collapsed.decks.length, 2)
assert.equal(collapsed.decks[0].key, "app:slack")
assert.equal(collapsed.decks[0].rows.length, 4)
assert.equal(collapsed.placements["1"].front, true)
assert.equal(collapsed.placements["1"].y, 0)
assert.equal(collapsed.placements["1"].scale, 1)
assert.equal(collapsed.placements["1"].opacity, 1)
assert.equal(collapsed.placements["2"].y, 10)
assert.equal(collapsed.placements["2"].height, 100) // matches front card when collapsed
assert.equal(collapsed.placements["3"].y, 20)
assert.equal(collapsed.placements["3"].opacity, Layout.FADE)
assert.equal(collapsed.placements["4"].hidden, true)
assert.equal(collapsed.placements["5"].y, 100 + 20 + 12)
assert.equal(collapsed.height, 100 + 20 + 12 + 90)
assert.deepEqual(Array.from(collapsed.keyboardOrder), ["1", "2", "3", "4", "5"])

const expandedSlack = Layout.compute(rows, {
  expanded: true,
  openDeck: "app:slack",
  gap: 6,
  deckGap: 12,
  heightOf: k => heights[k]
})
assert.equal(expandedSlack.placements["1"].y, 0)
assert.equal(expandedSlack.placements["2"].y, 106)
assert.equal(expandedSlack.placements["2"].height, 80)
assert.equal(expandedSlack.placements["3"].y, 192)
assert.equal(expandedSlack.placements["4"].y, 268)
assert.equal(expandedSlack.placements["4"].hidden, false)
assert.equal(expandedSlack.placements["5"].y, 268 + 60 + 12)

console.log("test-notifications: all assertions passed")
