pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../components"
import "../services"
import "settings"

FloatingWindow {
  id: settingsWin

  title: "Desktop Settings"
  visible: ShellState.settingsOpen
  implicitWidth: 940
  implicitHeight: 650
  minimumSize: Qt.size(720, 480)
  color: Style.isLucid ? Theme.lucidShellBg : Theme.surfaceContainerLowest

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

  RowLayout {
    anchors.fill: parent
    spacing: 0

    // Left Navigation Rail
    Rectangle {
      Layout.preferredWidth: Style.isLucid ? 244 : 232
      Layout.fillHeight: true
      color: Style.isLucid ? Theme.lucidCardBg : Theme.surfaceContainerLow

      Rectangle {
        visible: Style.isLucid
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 1
        color: Theme.lucidDivider
      }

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
            color: Theme.primary

            MaterialSymbol {
              anchors.centerIn: parent
              text: "settings"
              iconSize: 20
              fill: 1
              color: Theme.fgPrimary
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
              ? (Style.isLucid ? Theme.primaryContainer : Theme.primary)
              : (navArea.containsMouse ? (Style.isLucid ? Theme.lucidTileHover : Theme.surfaceContainerHigh) : "transparent")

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
                color: navBtn.selected
                  ? (Style.isLucid ? Theme.fgPrimaryContainer : Theme.fgPrimary)
                  : Theme.fgSurfaceVariant
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: navBtn.modelData.label
                textFormat: Text.PlainText
                color: navBtn.selected
                  ? (Style.isLucid ? Theme.fgPrimaryContainer : Theme.fgPrimary)
                  : Theme.fgSurface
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

        AppearancePage { visible: settingsWin.currentPage === 0 }
        WallpaperPage { visible: settingsWin.currentPage === 1 }
        BarPage { visible: settingsWin.currentPage === 2 }
        HyprlandPage { visible: settingsWin.currentPage === 3 }
        WeatherPage { visible: settingsWin.currentPage === 4 }
        OskPage { visible: settingsWin.currentPage === 5 }
        AboutPage { visible: settingsWin.currentPage === 6 }
      }
    }
  }
}
