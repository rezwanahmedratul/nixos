.pragma library

function entryName(entry) {
  return String((entry && entry.name) || (entry && entry.id) || "")
}

function entrySubtext(entry) {
  return String((entry && (entry.genericName || entry.comment)) || "")
}

function keywordText(entry) {
  try {
    if (entry && entry.keywords && typeof entry.keywords.join === "function") {
      return entry.keywords.join(" ")
    }
  } catch (e) {
  }
  return ""
}

function entrySearchText(entry) {
  if (!entry) return ""
  return [entry.name, entry.genericName, entry.comment, keywordText(entry), entry.id].join(" ").toLowerCase()
}

function words(value) {
  const cleaned = String(value || "")
    .replace(/([a-z0-9])([A-Z])/g, "$1 $2")
    .replace(/[._:/\\-]+/g, " ")
    .toLowerCase()
  const parts = cleaned.split(/[^a-z0-9]+/)
  const out = []
  for (let i = 0; i < parts.length; i++) {
    if (parts[i]) out.push(parts[i])
  }
  return out
}

function entryAcronym(entry) {
  const values = words([entry && entry.name, entry && entry.genericName, keywordText(entry), entry && entry.id].join(" "))
  let result = ""
  for (let i = 0; i < values.length; i++) result += values[i].charAt(0)
  return result
}

function subsequenceScore(text, needle) {
  if (!needle) return 0
  if (!text) return -1
  var ti = 0
  var ni = 0
  var score = 0
  var consecutive = 0
  var firstMatch = -1

  while (ti < text.length && ni < needle.length) {
    if (text.charAt(ti) === needle.charAt(ni)) {
      if (firstMatch < 0) firstMatch = ti
      var ch = ti > 0 ? text.charAt(ti - 1) : " "
      var isBoundary = (ti === 0 || ch === " " || ch === "-" || ch === "_" || ch === "." || ch === "/")
      consecutive += 1
      score += 10
      if (isBoundary) score += 25
      if (consecutive > 1) score += Math.min(40, consecutive * 8)
      ni += 1
    } else {
      consecutive = 0
    }
    ti += 1
  }

  if (ni < needle.length) return -1
  score -= Math.min(200, firstMatch * 2)
  score -= Math.min(100, text.length - needle.length)
  return score
}

function termMatches(entry, term) {
  if (!term) return true
  const name = entryName(entry).toLowerCase()
  const id = String((entry && entry.id) || "").toLowerCase()
  const haystack = entrySearchText(entry)
  if (name.indexOf(term) >= 0) return true
  if (id.indexOf(term) >= 0) return true
  if (haystack.indexOf(term) >= 0) return true
  if (term.length <= 5 && entryAcronym(entry).indexOf(term) >= 0) return true
  return subsequenceScore(name, term) >= 0 || subsequenceScore(id, term) >= 0
}

function frecencyBonus(entry, frecencyMap, nowMs) {
  if (!frecencyMap || !entry) return 0
  const key = String(entry.id || entryName(entry) || "").trim()
  if (!key) return 0
  const rec = frecencyMap[key]
  if (!rec || typeof rec !== "object") return 0
  const count = Number(rec.count) || 0
  const lastMs = Number(rec.lastUsedMs) || 0
  if (count <= 0) return 0
  const now = isFinite(Number(nowMs)) && Number(nowMs) > 0 ? Number(nowMs) : Date.now()
  const ageHours = Math.max(0, (now - lastMs) / 3600000)
  // Decay factor halves roughly every 7 days while rewarding repeat usage.
  const decay = Math.pow(0.5, ageHours / 168)
  return Math.round(Math.min(1500, Math.log(count + 1) * 450 * (0.35 + 0.65 * decay)))
}

function fuzzyScore(entry, query) {
  const q = String(query || "").trim().toLowerCase()
  if (!q) return 0
  const terms = q.split(/\s+/)
  for (let i = 0; i < terms.length; i++) {
    if (terms[i] && !termMatches(entry, terms[i])) return -1
  }

  const name = entryName(entry).toLowerCase()
  const id = String((entry && entry.id) || "").toLowerCase()
  const haystack = entrySearchText(entry)
  const directName = name.indexOf(q)
  const directId = id.indexOf(q)
  if (directName === 0) return 10000 - name.length
  if (directId === 0) return 9500 - id.length
  if (directName > 0) return 8000 - directName * 10 - name.length
  if (directId > 0) return 7600 - directId * 10 - id.length

  const hayIndex = haystack.indexOf(q)
  if (hayIndex >= 0) return 6000 - hayIndex

  const acronym = entryAcronym(entry)
  const acronymIndex = acronym.indexOf(q)
  if (acronymIndex === 0) return 5000 - acronym.length
  if (acronymIndex > 0) return 4600 - acronymIndex * 10 - acronym.length

  const nameSub = subsequenceScore(name, q)
  if (nameSub >= 0) return 3500 + nameSub
  const idSub = subsequenceScore(id, q)
  if (idSub >= 0) return 3000 + idSub

  return 2500 - name.length
}

function sortedEntries(values, query, frecencyMap, nowMs) {
  const q = String(query || "").trim()
  const rows = []
  const list = values || []

  for (let i = 0; i < list.length; i++) {
    const entry = list[i]
    if (!entry || entry.noDisplay) continue
    const name = entryName(entry)
    if (!name) continue
    const baseScore = fuzzyScore(entry, q)
    if (baseScore < 0) continue
    const bonus = frecencyBonus(entry, frecencyMap, nowMs)
    rows.push({
      entry: entry,
      name: name,
      subtitle: entrySubtext(entry),
      id: String(entry.id || ""),
      icon: String(entry.icon || ""),
      score: baseScore + bonus,
      frecency: bonus,
      sortKey: name.toLowerCase()
    })
  }

  rows.sort(function(a, b) {
    if (a.score !== b.score) return b.score - a.score
    if (a.sortKey < b.sortKey) return -1
    if (a.sortKey > b.sortKey) return 1
    return 0
  })

  return rows
}
