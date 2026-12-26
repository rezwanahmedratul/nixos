pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

QtObject {
  id: root

  readonly property int maxHistory: 50
  readonly property int maxToasts: 4

  property int _nextInternalId: 1
  property var _liveRefs: ({})
  property var _actionsById: ({})

  readonly property ListModel historyModel: ListModel {}
  readonly property ListModel toastsModel: ListModel {}

  readonly property int historyCount: historyModel.count
  readonly property int toastCount: toastsModel.count
  readonly property bool hasReplyToast: {
    void toastsModel.count
    for (let i = 0; i < toastsModel.count; i++) {
      const row = toastsModel.get(i)
      if (row && row.hasReply) return true
    }
    return false
  }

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
      if (notif.hints && notif.hints["transient"]) return true
    } catch (e) {}
    return false
  }

  function _removeByIdFromModel(model, notifId) {
    for (let i = model.count - 1; i >= 0; i--) {
      const row = model.get(i)
      if (row && row.notifId === notifId) {
        model.remove(i)
      }
    }
  }

  function _trimHistory() {
    while (historyModel.count > maxHistory) {
      const last = historyModel.get(historyModel.count - 1)
      if (last) {
        delete _actionsById[last.notifId]
      }
      historyModel.remove(historyModel.count - 1)
    }
  }

  function _trimToasts() {
    while (toastsModel.count > maxToasts) {
      toastsModel.remove(toastsModel.count - 1)
    }
  }

  function parseActions(actionsJson) {
    try {
      const parsed = JSON.parse(actionsJson || "[]")
      return Array.isArray(parsed) ? parsed : []
    } catch (e) {
      return []
    }
  }

  function _actionsJsonFor(notif) {
    if (!notif || !notif.actions) return "[]"
    const list = []
    for (let i = 0; i < notif.actions.length; i++) {
      const a = notif.actions[i]
      if (!a) continue
      list.push({ identifier: String(a.identifier || ""), text: String(a.text || a.identifier || "Open") })
    }
    return JSON.stringify(list)
  }

  function _progressFor(notif) {
    if (!notif) return -1
    try {
      if (notif.hints && notif.hints["value"] !== undefined) {
        const n = Number(notif.hints["value"])
        if (isFinite(n)) return Math.max(0, Math.min(100, Math.round(n)))
      }
    } catch (e) {}
    return -1
  }

  function _hasReplyFor(notif) {
    if (!notif) return false
    try {
      if (notif.hasInlineReply) return true
    } catch (e) {}
    if (notif.actions) {
      for (let i = 0; i < notif.actions.length; i++) {
        const a = notif.actions[i]
        if (!a) continue
        const id = String(a.identifier || "").toLowerCase()
        if (id === "inline-reply" || id === "reply") return true
      }
    }
    return false
  }

  function handleNotification(notif) {
    if (!notif) return
    notif.tracked = true

    const id = _nextInternalId
    _nextInternalId += 1
    _liveRefs[id] = notif

    const actionsArr = []
    if (notif.actions) {
      for (let i = 0; i < notif.actions.length; i++) {
        if (notif.actions[i]) actionsArr.push(notif.actions[i])
      }
    }
    _actionsById[id] = actionsArr

    notif.closed.connect(function() {
      if (root._liveRefs[id] === notif) {
        delete root._liveRefs[id]
      }
      delete root._actionsById[id]
      root._removeByIdFromModel(root.toastsModel, id)
    })

    const urg = _urgencyValue(notif.urgency)
    const transient = _isTransient(notif)
    const now = Date.now()

    const entry = {
      notifId: id,
      appName: String(notif.appName || "System"),
      appIcon: String(notif.appIcon || ""),
      summary: String(notif.summary || ""),
      body: String(notif.body || ""),
      image: String(notif.image || ""),
      urgency: urg,
      timeoutMs: _timeoutFor(urg, notif.expireTimeout),
      timestamp: now,
      timeLabel: _formatTime(now),
      actionsJson: _actionsJsonFor(notif),
      progress: _progressFor(notif),
      hasReply: _hasReplyFor(notif)
    }

    if (!transient) {
      historyModel.insert(0, entry)
      _trimHistory()
    }

    if (ShellState.dndEnabled) {
      if (transient) {
        delete _liveRefs[id]
        delete _actionsById[id]
        notif.tracked = false
      }
      return
    }

    toastsModel.insert(0, entry)
    _trimToasts()
  }

  function pushSynthetic(summaryText, bodyText, appNameText) {
    const id = _nextInternalId
    _nextInternalId += 1
    const now = Date.now()
    const entry = {
      notifId: id,
      appName: String(appNameText || "Desktop Shell"),
      appIcon: "",
      summary: String(summaryText || ""),
      body: String(bodyText || ""),
      image: "",
      urgency: 1,
      timeoutMs: 5500,
      timestamp: now,
      timeLabel: _formatTime(now),
      actionsJson: "[]",
      progress: -1,
      hasReply: false
    }

    historyModel.insert(0, entry)
    _trimHistory()

    if (!ShellState.dndEnabled) {
      toastsModel.insert(0, entry)
      _trimToasts()
    }
    return id
  }

  function dismissToast(notifId) {
    _removeByIdFromModel(toastsModel, notifId)
    const live = _liveRefs[notifId]
    if (live) {
      delete _liveRefs[notifId]
      try { live.dismiss() } catch (e) {}
    }
  }

  function expireToast(notifId) {
    _removeByIdFromModel(toastsModel, notifId)
    const live = _liveRefs[notifId]
    if (live) {
      delete _liveRefs[notifId]
      try { live.expire() } catch (e) {}
    }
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
    while (toastsModel.count > 0) {
      const row = toastsModel.get(0)
      if (!row) {
        toastsModel.remove(0)
        continue
      }
      const id = row.notifId
      toastsModel.remove(0)
      const live = _liveRefs[id]
      if (live) {
        delete _liveRefs[id]
        try { live.dismiss() } catch (e) {}
      }
    }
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
        image: String(row.image || ""),
        summary: String(row.summary || ""),
        body: String(row.body || ""),
        urgency: row.urgency,
        timestamp: ts,
        timeLabel: String(row.timeLabel || ""),
        ageLabel: _relativeAge(ts),
        bucket: _bucketFor(ts),
        actionsJson: String(row.actionsJson || "[]"),
        progress: row.progress !== undefined ? row.progress : -1,
        hasReply: Boolean(row.hasReply)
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
    const activeToastIds = ({})
    for (let i = 0; i < toastsModel.count; i++) {
      const row = toastsModel.get(i)
      if (row) activeToastIds[row.notifId] = true
    }
    const nextActions = ({})
    for (const key in _actionsById) {
      if (Object.prototype.hasOwnProperty.call(_actionsById, key) && activeToastIds[key]) {
        nextActions[key] = _actionsById[key]
      }
    }
    _actionsById = nextActions
  }

  function statusJson() {
    return JSON.stringify({
      dnd: ShellState.dndEnabled,
      open: ShellState.notificationsOpen,
      historyCount: historyModel.count,
      toastCount: toastsModel.count
    })
  }

  readonly property NotificationServer _server: NotificationServer {
    keepOnReload: false
    imageSupported: true
    actionsSupported: true
    bodyMarkupSupported: false
    bodyHyperlinksSupported: false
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
