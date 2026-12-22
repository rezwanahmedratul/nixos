.pragma library

function fileUrl(path) {
  const raw = String(path || "").trim()
  if (!raw) return ""
  if (raw.indexOf("file://") === 0) return raw
  return "file://" + raw.split("/").map(function(seg) {
    return encodeURIComponent(seg)
  }).join("/")
}
