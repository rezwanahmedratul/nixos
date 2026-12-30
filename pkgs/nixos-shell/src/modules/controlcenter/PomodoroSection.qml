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
    { id: "longBreak", label: "Long" },
    { id: "custom", label: "Custom" }
  ]

  readonly property int pendingCustomSeconds: {
    const h = Math.max(0, parseInt(customHoursInput.text || "0", 10) || 0)
    const m = Math.max(0, parseInt(customMinutesInput.text || "0", 10) || 0)
    const s = Math.max(0, parseInt(customSecondsInput.text || "0", 10) || 0)
    return h * 3600 + m * 60 + s
  }

  readonly property bool canApplyCustom: pendingCustomSeconds >= 1 && pendingCustomSeconds <= PomodoroService.maxCustomDurationSeconds

  function syncCustomInputs() {
    const total = Math.max(0, PomodoroService.customDurationSeconds)
    const hrs = Math.floor(total / 3600)
    const mins = Math.floor((total % 3600) / 60)
    const secs = total % 60
    customHoursInput.text = hrs > 0 ? String(hrs) : "0"
    customMinutesInput.text = String(mins)
    customSecondsInput.text = String(secs)
  }

  function applyCustomDuration() {
    if (!canApplyCustom) return
    if (PomodoroService.setCustomDuration(pendingCustomSeconds)) {
      customHoursInput.focus = false
      customMinutesInput.focus = false
      customSecondsInput.focus = false
    }
  }

  Component.onCompleted: syncCustomInputs()

  Connections {
    target: PomodoroService
    function onCustomDurationSecondsChanged() {
      root.syncCustomInputs()
    }
  }

  implicitHeight: pomoCol.implicitHeight + Style.spacingMd * 2
  radius: Style.roundingLg
  color: Theme.surfaceContainerLow
  border.width: 0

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
        color: PomodoroService.completedSessions > 0 ? Theme.primary : Theme.layer2

        Row {
          id: badgeRow
          anchors.centerIn: parent
          spacing: 4

          MaterialSymbol {
            anchors.verticalCenter: parent.verticalCenter
            text: "local_fire_department"
            iconSize: 13
            fill: PomodoroService.completedSessions > 0 ? 1 : 0
            color: PomodoroService.completedSessions > 0 ? Theme.fgPrimary : Theme.fgSurfaceVariant
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: String(PomodoroService.completedSessions)
            textFormat: Text.PlainText
            color: PomodoroService.completedSessions > 0 ? Theme.fgPrimary : Theme.fgSurfaceVariant
            font.family: Style.monoFamily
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
              ? Theme.primary
              : (modeHover.hovered ? Theme.layer3 : "transparent")

            Behavior on color {
              ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
            }

            Text {
              anchors.centerIn: parent
              text: modePill.modelData.label
              textFormat: Text.PlainText
              color: modePill.selected ? Theme.fgPrimary : Theme.fgSurfaceVariant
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

    // Custom duration editor (visible in Custom mode)
    Rectangle {
      visible: PomodoroService.mode === "custom"
      width: parent.width
      implicitHeight: customCol.implicitHeight + Style.spacingSm * 2
      radius: Style.roundingMd
      color: Theme.layer2

      Column {
        id: customCol
        anchors.fill: parent
        anchors.margins: Style.spacingSm
        spacing: Style.spacingSm

        RowLayout {
          width: parent.width
          spacing: Style.spacingXs

          // Hours input
          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: Style.roundingSm
            color: Theme.surfaceContainerHighest
            border.width: 1
            border.color: customHoursInput.activeFocus ? Theme.primary : Theme.layer0Border

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 6
              anchors.rightMargin: 6
              spacing: 2

              TextInput {
                id: customHoursInput
                Layout.fillWidth: true
                horizontalAlignment: TextInput.AlignRight
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fgSurface
                selectionColor: Theme.primary
                selectedTextColor: Theme.fgPrimary
                font.family: Style.monoFamily
                font.pixelSize: Style.fontSizeBody
                font.weight: Font.Medium
                maximumLength: 2
                inputMethodHints: Qt.ImhDigitsOnly
                validator: RegularExpressionValidator { regularExpression: /[0-9]{0,2}/ }
                onAccepted: root.applyCustomDuration()
              }

              Text {
                text: "h"
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
              }
            }
          }

          // Minutes input
          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: Style.roundingSm
            color: Theme.surfaceContainerHighest
            border.width: 1
            border.color: customMinutesInput.activeFocus ? Theme.primary : Theme.layer0Border

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 6
              anchors.rightMargin: 6
              spacing: 2

              TextInput {
                id: customMinutesInput
                Layout.fillWidth: true
                horizontalAlignment: TextInput.AlignRight
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fgSurface
                selectionColor: Theme.primary
                selectedTextColor: Theme.fgPrimary
                font.family: Style.monoFamily
                font.pixelSize: Style.fontSizeBody
                font.weight: Font.Medium
                maximumLength: 2
                inputMethodHints: Qt.ImhDigitsOnly
                validator: RegularExpressionValidator { regularExpression: /[0-9]{0,2}/ }
                onAccepted: root.applyCustomDuration()
              }

              Text {
                text: "m"
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
              }
            }
          }

          // Seconds input
          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: Style.roundingSm
            color: Theme.surfaceContainerHighest
            border.width: 1
            border.color: customSecondsInput.activeFocus ? Theme.primary : Theme.layer0Border

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 6
              anchors.rightMargin: 6
              spacing: 2

              TextInput {
                id: customSecondsInput
                Layout.fillWidth: true
                horizontalAlignment: TextInput.AlignRight
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fgSurface
                selectionColor: Theme.primary
                selectedTextColor: Theme.fgPrimary
                font.family: Style.monoFamily
                font.pixelSize: Style.fontSizeBody
                font.weight: Font.Medium
                maximumLength: 2
                inputMethodHints: Qt.ImhDigitsOnly
                validator: RegularExpressionValidator { regularExpression: /[0-9]{0,2}/ }
                onAccepted: root.applyCustomDuration()
              }

              Text {
                text: "s"
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
              }
            }
          }

          // Apply button
          Rectangle {
            id: setCustomBtn
            Layout.preferredWidth: 52
            Layout.preferredHeight: 34
            radius: Style.roundingSm
            color: root.canApplyCustom
              ? (setCustomHover.hovered ? Qt.lighter(Theme.primary, 1.1) : Theme.primary)
              : Theme.layer3
            opacity: root.canApplyCustom ? 1.0 : 0.45

            Behavior on color {
              ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
            }

            Text {
              anchors.centerIn: parent
              text: "Set"
              textFormat: Text.PlainText
              color: root.canApplyCustom ? Theme.fgPrimary : Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeSm
              font.weight: Font.DemiBold
            }

            HoverHandler { id: setCustomHover }
            MouseArea {
              anchors.fill: parent
              enabled: root.canApplyCustom
              cursorShape: root.canApplyCustom ? Qt.PointingHandCursor : Qt.ArrowCursor
              onClicked: root.applyCustomDuration()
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
          text: PomodoroService.modeLabel(PomodoroService.mode)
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
          font.pixelSize: PomodoroService.formattedTime.length > 5 ? 36 : 44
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
