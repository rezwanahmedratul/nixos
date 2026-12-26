.pragma library

var PEEK = 10
var SHRINK = 0.035
var VISIBLE = 3
var FADE = 0.55

function groupKeyFor(row) {
  return String((row && (row.groupKey || row.source || row.appName || row.app)) || "?")
}

function rowKeyFor(row) {
  if (!row) return ""
  if (row.key !== undefined && row.key !== null && row.key !== "") return String(row.key)
  if (row.notifId !== undefined && row.notifId !== null) return String(row.notifId)
  return ""
}

// Rows are newest-first. Returns:
//   decks:         [{ key, rows: [row...] }] newest deck first
//   placements:    { rowKey: { y, height, width, scale, opacity, z, front, hidden, deckKey, deckSize, indexInDeck } }
//   height:        total vertical extent in px
//   width:         widest visible card in px
//   keyboardOrder: [rowKey...] deck by deck, front to back
function compute(rows, opts) {
  var options = opts || {}
  var list = Array.isArray(rows) ? rows : []
  var expanded = !!options.expanded
  var gap = typeof options.gap === "number" && isFinite(options.gap) ? options.gap : 6
  var deckGap = typeof options.deckGap === "number" && isFinite(options.deckGap) ? options.deckGap : 12
  var heightOf = typeof options.heightOf === "function" ? options.heightOf : function() { return 84 }
  var widthOf = typeof options.widthOf === "function" ? options.widthOf : function() { return 344 }

  var order = []
  var byKey = {}
  for (var i = 0; i < list.length; i++) {
    var row = list[i]
    if (!row) continue
    var dKey = groupKeyFor(row)
    if (!byKey[dKey]) {
      byKey[dKey] = { key: dKey, rows: [] }
      order.push(dKey)
    }
    byKey[dKey].rows.push(row)
  }

  var decks = order.map(function(key) { return byKey[key] })
  var placements = {}
  var keyboardOrder = []
  var y = 0
  var maxWidth = 0

  for (var k = 0; k < decks.length; k++) {
    var deckKey = decks[k].key
    var items = decks[k].rows
    var open = expanded && (options.openDeck === undefined || options.openDeck === "" || options.openDeck === deckKey)
    var deckTop = y
    var frontKey = rowKeyFor(items[0])
    var frontHeight = heightOf(frontKey)
    var frontWidth = widthOf(frontKey)

    for (var r = 0; r < items.length; r++) {
      var itemKey = rowKeyFor(items[r])
      keyboardOrder.push(itemKey)

      if (open) {
        var h = heightOf(itemKey)
        var w = widthOf(itemKey)
        placements[itemKey] = {
          y: y,
          height: h,
          width: w,
          scale: 1,
          opacity: 1,
          z: 1000 - k * 10 - r,
          front: r === 0,
          hidden: false,
          deckKey: deckKey,
          deckSize: items.length,
          indexInDeck: r
        }
        if (w > maxWidth) maxWidth = w
        y += h + gap
      } else {
        var drawn = r < VISIBLE
        placements[itemKey] = {
          y: deckTop + r * PEEK,
          height: frontHeight,
          width: frontWidth,
          scale: Math.max(0.7, 1 - r * SHRINK),
          opacity: r === 0 ? 1 : (drawn ? (r === VISIBLE - 1 ? FADE : 0.85) : 0),
          z: 1000 - k * 10 - r,
          front: r === 0,
          hidden: !drawn,
          deckKey: deckKey,
          deckSize: items.length,
          indexInDeck: r
        }
        if (drawn && frontWidth > maxWidth) maxWidth = frontWidth
      }
    }

    if (!open) {
      y = deckTop + frontHeight + Math.min(items.length - 1, VISIBLE - 1) * PEEK
    } else if (items.length > 0) {
      y -= gap
    }

    if (k < decks.length - 1) y += deckGap
  }

  return {
    decks: decks,
    placements: placements,
    height: Math.max(0, y),
    width: maxWidth,
    keyboardOrder: keyboardOrder
  }
}
