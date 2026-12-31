//@ pragma UseQApplication
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "components"
import "services"

ShellRoot {
  id: root

  // Reusable lazy loader that keeps popups mounted briefly on close so exit
  // transitions can animate smoothly without breaking loaded window APIs.
  component PopupHost: Loader {
    id: host
    property bool open: false
    property int exitDuration: Style.motionFast
    property bool _keepAlive: false

    active: Quickshell.screens.length > 0 && (open || _keepAlive)

    onOpenChanged: {
      if (open) {
        unloadTimer.stop()
        _keepAlive = true
      } else if (exitDuration > 0) {
        unloadTimer.restart()
      } else {
        unloadTimer.stop()
        _keepAlive = false
      }
    }

    Component.onCompleted: {
      if (open) _keepAlive = true
    }

    Timer {
      id: unloadTimer
      interval: Math.max(1, host.exitDuration)
      repeat: false
      onTriggered: {
        if (!host.open) host._keepAlive = false
      }
    }
  }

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
    void WarpService.enabled
    void CaptureService.open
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

  // Focused-output transient popups & flyouts (lazy-loaded with delayed unload for exit transitions)
  PopupHost {
    open: ShellState.weatherOpen
    source: "modules/WeatherPopup.qml"
  }

  PopupHost {
    open: ShellState.oskOpen
    source: "modules/OnScreenKeyboard.qml"
  }

  PopupHost {
    open: ShellState.mediaControlsOpen
    source: "modules/MediaControls.qml"
  }

  PopupHost {
    open: ShellState.controlCenterOpen
    source: "modules/controlcenter/ControlCenter.qml"
  }

  PopupHost {
    open: ShellState.wifiMenuOpen
    source: "modules/menus/WifiMenu.qml"
  }

  PopupHost {
    open: ShellState.bluetoothMenuOpen
    source: "modules/menus/BluetoothMenu.qml"
  }

  PopupHost {
    open: ShellState.brightnessMenuOpen
    source: "modules/menus/BrightnessMenu.qml"
  }

  PopupHost {
    open: ShellState.audioMenuOpen
    source: "modules/menus/AudioMenu.qml"
  }

  PopupHost {
    open: ShellState.powerMenuOpen
    source: "modules/menus/PowerMenu.qml"
  }

  PopupHost {
    open: ShellState.clockMenuOpen
    source: "modules/menus/ClockMenu.qml"
  }

  PopupHost {
    open: ShellState.updatesMenuOpen
    source: "modules/menus/UpdatesMenu.qml"
  }

  PopupHost {
    open: ShellState.notificationsOpen
    source: "modules/menus/NotificationsMenu.qml"
  }

  PopupHost {
    open: ShellState.todoMenuOpen
    source: "modules/menus/TodoMenu.qml"
  }

  PopupHost {
    open: ShellState.hotspotMenuOpen
    source: "modules/menus/HotspotMenu.qml"
  }

  PopupHost {
    open: OsdService.active
    source: "modules/OsdOverlay.qml"
  }

  // Focused-output modals & overlays (lazy-loaded on demand with delayed unload)
  // Keep the launcher mounted so ALT+SPACE opens instantly (~23ms vs ~125ms cold reload)
  Loader {
    active: Quickshell.screens.length > 0
    source: "modules/launcher/LauncherModal.qml"
  }

  PopupHost {
    open: ShellState.wallpaperOpen
    source: "modules/wallpaper/WallpaperPicker.qml"
  }

  PopupHost {
    open: ShellState.wallhavenOpen
    source: "modules/wallpaper/WallhavenModal.qml"
  }

  PopupHost {
    open: ShellState.overviewOpen
    source: "modules/overview/WindowOverview.qml"
  }

  PopupHost {
    open: ShellState.keybindsOpen
    source: "modules/KeybindsModal.qml"
  }

  // Fullscreen ii SessionScreen overlay
  PopupHost {
    open: ShellState.sessionOpen
    source: "modules/SessionScreen.qml"
  }

  // LucidShot-inspired fullscreen Capture overlay
  PopupHost {
    open: CaptureService.open || CaptureService.countdownActive
    source: "modules/CaptureOverlay.qml"
  }

  // Reload status feedback popup (success/failure signals)
  Loader {
    active: Quickshell.screens.length > 0
    source: "modules/ReloadPopup.qml"
  }
}
