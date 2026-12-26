.pragma library
.import "NotificationSecurity.js" as Security

var ALLOWED = ["b", "i", "u", "s", "em", "strong"]
var ENTITIES = { amp: "&", lt: "<", gt: ">", quot: "\"", apos: "'", nbsp: " " }
var BROWSERS = /^(google chrome|chromium|brave|brave browser|brave origin|microsoft edge|vivaldi|opera|helium|firefox|zen|zen browser|librewolf)$/i

function decodeOnce(text) {
  return String(text || "")
    .replace(/&#(\d{1,7});/g, function(whole, n) {
      var code = parseInt(n, 10)
      return (code > 0 && code < 0x110000) ? String.fromCodePoint(code) : whole
    })
    .replace(/&#x([0-9a-f]{1,6});/gi, function(whole, n) {
      var code = parseInt(n, 16)
      return (code > 0 && code < 0x110000) ? String.fromCodePoint(code) : whole
    })
    .replace(/&([a-z]+);/gi, function(whole, name) {
      var hit = ENTITIES[String(name).toLowerCase()]
      return hit === undefined ? whole : hit
    })
}

function decodeEntities(text) {
  var out = Security.bounded(text, Security.MAX_BODY)
  for (var i = 0; i < 3; i++) {
    var once = decodeOnce(out)
    if (once === out) break
    out = once
  }
  return out
}

function escapeAll(text) {
  return String(text || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
}

// Escape everything first, then re-enable only the safe markup subset so
// untrusted tags (and things like "<3" or "<String>") stay literal text.
function unescapeAllowed(text) {
  var out = text
  for (var i = 0; i < ALLOWED.length; i++) {
    var tag = ALLOWED[i]
    out = out.replace(new RegExp("&lt;" + tag + "&gt;", "gi"), "<" + tag + ">")
    out = out.replace(new RegExp("&lt;/" + tag + "&gt;", "gi"), "</" + tag + ">")
  }
  out = out.replace(/&lt;br\s*\/?&gt;/gi, "<br/>")
  out = out.replace(
    /&lt;a\s+href=(?:&quot;|")([^"&]+)(?:&quot;|")[^&]*&gt;([\s\S]*?)&lt;\/a&gt;/gi,
    function(whole, href, label) {
      var safe = Security.safeExternalUrl(href)
      return safe ? '<a href="' + safe + '">' + label + "</a>" : label
    }
  )
  return out
}

function hostname(value) {
  return Security.canonicalHostname(value)
}

function liftSource(body) {
  var text = Security.bounded(body, Security.MAX_BODY)
  var m = text.match(/^\s*<a\s+href="([^"]+)"[^>]*>([\s\S]*?)<\/a>\s*/i)
  if (!m) return { source: "", body: text }
  var host = Security.hostOf(m[1])
  if (!host) return { source: "", body: text }
  var label = String(m[2]).trim()
  var looksLikeSource = label === host || /^[\w.-]+\.[a-z]{2,}$/i.test(label)
  if (!looksLikeSource) return { source: "", body: text }
  return { source: host, body: text.slice(m[0].length) }
}

function linkify(escaped) {
  return escaped.replace(/(https?:\/\/[^\s<]+)/g, function(url) {
    var cleanUrl = url.replace(/[.,;:!?)\]}'"]+$/, "")
    var trailing = url.slice(cleanUrl.length)
    var safe = Security.safeHttpUrl(decodeEntities(cleanUrl))
    return safe ? '<a href="' + safe.replace(/&/g, "&amp;") + '">' + cleanUrl + "</a>" + trailing : url
  })
}

function render(body) {
  var text = decodeEntities(body)
  // Qt StyledText does not support <em>.
  var out = unescapeAllowed(escapeAll(text)).replace(/<(\/?)em>/gi, "<$1i>")
  if (!/<a\b/i.test(out)) out = linkify(out)
  return out.replace(/\r?\n/g, "<br/>")
}

function oneLine(body) {
  var text = unescapeAllowed(escapeAll(decodeEntities(body)))
  return decodeOnce(text.replace(/<[^>]+>/g, " "))
    .replace(/\s+/g, " ")
    .trim()
}

function isBrowser(app) {
  return BROWSERS.test(String(app || "").trim())
}

function identify(row) {
  var app = String((row && row.app) || "")
  var rawBody = Security.bounded(row && row.body, Security.MAX_BODY)
  var lifted = isBrowser(app) ? liftSource(rawBody) : { source: "", body: rawBody }
  return {
    source: lifted.source || app,
    body: lifted.body,
    summary: String((row && row.summary) || "")
  }
}

function slug(text) {
  return String(text || "").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "")
}

function regroup(row) {
  var app = String((row && (row.app || row.appName)) || "")
  var source = String((row && row.source) || "")
  if (app === "notify-send" || app === "nixos-action") {
    return "toast:" + String((row && (row.key || row.notifId)) || "")
  }
  if (isBrowser(app) && source && source !== app && hostname(source)) {
    return "web:" + hostname(source)
  }
  var s = slug(app)
  return s ? "app:" + s : "toast:" + String((row && (row.key || row.notifId)) || "")
}
