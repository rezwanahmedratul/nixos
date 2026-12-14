//@ pragma UseQApplication
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "services"

ShellRoot {
  id: root

  Component.onCompleted: {
    // Eagerly instantiate all service singletons (including IPC handlers and
    // FileView watchers) even when zero Wayland outputs are attached.
    void Theme.mode
    void ShellState.controlCenterOpen
    void LockService.locked
    void HyprlandService.focusedWorkspaceId
    void MediaService.hasMedia
    void BatteryService.percentage
    void PowerProfileService.enabled
    void BrightnessService.available
    void BluetoothService.enabled
    void NotificationService.historyCount
    void SystemStatusService.volumePercent
    void OsdService.active
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/BackdropCanvas.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/TopBar.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/ControlCenter.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/NotificationToasts.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/OsdOverlay.qml", { screen: modelData })
      }
    }
  }
}
