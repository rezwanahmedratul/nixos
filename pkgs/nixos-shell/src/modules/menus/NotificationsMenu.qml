pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "notifications"
  layerNamespace: "nixos-notifications"
  panelWidth: 380
  enableNavKeys: true

  onNavShortcutRequested: function(key) {
    if (key === "d") {
      ShellState.dndEnabled = !ShellState.dndEnabled
    } else if (key === "c" && NotificationService.historyCount > 0) {
      NotificationService.clearHistory()
    }
  }

  FlyoutHeader {
    iconName: ShellState.dndEnabled ? "notifications_off" : "notifications"
    iconActive: !ShellState.dndEnabled && NotificationService.historyCount > 0
    titleText: "Notifications"
    subtitleText: ShellState.dndEnabled
      ? "Do Not Disturb"
      : (NotificationService.historyCount > 0
        ? (NotificationService.historyCount + (NotificationService.historyCount === 1 ? " notification" : " notifications"))
        : "All caught up")

    IconButton {
      visible: NotificationService.historyCount > 0
      width: 30
      height: 30
      horizontalPadding: 0
      iconText: "clear_all"
      iconPixelSize: 16
      baseColor: "transparent"
      hoverColor: Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
      contentColor: Theme.fgSurfaceVariant
      tooltipTitle: "Clear all (C)"
      tooltipPlacement: "below"
      onClicked: NotificationService.clearHistory()
    }

    IconButton {
      width: 30
      height: 30
      horizontalPadding: 0
      active: ShellState.dndEnabled
      iconText: ShellState.dndEnabled ? "notifications_off" : "notifications_active"
      iconPixelSize: 16
      baseColor: ShellState.dndEnabled ? Theme.surfaceActive : "transparent"
      hoverColor: ShellState.dndEnabled
        ? Theme.stateLayer(Theme.surfaceActive, Theme.fgPrimaryContainer, 0.12)
        : Theme.stateLayer("transparent", Theme.fgSurface, 0.08)
      contentColor: ShellState.dndEnabled ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
      tooltipTitle: ShellState.dndEnabled ? "Enable notifications (D)" : "Do Not Disturb (D)"
      tooltipPlacement: "below"
      onClicked: ShellState.dndEnabled = !ShellState.dndEnabled
    }
  }

  NotificationsSection {
    width: parent.width
  }
}
