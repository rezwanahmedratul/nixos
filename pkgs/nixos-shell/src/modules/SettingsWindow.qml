pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../components"
import "../services"

FloatingWindow {
  id: settingsWin

  title: "Desktop Settings"
  visible: ShellState.settingsOpen
  implicitWidth: 940
  implicitHeight: 650
  minimumSize: Qt.size(720, 480)
  color: Theme.surfaceContainerLowest

  onClosed: ShellState.settingsOpen = false

  property int currentPage: 0

  readonly property var pages: [
    { id: "appearance", label: "Appearance", icon: "palette" },
    { id: "wallpaper", label: "Wallpaper", icon: "wallpaper" },
    { id: "bar", label: "Top Bar", icon: "web_asset" },
    { id: "hyprland", label: "Windows", icon: "grid_view" },
    { id: "weather", label: "Weather", icon: "partly_cloudy_day" },
    { id: "osk", label: "Keyboard", icon: "keyboard" },
    { id: "about", label: "About", icon: "info" }
  ]

  component SectionCard: Rectangle {
    default property alias content: innerCol.data
    Layout.fillWidth: true
    implicitHeight: innerCol.implicitHeight + 32
    radius: Style.roundingXl
    color: Theme.surfaceContainerLow

    ColumnLayout {
      id: innerCol
      anchors.fill: parent
      anchors.margins: 16
      spacing: 12
    }
  }

  component SettingToggleRow: RowLayout {
    id: toggleRow
    property string title: ""
    property string subtitle: ""
    property bool checked: false
    signal toggled(bool nextVal)

    Layout.fillWidth: true
    spacing: 12

    Column {
      Layout.fillWidth: true
      spacing: 2

      Text {
        text: toggleRow.title
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 13
        font.weight: Font.Medium
      }

      Text {
        visible: toggleRow.subtitle !== ""
        text: toggleRow.subtitle
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeSm
      }
    }

    Rectangle {
      id: swTrack
      property bool on: toggleRow.checked
      Layout.preferredWidth: 50
      Layout.preferredHeight: 28
      radius: 14
      color: on ? Theme.primary : Theme.surfaceContainerHighest

      Behavior on color {
        ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
      }

      Rectangle {
        x: swTrack.on ? (swTrack.width - width - 4) : 4
        anchors.verticalCenter: parent.verticalCenter
        width: swTrack.on ? 20 : 16
        height: width
        radius: width / 2
        color: swTrack.on ? Theme.fgPrimary : Theme.outline

        Behavior on x {
          NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }
        Behavior on width {
          NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: toggleRow.toggled(!toggleRow.checked)
      }
    }
  }

  component SettingStepperRow: RowLayout {
    id: stepRow
    property string title: ""
    property string subtitle: ""
    property int value: 0
    property int minValue: 0
    property int maxValue: 100
    property int step: 1
    property string unit: ""
    signal valueEdited(int nextVal)

    Layout.fillWidth: true
    spacing: 12

    Column {
      Layout.fillWidth: true
      spacing: 2

      Text {
        text: stepRow.title
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 13
        font.weight: Font.Medium
      }

      Text {
        visible: stepRow.subtitle !== ""
        text: stepRow.subtitle
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeSm
      }
    }

    Row {
      spacing: 6

      IconButton {
        iconText: "remove"
        iconPixelSize: 16
        baseColor: Theme.surfaceContainerHigh
        hoverColor: Theme.surfaceContainerHighest
        onClicked: stepRow.valueEdited(Math.max(stepRow.minValue, stepRow.value - stepRow.step))
      }

      Rectangle {
        width: 58
        height: 28
        radius: 14
        color: Theme.surfaceContainerHigh

        Text {
          anchors.centerIn: parent
          text: String(stepRow.value) + stepRow.unit
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.monoFamily
          font.pixelSize: Style.fontSizeSm
          font.weight: Font.DemiBold
        }
      }

      IconButton {
        iconText: "add"
        iconPixelSize: 16
        baseColor: Theme.surfaceContainerHigh
        hoverColor: Theme.surfaceContainerHighest
        onClicked: stepRow.valueEdited(Math.min(stepRow.maxValue, stepRow.value + stepRow.step))
      }
    }
  }

  RowLayout {
    anchors.fill: parent
    spacing: 0

    // Left Navigation Rail (Android / ii settings.qml style)
    Rectangle {
      Layout.preferredWidth: 232
      Layout.fillHeight: true
      color: Theme.surfaceContainerLow

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 8

        Row {
          spacing: 10
          Layout.bottomMargin: 12

          Rectangle {
            width: 36
            height: 36
            radius: 18
            color: Theme.primaryContainer

            MaterialSymbol {
              anchors.centerIn: parent
              text: "settings"
              iconSize: 20
              fill: 1
              color: Theme.fgPrimaryContainer
            }
          }

          Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Text {
              text: "Settings"
              textFormat: Text.PlainText
              color: Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: 16
              font.weight: Font.DemiBold
            }

            Text {
              text: "Desktop Shell"
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeSm
            }
          }
        }

        Repeater {
          model: settingsWin.pages

          delegate: Rectangle {
            id: navBtn
            required property var modelData
            required property int index
            readonly property bool selected: settingsWin.currentPage === index

            Layout.fillWidth: true
            implicitHeight: 42
            radius: 21
            color: selected
              ? Theme.primaryContainer
              : (navArea.containsMouse ? Theme.surfaceContainerHigh : "transparent")

            Behavior on color {
              ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
            }

            Row {
              anchors.fill: parent
              anchors.leftMargin: 14
              anchors.rightMargin: 14
              spacing: 12

              MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: navBtn.modelData.icon
                iconSize: 19
                fill: navBtn.selected ? 1 : 0
                color: navBtn.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: navBtn.modelData.label
                textFormat: Text.PlainText
                color: navBtn.selected ? Theme.fgPrimaryContainer : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: 13
                font.weight: navBtn.selected ? Font.DemiBold : Font.Medium
              }
            }

            MouseArea {
              id: navArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: settingsWin.currentPage = navBtn.index
            }
          }
        }

        Item { Layout.fillHeight: true }

        // Reset to host Declarative defaults
        Rectangle {
          Layout.fillWidth: true
          implicitHeight: 40
          radius: 20
          color: resetArea.containsMouse ? Theme.errorContainer : Theme.surfaceContainerHigh

          Row {
            anchors.centerIn: parent
            spacing: 8

            MaterialSymbol {
              anchors.verticalCenter: parent.verticalCenter
              text: "restart_alt"
              iconSize: 17
              color: resetArea.containsMouse ? Theme.fgErrorContainer : Theme.fgSurfaceVariant
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: "Reset to defaults"
              textFormat: Text.PlainText
              color: resetArea.containsMouse ? Theme.fgErrorContainer : Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              font.weight: Font.Medium
            }
          }

          MouseArea {
            id: resetArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: SettingsService.resetToDefaults()
          }
        }
      }
    }

    // Right Content Area
    Flickable {
      Layout.fillWidth: true
      Layout.fillHeight: true
      contentWidth: width
      contentHeight: pageStack.implicitHeight + 48
      boundsBehavior: Flickable.StopAtBounds
      clip: true

      ColumnLayout {
        id: pageStack
        x: 24
        y: 24
        width: Math.max(300, parent.width - 48)
        spacing: 14

        // Page Title
        RowLayout {
          Layout.fillWidth: true

          Text {
            text: settingsWin.pages[settingsWin.currentPage].label
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 22
            font.weight: Font.DemiBold
          }

          Item { Layout.fillWidth: true }

          IconButton {
            iconText: "close"
            iconPixelSize: 18
            baseColor: Theme.surfaceContainerHigh
            hoverColor: Theme.surfaceContainerHighest
            onClicked: ShellState.settingsOpen = false
          }
        }

        // Page 0: Appearance
        ColumnLayout {
          visible: settingsWin.currentPage === 0
          Layout.fillWidth: true
          spacing: 14

          SectionCard {
            Text { text: "Theme & Color"; textFormat: Text.PlainText; color: Theme.primary; font.family: Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }

            SettingToggleRow {
              title: "Dark mode"
              subtitle: "Live Material You polarity across shell, Hyprland, terminals, and apps"
              checked: Theme.isDarkMode
              onToggled: function(on) { Theme.requestTheme(Theme.pendingWallpaper || Theme.activeWallpaper, on ? "dark" : "light", Theme.scheme) }
            }

            Text { text: "Palette scheme"; textFormat: Text.PlainText; color: Theme.fgSurface; font.family: Style.fontFamily; font.pixelSize: 13; font.weight: Font.Medium }

            Flow {
              Layout.fillWidth: true
              spacing: 8

              Repeater {
                model: Theme.availableSchemes

                delegate: IconButton {
                  required property string modelData
                  labelText: modelData
                  active: Theme.scheme === modelData
                  horizontalPadding: 14
                  baseColor: Theme.scheme === modelData ? Theme.primaryContainer : Theme.surfaceContainerHigh
                  contentColor: Theme.scheme === modelData ? Theme.fgPrimaryContainer : Theme.fgSurface
                  onClicked: Theme.requestTheme(Theme.pendingWallpaper || Theme.activeWallpaper, Theme.mode, modelData)
                }
              }
            }
          }

          SectionCard {
            Text { text: "Transitions & Transparency"; textFormat: Text.PlainText; color: Theme.primary; font.family: Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }

            SettingToggleRow {
              title: "Adaptive transparency"
              subtitle: "Adjust shell surface opacity based on wallpaper vibrancy"
              checked: Theme.transparencyEnabled
              onToggled: function(on) { Theme.transparencyEnabled = on }
            }

            Row {
              spacing: 8

              Repeater {
                model: ["slanted", "crossfade", "instant"]

                delegate: IconButton {
                  required property string modelData
                  labelText: modelData
                  active: Theme.transitionKind === modelData
                  horizontalPadding: 14
                  baseColor: Theme.transitionKind === modelData ? Theme.primaryContainer : Theme.surfaceContainerHigh
                  contentColor: Theme.transitionKind === modelData ? Theme.fgPrimaryContainer : Theme.fgSurface
                  onClicked: Theme.transitionKind = modelData
                }
              }
            }
          }
        }

        // Page 1: Wallpaper Manager (Add / Delete / Apply directly in repo wallpaper/)
        ColumnLayout {
          visible: settingsWin.currentPage === 1
          Layout.fillWidth: true
          spacing: 14

          SectionCard {
            RowLayout {
              Layout.fillWidth: true

              Column {
                Layout.fillWidth: true
                spacing: 2

                Text { text: "Wallpaper Library"; textFormat: Text.PlainText; color: Theme.fgSurface; font.family: Style.fontFamily; font.pixelSize: 14; font.weight: Font.DemiBold }
                Text {
                  text: WallpaperService.wallpaperDir + (WallpaperService.isWritable ? "  (writable repo folder)" : "  (read-only fallback)")
                  textFormat: Text.PlainText
                  elide: Text.ElideMiddle
                  width: Math.max(120, parent.width)
                  color: Theme.fgSurfaceVariant
                  font.family: Style.monoFamily
                  font.pixelSize: 11
                }
              }

              IconButton {
                iconText: "add_photo_alternate"
                labelText: "Add"
                active: true
                horizontalPadding: 12
                baseColor: Theme.primaryContainer
                contentColor: Theme.fgPrimaryContainer
                onClicked: WallpaperService.addWallpaperInteractive()
              }

              IconButton {
                iconText: "refresh"
                baseColor: Theme.surfaceContainerHigh
                onClicked: WallpaperService.refreshWallpapers()
              }
            }

            Text {
              visible: WallpaperService.statusMessage !== ""
              text: WallpaperService.statusMessage
              textFormat: Text.PlainText
              color: Theme.primary
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeSm
            }

            GridLayout {
              Layout.fillWidth: true
              columns: 3
              columnSpacing: 10
              rowSpacing: 10

              Repeater {
                model: WallpaperService.wallpapers

                delegate: Rectangle {
                  id: wpCard
                  required property var modelData
                  readonly property bool isActive: modelData.path === Theme.activeWallpaper || modelData.path === Theme.pendingWallpaper

                  Layout.fillWidth: true
                  implicitHeight: 132
                  radius: Style.roundingLg
                  color: isActive ? Theme.primaryContainer : Theme.surfaceContainerHigh
                  clip: true

                  Image {
                    anchors.fill: parent
                    anchors.bottomMargin: 34
                    source: WallpaperService.fileUrl(wpCard.modelData.path)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 360
                  }

                  RowLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 34
                    anchors.leftMargin: 10
                    anchors.rightMargin: 6
                    spacing: 4

                    Text {
                      Layout.fillWidth: true
                      text: wpCard.modelData.name
                      textFormat: Text.PlainText
                      elide: Text.ElideRight
                      color: wpCard.isActive ? Theme.fgPrimaryContainer : Theme.fgSurface
                      font.family: Style.fontFamily
                      font.pixelSize: Style.fontSizeSm
                      font.weight: wpCard.isActive ? Font.DemiBold : Font.Medium
                    }

                    IconButton {
                      visible: WallpaperService.isWritable
                      iconText: "delete"
                      iconPixelSize: 15
                      horizontalPadding: 4
                      contentColor: wpCard.isActive ? Theme.fgPrimaryContainer : Theme.error
                      onClicked: WallpaperService.deleteWallpaper(wpCard.modelData.path)
                    }
                  }

                  MouseArea {
                    anchors.fill: parent
                    anchors.bottomMargin: 34
                    cursorShape: Qt.PointingHandCursor
                    onClicked: WallpaperService.applyWallpaper(wpCard.modelData.path)
                  }
                }
              }
            }
          }
        }

        // Page 2: Top Bar
        ColumnLayout {
          visible: settingsWin.currentPage === 2
          Layout.fillWidth: true
          spacing: 14

          SectionCard {
            RowLayout {
              Layout.fillWidth: true
              spacing: 12

              Column {
                Layout.fillWidth: true
                spacing: 2

                Text {
                  text: "Workspace style"
                  textFormat: Text.PlainText
                  color: Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: 13
                  font.weight: Font.Medium
                }

                Text {
                  text: "Choose between dot indicators and Omanix-style numbers"
                  textFormat: Text.PlainText
                  color: Theme.fgSurfaceVariant
                  font.family: Style.fontFamily
                  font.pixelSize: Style.fontSizeSm
                }
              }

              Rectangle {
                implicitWidth: wsStyleRow.implicitWidth + 8
                implicitHeight: 34
                radius: 17
                color: Theme.surfaceContainerHigh

                Row {
                  id: wsStyleRow
                  anchors.centerIn: parent
                  spacing: 4

                  Repeater {
                    model: [
                      { id: "dots", label: "Dots" },
                      { id: "omanix", label: "Omanix" }
                    ]

                    delegate: Rectangle {
                      id: wsStyleBtn
                      required property var modelData
                      readonly property bool selected: SettingsService.barWorkspaceStyle === modelData.id

                      implicitWidth: wsStyleLbl.implicitWidth + 24
                      implicitHeight: 26
                      radius: 13
                      color: selected
                        ? Theme.primary
                        : (wsStyleArea.containsMouse ? Theme.surfaceContainerHighest : "transparent")

                      Behavior on color {
                        ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
                      }

                      Text {
                        id: wsStyleLbl
                        anchors.centerIn: parent
                        text: wsStyleBtn.modelData.label
                        textFormat: Text.PlainText
                        color: wsStyleBtn.selected ? Theme.fgPrimary : Theme.fgSurfaceVariant
                        font.family: Style.fontFamily
                        font.pixelSize: Style.fontSizeSm
                        font.weight: Font.DemiBold
                      }

                      MouseArea {
                        id: wsStyleArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SettingsService.setValue("barWorkspaceStyle", wsStyleBtn.modelData.id)
                      }
                    }
                  }
                }
              }
            }

            SettingToggleRow {
              title: "24-hour clock"
              subtitle: "Display time in 24-hour format instead of 12-hour AM/PM"
              checked: SettingsService.barClock24h
              onToggled: function(on) { SettingsService.setValue("barClock24h", on) }
            }

            SettingStepperRow {
              title: "Bar height"
              subtitle: "Top bar thickness in logical pixels"
              value: SettingsService.barHeight
              minValue: 28
              maxValue: 56
              step: 2
              unit: "px"
              onValueEdited: function(v) { SettingsService.setValue("barHeight", v) }
            }
          }

          SectionCard {
            Text {
              text: "Left & Center"
              textFormat: Text.PlainText
              color: Theme.primary
              font.family: Style.fontFamily
              font.pixelSize: 12
              font.weight: Font.DemiBold
            }

            SettingToggleRow {
              title: "NixOS launcher icon"
              subtitle: "Snowflake icon on the left that opens the app launcher"
              checked: SettingsService.barShowLauncher
              onToggled: function(on) { SettingsService.setValue("barShowLauncher", on) }
            }

            SettingToggleRow {
              title: "Workspaces"
              subtitle: "Workspace switcher indicators on the left"
              checked: SettingsService.barShowWorkspaces
              onToggled: function(on) { SettingsService.setValue("barShowWorkspaces", on) }
            }

            SettingToggleRow {
              title: "Clock"
              subtitle: "Date and time button in the center (opens Calendar & Timer)"
              checked: SettingsService.barShowClock
              onToggled: function(on) { SettingsService.setValue("barShowClock", on) }
            }
          }

          SectionCard {
            Text {
              text: "Right Side"
              textFormat: Text.PlainText
              color: Theme.primary
              font.family: Style.fontFamily
              font.pixelSize: 12
              font.weight: Font.DemiBold
            }

            SettingToggleRow {
              title: "Status indicators"
              subtitle: "Recording, mic privacy, timer, caps lock, layout, stay awake, and DND"
              checked: SettingsService.barShowIndicators
              onToggled: function(on) { SettingsService.setValue("barShowIndicators", on) }
            }

            SettingToggleRow {
              title: "System tray"
              subtitle: "Background application tray icons"
              checked: SettingsService.barShowTray
              onToggled: function(on) { SettingsService.setValue("barShowTray", on) }
            }

            SettingToggleRow {
              title: "Notifications"
              subtitle: "Dedicated bell icon for the notifications flyout (middle-click toggles DND)"
              checked: SettingsService.barShowNotifications
              onToggled: function(on) { SettingsService.setValue("barShowNotifications", on) }
            }

            SettingToggleRow {
              title: "Todo"
              subtitle: "Quick tasks icon (always available inside Control Center)"
              checked: SettingsService.barShowTodo
              onToggled: function(on) { SettingsService.setValue("barShowTodo", on) }
            }

            SettingToggleRow {
              title: "Wi-Fi"
              subtitle: "Network status icon and flyout"
              checked: SettingsService.barShowWifi
              onToggled: function(on) { SettingsService.setValue("barShowWifi", on) }
            }

            SettingToggleRow {
              title: "Bluetooth"
              subtitle: "Bluetooth status icon and flyout"
              checked: SettingsService.barShowBluetooth
              onToggled: function(on) { SettingsService.setValue("barShowBluetooth", on) }
            }

            SettingToggleRow {
              title: "Audio"
              subtitle: "Speaker icon and volume mixer flyout"
              checked: SettingsService.barShowAudio
              onToggled: function(on) { SettingsService.setValue("barShowAudio", on) }
            }

            SettingToggleRow {
              title: "Battery"
              subtitle: "iOS-style battery pill with percentage inside"
              checked: SettingsService.barShowBattery
              onToggled: function(on) { SettingsService.setValue("barShowBattery", on) }
            }

            SettingToggleRow {
              title: "Control Center"
              subtitle: "Combined quick settings hub icon"
              checked: SettingsService.barShowControlCenter
              onToggled: function(on) { SettingsService.setValue("barShowControlCenter", on) }
            }
          }

          RowLayout {
            Layout.fillWidth: true

            Text {
              Layout.fillWidth: true
              text: "Defaults are declared in hosts/<host>/topbar.nix."
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeSm
            }

            IconButton {
              iconText: "restart_alt"
              labelText: "Reset to defaults"
              horizontalPadding: 12
              baseColor: Theme.surfaceContainerHigh
              hoverColor: Theme.surfaceContainerHighest
              contentColor: Theme.fgSurface
              onClicked: SettingsService.resetToDefaults()
            }
          }
        }

        // Page 3: Hyprland Windows & Effects
        ColumnLayout {
          visible: settingsWin.currentPage === 3
          Layout.fillWidth: true
          spacing: 14

          SectionCard {
            Text { text: "Geometry (applies live)"; textFormat: Text.PlainText; color: Theme.primary; font.family: Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }

            SettingStepperRow {
              title: "Window border size"
              subtitle: "0 for completely borderless windows"
              value: SettingsService.borderSize
              minValue: 0
              maxValue: 8
              unit: "px"
              onValueEdited: function(v) { SettingsService.setValue("borderSize", v) }
            }

            SettingStepperRow {
              title: "Window rounding"
              subtitle: "Corner radius for application windows"
              value: SettingsService.rounding
              minValue: 0
              maxValue: 32
              step: 2
              unit: "px"
              onValueEdited: function(v) { SettingsService.setValue("rounding", v) }
            }

            SettingStepperRow {
              title: "Inner gaps"
              subtitle: "Space between tiled windows"
              value: SettingsService.gapsIn
              minValue: 0
              maxValue: 32
              unit: "px"
              onValueEdited: function(v) { SettingsService.setValue("gapsIn", v) }
            }

            SettingStepperRow {
              title: "Outer gaps"
              subtitle: "Space between windows and screen edges"
              value: SettingsService.gapsOut
              minValue: 0
              maxValue: 48
              unit: "px"
              onValueEdited: function(v) { SettingsService.setValue("gapsOut", v) }
            }
          }

          SectionCard {
            Text { text: "Compositor Effects"; textFormat: Text.PlainText; color: Theme.primary; font.family: Style.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }

            SettingToggleRow {
              title: "Blur"
              subtitle: "Frosted background blur behind shell overlays"
              checked: SettingsService.blurEnabled
              onToggled: function(on) { SettingsService.setValue("blurEnabled", on) }
            }

            SettingToggleRow {
              title: "Drop shadows"
              subtitle: "Subtle elevation shadow beneath windows"
              checked: SettingsService.shadowEnabled
              onToggled: function(on) { SettingsService.setValue("shadowEnabled", on) }
            }

            SettingToggleRow {
              title: "Animations"
              subtitle: "Material 3 motion curves for windows and workspaces"
              checked: SettingsService.animationsEnabled
              onToggled: function(on) { SettingsService.setValue("animationsEnabled", on) }
            }
          }
        }

        // Page 4: Weather
        ColumnLayout {
          visible: settingsWin.currentPage === 4
          Layout.fillWidth: true
          spacing: 14

          SectionCard {
            Text { text: "Location (empty = auto by IP via wttr.in)"; textFormat: Text.PlainText; color: Theme.fgSurface; font.family: Style.fontFamily; font.pixelSize: 13; font.weight: Font.Medium }

            RowLayout {
              Layout.fillWidth: true
              spacing: 8

              Rectangle {
                Layout.fillWidth: true
                implicitHeight: 38
                radius: 19
                color: Theme.surfaceContainerHigh

                TextInput {
                  id: cityInput
                  anchors.fill: parent
                  anchors.leftMargin: 14
                  anchors.rightMargin: 14
                  verticalAlignment: TextInput.AlignVCenter
                  color: Theme.fgSurface
                  font.family: Style.fontFamily
                  font.pixelSize: 13
                  text: SettingsService.weatherCity
                  selectByMouse: true
                  onAccepted: SettingsService.setValue("weatherCity", text)
                }
              }

              IconButton {
                iconText: "check"
                labelText: "Save"
                active: true
                baseColor: Theme.primaryContainer
                contentColor: Theme.fgPrimaryContainer
                horizontalPadding: 14
                onClicked: SettingsService.setValue("weatherCity", cityInput.text)
              }
            }

            SettingToggleRow {
              title: "Use Fahrenheit (°F)"
              subtitle: "Switch between Celsius (°C) and Fahrenheit (°F)"
              checked: SettingsService.weatherFahrenheit
              onToggled: function(on) { SettingsService.setValue("weatherFahrenheit", on) }
            }

            SettingStepperRow {
              title: "Refresh interval"
              subtitle: "Minutes between automatic weather updates"
              value: SettingsService.weatherIntervalMin
              minValue: 5
              maxValue: 180
              step: 5
              unit: "m"
              onValueEdited: function(v) { SettingsService.setValue("weatherIntervalMin", v) }
            }
          }
        }

        // Page 5: On-Screen Keyboard
        ColumnLayout {
          visible: settingsWin.currentPage === 5
          Layout.fillWidth: true
          spacing: 14

          SectionCard {
            SettingToggleRow {
              title: "Show On-Screen Keyboard"
              subtitle: "Toggle the ydotool virtual keyboard (Wayland + XWayland)"
              checked: ShellState.oskOpen
              onToggled: function(on) { ShellState.oskOpen = on }
            }

            SettingToggleRow {
              title: "Reserve screen space when open"
              subtitle: "Push tiled windows up instead of floating over them"
              checked: SettingsService.oskPinned
              onToggled: function(on) { SettingsService.setValue("oskPinned", on) }
            }
          }
        }

        // Page 6: About
        ColumnLayout {
          visible: settingsWin.currentPage === 6
          Layout.fillWidth: true
          spacing: 14

          SectionCard {
            Text { text: "nixos"; textFormat: Text.PlainText; color: Theme.fgSurface; font.family: Style.fontFamily; font.pixelSize: 18; font.weight: Font.DemiBold }
            Text {
              text: "Minimal Material 3 / Android-inspired Quickshell Desktop Shell powered by live matugen theming, Hyprland Lua, and declarative NixOS."
              textFormat: Text.PlainText
              wrapMode: Text.Wrap
              Layout.fillWidth: true
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: 13
            }
            Text {
              text: "Settings file: " + SettingsService.settingsPath
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.monoFamily
              font.pixelSize: 11
            }
            Text {
              text: "Shortcut: Super + , opens Settings · Super + C opens Quick Settings · Super + Shift + W opens Wallpapers"
              textFormat: Text.PlainText
              wrapMode: Text.Wrap
              Layout.fillWidth: true
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: 12
            }
          }
        }
      }
    }
  }
}
