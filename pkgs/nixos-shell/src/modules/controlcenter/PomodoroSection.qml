pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  id: root

  // Hidden by default so flyout headers (e.g. ClockMenu) never show duplicate titles.
  property bool showHeader: false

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

  implicitHeight: pomoCol.implicitHeight
  color: "transparent"
  border.width: 0

  Column {
    id: pomoCol
    width: parent.width
    spacing: Style.space3

    // Optional header row (hidden when embedded in ClockMenu)
    RowLayout {
      visible: root.showHeader
      width: parent.width
      spacing: Style.space2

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
        font.pixelSize: Style.textTitle
        font.weight: Font.DemiBold
      }

      Rectangle {
        Layout.preferredWidth: badgeRow.implicitWidth + 14
        Layout.preferredHeight: 24
        radius: Style.radiusFull
        color: PomodoroService.completedSessions > 0 ? Theme.primaryContainer : Theme.surfaceInteractive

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
            text: String(PomodoroService.completedSessions)
            textFormat: Text.PlainText
            color: PomodoroService.completedSessions > 0 ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textSm
            font.weight: Font.DemiBold
            font.features: Style.tabularNums
          }
        }
      }
    }

    // Mode pills
    Rectangle {
      width: parent.width
      height: 36
      radius: Style.radiusFull
      color: Theme.surfaceInteractive

      RowLayout {
        anchors.fill: parent
        anchors.margins: 3
        spacing: 2

        Repeater {
          model: root.modes

          delegate: Rectangle {
            id: modePill
            required property var modelData
            readonly property bool selected: PomodoroService.mode === modelData.id

            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Style.radiusFull
            color: selected
              ? Theme.primary
              : (modeHover.hovered ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08) : "transparent")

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

    // Open countdown area (no nested card)
    Column {
      id: displayCol
      width: parent.width
      topPadding: Style.space2
      bottomPadding: Style.space2
      spacing: Style.space3

      // Editable Hours / Minutes picker when idle in Custom mode
      RowLayout {
        visible: root.showCustomEditor
        width: parent.width
        spacing: Style.space1

        // Hours column
        ColumnLayout {
          Layout.fillWidth: true
          spacing: Style.space1

          Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: "Hours"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textSm
            font.weight: Font.Medium
          }

          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            radius: Style.radiusMd
            color: Theme.surfaceInteractive
            border.width: customHoursInput.activeFocus ? 1.5 : 0
            border.color: Theme.strokeFocus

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
                radius: Style.radiusSm
                color: hrMinusHover.hovered ? Theme.surfaceInteractiveHover : "transparent"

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
                  font.pixelSize: Style.textHero
                  font.weight: Font.Bold
                  font.features: Style.tabularNums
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
                  font.pixelSize: Style.textHero
                  font.weight: Font.Bold
                  font.features: Style.tabularNums
                  maximumLength: 2
                  selectByMouse: true
                  inputMethodHints: Qt.ImhDigitsOnly
                  validator: RegularExpressionValidator { regularExpression: /(?:[01]?[0-9]|2[0-3])/ }
                  KeyNavigation.tab: customMinutesInput
                  KeyNavigation.backtab: customMinutesInput
                  Keys.onEscapePressed: function(event) {
                    focus = false
                    event.accepted = true
                  }
                  onActiveFocusChanged: {
                    if (activeFocus) selectAll()
                    else root.applyCustomDuration(false)
                  }
                  onAccepted: root.applyCustomDuration(true)
                }
              }

              Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 34
                radius: Style.radiusSm
                color: hrPlusHover.hovered ? Theme.surfaceInteractiveHover : "transparent"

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
          spacing: Style.space1

          Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: "Minutes"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textSm
            font.weight: Font.Medium
          }

          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            radius: Style.radiusMd
            color: Theme.surfaceInteractive
            border.width: customMinutesInput.activeFocus ? 1.5 : 0
            border.color: Theme.strokeFocus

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
                radius: Style.radiusSm
                color: minMinusHover.hovered ? Theme.surfaceInteractiveHover : "transparent"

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
                  font.pixelSize: Style.textHero
                  font.weight: Font.Bold
                  font.features: Style.tabularNums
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
                  font.pixelSize: Style.textHero
                  font.weight: Font.Bold
                  font.features: Style.tabularNums
                  maximumLength: 2
                  selectByMouse: true
                  inputMethodHints: Qt.ImhDigitsOnly
                  validator: RegularExpressionValidator { regularExpression: /[0-5]?[0-9]/ }
                  KeyNavigation.tab: customHoursInput
                  KeyNavigation.backtab: customHoursInput
                  Keys.onEscapePressed: function(event) {
                    focus = false
                    event.accepted = true
                  }
                  onActiveFocusChanged: {
                    if (activeFocus) selectAll()
                    else root.applyCustomDuration(false)
                  }
                  onAccepted: root.applyCustomDuration(true)
                }
              }

              Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 34
                radius: Style.radiusSm
                color: minPlusHover.hovered ? Theme.surfaceInteractiveHover : "transparent"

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

      // Countdown readout (tabular numerals prevent jitter)
      Text {
        visible: !root.showCustomEditor
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: PomodoroService.formattedTime
        textFormat: Text.PlainText
        color: PomodoroService.running ? Theme.primary : Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: PomodoroService.formattedTime.length > 5 ? 36 : 46
        font.weight: Font.Bold
        font.features: Style.tabularNums

        Behavior on color {
          enabled: Theme.animateColors
          ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
        }
      }

      // Subtle completed sessions line when embedded without header
      Row {
        visible: !root.showHeader && PomodoroService.completedSessions > 0 && !root.showCustomEditor
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space1

        MaterialSymbol {
          anchors.verticalCenter: parent.verticalCenter
          text: "local_fire_department"
          iconSize: 13
          fill: 1
          color: Theme.primary
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: PomodoroService.completedSessions + (PomodoroService.completedSessions === 1 ? " session completed" : " sessions completed")
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: Style.textSm
          font.features: Style.tabularNums
        }
      }

      // Progress bar (shown once the timer has started)
      Rectangle {
        visible: PomodoroService.running
          || (PomodoroService.remainingSeconds > 0 && PomodoroService.remainingSeconds < PomodoroService.durationSeconds)
        width: parent.width
        height: 6
        radius: Style.radiusFull
        color: Theme.applyAlpha(Theme.fgSurface, 0.12)
        clip: true

        Rectangle {
          width: Math.max(0, Math.min(parent.width, parent.width * PomodoroService.progress))
          height: parent.height
          radius: Style.radiusFull
          color: Theme.primary

          Behavior on width {
            enabled: !Style.reduceMotion
            NumberAnimation { duration: Style.motionDefault; easing.type: Easing.OutCubic }
          }
        }
      }
    }

    Rectangle {
      width: parent.width
      height: 1
      color: Theme.strokeHairline
    }

    // Action buttons (borderless minimal pills)
    RowLayout {
      width: parent.width
      spacing: Style.space2

      Rectangle {
        readonly property bool canStart: !root.showCustomEditor || root.canApplyCustom
        Layout.fillWidth: true
        Layout.preferredHeight: 40
        radius: Style.radiusFull
        opacity: canStart ? 1.0 : 0.45
        color: PomodoroService.running
          ? (toggleHover.hovered
            ? Theme.stateLayer(Theme.secondaryContainer, Theme.fgSecondaryContainer, 0.10)
            : Theme.secondaryContainer)
          : (canStart && toggleHover.hovered
            ? Theme.stateLayer(Theme.primary, Theme.fgPrimary, 0.10)
            : Theme.primary)

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Row {
          anchors.centerIn: parent
          spacing: Style.space1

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
            font.pixelSize: Style.textBody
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
        Layout.preferredWidth: 96
        Layout.preferredHeight: 40
        radius: Style.radiusFull
        color: resetHover.hovered ? Theme.surfaceInteractiveHover : Theme.surfaceInteractive
        border.width: 0

        Behavior on color {
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        Row {
          anchors.centerIn: parent
          spacing: Style.space1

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
            font.pixelSize: Style.textBody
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
