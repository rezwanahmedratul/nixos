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

  readonly property int pendingHours: Math.min(23, Math.max(0, parseInt(customHoursInput.text || "0", 10) || 0))
  readonly property int pendingMinutes: Math.min(59, Math.max(0, parseInt(customMinutesInput.text || "0", 10) || 0))
  readonly property int pendingCustomSeconds: pendingHours * 3600 + pendingMinutes * 60
  readonly property bool showCustomEditor: PomodoroService.mode === "custom"
    && !PomodoroService.running
    && PomodoroService.remainingSeconds === PomodoroService.durationSeconds
  readonly property bool canApplyCustom: pendingCustomSeconds >= 60 && pendingCustomSeconds <= PomodoroService.maxCustomDurationSeconds

  function pad2(n) {
    const v = Math.max(0, Math.floor(Number(n) || 0))
    return v < 10 ? ("0" + v) : String(v)
  }

  function syncCustomInputs(force) {
    const total = Math.max(0, PomodoroService.customDurationSeconds)
    const hrs = Math.min(23, Math.floor(total / 3600))
    const mins = Math.min(59, Math.floor((total % 3600) / 60))
    if (force || !customHoursInput.activeFocus) {
      customHoursInput.text = pad2(hrs)
    }
    if (force || !customMinutesInput.activeFocus) {
      customMinutesInput.text = pad2(mins)
    }
  }

  function applyCustomDuration(startAfter) {
    const hrs = Math.min(23, Math.max(0, parseInt(customHoursInput.text || "0", 10) || 0))
    const mins = Math.min(59, Math.max(0, parseInt(customMinutesInput.text || "0", 10) || 0))
    const total = hrs * 3600 + mins * 60
    customHoursInput.text = pad2(hrs)
    customMinutesInput.text = pad2(mins)
    if (total < 60 || total > PomodoroService.maxCustomDurationSeconds) return false
    const ok = PomodoroService.setCustomDuration(total)
    if (ok) {
      customHoursInput.focus = false
      customMinutesInput.focus = false
      if (startAfter) PomodoroService.start()
    }
    return ok
  }

  function stepHours(delta) {
    const next = Math.max(0, Math.min(23, pendingHours + delta))
    customHoursInput.text = pad2(next)
    const total = next * 3600 + pendingMinutes * 60
    if (total >= 60 && total <= PomodoroService.maxCustomDurationSeconds) {
      PomodoroService.setCustomDuration(total)
    }
  }

  function stepMinutes(delta) {
    const totalMins = pendingHours * 60 + pendingMinutes + delta
    const clamped = Math.max(0, Math.min(23 * 60 + 59, totalMins))
    const nextHrs = Math.floor(clamped / 60)
    const nextMins = clamped % 60
    customHoursInput.text = pad2(nextHrs)
    customMinutesInput.text = pad2(nextMins)
    const total = nextHrs * 3600 + nextMins * 60
    if (total >= 60 && total <= PomodoroService.maxCustomDurationSeconds) {
      PomodoroService.setCustomDuration(total)
    }
  }

  function handleStartOrToggle() {
    if (showCustomEditor) {
      applyCustomDuration(true)
    } else {
      PomodoroService.toggle()
    }
  }

  Component.onCompleted: syncCustomInputs(true)

  Connections {
    target: PomodoroService
    function onCustomDurationSecondsChanged() {
      root.syncCustomInputs(false)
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

    // Countdown display card (with inline Hours / Minutes editor in Custom mode)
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

        // Editable Hours / Minutes picker when idle in Custom mode
        RowLayout {
          visible: root.showCustomEditor
          width: parent.width
          spacing: Style.spacingXs

          // Hours column
          ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Text {
              Layout.fillWidth: true
              horizontalAlignment: Text.AlignHCenter
              text: "Hours"
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: 11
              font.weight: Font.Medium
            }

            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 46
              radius: Style.roundingMd
              color: Theme.surfaceContainerHighest
              border.width: customHoursInput.activeFocus ? 2 : 1
              border.color: customHoursInput.activeFocus ? Theme.primary : Theme.layer0Border

              Behavior on border.color {
                ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
              }

              WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                  if (event.angleDelta.y > 0) root.stepHours(1)
                  else if (event.angleDelta.y < 0) root.stepHours(-1)
                }
              }

              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                spacing: 0

                Rectangle {
                  Layout.preferredWidth: 28
                  Layout.preferredHeight: 34
                  radius: Style.roundingSm
                  color: hrMinusHover.hovered ? Theme.layer3 : "transparent"

                  MaterialSymbol {
                    anchors.centerIn: parent
                    text: "remove"
                    iconSize: 16
                    color: root.pendingHours > 0 ? Theme.fgSurface : Theme.fgSurfaceVariant
                    opacity: root.pendingHours > 0 ? 1.0 : 0.4
                  }

                  HoverHandler { id: hrMinusHover }
                  MouseArea {
                    anchors.fill: parent
                    enabled: root.pendingHours > 0
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.stepHours(-1)
                  }
                }

                Item {
                  Layout.fillWidth: true
                  Layout.fillHeight: true

                  Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    visible: customHoursInput.text === ""
                    text: "00"
                    textFormat: Text.PlainText
                    color: Theme.fgSurfaceVariant
                    opacity: 0.45
                    font.family: Style.monoFamily
                    font.pixelSize: 22
                    font.weight: Font.Bold
                  }

                  TextInput {
                    id: customHoursInput
                    anchors.fill: parent
                    horizontalAlignment: TextInput.AlignHCenter
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.fgSurface
                    selectionColor: Theme.primary
                    selectedTextColor: Theme.fgPrimary
                    font.family: Style.monoFamily
                    font.pixelSize: 22
                    font.weight: Font.Bold
                    maximumLength: 2
                    selectByMouse: true
                    inputMethodHints: Qt.ImhDigitsOnly
                    validator: RegularExpressionValidator { regularExpression: /[0-9]{0,2}/ }
                    KeyNavigation.tab: customMinutesInput
                    KeyNavigation.backtab: customMinutesInput
                    onActiveFocusChanged: {
                      if (activeFocus) {
                        selectAll()
                      } else {
                        root.applyCustomDuration(false)
                      }
                    }
                    onAccepted: root.applyCustomDuration(true)
                  }
                }

                Rectangle {
                  Layout.preferredWidth: 28
                  Layout.preferredHeight: 34
                  radius: Style.roundingSm
                  color: hrPlusHover.hovered ? Theme.layer3 : "transparent"

                  MaterialSymbol {
                    anchors.centerIn: parent
                    text: "add"
                    iconSize: 16
                    color: root.pendingHours < 23 ? Theme.fgSurface : Theme.fgSurfaceVariant
                    opacity: root.pendingHours < 23 ? 1.0 : 0.4
                  }

                  HoverHandler { id: hrPlusHover }
                  MouseArea {
                    anchors.fill: parent
                    enabled: root.pendingHours < 23
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.stepHours(1)
                  }
                }
              }
            }
          }

          // Colon separator aligned with the input boxes
          Text {
            Layout.alignment: Qt.AlignBottom
            Layout.preferredHeight: 46
            verticalAlignment: Text.AlignVCenter
            text: ":"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.monoFamily
            font.pixelSize: 24
            font.weight: Font.Bold
          }

          // Minutes column
          ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Text {
              Layout.fillWidth: true
              horizontalAlignment: Text.AlignHCenter
              text: "Minutes"
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: 11
              font.weight: Font.Medium
            }

            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 46
              radius: Style.roundingMd
              color: Theme.surfaceContainerHighest
              border.width: customMinutesInput.activeFocus ? 2 : 1
              border.color: customMinutesInput.activeFocus ? Theme.primary : Theme.layer0Border

              Behavior on border.color {
                ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
              }

              WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: function(event) {
                  if (event.angleDelta.y > 0) root.stepMinutes(1)
                  else if (event.angleDelta.y < 0) root.stepMinutes(-1)
                }
              }

              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                spacing: 0

                Rectangle {
                  Layout.preferredWidth: 28
                  Layout.preferredHeight: 34
                  radius: Style.roundingSm
                  color: minMinusHover.hovered ? Theme.layer3 : "transparent"

                  MaterialSymbol {
                    anchors.centerIn: parent
                    text: "remove"
                    iconSize: 16
                    color: (root.pendingHours > 0 || root.pendingMinutes > 0) ? Theme.fgSurface : Theme.fgSurfaceVariant
                    opacity: (root.pendingHours > 0 || root.pendingMinutes > 0) ? 1.0 : 0.4
                  }

                  HoverHandler { id: minMinusHover }
                  MouseArea {
                    anchors.fill: parent
                    enabled: root.pendingHours > 0 || root.pendingMinutes > 0
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.stepMinutes(-1)
                  }
                }

                Item {
                  Layout.fillWidth: true
                  Layout.fillHeight: true

                  Text {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    visible: customMinutesInput.text === ""
                    text: "00"
                    textFormat: Text.PlainText
                    color: Theme.fgSurfaceVariant
                    opacity: 0.45
                    font.family: Style.monoFamily
                    font.pixelSize: 22
                    font.weight: Font.Bold
                  }

                  TextInput {
                    id: customMinutesInput
                    anchors.fill: parent
                    horizontalAlignment: TextInput.AlignHCenter
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.fgSurface
                    selectionColor: Theme.primary
                    selectedTextColor: Theme.fgPrimary
                    font.family: Style.monoFamily
                    font.pixelSize: 22
                    font.weight: Font.Bold
                    maximumLength: 2
                    selectByMouse: true
                    inputMethodHints: Qt.ImhDigitsOnly
                    validator: RegularExpressionValidator { regularExpression: /[0-9]{0,2}/ }
                    KeyNavigation.tab: customHoursInput
                    KeyNavigation.backtab: customHoursInput
                    onActiveFocusChanged: {
                      if (activeFocus) {
                        selectAll()
                      } else {
                        root.applyCustomDuration(false)
                      }
                    }
                    onAccepted: root.applyCustomDuration(true)
                  }
                }

                Rectangle {
                  Layout.preferredWidth: 28
                  Layout.preferredHeight: 34
                  radius: Style.roundingSm
                  color: minPlusHover.hovered ? Theme.layer3 : "transparent"

                  MaterialSymbol {
                    anchors.centerIn: parent
                    text: "add"
                    iconSize: 16
                    color: (root.pendingHours < 23 || root.pendingMinutes < 59) ? Theme.fgSurface : Theme.fgSurfaceVariant
                    opacity: (root.pendingHours < 23 || root.pendingMinutes < 59) ? 1.0 : 0.4
                  }

                  HoverHandler { id: minPlusHover }
                  MouseArea {
                    anchors.fill: parent
                    enabled: root.pendingHours < 23 || root.pendingMinutes < 59
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.stepMinutes(1)
                  }
                }
              }
            }
          }
        }

        // Countdown readout (shown for presets, or while Custom timer is running/paused)
        Text {
          visible: !root.showCustomEditor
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
        readonly property bool canStart: !root.showCustomEditor || root.canApplyCustom
        Layout.fillWidth: true
        Layout.preferredHeight: 40
        radius: Style.roundingFull
        opacity: canStart ? 1.0 : 0.45
        color: PomodoroService.running
          ? (toggleHover.hovered ? Qt.lighter(Theme.secondaryContainer, 1.08) : Theme.secondaryContainer)
          : (canStart && toggleHover.hovered ? Qt.lighter(Theme.primary, 1.08) : Theme.primary)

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
          enabled: !root.showCustomEditor || root.canApplyCustom
          cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: root.handleStartOrToggle()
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
