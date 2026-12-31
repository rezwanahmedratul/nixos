pragma ComponentBehavior: Bound
import QtQuick
import "../../services/internal/FlyoutNav.js" as FlyoutNav

// Reusable keyboard navigation helper for Flyout Menus (j/k/Up/Down, h/l/Left/Right,
// Enter/Space, Delete/x, Escape, contextual shortcuts, and Tab/Shift+Tab flyout cycling).
Item {
  id: root

  property bool blocked: false
  property bool handleNavigationKeys: true
  property bool handleCloseKey: true
  property bool handleCycleKeys: true
  property int itemCount: 0
  property int selectedIndex: -1
  property bool wrapNavigation: true

  signal moveRequested(int dx, int dy)
  signal activateRequested(string source, int modifiers)
  signal closeRequested()
  signal deleteRequested()
  signal cycleFlyoutRequested(int direction)
  signal shortcutRequested(string key, string raw, int modifiers)

  function moveSelection(delta) {
    const next = FlyoutNav.moveIndex(root.selectedIndex, delta, root.itemCount, root.wrapNavigation)
    root.selectedIndex = next
    return next
  }

  function resetSelection() {
    root.selectedIndex = root.itemCount > 0 ? 0 : -1
  }

  function clampSelection() {
    root.selectedIndex = FlyoutNav.clampIndex(root.selectedIndex, root.itemCount)
  }

  function isTextEditorFocused() {
    const item = root.Window.window ? root.Window.window.activeFocusItem : null
    if (!item) return false
    return (item instanceof TextInput) || (item instanceof TextEdit)
  }

  onItemCountChanged: clampSelection()

  focus: true
  Keys.priority: Keys.BeforeItem
  Keys.onPressed: function(event) {
    if (root.blocked) return
    const editingText = root.isTextEditorFocused()

    const result = FlyoutNav.classifyKey({
      key: event.key,
      text: event.text,
      modifiers: event.modifiers,
      shiftModifier: Qt.ShiftModifier,
      ctrlModifier: Qt.ControlModifier,
      altModifier: Qt.AltModifier,
      metaModifier: Qt.MetaModifier,
      mirrorRtl: LayoutMirroring.enabled,
      keys: {
        escape: Qt.Key_Escape,
        tab: Qt.Key_Tab,
        backtab: Qt.Key_Backtab,
        up: Qt.Key_Up,
        down: Qt.Key_Down,
        left: Qt.Key_Left,
        right: Qt.Key_Right,
        ret: Qt.Key_Return,
        enter: Qt.Key_Enter,
        space: Qt.Key_Space,
        del: Qt.Key_Delete
      }
    })

    if (result.action === "close") {
      // Let focused TextInput / TextEdit handle Escape first to cancel inline edits.
      if (editingText) return
      if (root.handleCloseKey) {
        root.closeRequested()
        event.accepted = true
      }
      return
    }
    if (result.action === "cycleFlyout") {
      if (root.handleCycleKeys && !editingText) {
        root.cycleFlyoutRequested(result.direction)
        event.accepted = true
      }
      return
    }

    if (!root.handleNavigationKeys || editingText) return

    if (result.action === "move") {
      if (result.dy !== 0 && root.itemCount > 0) {
        root.moveSelection(result.dy)
      }
      root.moveRequested(result.dx, result.dy)
      event.accepted = true
    } else if (result.action === "activate") {
      root.activateRequested(result.source, result.modifiers)
      event.accepted = true
    } else if (result.action === "delete") {
      root.deleteRequested()
      event.accepted = true
    } else if (result.action === "shortcut") {
      root.shortcutRequested(result.key, result.raw, result.modifiers)
      event.accepted = true
    }
  }
}
