pragma Singleton
import QtQuick

QtObject {
  id: root

  property var owner: null
  property bool shown: false
  property bool _pendingShow: false
  property bool _inGrace: false
  property string hoverKey: ""

  property var targetScreen: null
  property real anchorX: -1
  property real anchorY: -1
  property string placement: "below"
  property bool allowWhilePopupOpen: false

  property string title: ""
  property var rows: []

  // Queued state while waiting for show delay
  property var _queuedOwner: null
  property var _queuedScreen: null
  property real _queuedAnchorX: -1
  property real _queuedAnchorY: -1
  property string _queuedPlacement: "below"
  property bool _queuedAllowPopup: false
  property string _queuedHoverKey: ""
  property string _queuedTitle: ""
  property var _queuedRows: []

  readonly property Connections _popupConn: Connections {
    target: ShellState
    function onActivePopupChanged() {
      if (ShellState.activePopup === "") {
        if (root.allowWhilePopupOpen) root.hideAll()
      } else if (!root.allowWhilePopupOpen || ShellState.activePopup !== "controlCenter") {
        root.hideAll()
      }
    }
  }

  readonly property Timer _showTimer: Timer {
    interval: 380
    repeat: false
    onTriggered: {
      if (!root._pendingShow || !root._queuedOwner) return
      root._pendingShow = false
      root._commit(
        root._queuedOwner,
        root._queuedScreen,
        root._queuedAnchorX,
        root._queuedAnchorY,
        root._queuedPlacement,
        root._queuedAllowPopup,
        root._queuedHoverKey,
        root._queuedTitle,
        root._queuedRows
      )
    }
  }

  readonly property Timer _graceTimer: Timer {
    interval: 180
    repeat: false
    onTriggered: root._inGrace = false
  }

  function _commit(item, screen, ax, ay, place, allowPopup, hKey, t, r) {
    owner = item
    targetScreen = screen
    anchorX = ax
    anchorY = ay
    placement = place || "below"
    allowWhilePopupOpen = !!allowPopup
    hoverKey = String(hKey || "")
    title = String(t || "")
    rows = Array.isArray(r) ? r : []
    shown = title !== "" || rows.length > 0
  }

  function requestShow(item, screen, ax, ay, place, allowPopup, hKey, t, r) {
    if (!item) return
    if (!allowPopup && ShellState.activePopup !== "") return
    if (allowPopup && ShellState.activePopup !== "controlCenter") return

    _graceTimer.stop()
    const cleanTitle = String(t || "")
    const cleanRows = Array.isArray(r) ? r : []
    if (cleanTitle === "" && cleanRows.length === 0) {
      clear(item)
      return
    }

    if (shown || _inGrace) {
      _showTimer.stop()
      _pendingShow = false
      _commit(item, screen, ax, ay, place, allowPopup, hKey, cleanTitle, cleanRows)
      return
    }

    _queuedOwner = item
    _queuedScreen = screen
    _queuedAnchorX = ax
    _queuedAnchorY = ay
    _queuedPlacement = place || "below"
    _queuedAllowPopup = !!allowPopup
    _queuedHoverKey = String(hKey || "")
    _queuedTitle = cleanTitle
    _queuedRows = cleanRows
    hoverKey = _queuedHoverKey
    _pendingShow = true
    _showTimer.restart()
  }

  function update(item, t, r) {
    if (!item) return
    const cleanTitle = String(t || "")
    const cleanRows = Array.isArray(r) ? r : []
    if (owner === item && shown) {
      if (cleanTitle === "" && cleanRows.length === 0) {
        clear(item)
        return
      }
      title = cleanTitle
      rows = cleanRows
    } else if (_pendingShow && _queuedOwner === item) {
      _queuedTitle = cleanTitle
      _queuedRows = cleanRows
    }
  }

  function updateAnchor(item, ax, ay) {
    if (owner === item && shown) {
      anchorX = ax
      anchorY = ay
    } else if (_pendingShow && _queuedOwner === item) {
      _queuedAnchorX = ax
      _queuedAnchorY = ay
    }
  }

  function clear(item) {
    if (_pendingShow && _queuedOwner === item) {
      _showTimer.stop()
      _pendingShow = false
      _queuedOwner = null
      if (hoverKey === _queuedHoverKey) hoverKey = ""
    }
    if (owner === item) {
      const wasShown = shown
      shown = false
      owner = null
      hoverKey = ""
      if (wasShown) {
        _inGrace = true
        _graceTimer.restart()
      }
    }
  }

  function hideAll() {
    _showTimer.stop()
    _graceTimer.stop()
    _pendingShow = false
    _inGrace = false
    _queuedOwner = null
    owner = null
    hoverKey = ""
    shown = false
  }
}
