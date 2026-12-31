pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property string curlBin: Quickshell.env("NIXOS_CURL_BIN") || "curl"
  readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || ((Quickshell.env("HOME") || "/tmp") + "/.local/state")
  readonly property string wallhavenDir: Quickshell.env("NIXOS_WALLHAVEN_DIR") || (stateHome + "/nixos/wallpapers")
  readonly property string apiKeyFile: Quickshell.env("NIXOS_WALLHAVEN_API_KEY_FILE") || ""

  property string query: ""
  property bool catGeneral: true
  property bool catAnime: true
  property bool catPeople: true
  property bool puritySfw: true
  property bool puritySketchy: false
  property bool purityNsfw: false
  property string sorting: "date_added"
  property bool sortingOverridden: false
  property string sortOrder: "desc"
  property string topRange: "1M"
  property string ratio: "landscape"
  property string minResolution: ""
  property string colorFilter: ""
  property bool hideAiArt: false

  readonly property var paletteColors: [
    "660000", "990000", "cc0000", "cc3333", "ea4c88", "993399",
    "663399", "333399", "0066cc", "0099cc", "66cccc", "77cc33",
    "669900", "336600", "666600", "999900", "cccc33", "ffff00",
    "ffcc33", "ff9900", "ff6600", "cc6633", "996633", "663300",
    "000000", "999999", "cccccc", "ffffff", "424153"
  ]

  readonly property bool hasCustomFilters:
    !catGeneral || !catAnime || !catPeople
    || !puritySfw || puritySketchy || purityNsfw
    || sortingOverridden
    || sortOrder !== "desc"
    || topRange !== "1M"
    || ratio !== "landscape"
    || minResolution !== ""
    || colorFilter !== ""
    || hideAiArt

  property int currentPage: 1
  property int lastPage: 1
  property int totalResults: 0
  property var results: []
  readonly property bool hasMore: currentPage < lastPage

  signal resultsReset()
  signal resultsAppended(var newItems)

  property bool loading: false
  property bool hasSearched: false
  property int _searchGen: 0
  property string downloadingId: ""
  property string errorMessage: ""
  property string statusMessage: ""
  property bool _pendingRandomApply: false

  function _categoriesParam() {
    return (catGeneral ? "1" : "0") + (catAnime ? "1" : "0") + (catPeople ? "1" : "0")
  }

  function _purityParam() {
    return (puritySfw ? "1" : "0") + (puritySketchy ? "1" : "0") + (purityNsfw ? "1" : "0")
  }

  function _effectiveSorting(q, overrideSorting) {
    if (overrideSorting) return overrideSorting
    if (sortingOverridden) return sorting || "date_added"
    return q ? "relevance" : "date_added"
  }

  function _encodeQuery(q) {
    return encodeURIComponent(q).replace(/%3A/gi, ":")
  }

  function _buildSearchUrl(page, overrideSorting) {
    const params = []
    const q = String(query || "").trim()
    if (q) params.push("q=" + _encodeQuery(q))
    params.push("categories=" + _categoriesParam())
    params.push("purity=" + _purityParam())
    const activeSort = _effectiveSorting(q, overrideSorting)
    params.push("sorting=" + encodeURIComponent(activeSort))
    if (activeSort === "toplist" && topRange) {
      params.push("topRange=" + encodeURIComponent(topRange))
    }
    params.push("order=" + (sortOrder === "asc" ? "asc" : "desc"))
    if (ratio) params.push("ratios=" + encodeURIComponent(ratio))
    if (minResolution) params.push("atleast=" + encodeURIComponent(minResolution))
    if (colorFilter) params.push("colors=" + encodeURIComponent(colorFilter))
    if (hideAiArt) params.push("ai_art_filter=1")
    params.push("page=" + Math.max(1, Number(page) || 1))
    return "https://wallhaven.cc/api/v1/search?" + params.join("&")
  }

  function _safeExtension(item) {
    const path = String((item && item.path) || "")
    const m = path.match(/\.([a-zA-Z0-9]+)(?:\?.*)?$/)
    if (m) {
      const ext = m[1].toLowerCase()
      if (ext === "jpg" || ext === "jpeg" || ext === "png" || ext === "webp") return ext
    }
    const ft = String((item && item.fileType) || "").toLowerCase()
    if (ft.indexOf("png") >= 0) return "png"
    if (ft.indexOf("webp") >= 0) return "webp"
    return "jpg"
  }

  function _safeFilename(item) {
    const id = String((item && item.id) || "").toLowerCase().replace(/[^a-z0-9]/g, "")
    if (!id) return ""
    return "wallhaven-" + id + "." + _safeExtension(item)
  }

  function toggleCategory(key) {
    let g = catGeneral
    let a = catAnime
    let p = catPeople
    if (key === "general") g = !g
    else if (key === "anime") a = !a
    else if (key === "people") p = !p
    else return
    // Keep at least one category enabled so Wallhaven doesn't reject "000".
    if (!g && !a && !p) return
    catGeneral = g
    catAnime = a
    catPeople = p
    if (hasSearched) search(1)
  }

  function togglePurity(key) {
    let sfw = puritySfw
    let sketchy = puritySketchy
    let nsfw = purityNsfw
    if (key === "sfw") sfw = !sfw
    else if (key === "sketchy") sketchy = !sketchy
    else if (key === "nsfw") nsfw = !nsfw
    else return
    // Keep at least one purity enabled so Wallhaven doesn't reject "000".
    if (!sfw && !sketchy && !nsfw) return
    puritySfw = sfw
    puritySketchy = sketchy
    purityNsfw = nsfw
    if (hasSearched) search(1)
  }

  function setSorting(value) {
    const allowed = ["relevance", "date_added", "toplist", "hot", "favorites", "views", "random"]
    if (allowed.indexOf(value) < 0) return
    sorting = value
    sortingOverridden = true
    if (hasSearched) search(1)
  }

  function setTopRange(value) {
    const allowed = ["1d", "3d", "1w", "1M", "3M", "6M", "1y"]
    if (allowed.indexOf(value) < 0) return
    topRange = value
    if (hasSearched) search(1)
  }

  function setRatio(value) {
    const allowed = ["", "landscape", "16x9", "16x10"]
    if (allowed.indexOf(value) < 0) return
    ratio = value
    if (hasSearched) search(1)
  }

  function setMinResolution(value) {
    const allowed = ["", "1920x1080", "1920x1200", "2560x1440", "3840x2160"]
    if (allowed.indexOf(value) < 0) return
    minResolution = value
    if (hasSearched) search(1)
  }

  function formatFileSize(bytes) {
    const n = Number(bytes || 0)
    if (!isFinite(n) || n <= 0) return ""
    if (n < 1024) return Math.round(n) + " B"
    if (n < 1024 * 1024) return (n / 1024).toFixed(0) + " KB"
    if (n < 1024 * 1024 * 1024) return (n / (1024 * 1024)).toFixed(1) + " MB"
    return (n / (1024 * 1024 * 1024)).toFixed(2) + " GB"
  }

  function nearestWallhavenColor(colorObj) {
    if (!colorObj) return ""
    const r = Math.round(Math.max(0, Math.min(1, colorObj.r)) * 255)
    const g = Math.round(Math.max(0, Math.min(1, colorObj.g)) * 255)
    const b = Math.round(Math.max(0, Math.min(1, colorObj.b)) * 255)
    let bestHex = paletteColors[0]
    let bestDist = Infinity
    for (let i = 0; i < paletteColors.length; i++) {
      const hex = paletteColors[i]
      const pr = parseInt(hex.slice(0, 2), 16)
      const pg = parseInt(hex.slice(2, 4), 16)
      const pb = parseInt(hex.slice(4, 6), 16)
      const d = (r - pr) * (r - pr) + (g - pg) * (g - pg) + (b - pb) * (b - pb)
      if (d < bestDist) {
        bestDist = d
        bestHex = hex
      }
    }
    return bestHex
  }

  function toggleSortOrder() {
    sortOrder = sortOrder === "asc" ? "desc" : "asc"
    if (hasSearched) search(1)
  }

  function setSortOrder(value) {
    const next = value === "asc" ? "asc" : "desc"
    if (sortOrder === next) return
    sortOrder = next
    if (hasSearched) search(1)
  }

  function setColorFilter(hex) {
    const clean = String(hex || "").toLowerCase().replace(/^#/, "")
    if (clean !== "" && paletteColors.indexOf(clean) < 0) return
    colorFilter = (colorFilter === clean && clean !== "") ? "" : clean
    if (hasSearched) search(1)
  }

  function toggleAiArtFilter() {
    hideAiArt = !hideAiArt
    if (hasSearched) search(1)
  }

  function searchSimilar(id) {
    const cleanId = String(id || "").trim().toLowerCase().replace(/[^a-z0-9]/g, "")
    if (!cleanId) return false
    if (searchProc.running) {
      searchProc.running = false
    }
    query = "like:" + cleanId
    sortingOverridden = false
    sorting = "relevance"
    colorFilter = ""
    ratio = ""
    minResolution = ""
    const started = search(1)
    if (started) {
      statusMessage = "Finding wallpapers similar to " + cleanId + "..."
    }
    return started
  }

  function cancelDownload() {
    if (!downloadProc.running) return false
    downloadProc.running = false
    downloadingId = ""
    statusMessage = "Download cancelled"
    errorMessage = ""
    return true
  }

  function resetFilters() {
    catGeneral = true
    catAnime = true
    catPeople = true
    puritySfw = true
    puritySketchy = false
    purityNsfw = false
    sortingOverridden = false
    sortOrder = "desc"
    topRange = "1M"
    ratio = "landscape"
    minResolution = ""
    colorFilter = ""
    hideAiArt = false
    const q = String(query || "").trim()
    sorting = q ? "relevance" : "date_added"
    if (hasSearched) search(1)
  }

  function _buildSearchCommand(url) {
    return [
      "sh", "-c",
      "cbin=\"$1\"; url=\"$2\"; keyfile=\"$3\"; "
      + "if [ -n \"$keyfile\" ] && [ -r \"$keyfile\" ]; then "
      + "key=$(tr -d '\\r\\n' < \"$keyfile\"); "
      + "if [ -n \"$key\" ]; then "
      + "printf 'X-API-Key: %s\\n' \"$key\" | \"$cbin\" -sS --max-time 15 -H @- -w '\\n__HTTP__%{http_code}' \"$url\"; "
      + "exit $?; "
      + "fi; fi; "
      + "exec \"$cbin\" -sS --max-time 15 -w '\\n__HTTP__%{http_code}' \"$url\"",
      "sh",
      curlBin,
      url,
      apiKeyFile
    ]
  }

  function search(page, append) {
    const targetPage = Math.max(1, Number(page) || 1)
    const shouldAppend = append === true && targetPage > 1
    if (searchProc.running) {
      if (shouldAppend) return false
      searchProc.running = false
    }
    const q = String(query || "").trim()
    if (!sortingOverridden) {
      sorting = q ? "relevance" : "date_added"
    }
    loading = true
    _pendingRandomApply = false
    errorMessage = ""
    statusMessage = ""
    const url = _buildSearchUrl(targetPage, "")
    _searchGen += 1
    searchProc.gen = _searchGen
    searchProc.requestedPage = targetPage
    searchProc.append = shouldAppend
    searchProc.command = _buildSearchCommand(url)
    searchProc.running = true
    return true
  }

  function randomAndApply() {
    if (searchProc.running || downloadProc.running) return false
    loading = true
    _pendingRandomApply = true
    errorMessage = ""
    statusMessage = "Finding a random wallpaper..."
    const url = _buildSearchUrl(1, "random")
    _searchGen += 1
    searchProc.gen = _searchGen
    searchProc.requestedPage = 1
    searchProc.append = false
    searchProc.command = _buildSearchCommand(url)
    searchProc.running = true
    return true
  }

  function loadMore() {
    if (loading || !hasMore || !hasSearched) return false
    return search(currentPage + 1, true)
  }

  function downloadAndApply(item) {
    if (!item || !item.id || !item.path) return false
    const existing = WallpaperService.pathForWallhavenId(item.id)
    if (existing) {
      errorMessage = ""
      statusMessage = "Applied " + item.id
      WallpaperService.applyWallpaper(existing)
      return true
    }
    if (downloadProc.running) return false
    const filename = _safeFilename(item)
    if (!filename) {
      errorMessage = "Invalid Wallhaven image ID"
      return false
    }
    const targetPath = wallhavenDir.replace(/\/+$/, "") + "/" + filename
    downloadingId = String(item.id)
    errorMessage = ""
    statusMessage = "Downloading " + item.id + "..."
    downloadProc.targetId = String(item.id)
    downloadProc.targetPath = targetPath
    downloadProc.command = [
      "sh", "-c",
      "cbin=\"$1\"; dest=\"$2\"; out=\"$3\"; url=\"$4\"; "
      + "mkdir -p \"$dest\" || exit 1; "
      + "tmp=\"$out.part\"; "
      + "trap 'rm -f \"$tmp\"' EXIT; "
      + "\"$cbin\" -fsSL --max-time 30 -o \"$tmp\" \"$url\" || exit $?; "
      + "mv -f \"$tmp\" \"$out\" && printf '%s\\n' \"$out\"",
      "sh",
      curlBin,
      wallhavenDir,
      targetPath,
      String(item.path)
    ]
    downloadProc.running = true
    return true
  }

  readonly property Process _searchProc: Process {
    id: searchProc
    property int gen: 0
    property int requestedPage: 1
    property bool append: false
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (searchProc.gen !== root._searchGen) return
        const raw = String(text || "")
        const markerIdx = raw.lastIndexOf("\n__HTTP__")
        let body = raw
        let httpCode = 0
        if (markerIdx >= 0) {
          body = raw.slice(0, markerIdx)
          httpCode = parseInt(raw.slice(markerIdx + 9).trim(), 10) || 0
        }
        if (httpCode === 429) {
          root.errorMessage = "Wallhaven rate limit reached (HTTP 429). Wait a moment and try again."
          root.statusMessage = ""
          root._pendingRandomApply = false
          return
        }
        if (httpCode === 0) {
          root.errorMessage = "Could not reach Wallhaven. Check your internet connection."
          root.statusMessage = ""
          root._pendingRandomApply = false
          return
        }
        if (httpCode < 200 || httpCode >= 300) {
          root.errorMessage = "Wallhaven request failed (HTTP " + httpCode + ")."
          root.statusMessage = ""
          root._pendingRandomApply = false
          return
        }
        let parsed = null
        try {
          parsed = JSON.parse(body)
        } catch (e) {
          root.errorMessage = "Unexpected response from Wallhaven."
          root.statusMessage = ""
          root._pendingRandomApply = false
          return
        }
        const data = Array.isArray(parsed.data) ? parsed.data : []
        const meta = parsed.meta || {}
        const mapped = []
        for (let i = 0; i < data.length; i++) {
          const entry = data[i]
          if (!entry || !entry.id || !entry.path) continue
          const thumbs = entry.thumbs || {}
          mapped.push({
            id: String(entry.id),
            url: String(entry.url || ""),
            path: String(entry.path),
            thumb: String(thumbs.small || thumbs.large || thumbs.original || entry.path),
            resolution: String(entry.resolution || ""),
            fileType: String(entry.file_type || ""),
            category: String(entry.category || ""),
            fileSize: Number(entry.file_size || 0)
          })
        }
        if (root._pendingRandomApply) {
          root._pendingRandomApply = false
          if (mapped.length === 0) {
            root.errorMessage = "No matching wallpapers found on Wallhaven."
            root.statusMessage = ""
            return
          }
          root.downloadAndApply(mapped[0])
          return
        }
        if (searchProc.append) {
          const seen = {}
          const merged = root.results.slice()
          for (let j = 0; j < merged.length; j++) {
            seen[merged[j].id] = true
          }
          const added = []
          for (let k = 0; k < mapped.length; k++) {
            const item = mapped[k]
            if (seen[item.id]) continue
            seen[item.id] = true
            merged.push(item)
            added.push(item)
          }
          root.results = merged
          root.resultsAppended(added)
        } else {
          root.results = mapped
          root.resultsReset()
        }
        root.currentPage = Number(meta.current_page || searchProc.requestedPage || 1)
        root.lastPage = Math.max(1, Number(meta.last_page || 1))
        root.totalResults = Number(meta.total || root.results.length)
        root.hasSearched = true
        root.errorMessage = ""
        root.statusMessage = root.results.length === 0 ? "No wallpapers matched your filters." : ""
      }
    }
    onExited: function(exitCode) {
      if (searchProc.gen !== root._searchGen) return
      root.loading = false
      if (exitCode !== 0 && root.errorMessage === "") {
        root.errorMessage = "Could not reach Wallhaven. Check your internet connection."
        root.statusMessage = ""
        root._pendingRandomApply = false
      }
    }
  }

  readonly property Process _downloadProc: Process {
    id: downloadProc
    property string targetId: ""
    property string targetPath: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const saved = String(text || "").trim()
        if (saved) {
          root.statusMessage = "Applied " + downloadProc.targetId
          root.errorMessage = ""
          WallpaperService.applyWallpaper(saved)
          WallpaperService.refreshWallpapers()
        }
      }
    }
    onExited: function(exitCode) {
      const failedId = downloadProc.targetId
      if (exitCode !== 0 && root.downloadingId !== "") {
        root.errorMessage = "Failed to download " + (failedId || "wallpaper") + "."
        root.statusMessage = ""
      }
      root.downloadingId = ""
    }
  }
}
