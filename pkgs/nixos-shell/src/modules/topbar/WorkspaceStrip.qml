pragma ComponentBehavior: Bound
import QtQuick
import "../../components"
import "../../services"

Item {
  id: wsCluster

  required property int activeWsId
  required property color adaptiveFg
  required property color adaptiveFgMuted
  required property color adaptiveDotIdle

  readonly property string effectiveStyle: (StyleConfig.isLucid && StyleConfig.lucidBarStyleWorkspaces !== "inherit")
    ? StyleConfig.lucidBarStyleWorkspaces
    : SettingsService.barWorkspaceStyle

  anchors.verticalCenter: parent ? parent.verticalCenter : undefined
  implicitWidth: (
    effectiveStyle === "dots" ? wsDotsRow.implicitWidth
    : (effectiveStyle === "shapes" ? wsShapesRow.implicitWidth
    : (effectiveStyle === "numbers" ? wsNumbersRow.implicitWidth
    : wsOmanixRow.implicitWidth))
  ) + 4
  implicitHeight: Style.barHeight - 8

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.NoButton | Qt.RightButton
    onClicked: function(mouse) {
      if (mouse.button === Qt.RightButton) ShellState.toggleOverview()
    }
    onWheel: function(wheel) {
      if (wheel.angleDelta.y > 0) HyprlandService.cycleWorkspace(-1)
      else if (wheel.angleDelta.y < 0) HyprlandService.cycleWorkspace(1)
    }
  }

  // Style 1: "dots" (original focused number + subtle dots)
  Row {
    id: wsDotsRow
    visible: wsCluster.effectiveStyle === "dots"
    anchors.centerIn: parent
    spacing: 8

    Repeater {
      model: HyprlandService.workspaceIds()

      delegate: Item {
        id: wsItem
        required property int modelData
        readonly property bool focused: wsCluster.activeWsId === modelData
        readonly property bool occupied: HyprlandService.isWorkspaceOccupied(modelData)

        anchors.verticalCenter: parent.verticalCenter
        width: focused ? Math.max(12, wsNum.implicitWidth + 2) : (occupied ? 7 : 5)
        height: 20

        Behavior on width {
          NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        Rectangle {
          visible: !wsItem.focused
          anchors.centerIn: parent
          width: wsItem.occupied ? 6 : 4
          height: wsItem.occupied ? 6 : 4
          radius: width / 2
          color: wsArea.containsMouse
            ? wsCluster.adaptiveFg
            : (wsItem.occupied ? wsCluster.adaptiveFgMuted : wsCluster.adaptiveDotIdle)

          Behavior on color {
            ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
          }
        }

        Text {
          id: wsNum
          visible: wsItem.focused
          anchors.centerIn: parent
          text: wsItem.modelData === 10 ? "0" : String(wsItem.modelData)
          textFormat: Text.PlainText
          color: Theme.primary
          font.family: Style.fontFamily
          font.pixelSize: 13
          font.weight: Font.Bold
        }

        MouseArea {
          id: wsArea
          anchors.fill: parent
          anchors.margins: -4
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: HyprlandService.focusWorkspace(wsItem.modelData)
        }
      }
    }
  }

  // Style 2: "omanix" (numbers 1-5+, focused shows filled dot glyph, empty dimmed)
  Row {
    id: wsOmanixRow
    visible: wsCluster.effectiveStyle === "omanix"
    anchors.centerIn: parent
    spacing: 4

    Repeater {
      model: HyprlandService.workspaceIds()

      delegate: Item {
        id: omItem
        required property int modelData
        readonly property bool focused: wsCluster.activeWsId === modelData
        readonly property bool occupied: HyprlandService.isWorkspaceOccupied(modelData)

        anchors.verticalCenter: parent.verticalCenter
        width: 20
        height: 22

        Text {
          anchors.centerIn: parent
          text: omItem.focused ? "\uDB85\uDCFB" : (omItem.modelData === 10 ? "0" : String(omItem.modelData))
          textFormat: Text.PlainText
          color: omItem.focused ? Theme.primary : wsCluster.adaptiveFg
          opacity: omItem.occupied || omItem.focused || omArea.containsMouse ? 1.0 : 0.45
          font.family: omItem.focused ? Style.monoFamily : Style.fontFamily
          font.pixelSize: 12
          font.weight: omItem.occupied || omItem.focused ? Font.DemiBold : Font.Medium

          Behavior on opacity {
            NumberAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
          }
        }

        MouseArea {
          id: omArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: HyprlandService.focusWorkspace(omItem.modelData)
        }
      }
    }
  }

  // Style 3: Lucid "shapes" (empty dot, occupied rounded square/circle, focused elongated pill)
  Row {
    id: wsShapesRow
    visible: wsCluster.effectiveStyle === "shapes"
    anchors.centerIn: parent
    spacing: 7

    Repeater {
      model: HyprlandService.workspaceIds()

      delegate: Item {
        id: shItem
        required property int modelData
        readonly property bool focused: wsCluster.activeWsId === modelData
        readonly property bool occupied: HyprlandService.isWorkspaceOccupied(modelData)

        anchors.verticalCenter: parent.verticalCenter
        width: shItem.focused ? 24 : (shItem.occupied ? 10 : 8)
        height: 20

        Behavior on width {
          NumberAnimation { duration: 180; easing.type: Easing.OutBack }
        }

        Rectangle {
          anchors.centerIn: parent
          width: shItem.focused ? 22 : (shItem.occupied ? 9 : 6)
          height: shItem.focused ? 10 : (shItem.occupied ? 9 : 6)
          radius: shItem.focused ? 5 : (shItem.occupied ? 3 : 3)
          color: shItem.focused
            ? Theme.primary
            : (shArea.containsMouse
              ? wsCluster.adaptiveFg
              : (shItem.occupied ? Theme.applyAlpha(wsCluster.adaptiveFg, 0.72) : wsCluster.adaptiveDotIdle))

          Behavior on width {
            NumberAnimation { duration: 180; easing.type: Easing.OutBack }
          }
          Behavior on color {
            ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
          }
        }

        MouseArea {
          id: shArea
          anchors.fill: parent
          anchors.margins: -3
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: HyprlandService.focusWorkspace(shItem.modelData)
        }
      }
    }
  }

  // Style 4: Lucid "numbers" (numbered pills, focused accent pill, empty dimmed)
  Row {
    id: wsNumbersRow
    visible: wsCluster.effectiveStyle === "numbers"
    anchors.centerIn: parent
    spacing: 4

    Repeater {
      model: HyprlandService.workspaceIds()

      delegate: Item {
        id: nmItem
        required property int modelData
        readonly property bool focused: wsCluster.activeWsId === modelData
        readonly property bool occupied: HyprlandService.isWorkspaceOccupied(modelData)

        anchors.verticalCenter: parent.verticalCenter
        width: nmItem.focused ? 24 : 20
        height: 22

        Rectangle {
          anchors.centerIn: parent
          width: nmItem.focused ? 22 : 18
          height: 18
          radius: 9
          color: nmItem.focused
            ? Theme.primary
            : (nmArea.containsMouse ? Theme.applyAlpha(wsCluster.adaptiveFg, 0.14) : "transparent")
        }

        Text {
          anchors.centerIn: parent
          text: nmItem.modelData === 10 ? "0" : String(nmItem.modelData)
          textFormat: Text.PlainText
          color: nmItem.focused ? Theme.fgPrimary : wsCluster.adaptiveFg
          opacity: nmItem.occupied || nmItem.focused || nmArea.containsMouse ? 1.0 : 0.38
          font.family: Style.fontFamily
          font.pixelSize: 11
          font.weight: nmItem.focused ? Font.Bold : Font.Medium
        }

        MouseArea {
          id: nmArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: HyprlandService.focusWorkspace(nmItem.modelData)
        }
      }
    }
  }
}
