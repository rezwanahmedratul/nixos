.pragma library

var MAX_APP_NAME = 256
var MAX_SUMMARY = 2048
var MAX_BODY = 32768
var MAX_ACTIONS = 16
var MAX_ACTION_LABEL = 256
var MAX_ACTION_ID = 256
var MAX_SOURCE = 253
var MAX_URL = 4096
var MAX_CODES = 8
var MAX_IMAGE_PATH = 1024

var KERNEL_PATHS = /^\/(?:proc|sys|dev)(?:\/|$)/
var RUN_PATHS = /^\/(?:var\/)?run(?:\/|$)/

function bounded(value, max) {
  return typeof value === "string" ? value.slice(0, max) : ""
}

function containsControlChars(s) {
  return /[\x00-\x20\x7f-\x9f\\]/.test(s)
}

function canonicalHostname(raw) {
  if (typeof raw !== "string" || raw.length > MAX_SOURCE) return ""
  var h = raw.toLowerCase().replace(/\.$/, "")
  if (!/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$/.test(h)) return ""
  // Reject numeric-looking last labels (decimal, octal, 0x hex) that WHATWG
  // parses as IPv4 (e.g. 0x7f.0x0.0x0.0x1 or 127.0.0.1).
  if (/^(?:0x[0-9a-f]*|[0-9]+)$/i.test(h.split(".").pop())) return ""
  return h
}

function urlHasUserInfo(s) {
  return /^[a-z]+:\/\/[^/?#]*@/i.test(s)
}

function safeHttpUrl(raw) {
  if (typeof raw !== "string" || raw.length > MAX_URL || containsControlChars(raw)) return ""
  if (/%(?:0[0-9a-f]|1[0-9a-f]|7f|25|5c)/i.test(raw) || /[<>"']/.test(raw)) return ""
  var m = raw.match(/^(https?):\/\/([^/?#]+)([^]*)$/i)
  if (!m || urlHasUserInfo(raw)) return ""
  var a = m[2].match(/^([^:%@]+)(?::([0-9]{1,5}))?$/)
  if (!a) return ""
  var h = canonicalHostname(a[1])
  if (!h || (a[2] && (+a[2] < 1 || +a[2] > 65535))) return ""
  if (/%(?![0-9a-f]{2})/i.test(m[3])) return ""
  return m[1].toLowerCase() + "://" + h + (a[2] ? ":" + String(+a[2]) : "") + (m[3] || "/")
}

function safeMailtoUrl(raw) {
  if (typeof raw !== "string" || raw.length > MAX_URL || containsControlChars(raw)) return ""
  var m = raw.match(/^mailto:([a-z0-9.!#$&'*+\/=?^_`{|}~-]{1,64})@([^?\/#]+)$/i)
  if (!m || /[?#]/.test(m[1])) return ""
  var h = canonicalHostname(m[2])
  return h ? "mailto:" + m[1] + "@" + h : ""
}

function safeExternalUrl(raw) {
  if (typeof raw !== "string") return ""
  return /^mailto:/i.test(raw) ? safeMailtoUrl(raw) : safeHttpUrl(raw)
}

function hostOf(raw) {
  var u = safeHttpUrl(raw)
  var m = u.match(/^https?:\/\/([^/:?#]+)/)
  return m ? m[1] : ""
}

function localImagePath(raw) {
  var text = typeof raw === "string" && raw.length <= MAX_IMAGE_PATH * 3 ? raw : ""
  if (text.indexOf("image://icon/") === 0) text = text.slice("image://icon/".length)
  if (/^file:\/\//i.test(text)) {
    if (!/^file:\/\/\//i.test(text) || /[?#]/.test(text)) return ""
    try { text = decodeURIComponent(text.slice("file://".length)) } catch (e) { return "" }
  }
  if (!text || text.length > MAX_IMAGE_PATH || text.charAt(0) !== "/" || /[\x00-\x1f\x7f-\x9f]/.test(text)) return ""
  var parts = text.slice(1).split("/")
  for (var i = 0; i < parts.length; i++) {
    if (parts[i] === "" || parts[i] === "." || parts[i] === "..") return ""
  }
  if (KERNEL_PATHS.test(text)) return ""
  if (RUN_PATHS.test(text) && !/^\/run\/user\/[0-9]+\/./.test(text)) return ""
  return text
}

function localImageUrl(path) {
  var text = localImagePath(path)
  return text ? "file://" + text.split("/").map(encodeURIComponent).join("/") : ""
}
