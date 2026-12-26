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

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/WeatherPopup.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/OnScreenKeyboard.qml", { screen: modelData })
      }
    }
  }

  // Focused output (gated inside each surface via HyprlandService.isFocusedScreen)
  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/MediaControls.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/controlcenter/ControlCenter.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/menus/WifiMenu.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/menus/BluetoothMenu.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/menus/BrightnessMenu.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/menus/AudioMenu.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/menus/PowerMenu.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/menus/ClockMenu.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/menus/UpdatesMenu.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/menus/NotificationsMenu.qml", { screen: modelData })
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Loader {
      required property var modelData
      active: Quickshell.screens.length > 0
      Component.onCompleted: {
        if (active) setSource("modules/menus/TodoMenu.qml", { screen: modelData })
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

  // Focused output: Launcher, Wallpaper Picker, Window Overview, Keybinds Cheatsheet
  Loader {
    active: Quickshell.screens.length > 0
    source: "modules/launcher/LauncherModal.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0
    source: "modules/wallpaper/WallpaperPicker.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0
    source: "modules/wallpaper/WallhavenModal.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0
    source: "modules/overview/WindowOverview.qml"
  }

  Loader {
    active: Quickshell.screens.length > 0
    source: "modules/KeybindsModal.qml"
  }

  // Fullscreen ii SessionScreen overlay
  Loader {
    active: Quickshell.screens.length > 0
    source: "modules/SessionScreen.qml"
  }

  // LucidShot-inspired fullscreen Capture overlay
  Loader {
    active: Quickshell.screens.length > 0
    source: "modules/CaptureOverlay.qml"
  }

  // Reload status feedback popup (success/failure signals)
  Loader {
    active: Quickshell.screens.length > 0
    source: "modules/ReloadPopup.qml"
  }
}
