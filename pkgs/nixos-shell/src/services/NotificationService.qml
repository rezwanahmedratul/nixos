pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import "internal"
import "internal/NotificationSecurity.js" as Security
import "internal/NotificationMarkup.js" as Markup
import "internal/NotificationDetect.js" as Detect
import "internal/NotificationLayout.js" as Layout
import "internal/NotificationLogic.js" as Logic

QtObject {
  id: root

  readonly property int maxHistory: Logic.MAX_HISTORY
  readonly property int maxLiveNotifications: Logic.MAX_LIVE
  readonly property int safetyHoldMs: Logic.SAFETY_HOLD_MS
  readonly property int keyboardIdleMs: Logic.KEYBOARD_IDLE_MS
  readonly property int otpClearMs: Logic.OTP_CLEAR_MS

  property int _nextInternalId: 1
  // Live Notification QObjects live strictly in _liveRefs, NEVER inside ListModel.
  property var _liveRefs: ({})
  property int liveRevision: 0
  property var _actionsById: ({})
  property var _liveOrder: [] // oldest-first internal notifIds across visible + held
  property var _recentSnapshots: [] // plain snapshots for duplicate burst detection
  property var _heldQueue: [] // plain snapshots waiting while deck is hovered / keyboard-focused
  property var _heldIds: ({}) // notifId -> true

  // Deck state & pinning
  property string pinnedScreenName: ""
  property bool deckPointerIn: false
  property bool deckExpanded: false
  property string openDeckKey: ""
  property var cardHeights: ({})
  property var cardWidths: ({})
  property int layoutRevision: 0

  // Keyboard toast mode (never steals focus on arrival)
  property bool keyboardMode: false
  property int keyboardNotifId: -1

  // Fullscreen tracking (Hyprland mode bit 2: fullscreen & 2)
  property int hyprRevision: 0

  // OTP clipboard auto-clear
  property string _secretHeld: ""
  property var _copiedCodeMap: ({}) // notifId -> code copied for feedback

  // Persistent DND state
  readonly property string dndStatePath: RuntimeState.notificationsJsonPath
  property bool _dndLoaded: false
  property int _dndPendingWrites: 0
  readonly property bool _dndWriting: _dndPendingWrites > 0

  readonly property ListModel historyModel: ListModel {}
  readonly property ListModel toastsModel: ListModel {}

  readonly property int historyCount: historyModel.count
  readonly property int toastCount: toastsModel.count
  readonly property int heldCount: _heldQueue.length
  readonly property int liveCount: _liveOrder.length

  readonly property bool hasReplyToast: {
    void toastsModel.count
    for (let i = 0; i < toastsModel.count; i++) {
      const row = toastsModel.get(i)
      if (row && row.hasReply) return true
    }
    return false
  }

  readonly property var deckLayout: {
    void toastsModel.count
    void root.deckExpanded
    void root.openDeckKey
    void root.layoutRevision
    const rows = []
    for (let i = 0; i < toastsModel.count; i++) {
      const row = toastsModel.get(i)
      if (!row) continue
      rows.push({
        key: String(row.notifId),
        notifId: row.notifId,
        groupKey: String(row.groupKey || ""),
        appName: String(row.appName || ""),
        source: String(row.source || "")
      })
    }
    return Layout.compute(rows, {
      expanded: root.deckExpanded,
      openDeck: root.openDeckKey,
      gap: 6,
      deckGap: 12,
      heightOf: function(k) {
        const h = Number(root.cardHeights[k])
        return isFinite(h) && h > 0 ? h : 92
      },
      widthOf: function(k) {
        const w = Number(root.cardWidths[k])
        return isFinite(w) && w > 0 ? w : 344
      }
    })
  }

  // -------------------------------------------------------------- helpers
  function _formatTime(ts) {
    const d = new Date(ts)
    let h = d.getHours()
    const ampm = h >= 12 ? "PM" : "AM"
    h = h % 12
    if (h === 0) h = 12
    const mm = String(d.getMinutes()).padStart(2, "0")
    return h + ":" + mm + " " + ampm
  }

  function _urgencyValue(u) {
    if (u === NotificationUrgency.Low) return 0
    if (u === NotificationUrgency.Critical) return 2
    return 1
  }

  function _timeoutFor(urgencyVal, requestedMs) {
    if (urgencyVal === 2) return 0
    const ms = Number(requestedMs || 0)
    if (isFinite(ms) && ms > 0) return Math.max(2500, Math.min(15000, Math.round(ms)))
    return urgencyVal === 0 ? 4000 : 5500
  }

  function _isTransient(notif) {
    if (!notif) return false
    if (notif.transient) return true
    try {
      if (notif.hints && (notif.hints["transient"] === true || notif.hints["transient"] === 1)) return true
    } catch (e) {}
    return false
  }

  function _findIndexById(model, notifId) {
    for (let i = 0; i < model.count; i++) {
      const row = model.get(i)
      if (row && row.notifId === notifId) return i
    }
    return -1
  }

  function _removeByIdFromModel(model, notifId) {
    for (let i = model.count - 1; i >= 0; i--) {
      const row = model.get(i)
      if (row && row.notifId === notifId) {
        model.remove(i)
      }
    }
  }

  function _hasReplyFor(notif) {
    if (!notif) return false
    try {
      return Boolean(notif.hasInlineReply)
    } catch (e) {}
    return false
  }

  function _releaseLiveRef(notifId, mode) {
    const live = _liveRefs[notifId]
    if (!live) return
    delete _liveRefs[notifId]
    liveRevision += 1
    try {
      if (mode === "expire") live.expire()
      else if (mode === "dismiss") live.dismiss()
      else live.tracked = false
    } catch (e) {}
  }

  function _isLiveReplyable(notifId) {
    const live = _liveRefs[notifId]
    return Boolean(live && typeof live.sendInlineReply === "function")
  }

  function _actionsArrayFor(notif) {
    const out = []
    if (!notif || !notif.actions) return out
    for (let i = 0; i < notif.actions.length; i++) {
      if (notif.actions[i]) out.push(notif.actions[i])
    }
    return out
  }

  function _actionsJsonFor(actionsArr) {
    if (!Array.isArray(actionsArr) || actionsArr.length === 0) return "[]"
    const list = []
    for (let i = 0; i < actionsArr.length && list.length < Security.MAX_ACTIONS; i++) {
      const a = actionsArr[i]
      if (!a) continue
      list.push({
        identifier: Security.bounded(String(a.identifier || ""), Security.MAX_ACTION_ID),
        text: Security.bounded(String(a.text || a.identifier || "Open"), Security.MAX_ACTION_LABEL)
      })
    }
    return JSON.stringify(list)
  }

  function _safeImageFor(rawImage) {
    const img = Security.bounded(String(rawImage || ""), 1024)
    if (!img) return { image: "", namedIcon: "" }
    if (/^image:\/\/qsimage\/[0-9]+\/[0-9]+$/.test(img)) {
      return { image: img, namedIcon: "" }
    }
    if (img.indexOf("image://icon/") === 0 && !/^image:\/\/icon\/(?:\/|file:)/i.test(img)) {
      const named = img.slice("image://icon/".length)
      return { image: "", namedIcon: /^[a-zA-Z0-9_.-]{1,256}$/.test(named) ? named : "" }
    }
    const localPath = Security.localImagePath(img)
    return { image: localPath ? Security.localImageUrl(localPath) : "", namedIcon: "" }
  }

  function parseActions(actionsJson) {
    try {
      const parsed = JSON.parse(actionsJson || "[]")
      return Array.isArray(parsed) ? parsed : []
    } catch (e) {
      return []
    }
  }

  // Ordered buttons drawn on a card & bound to keys 1..9: OTP copy first, then sender actions.
  function deedsFor(notifId, codesStr, actionsJson) {
    return Logic.deedsFor({ codes: codesStr }, parseActions(actionsJson))
  }

  function openLink(rawUrl) {
    const safe = Security.safeExternalUrl(String(rawUrl || ""))
    if (!safe) return false
    try {
      return Qt.openUrlExternally(safe)
    } catch (e) {
      return false
    }
  }

  function _makePlainEntry(opts) {
    const rawApp = Security.bounded(String(opts.appName || "System"), Security.MAX_APP_NAME)
    const rawSummary = Security.bounded(String(opts.summary || ""), Security.MAX_SUMMARY)
    const rawBody = Security.bounded(String(opts.body || ""), Security.MAX_BODY)
    const plainBody = opts.plainBody === true
    const identified = plainBody
      ? { source: rawApp, body: rawBody, summary: rawSummary }
      : Markup.identify({ app: rawApp, summary: rawSummary, body: rawBody })
    const found = plainBody ? { code: "", codes: "", link: "" } : Detect.scan(identified.summary, identified.body)
    const bodyRich = plainBody
      ? Markup.escapeAll(identified.body).replace(/\r?\n/g, "<br/>")
      : Markup.render(identified.body)
    const bodyLine = plainBody
      ? identified.body.replace(/\s+/g, " ").trim()
      : Markup.oneLine(identified.body)
    const id = Number(opts.notifId || 0)
    const groupKey = Markup.regroup({
      app: rawApp,
      source: identified.source,
      notifId: id
    })
    const safeImg = _safeImageFor(opts.image)
    const rawIcon = String(opts.appIcon || safeImg.namedIcon || "")
    const appIcon = /^[a-zA-Z0-9_.-]{1,256}$/.test(rawIcon) ? rawIcon : ""
    const ts = Number(opts.timestamp || Date.now())

    return {
      notifId: id,
      originalId: Number(opts.originalId || 0),
      groupKey: String(groupKey),
      appName: rawApp,
      appIcon: appIcon,
      source: Security.bounded(String(identified.source || rawApp), Security.MAX_SOURCE),
      summary: identified.summary,
      body: identified.body,
      bodyRich: String(bodyRich || ""),
      bodyLine: String(bodyLine || ""),
      image: safeImg.image,
      urgency: Number(opts.urgency !== undefined ? opts.urgency : 1),
      timeoutMs: Number(opts.timeoutMs !== undefined ? opts.timeoutMs : 5500),
      timestamp: ts,
      timeLabel: _formatTime(ts),
      actionsJson: String(opts.actionsJson || "[]"),
      progress: Number(opts.progress !== undefined ? opts.progress : -1),
      hasReply: Boolean(opts.hasReply),
      code: String(found.code || ""),
      codes: String(found.codes || ""),
      link: Security.safeHttpUrl(String(found.link || ""))
    }
  }

  function _updateModelRow(model, idx, entry) {
    if (idx < 0 || idx >= model.count) return
    const current = model.get(idx)
    if (!current) return
    for (const key in entry) {
      if (!Object.prototype.hasOwnProperty.call(entry, key)) continue
      if (current[key] !== entry[key]) {
        model.setProperty(idx, key, entry[key])
      }
    }
  }

  function _trimHistory() {
    while (historyModel.count > maxHistory) {
      const last = historyModel.get(historyModel.count - 1)
      if (last && _findIndexById(toastsModel, last.notifId) < 0 && !_heldIds[last.notifId]) {
        const id = last.notifId
        delete _actionsById[id]
        _untrackLiveId(id)
        _releaseLiveRef(id, "expire")
      }
      historyModel.remove(historyModel.count - 1)
    }
  }

  function _pruneRecentSnapshots(now) {
    const cutoff = now - Logic.DUPLICATE_WINDOW_MS * 2
    const next = []
    for (let i = 0; i < _recentSnapshots.length; i++) {
      if (_recentSnapshots[i] && _recentSnapshots[i].timestamp >= cutoff) {
        next.push(_recentSnapshots[i])
      }
    }
    _recentSnapshots = next
  }

  function _trackLiveId(notifId) {
    if (_liveOrder.indexOf(notifId) >= 0) return
    const next = _liveOrder.concat([notifId])
    while (next.length > maxLiveNotifications) {
      const evictedId = next.shift()
      _evictLiveId(evictedId)
    }
    _liveOrder = next
  }

  function _untrackLiveId(notifId) {
    const idx = _liveOrder.indexOf(notifId)
    if (idx < 0) return
    const next = _liveOrder.slice()
    next.splice(idx, 1)
    _liveOrder = next
  }

  function _evictLiveId(notifId) {
    _removeByIdFromModel(toastsModel, notifId)
    _removeHeld(notifId)
    _releaseLiveRef(notifId, "untrack")
    delete _actionsById[notifId]
    _dropCardMetrics(notifId)
  }

  function _removeHeld(notifId) {
    if (!_heldIds[notifId]) return
    const nextIds = Object.assign({}, _heldIds)
    delete nextIds[notifId]
    _heldIds = nextIds
    const next = []
    for (let i = 0; i < _heldQueue.length; i++) {
      if (_heldQueue[i] && _heldQueue[i].notifId !== notifId) next.push(_heldQueue[i])
    }
    _heldQueue = next
  }

  function _updateHeld(notifId, entry) {
    if (!_heldIds[notifId]) return false
    const next = _heldQueue.slice()
    for (let i = 0; i < next.length; i++) {
      if (next[i] && next[i].notifId === notifId) {
        next[i] = entry
        _heldQueue = next
        return true
      }
    }
    return false
  }

  function _dropCardMetrics(notifId) {
    const k = String(notifId)
    if (cardHeights[k] === undefined && cardWidths[k] === undefined) return
    const nh = Object.assign({}, cardHeights)
    const nw = Object.assign({}, cardWidths)
    delete nh[k]
    delete nw[k]
    cardHeights = nh
    cardWidths = nw
    layoutRevision += 1
  }

  function reportCardSize(notifId, w, h) {
    const k = String(notifId)
    const nwVal = Math.round(Number(w || 0))
    const nhVal = Math.round(Number(h || 0))
    if (!isFinite(nwVal) || !isFinite(nhVal) || nwVal <= 0 || nhVal <= 0) return
    const prevH = Number(cardHeights[k] || 0)
    const prevW = Number(cardWidths[k] || 0)
    if (Math.abs(prevH - nhVal) < 1 && Math.abs(prevW - nwVal) < 1) return
    const nextH = Object.assign({}, cardHeights)
    const nextW = Object.assign({}, cardWidths)
    nextH[k] = nhVal
    nextW[k] = nwVal
    cardHeights = nextH
    cardWidths = nextW
    layoutRevision += 1
  }

  // ------------------------------------------------------- output pinning
  function _ensurePinnedScreen() {
    if (pinnedScreenName !== "") return
    const screen = HyprlandService.focusedOutput
    if (screen && screen.name) {
      pinnedScreenName = String(screen.name)
    }
  }

  function _clearPinnedIfEmpty() {
    if (toastsModel.count === 0 && _heldQueue.length === 0) {
      pinnedScreenName = ""
      deckPointerIn = false
      deckExpanded = false
      openDeckKey = ""
      if (keyboardMode) stopKeyboard()
    }
  }

  function isTargetScreen(screen) {
    if (!screen) return false
    if (pinnedScreenName !== "") {
      return String(screen.name || "") === pinnedScreenName
    }
    return HyprlandService.isFocusedScreen(screen)
  }

  // ------------------------------------------------------- fullscreen
  function isScreenFullscreen(screen) {
    void root.hyprRevision
    if (!screen || !Hyprland.monitorFor) return false
    const mon = Hyprland.monitorFor(screen)
    if (!mon) return false
    const wsToplevels = (mon.activeWorkspace && mon.activeWorkspace.toplevels && mon.activeWorkspace.toplevels.values)
      ? mon.activeWorkspace.toplevels.values
      : []
    const allToplevels = (Hyprland.toplevels && Hyprland.toplevels.values)
      ? Hyprland.toplevels.values
      : []
    return Logic.isFullscreenOnMonitor(mon, wsToplevels, allToplevels)
  }

  function _isTargetOutputFullscreen() {
    const screens = Quickshell.screens
    if (!screens || screens.length === 0) return false
    for (let i = 0; i < screens.length; i++) {
      if (root.isTargetScreen(screens[i])) return root.isScreenFullscreen(screens[i])
    }
    return false
  }

  readonly property Connections _hyprConn: Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!event) return
      switch (event.name) {
        case "fullscreen":
        case "openwindow":
        case "closewindow":
        case "movewindowv2":
        case "activewindowv2":
        case "workspacev2":
        case "focusedmonv2":
        case "changefloatingmode":
        case "activespecial":
        case "activespecialv2":
          _hyprRefreshTimer.restart()
          break
      }
    }
  }

  readonly property Timer _hyprRefreshTimer: Timer {
    id: _hyprRefreshTimer
    interval: 100
    onTriggered: {
      try {
        Hyprland.refreshMonitors()
        Hyprland.refreshWorkspaces()
        Hyprland.refreshToplevels()
      } catch (e) {}
      _hyprSettleTimer.restart()
    }
  }

  readonly property Timer _hyprSettleTimer: Timer {
    id: _hyprSettleTimer
    interval: 250
    onTriggered: root.hyprRevision += 1
  }

  // ------------------------------------------------------- hover & safety hold
  function isHoldingArrivals() {
    return (deckPointerIn || keyboardMode) && deckExpanded
  }

  function pointerEntered(deckKey) {
    _collapseGraceTimer.stop()
    deckPointerIn = true
    deckExpanded = true
    if (deckKey !== undefined) {
      openDeckKey = String(deckKey || "")
    }
  }

  function pointerLeft() {
    deckPointerIn = false
    if (keyboardMode) return
    _collapseGraceTimer.restart()
  }

  readonly property Timer _collapseGraceTimer: Timer {
    id: _collapseGraceTimer
    interval: 120
    onTriggered: {
      if (root.keyboardMode || root.deckPointerIn) return
      root.deckExpanded = false
      root.openDeckKey = ""
      root.releaseHeld()
    }
  }

  // Safety cap: a parked pointer can never silence incoming notifications forever.
  readonly property Timer _heldTooLongTimer: Timer {
    id: _heldTooLongTimer
    interval: root.safetyHoldMs
    running: root._heldQueue.length > 0
    onTriggered: root.releaseHeld()
  }

  function releaseHeld() {
    if (_heldQueue.length === 0) return
    const queue = _heldQueue
    _heldQueue = []
    _heldIds = ({})
    for (let i = 0; i < queue.length; i++) {
      const entry = queue[i]
      if (!entry) continue
      if (_findIndexById(toastsModel, entry.notifId) >= 0) continue
      _ensurePinnedScreen()
      toastsModel.insert(0, entry)
    }
    _syncKeyboardAfterChange()
  }

  // ------------------------------------------------------- keyboard mode
  readonly property Timer _keyboardIdleTimer: Timer {
    id: _keyboardIdleTimer
    interval: root.keyboardIdleMs
    onTriggered: root.stopKeyboard()
  }

  function _keyboardOrder() {
    const ord = deckLayout && Array.isArray(deckLayout.keyboardOrder) ? deckLayout.keyboardOrder : []
    return ord
  }

  function _selectKeyboardId(notifId) {
    const id = Number(notifId)
    const idx = _findIndexById(toastsModel, id)
    if (idx < 0) return false
    const row = toastsModel.get(idx)
    keyboardNotifId = id
    deckExpanded = true
    openDeckKey = row ? String(row.groupKey || "") : ""
    return true
  }

  function _syncKeyboardAfterChange() {
    if (!keyboardMode) return
    const ord = _keyboardOrder()
    if (ord.length === 0) {
      stopKeyboard()
      return
    }
    if (ord.indexOf(String(keyboardNotifId)) >= 0) return
    _selectKeyboardId(Number(ord[0]))
  }

  function startKeyboard() {
    const ord = _keyboardOrder()
    if (ord.length === 0) return false
    if (_isTargetOutputFullscreen()) return false
    keyboardMode = true
    const keepIdx = ord.indexOf(String(keyboardNotifId))
    _selectKeyboardId(Number(keepIdx >= 0 ? ord[keepIdx] : ord[0]))
    _keyboardIdleTimer.restart()
    return true
  }

  function stopKeyboard() {
    if (!keyboardMode) return false
    _keyboardIdleTimer.stop()
    keyboardMode = false
    keyboardNotifId = -1
    if (!deckPointerIn) {
      _collapseGraceTimer.restart()
    }
    return false
  }

  function toggleKeyboard() {
    return keyboardMode ? stopKeyboard() : startKeyboard()
  }

  function _moveKeyboard(delta) {
    const ord = _keyboardOrder()
    if (ord.length === 0) {
      stopKeyboard()
      return
    }
    const cur = ord.indexOf(String(keyboardNotifId))
    const nextIdx = Logic.nextKeyboardIndex(cur, ord.length, delta)
    if (nextIdx >= 0) {
      _selectKeyboardId(Number(ord[nextIdx]))
    }
  }

  function _invokeDeed(notifId, deedIndex) {
    const idx = _findIndexById(toastsModel, notifId)
    if (idx < 0) return false
    const row = toastsModel.get(idx)
    if (!row) return false
    const list = deedsFor(notifId, row.codes, row.actionsJson)
    const deed = list[deedIndex]
    if (!deed) return false
    if (deed.kind === "code") {
      copyCode(deed.value, notifId)
      return true
    }
    invokeAction(notifId, deed.value)
    return true
  }

  function keyboardPressed(key, text, shiftHeld) {
    if (!keyboardMode) return false
    _keyboardIdleTimer.restart()
    const selected = keyboardNotifId

    if (key === Qt.Key_Escape) {
      stopKeyboard()
      return true
    }
    if (key === Qt.Key_Down || key === Qt.Key_J || (key === Qt.Key_Tab && !shiftHeld)) {
      _moveKeyboard(1)
      return true
    }
    if (key === Qt.Key_Up || key === Qt.Key_K || key === Qt.Key_Backtab || (key === Qt.Key_Tab && shiftHeld)) {
      _moveKeyboard(-1)
      return true
    }
    if (key === Qt.Key_Delete || key === Qt.Key_Backspace) {
      if (selected >= 0) dismissToast(selected)
      return true
    }
    if (key === Qt.Key_Return || key === Qt.Key_Enter) {
      if (selected >= 0) {
        const idx = _findIndexById(toastsModel, selected)
        const row = idx >= 0 ? toastsModel.get(idx) : null
        if (row && row.code) {
          copyCode(row.code, selected)
        } else {
          invokeDefaultOrDismiss(selected)
        }
      }
      return true
    }
    const ch = String(text || "")
    if (/^[1-9]$/.test(ch)) {
      const deedIdx = parseInt(ch, 10) - 1
      if (selected >= 0) _invokeDeed(selected, deedIdx)
      return true
    }
    return false
  }

  // ------------------------------------------------------- OTP clipboard
  readonly property Process _clipProc: Process {
    id: _clipProc
    running: false
  }

  readonly property Process _clipReadProc: Process {
    id: _clipReadProc
    running: false
    command: ["wl-paste", "--no-newline"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const held = root._secretHeld
        root._secretHeld = ""
        if (held && String(text) === held) {
          _clipProc.running = false
          _clipProc.command = ["wl-copy", "--clear"]
          _clipProc.running = true
        }
      }
    }
  }

  readonly property Timer _secretClearTimer: Timer {
    id: _secretClearTimer
    interval: root.otpClearMs
    onTriggered: {
      if (!root._secretHeld) return
      _clipReadProc.running = false
      _clipReadProc.running = true
    }
  }

  readonly property Timer _copiedResetTimer: Timer {
    id: _copiedResetTimer
    interval: 1500
    onTriggered: root._copiedCodeMap = ({})
  }

  function isCodeCopied(notifId, code) {
    return _copiedCodeMap[String(notifId)] === String(code)
  }

  function copyCode(code, notifId) {
    const val = String(code || "").trim()
    if (!val || val.length > 64) return false
    _clipProc.running = false
    _clipProc.command = ["wl-copy", "--sensitive", "--", val]
    _clipProc.running = true
    _secretHeld = val
    _secretClearTimer.restart()

    const next = Object.assign({}, _copiedCodeMap)
    next[String(notifId)] = val
    _copiedCodeMap = next
    _copiedResetTimer.restart()
    return true
  }

  // ------------------------------------------------------- ingestion & live watching
  function _buildSnapshotFor(notif, id) {
    const actionsArr = _actionsArrayFor(notif)
    _actionsById[id] = actionsArr
    const urg = _urgencyValue(notif.urgency)
    let rawImage = ""
    try { rawImage = String(notif.image || "") } catch (e) {}
    let rawIcon = ""
    try { rawIcon = String(notif.appIcon || notif.desktopEntry || "") } catch (e) {}
    return _makePlainEntry({
      notifId: id,
      originalId: Number(notif.id || 0),
      appName: notif.appName || "System",
      appIcon: rawIcon,
      summary: notif.summary || "",
      body: notif.body || "",
      image: rawImage,
      urgency: urg,
      timeoutMs: _timeoutFor(urg, notif.expireTimeout),
      timestamp: Date.now(),
      actionsJson: _actionsJsonFor(actionsArr),
      progress: Logic.progressOf(notif.hints),
      hasReply: _hasReplyFor(notif),
      plainBody: false
    })
  }

  function _watchNotification(notif, id) {
    let queued = false
    const refresh = function() {
      if (!queued) return
      queued = false
      if (root._liveRefs[id] !== notif) return
      const updated = root._buildSnapshotFor(notif, id)
      const histIdx = root._findIndexById(root.historyModel, id)
      if (histIdx >= 0) {
        root._updateModelRow(root.historyModel, histIdx, updated)
      }
      const toastIdx = root._findIndexById(root.toastsModel, id)
      if (toastIdx >= 0) {
        root._updateModelRow(root.toastsModel, toastIdx, updated)
        return
      }
      if (root._updateHeld(id, updated)) {
        return
      }
    }
    const schedule = function() {
      if (queued || root._liveRefs[id] !== notif) return
      queued = true
      Qt.callLater(refresh)
    }

    notif.closed.connect(function() {
      if (root._liveRefs[id] !== notif) return
      delete root._liveRefs[id]
      root.liveRevision += 1
      delete root._actionsById[id]
      root._untrackLiveId(id)
      root._removeHeld(id)
      root._removeByIdFromModel(root.toastsModel, id)
      root._dropCardMetrics(id)
      root._syncKeyboardAfterChange()
      root._clearPinnedIfEmpty()
    })

    const signals = [
      notif.summaryChanged, notif.bodyChanged, notif.appNameChanged,
      notif.appIconChanged, notif.imageChanged, notif.urgencyChanged,
      notif.expireTimeoutChanged, notif.hintsChanged, notif.actionsChanged
    ]
    for (let i = 0; i < signals.length; i++) {
      if (signals[i] && typeof signals[i].connect === "function") {
        signals[i].connect(schedule)
      }
    }
  }

  function _deliverEntry(entry, isTransient, isLiveObject, notifObj) {
    const id = entry.notifId
    const now = entry.timestamp

    _pruneRecentSnapshots(now)
    _recentSnapshots = _recentSnapshots.concat([entry])

    if (!isTransient) {
      historyModel.insert(0, entry)
      _trimHistory()
    }

    const suppress = (ShellState.dndEnabled || _isTargetOutputFullscreen()) && entry.urgency !== 2
    if (suppress) {
      if (isTransient && isLiveObject && notifObj) {
        delete _liveRefs[id]
        delete _actionsById[id]
        try { notifObj.tracked = false } catch (e) {}
      }
      return id
    }

    _trackLiveId(id)
    if (isHoldingArrivals()) {
      const nextIds = Object.assign({}, _heldIds)
      nextIds[id] = true
      _heldIds = nextIds
      _heldQueue = _heldQueue.concat([entry])
      return id
    }

    _ensurePinnedScreen()
    toastsModel.insert(0, entry)
    _syncKeyboardAfterChange()
    return id
  }

  function handleNotification(notif) {
    if (!notif) return
    const hints = notif.hints || null

    // If the same QObject arrived again (replaces_id reuse), update in place.
    for (const existingKey in _liveRefs) {
      if (_liveRefs[existingKey] === notif) {
        const existingId = Number(existingKey)
        const updated = _buildSnapshotFor(notif, existingId)
        const hIdx = _findIndexById(historyModel, existingId)
        if (hIdx >= 0) _updateModelRow(historyModel, hIdx, updated)
        const tIdx = _findIndexById(toastsModel, existingId)
        if (tIdx >= 0) _updateModelRow(toastsModel, tIdx, updated)
        else _updateHeld(existingId, updated)
        return
      }
    }

    // Drop orphaned progress updates whose target notification is gone.
    if (Logic.isOrphanedProgress(hints, false)) {
      try { notif.tracked = false } catch (e) {}
      return
    }

    const id = _nextInternalId
    const entry = _buildSnapshotFor(notif, id)

    // Deduplicate simultaneous bursts (e.g. multi-tab browser notifications).
    _pruneRecentSnapshots(entry.timestamp)
    if (Logic.isDuplicate(entry, _recentSnapshots, Logic.DUPLICATE_WINDOW_MS)) {
      delete _actionsById[id]
      try { notif.tracked = false } catch (e) {}
      return
    }

    _nextInternalId += 1
    notif.tracked = true
    _liveRefs[id] = notif
    _watchNotification(notif, id)
    _deliverEntry(entry, _isTransient(notif), true, notif)
  }

  function pushSynthetic(summaryText, bodyText, appNameText, urgencyOverride) {
    const id = _nextInternalId
    const urgNum = Number(urgencyOverride)
    const urgency = (isFinite(urgNum) && urgNum >= 0 && urgNum <= 2) ? Math.floor(urgNum) : 1
    const entry = _makePlainEntry({
      notifId: id,
      originalId: 0,
      appName: appNameText || "Desktop Shell",
      appIcon: "",
      summary: summaryText || "",
      body: bodyText || "",
      image: "",
      urgency: urgency,
      timeoutMs: urgency === 2 ? 0 : 5500,
      timestamp: Date.now(),
      actionsJson: "[]",
      progress: -1,
      hasReply: false,
      plainBody: false
    })

    _pruneRecentSnapshots(entry.timestamp)
    if (Logic.isDuplicate(entry, _recentSnapshots, Logic.DUPLICATE_WINDOW_MS)) {
      return -1
    }

    _nextInternalId += 1
    return _deliverEntry(entry, false, false, null)
  }

  // ------------------------------------------------------- dismissal & actions
  function dismissToast(notifId) {
    _removeHeld(notifId)
    _removeByIdFromModel(toastsModel, notifId)
    _untrackLiveId(notifId)
    _dropCardMetrics(notifId)
    _releaseLiveRef(notifId, "dismiss")
    _syncKeyboardAfterChange()
    _clearPinnedIfEmpty()
  }

  function expireToast(notifId) {
    _removeHeld(notifId)
    _removeByIdFromModel(toastsModel, notifId)
    _dropCardMetrics(notifId)
    // Keep the live Notification ref alive while its card remains in history
    // so inline replies from the notification panel still work after timeout.
    if (_findIndexById(historyModel, notifId) < 0) {
      _untrackLiveId(notifId)
      _releaseLiveRef(notifId, "expire")
    }
    _syncKeyboardAfterChange()
    _clearPinnedIfEmpty()
  }

  function dismissHistoryItem(notifId) {
    _removeByIdFromModel(historyModel, notifId)
    delete _actionsById[notifId]
    dismissToast(notifId)
  }

  function invokeAction(notifId, identifier) {
    const actions = _actionsById[notifId]
    if (actions) {
      for (let i = 0; i < actions.length; i++) {
        const a = actions[i]
        if (a && (!identifier || String(a.identifier) === String(identifier))) {
          try { a.invoke() } catch (e) {}
          break
        }
      }
    }
    dismissToast(notifId)
  }

  function invokeDefaultOrDismiss(notifId) {
    const actions = _actionsById[notifId]
    if (actions && actions.length > 0) {
      invokeAction(notifId, actions[0].identifier)
    } else {
      dismissToast(notifId)
    }
  }

  function dismissAllToasts() {
    const heldCopy = _heldQueue.slice()
    _heldQueue = []
    _heldIds = ({})
    for (let h = 0; h < heldCopy.length; h++) {
      const hid = heldCopy[h] ? heldCopy[h].notifId : -1
      if (hid >= 0) {
        _untrackLiveId(hid)
        _dropCardMetrics(hid)
        _releaseLiveRef(hid, "dismiss")
      }
    }
    while (toastsModel.count > 0) {
      const row = toastsModel.get(0)
      if (!row) {
        toastsModel.remove(0)
        continue
      }
      const id = row.notifId
      toastsModel.remove(0)
      _untrackLiveId(id)
      _dropCardMetrics(id)
      _releaseLiveRef(id, "dismiss")
    }
    _clearPinnedIfEmpty()
  }

  function invokeInlineReply(notifId, replyText) {
    const msg = String(replyText || "").trim()
    if (!msg) return false
    const live = _liveRefs[notifId]
    if (live && typeof live.sendInlineReply === "function") {
      try {
        live.sendInlineReply(msg)
        dismissToast(notifId)
        return true
      } catch (e) {}
    }
    return false
  }

  function dismissAppGroup(appName) {
    const target = String(appName || "")
    for (let i = historyModel.count - 1; i >= 0; i--) {
      const row = historyModel.get(i)
      if (row && String(row.appName || "System") === target) {
        const id = row.notifId
        historyModel.remove(i)
        delete _actionsById[id]
        dismissToast(id)
      }
    }
  }

  // ------------------------------------------------------- history grouping
  function _bucketFor(ts) {
    const now = Date.now()
    const ageMs = Math.max(0, now - Number(ts || now))
    if (ageMs < 5 * 60 * 1000) return "New"
    const dNow = new Date(now)
    const dTs = new Date(Number(ts || now))
    if (dNow.getFullYear() === dTs.getFullYear()
        && dNow.getMonth() === dTs.getMonth()
        && dNow.getDate() === dTs.getDate()) {
      return "Earlier today"
    }
    return "Earlier"
  }

  function _relativeAge(ts) {
    const ageSec = Math.max(0, Math.floor((Date.now() - Number(ts || Date.now())) / 1000))
    if (ageSec < 60) return "now"
    const m = Math.floor(ageSec / 60)
    if (m < 60) return m + "m"
    const h = Math.floor(m / 60)
    if (h < 24) return h + "h"
    return Math.floor(h / 24) + "d"
  }

  function groupHistory() {
    const byApp = ({})
    const order = []
    for (let i = 0; i < historyModel.count; i++) {
      const row = historyModel.get(i)
      if (!row) continue
      const app = String(row.appName || "System")
      const ts = Number(row.timestamp || Date.now())
      const copy = {
        notifId: row.notifId,
        appName: app,
        appIcon: String(row.appIcon || ""),
        source: String(row.source || app),
        image: String(row.image || ""),
        summary: String(row.summary || ""),
        body: String(row.body || ""),
        bodyRich: String(row.bodyRich || ""),
        bodyLine: String(row.bodyLine || ""),
        urgency: row.urgency,
        timestamp: ts,
        timeLabel: String(row.timeLabel || ""),
        ageLabel: _relativeAge(ts),
        bucket: _bucketFor(ts),
        actionsJson: String(row.actionsJson || "[]"),
        progress: row.progress !== undefined ? row.progress : -1,
        hasReply: Boolean(row.hasReply && root._isLiveReplyable(row.notifId)),
        code: String(row.code || ""),
        codes: String(row.codes || ""),
        link: String(row.link || "")
      }
      if (!byApp[app]) {
        byApp[app] = {
          appName: app,
          appIcon: copy.appIcon,
          image: copy.image,
          bucket: copy.bucket,
          items: [],
          latestSummary: copy.summary,
          latestTime: copy.ageLabel
        }
        order.push(app)
      }
      byApp[app].items.push(copy)
    }
    const groups = []
    for (let j = 0; j < order.length; j++) {
      groups.push(byApp[order[j]])
    }
    return groups
  }

  function groupHistoryByBucket() {
    const all = groupHistory()
    const bucketNames = ["New", "Earlier today", "Earlier"]
    const buckets = ({ "New": [], "Earlier today": [], "Earlier": [] })
    for (let i = 0; i < all.length; i++) {
      const g = all[i]
      const b = buckets[g.bucket] ? g.bucket : "Earlier"
      buckets[b].push(g)
    }
    const out = []
    for (let k = 0; k < bucketNames.length; k++) {
      const name = bucketNames[k]
      if (buckets[name].length > 0) {
        out.push({ label: name, isNew: name === "New", groups: buckets[name] })
      }
    }
    return out
  }

  readonly property int uniqueAppCount: groupHistory().length

  function clearHistory() {
    historyModel.clear()
    const activeIds = ({})
    for (let i = 0; i < toastsModel.count; i++) {
      const row = toastsModel.get(i)
      if (row) activeIds[row.notifId] = true
    }
    for (const hid in _heldIds) {
      if (_heldIds[hid]) activeIds[hid] = true
    }
    const nextActions = ({})
    for (const key in _actionsById) {
      if (Object.prototype.hasOwnProperty.call(_actionsById, key) && activeIds[key]) {
        nextActions[key] = _actionsById[key]
      }
    }
    _actionsById = nextActions
    for (const refKey in _liveRefs) {
      if (Object.prototype.hasOwnProperty.call(_liveRefs, refKey) && !activeIds[refKey]) {
        const id = Number(refKey)
        _untrackLiveId(id)
        _releaseLiveRef(id, "dismiss")
      }
    }
  }

  // ------------------------------------------------------- persistent DND
  function _persistDndState() {
    if (!_dndLoaded) return
    _dndPendingWrites += 1
    const payload = Logic.serializeDndState(ShellState.dndEnabled)
    RuntimeState.writeAtomic(dndStatePath, payload, function() {
      root._dndPendingWrites = Math.max(0, root._dndPendingWrites - 1)
    })
  }

  readonly property Connections _dndConn: Connections {
    target: ShellState
    function onDndEnabledChanged() {
      root._persistDndState()
    }
  }

  readonly property FileView _dndFile: FileView {
    id: _dndFile
    path: root.dndStatePath
    preload: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      if (root._dndWriting) return
      const parsed = Logic.parseDndState(text())
      root._dndLoaded = false
      if (parsed) {
        ShellState.dndEnabled = parsed.dnd
      }
      root._dndLoaded = true
    }
    onLoadFailed: {
      root._dndLoaded = true
    }
  }

  // ------------------------------------------------------- status & IPC
  function statusJson() {
    return JSON.stringify({
      dnd: ShellState.dndEnabled,
      open: ShellState.notificationsOpen,
      historyCount: historyModel.count,
      toastCount: toastsModel.count,
      heldCount: _heldQueue.length,
      liveCount: _liveOrder.length,
      keyboardMode: keyboardMode,
      keyboardNotifId: keyboardNotifId,
      fullscreen: _isTargetOutputFullscreen(),
      pinnedScreen: pinnedScreenName
    })
  }

  readonly property NotificationServer _server: NotificationServer {
    keepOnReload: false
    imageSupported: true
    actionsSupported: true
    bodyMarkupSupported: true
    bodyHyperlinksSupported: true
    inlineReplySupported: StyleConfig.notificationsInlineReply
    persistenceSupported: false
    onNotification: function(notification) {
      root.handleNotification(notification)
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "notifications"

    function toggle(): bool { return ShellState.toggleNotifications() }
    function open(): bool {
      ShellState.closeTransientPopups("notifications")
      ShellState.openPopup("notifications")
      return true
    }
    function close(): bool {
      ShellState.closePopup("notifications")
      return false
    }
    function toggleDnd(): bool {
      ShellState.dndEnabled = !ShellState.dndEnabled
      return ShellState.dndEnabled
    }
    function toggleKeyboard(): bool {
      return root.toggleKeyboard()
    }
    function startKeyboard(): bool {
      return root.startKeyboard()
    }
    function stopKeyboard(): bool {
      return root.stopKeyboard()
    }
    function dismissAll(): string {
      root.dismissAllToasts()
      return "ok"
    }
    function clear(): string {
      root.clearHistory()
      return "ok"
    }
    function push(summary: string, body: string, appName: string): int {
      return root.pushSynthetic(summary, body, appName)
    }
    function status(): string {
      return root.statusJson()
    }
  }
}
