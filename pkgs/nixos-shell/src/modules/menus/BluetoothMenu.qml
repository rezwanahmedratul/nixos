pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

FlyoutMenu {
  id: root

  popupName: "bluetooth"
  layerNamespace: "nixos-bluetooth"
  panelWidth: 348

  onOpened: {
    if (BluetoothService.available && BluetoothService.enabled
        && (!QcyService.deviceConnected || QcyService.daemonConnected)) {
      BluetoothService.setDiscovering(true)
    }
    if (QcyService.deviceConnected && QcyService.daemonConnected) {
      QcyService.refresh()
    }
  }

  onMenuClosed: {
    BluetoothService.setDiscovering(false)
  }

  FlyoutHeader {
    iconName: BluetoothService.iconGlyph()
    iconActive: BluetoothService.enabled && BluetoothService.connectedCount > 0
    titleText: "Bluetooth"
    subtitleText: BluetoothService.statusText

    Rectangle {
      visible: BluetoothService.available && BluetoothService.enabled
      width: 32
      height: 32
      radius: 16
      color: BluetoothService.discovering ? Theme.primaryContainer : Theme.lucidTileBg

      MaterialSymbol {
        anchors.centerIn: parent
        text: "bluetooth_searching"
        iconSize: 16
        color: BluetoothService.discovering ? Theme.fgPrimaryContainer : Theme.fgSurface
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          TooltipService.hideAll()
          BluetoothService.setDiscovering(!BluetoothService.discovering)
        }
      }

      TooltipTrigger {
        allowWhilePopupOpen: true
        placement: "below"
        tooltipTitle: BluetoothService.discovering ? "Stop searching" : "Search for devices"
      }
    }

    ToggleSwitch {
      visible: BluetoothService.available
      checked: BluetoothService.enabled
      onToggled: BluetoothService.toggleAdapter()
    }
  }

  component DeviceRow: Rectangle {
    id: btRow
    required property var dev
    property bool isPaired: false
    readonly property bool isConnected: !!(dev && dev.connected)
    readonly property string batLabel: BluetoothService.batteryLabel(dev)

    width: parent ? parent.width : 320
    height: 46
    radius: 16
    color: isConnected
      ? Theme.primaryContainer
      : (btMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidCardBg)

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: 10
      anchors.rightMargin: 8
      spacing: 10

      Rectangle {
        Layout.preferredWidth: 30
        Layout.preferredHeight: 30
        radius: 15
        color: btRow.isConnected ? Theme.primary : Theme.lucidTileBg

        MaterialSymbol {
          anchors.centerIn: parent
          text: BluetoothService.deviceIcon(btRow.dev)
          color: btRow.isConnected ? Theme.fgPrimary : Theme.fgSurface
          iconSize: 16
          fill: btRow.isConnected ? 1 : 0
        }
      }

      Column {
        Layout.fillWidth: true
        spacing: 1

        Text {
          width: parent.width
          text: BluetoothService.deviceLabel(btRow.dev)
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: btRow.isConnected ? Theme.fgPrimaryContainer : Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeBody
          font.weight: btRow.isConnected ? Font.DemiBold : Font.Medium
        }

        Text {
          visible: btRow.isConnected || btRow.batLabel !== ""
          text: btRow.isConnected
            ? (btRow.batLabel !== "" ? ("Connected · " + btRow.batLabel) : "Connected")
            : btRow.batLabel
          textFormat: Text.PlainText
          color: btRow.isConnected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: 10
          opacity: 0.85
        }
      }

      IconButton {
        visible: btRow.isConnected
        iconText: "link_off"
        iconPixelSize: 15
        baseColor: "transparent"
        contentColor: Theme.fgPrimaryContainer
        tooltipTitle: "Disconnect"
        tooltipPlacement: "above"
        onClicked: if (btRow.dev) btRow.dev.disconnect()
      }

      IconButton {
        visible: btRow.isConnected || btRow.isPaired
        iconText: "delete"
        iconPixelSize: 15
        baseColor: "transparent"
        hoverColor: Theme.errorContainer
        contentColor: btRow.isConnected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
        tooltipTitle: "Forget device"
        tooltipPlacement: "above"
        onClicked: BluetoothService.forgetDevice(btRow.dev)
      }
    }

    MouseArea {
      id: btMouse
      anchors.fill: parent
      anchors.rightMargin: btRow.isConnected ? 66 : (btRow.isPaired ? 34 : 0)
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: BluetoothService.toggleDevice(btRow.dev)
    }
  }

  Text {
    visible: !BluetoothService.available
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    topPadding: 12
    bottomPadding: 12
    text: "No Bluetooth adapter available"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.fontSizeSm
  }

  Text {
    visible: BluetoothService.available && BluetoothService.enabled
      && BluetoothService.connectedDevices.length === 0
      && BluetoothService.pairedDevices.length === 0
      && BluetoothService.availableDevices.length === 0
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    topPadding: 14
    bottomPadding: 14
    text: BluetoothService.discovering ? "Searching for devices…" : "No devices found"
    textFormat: Text.PlainText
    color: Theme.fgSurfaceVariant
    font.family: Style.fontFamily
    font.pixelSize: Style.fontSizeSm
  }

  // QCY Earbuds controls (shown when a QCY device is connected)
  Rectangle {
    visible: QcyService.deviceConnected
    width: parent.width
    radius: 16
    color: Theme.lucidCardBg
    implicitHeight: qcyCol.implicitHeight + 20

    Column {
      id: qcyCol
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: 10
      spacing: 8

      // Header + battery + sync button
      RowLayout {
        width: parent.width
        spacing: 8

        MaterialSymbol {
          text: "headphones"
          iconSize: 16
          color: Theme.primary
        }

        Column {
          Layout.fillWidth: true
          spacing: 1

          Text {
            width: parent.width
            text: QcyService.modelName !== "" ? QcyService.modelName : QcyService.deviceName
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
            font.weight: Font.DemiBold
          }

          Text {
            visible: QcyService.leftBattery >= 0 || QcyService.busy || QcyService.lastError !== ""
            width: parent.width
            elide: Text.ElideRight
            text: QcyService.lastError !== ""
              ? QcyService.lastError
              : (QcyService.busy && QcyService.statusText !== ""
                ? QcyService.statusText
                : ("L " + QcyService.leftBattery + "% · R " + QcyService.rightBattery + "%"
                  + (QcyService.caseBattery > 0 ? (" · Case " + QcyService.caseBattery + "%") : "")))
            textFormat: Text.PlainText
            color: QcyService.lastError !== "" ? Theme.error : Theme.fgSurfaceVariant
            font.family: Style.monoFamily
            font.pixelSize: 10
          }
        }

        IconButton {
          iconText: "sync"
          iconPixelSize: 15
          enabled: QcyService.deviceConnected
          baseColor: "transparent"
          contentColor: Theme.fgSurfaceVariant
          tooltipTitle: "Refresh earbuds"
          tooltipPlacement: "above"
          onClicked: QcyService.refresh()
        }
      }

      // Noise Control primary mode strip: Normal / ANC / Transparency
      RowLayout {
        width: parent.width
        spacing: 6
        enabled: QcyService.daemonConnected
        opacity: QcyService.daemonConnected ? 1.0 : 0.45

        Repeater {
          model: [
            { id: "off", label: "Normal", icon: "hearing_disabled" },
            { id: "anc", label: "ANC", icon: "noise_control_on" },
            { id: "transparency", label: "Trans", icon: "hearing" }
          ]

          delegate: Rectangle {
            id: modeChip
            required property var modelData
            readonly property bool isActive: QcyService.ancMode === modelData.id

            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: 15
            color: isActive
              ? Theme.primaryContainer
              : (modeMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidTileBg)

            Row {
              anchors.centerIn: parent
              spacing: 4

              MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: modeChip.modelData.icon
                iconSize: 14
                color: modeChip.isActive ? Theme.fgPrimaryContainer : Theme.fgSurface
              }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                text: modeChip.modelData.label
                textFormat: Text.PlainText
                color: modeChip.isActive ? Theme.fgPrimaryContainer : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: 11
                font.weight: modeChip.isActive ? Font.DemiBold : Font.Medium
              }
            }

            MouseArea {
              id: modeMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: QcyService.setAncMode(modeChip.modelData.id)
            }
          }
        }
      }

      // ANC scene selector (shown when ANC is active)
      Column {
        visible: QcyService.ancMode === "anc"
        enabled: QcyService.daemonConnected
        opacity: QcyService.daemonConnected ? 1.0 : 0.45
        width: parent.width
        spacing: 6

        Text {
          leftPadding: 2
          text: "NOISE CANCELLING MODE"
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 9
          font.weight: Font.Bold
          font.letterSpacing: 0.7
        }

        Flow {
          width: parent.width
          spacing: 5

          Repeater {
            model: QcyService.ancSceneOptions

            delegate: Rectangle {
              id: sceneChip
              required property var modelData
              readonly property bool isActive: QcyService.ancScene === modelData.id

              width: Math.max(58, sceneLabel.implicitWidth + 18)
              height: 26
              radius: 13
              color: isActive
                ? Theme.primary
                : (sceneMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidTileBg)

              Text {
                id: sceneLabel
                anchors.centerIn: parent
                text: sceneChip.modelData.label
                textFormat: Text.PlainText
                color: sceneChip.isActive ? Theme.fgPrimary : Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: 10
                font.weight: sceneChip.isActive ? Font.DemiBold : Font.Medium
              }

              MouseArea {
                id: sceneMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: QcyService.setAncScene(sceneChip.modelData.id)
              }
            }
          }
        }

        // Strength levels (1-3) for Noisy, Commuting, Indoor
        RowLayout {
          visible: QcyService.sceneHasLevels
          width: parent.width
          spacing: 6

          Text {
            text: "Level"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: 10
            font.weight: Font.Medium
          }

          Repeater {
            model: [
              { level: 1, label: "Low" },
              { level: 2, label: "Mid" },
              { level: 3, label: "High" }
            ]

            delegate: Rectangle {
              id: lvlChip
              required property var modelData
              readonly property bool isActive: QcyService.ancLevel === modelData.level

              Layout.fillWidth: true
              Layout.preferredHeight: 26
              radius: 13
              color: isActive
                ? Theme.primaryContainer
                : (lvlMouse.containsMouse ? Theme.lucidTileHover : Theme.lucidTileBg)

              Text {
                anchors.centerIn: parent
                text: lvlChip.modelData.label
                textFormat: Text.PlainText
                color: lvlChip.isActive ? Theme.fgPrimaryContainer : Theme.fgSurface
                font.family: Style.monoFamily
                font.pixelSize: 11
                font.weight: lvlChip.isActive ? Font.Bold : Font.Medium
              }

              MouseArea {
                id: lvlMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: QcyService.setAncLevel(lvlChip.modelData.level)
              }
            }
          }
        }
      }

      // Gaming mode toggle
      RowLayout {
        width: parent.width
        spacing: 8
        enabled: QcyService.daemonConnected
        opacity: QcyService.daemonConnected ? 1.0 : 0.45

        MaterialSymbol {
          text: "sports_esports"
          iconSize: 16
          color: QcyService.gamingMode ? Theme.primary : Theme.fgSurfaceVariant
        }

        Text {
          Layout.fillWidth: true
          text: "Gaming mode"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
          font.weight: Font.Medium
        }

        ToggleSwitch {
          checked: QcyService.gamingMode
          onToggled: QcyService.toggleGamingMode()
        }
      }

      // Sleeping mode toggle
      RowLayout {
        width: parent.width
        spacing: 8
        enabled: QcyService.daemonConnected
        opacity: QcyService.daemonConnected ? 1.0 : 0.45

        MaterialSymbol {
          text: "bedtime"
          iconSize: 16
          color: QcyService.sleepMode ? Theme.primary : Theme.fgSurfaceVariant
        }

        Text {
          Layout.fillWidth: true
          text: "Sleeping mode"
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
          font.weight: Font.Medium
        }

        ToggleSwitch {
          checked: QcyService.sleepMode
          onToggled: QcyService.toggleSleepMode()
        }
      }
    }
  }

  // Connected section
  Column {
    visible: BluetoothService.available && BluetoothService.enabled && BluetoothService.connectedDevices.length > 0
    width: parent.width
    spacing: 5

    Text {
      leftPadding: 4
      text: "CONNECTED"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Bold
      font.letterSpacing: 0.8
    }

    Repeater {
      model: BluetoothService.connectedDevices

      delegate: DeviceRow {
        required property var modelData
        dev: modelData
        isPaired: true
      }
    }
  }

  // Paired section
  Column {
    visible: BluetoothService.available && BluetoothService.enabled && BluetoothService.pairedDevices.length > 0
    width: parent.width
    spacing: 5

    Text {
      leftPadding: 4
      topPadding: BluetoothService.connectedDevices.length > 0 ? 4 : 0
      text: "PAIRED"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Bold
      font.letterSpacing: 0.8
    }

    Repeater {
      model: BluetoothService.pairedDevices

      delegate: DeviceRow {
        required property var modelData
        dev: modelData
        isPaired: true
      }
    }
  }

  // Available section
  Column {
    visible: BluetoothService.available && BluetoothService.enabled && BluetoothService.availableDevices.length > 0
    width: parent.width
    spacing: 5

    Text {
      leftPadding: 4
      topPadding: (BluetoothService.connectedDevices.length > 0 || BluetoothService.pairedDevices.length > 0) ? 4 : 0
      text: "AVAILABLE"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: 10
      font.weight: Font.Bold
      font.letterSpacing: 0.8
    }

    Repeater {
      model: BluetoothService.availableDevices.slice(0, 8)

      delegate: DeviceRow {
        required property var modelData
        dev: modelData
        isPaired: false
      }
    }
  }
}
