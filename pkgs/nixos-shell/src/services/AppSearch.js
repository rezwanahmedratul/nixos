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

function termMatches(entry, term) {
  if (!term) return true
  const name = entryName(entry).toLowerCase()
  const id = String((entry && entry.id) || "").toLowerCase()
  const haystack = entrySearchText(entry)
  if (name.indexOf(term) >= 0) return true
  if (id.indexOf(term) >= 0) return true
  if (haystack.indexOf(term) >= 0) return true
  return term.length <= 5 && entryAcronym(entry).indexOf(term) >= 0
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

  return 4000 - name.length
}

function sortedEntries(values, query) {
  const q = String(query || "").trim()
  const rows = []
  const list = values || []

  for (let i = 0; i < list.length; i++) {
    const entry = list[i]
    if (!entry || entry.noDisplay) continue
    const name = entryName(entry)
    if (!name) continue
    const score = fuzzyScore(entry, q)
    if (score < 0) continue
    rows.push({
      entry: entry,
      name: name,
      subtitle: entrySubtext(entry),
      id: String(entry.id || ""),
      icon: String(entry.icon || ""),
      score: score,
      sortKey: name.toLowerCase()
    })
  }

  rows.sort(function(a, b) {
    if (q && a.score !== b.score) return b.score - a.score
    if (a.sortKey < b.sortKey) return -1
    if (a.sortKey > b.sortKey) return 1
    return 0
  })

  return rows
}
