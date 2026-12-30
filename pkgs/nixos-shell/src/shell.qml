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
    void HyprlandService.focusedWorkspaceId
    void MediaService.hasMedia
    void BatteryService.percentage
    void PowerProfileService.enabled
    void BrightnessService.available
    void BluetoothService.enabled
    void NotificationService.historyCount
    void AudioService.volumePercent
    void NetworkService.wifiConnected
    void HotspotService.available
    void SystemStatsService.recording
    void OsdService.active
    void LauncherService.ready
    void ClipboardService.ready
    void WallpaperService.ready
    void OverviewService.ready
    void TodoService.count
    void PomodoroService.mode
    void RemindersService.active
    void SettingsService.barHeight
    void StyleConfig.font
    void WeatherService.hasData
    void NightLightService.active
    void UpdatesService.hasUpdates
    void OskService.shiftActive
    void TooltipService.shown
  }

  // All active outputs: Wallpaper backdrop & Top Bar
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

  // Notification toasts: only instantiate on the pinned target output while toasts exist
  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0 && NotificationService.toastCount > 0 && NotificationService.isTargetScreen(modelData)
      onActiveChanged: {
        if (active) setSource("modules/NotificationToasts.qml", { screen: modelData })
        else source = ""
      }
      Component.onCompleted: {
        if (active) setSource("modules/NotificationToasts.qml", { screen: modelData })
      }
    }
  }

  // Tooltips stay mounted per output to preserve fade-out animations
  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/TooltipOverlay.qml", { screen: modelData })
      }
    }
  }

  // Focused-output transient popups & flyouts (lazy-loaded once on demand)
  Loader {
    active: Quickshell.screens.length > 0 && ShellState.weatherOpen
    source: "modules/WeatherPopup.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.oskOpen
    source: "modules/OnScreenKeyboard.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.mediaControlsOpen
    source: "modules/MediaControls.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.controlCenterOpen
    source: "modules/controlcenter/ControlCenter.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.wifiMenuOpen
    source: "modules/menus/WifiMenu.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.bluetoothMenuOpen
    source: "modules/menus/BluetoothMenu.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.brightnessMenuOpen
    source: "modules/menus/BrightnessMenu.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.audioMenuOpen
    source: "modules/menus/AudioMenu.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.powerMenuOpen
    source: "modules/menus/PowerMenu.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.clockMenuOpen
    source: "modules/menus/ClockMenu.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.updatesMenuOpen
    source: "modules/menus/UpdatesMenu.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.notificationsOpen
    source: "modules/menus/NotificationsMenu.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.todoMenuOpen
    source: "modules/menus/TodoMenu.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.hotspotMenuOpen
    source: "modules/menus/HotspotMenu.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && OsdService.active
    source: "modules/OsdOverlay.qml"
  }

  // Focused-output modals & overlays (lazy-loaded on demand)
  Loader {
    active: Quickshell.screens.length > 0 && ShellState.launcherOpen
    source: "modules/launcher/LauncherModal.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.wallpaperOpen
    source: "modules/wallpaper/WallpaperPicker.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.wallhavenOpen
    source: "modules/wallpaper/WallhavenModal.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.overviewOpen
    source: "modules/overview/WindowOverview.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0 && ShellState.keybindsOpen
    source: "modules/KeybindsModal.qml"
  }

  // Fullscreen ii SessionScreen overlay
  Loader {
    active: Quickshell.screens.length > 0 && ShellState.sessionOpen
    source: "modules/SessionScreen.qml"
  }

  // LucidShot-inspired fullscreen Capture overlay
  Loader {
    active: Quickshell.screens.length > 0 && (CaptureService.open || CaptureService.countdownActive)
    source: "modules/CaptureOverlay.qml"
  }

  // Reload status feedback popup (success/failure signals)
  Loader {
    active: Quickshell.screens.length > 0
    source: "modules/ReloadPopup.qml"
  }
}
