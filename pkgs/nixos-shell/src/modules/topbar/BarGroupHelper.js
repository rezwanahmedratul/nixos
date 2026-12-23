.pragma library

function groupIndexFor(joinedGroups, itemId) {
  if (!Array.isArray(joinedGroups) || !itemId) return -1
  for (let i = 0; i < joinedGroups.length; i++) {
    const grp = joinedGroups[i]
    if (!Array.isArray(grp)) continue
    if (grp.indexOf(itemId) >= 0) return i
  }
  return -1
}

// Compute join flags against the ordered list of currently visible items in a bar section.
function joinState(joinedGroups, visibleItems, itemId) {
  const result = { left: false, right: false }
  if (!Array.isArray(visibleItems) || !itemId) return result
  const idx = visibleItems.indexOf(itemId)
  if (idx < 0) return result
  const gIdx = groupIndexFor(joinedGroups, itemId)
  if (gIdx < 0) return result
  if (idx > 0 && groupIndexFor(joinedGroups, visibleItems[idx - 1]) === gIdx) {
    result.left = true
  }
  if (idx + 1 < visibleItems.length && groupIndexFor(joinedGroups, visibleItems[idx + 1]) === gIdx) {
    result.right = true
  }
  return result
}
