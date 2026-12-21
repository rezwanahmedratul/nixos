pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  id: root

  readonly property var modes: [
    { id: "focus", label: "Focus" },
    { id: "shortBreak", label: "Short" },
    { id: "longBreak", label: "Long" }
  ]

  implicitHeight: pomoCol.implicitHeight + Style.spacingMd * 2
  radius: Style.roundingLg
  color: Theme.layer1
  border.width: 1
  border.color: Theme.layer0Border

  Behavior on color {
    enabled: Theme.animateColors
    ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
  }

  Column {
    id: pomoCol
    anchors.fill: parent
    anchors.margins: Style.spacingMd
    spacing: Style.spacingMd

    // Header row: icon + title + completed sessions badge
    RowLayout {
      width: parent.width
      spacing: Style.spacingSm

      MaterialSymbol {
        text: "timer"
        iconSize: 18
        fill: PomodoroService.running ? 1 : 0
        color: PomodoroService.running ? Theme.primary : Theme.fgSurface
      }

      Text {
        Layout.fillWidth: true
        text: "Pomodoro"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: 15
        font.weight: Font.DemiBold
      }

      Rectangle {
        Layout.preferredWidth: badgeRow.implicitWidth + 16
        Layout.preferredHeight: 24
        radius: Style.roundingFull
        color: PomodoroService.completedSessions > 0 ? Theme.primaryContainer : Theme.layer2

        Row {
          id: badgeRow
          anchors.centerIn: parent
          spacing: 4

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: "local_fire_department"
            iconSize: 13
            fill: PomodoroService.completedSessions > 0 ? 1 : 0
            color: PomodoroService.completedSessions > 0 ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: PomodoroService.completedSessions + (PomodoroService.completedSessions === 1 ? " session" : " sessions")
            textFormat: Text.PlainText
            color: PomodoroService.completedSessions > 0 ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
            font.weight: Font.DemiBold
          }
        }
      }
    }

    // Mode pills
    Rectangle {
      width: parent.width
      height: 36
      radius: Style.roundingFull
      color: Theme.layer2

      RowLayout {
        anchors.fill: parent
        anchors.margins: 3
        spacing: 3

        Repeater {
          model: root.modes

          delegate: Rectangle {
            id: modePill
            required property var modelData
            readonly property bool selected: PomodoroService.mode === modelData.id

            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Style.roundingFull
            color: selected
              ? Theme.primaryContainer
              : (modeHover.hovered ? Theme.layer3 : "transparent")

            Behavior on color {
              ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
            }

            Text {
              anchors.centerIn: parent
              text: modePill.modelData.label
              textFormat: Text.PlainText
              color: modePill.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              font.weight: modePill.selected ? Font.DemiBold : Font.Medium
            }

            HoverHandler { id: modeHover }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: PomodoroService.setMode(modePill.modelData.id)
            }
          }
        }
      }
    }

    // Countdown display card
    Rectangle {
      width: parent.width
      implicitHeight: displayCol.implicitHeight + Style.spacingLg * 2
      radius: Style.roundingMd
      color: Theme.layer2

      Column {
        id: displayCol
        anchors.fill: parent
        anchors.margins: Style.spacingLg
        spacing: Style.spacingMd

        Text {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          text: PomodoroService.modeLabel(PomodoroService.mode) + (PomodoroService.running ? " · Running" : " · Ready")
          textFormat: Text.PlainText
          color: PomodoroService.running ? Theme.primary : Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: Style.fontSizeSm
          font.weight: Font.DemiBold
        }

        Text {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          text: PomodoroService.formattedTime
          textFormat: Text.PlainText
          color: PomodoroService.running ? Theme.primary : Theme.fgSurface
          font.family: Style.monoFamily
          font.pixelSize: 44
          font.weight: Font.Bold

          Behavior on color {
            enabled: Theme.animateColors
            ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
          }
        }

        // Progress bar
        Rectangle {
          width: parent.width
          height: 8
          radius: Style.roundingFull
          color: Theme.surfaceContainerHighest
          clip: true

          Rectangle {
            width: Math.max(0, Math.min(parent.width, parent.width * PomodoroService.progress))
            height: parent.height
            radius: Style.roundingFull
            color: Theme.primary

            Behavior on width {
              NumberAnimation { duration: Style.motionDefaultMs; easing.type: Easing.OutCubic }
            }
          }
        }
      }
    }

    // Action buttons
    RowLayout {
      width: parent.width
      spacing: Style.spacingSm

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 40
        radius: Style.roundingFull
        color: PomodoroService.running
          ? (toggleHover.hovered ? Qt.lighter(Theme.secondaryContainer, 1.08) : Theme.secondaryContainer)
          : (toggleHover.hovered ? Qt.lighter(Theme.primary, 1.08) : Theme.primary)

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Row {
          anchors.centerIn: parent
          spacing: Style.spacingXs

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: PomodoroService.running ? "pause" : "play_arrow"
            iconSize: 20
            fill: 1
            color: PomodoroService.running ? Theme.fgSecondaryContainer : Theme.fgPrimary
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: PomodoroService.running ? "Pause" : "Start"
            textFormat: Text.PlainText
            color: PomodoroService.running ? Theme.fgSecondaryContainer : Theme.fgPrimary
            font.family: Style.fontFamily
            font.pixelSize: 13
            font.weight: Font.DemiBold
          }
        }

        HoverHandler { id: toggleHover }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: PomodoroService.toggle()
        }
      }

      Rectangle {
        Layout.preferredWidth: 100
        Layout.preferredHeight: 40
        radius: Style.roundingFull
        color: resetHover.hovered ? Theme.layer3 : Theme.layer2
        border.width: 1
        border.color: Theme.layer0Border

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Row {
          anchors.centerIn: parent
          spacing: Style.spacingXs

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: "restart_alt"
            iconSize: 18
            color: Theme.fgSurface
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Reset"
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 13
            font.weight: Font.Medium
          }
        }

        HoverHandler { id: resetHover }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: PomodoroService.reset()
        }
      }
    }
  }
}
