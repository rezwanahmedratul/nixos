pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"
import "../../services/internal/BatteryHistory.js" as BatteryHistory
import "../controlcenter"

FlyoutMenu {
  id: root

  popupName: "power"
  layerNamespace: "nixos-power"
  panelWidth: 320
  enableNavKeys: true
  itemCount: 6

  property bool cursorActive: false
  property string pendingAction: ""
  readonly property int navIndex: root.cursorActive ? root.selectedIndex : -1

  function runPowerAction(actionId) {
    root.pendingAction = ""
    confirmTimer.stop()
    ShellState.closePopup("power")
    LauncherService.executePowerAction({ id: actionId })
  }

  function requestDestructiveAction(actionId) {
    if (root.pendingAction === actionId) {
      root.runPowerAction(actionId)
      return
    }
    root.pendingAction = actionId
    confirmTimer.restart()
  }

  function activateItem(idx) {
    switch (idx) {
      case 0:
        ShellState.toggleStayAwake()
        break
      case 1:
        ShellState.toggleLidGuard()
        break
      case 2:
        root.runPowerAction("lock")
        break
      case 3:
        root.runPowerAction("suspend")
        break
      case 4:
        root.requestDestructiveAction("reboot")
        break
      case 5:
        root.requestDestructiveAction("poweroff")
        break
    }
  }

  onOpened: {
    root.cursorActive = false
    root.selectedIndex = -1
    root.pendingAction = ""
    confirmTimer.stop()
    BatteryService.refreshUsageChart()
    BatteryService.refreshSleepStats()
  }

  onMenuClosed: {
    root.cursorActive = false
    root.selectedIndex = -1
    root.pendingAction = ""
    confirmTimer.stop()
  }

  onNavMoveRequested: function(dx, dy) {
    if (!root.cursorActive) {
      root.cursorActive = true
      if (root.selectedIndex < 0) root.selectedIndex = 0
      return
    }
    if (dx !== 0 && dy === 0) {
      root.selectedIndex = (root.selectedIndex + dx + root.itemCount) % root.itemCount
    }
  }

  onNavActivateRequested: {
    if (root.navIndex >= 0) root.activateItem(root.navIndex)
  }

  onNavShortcutRequested: function(key) {
    if (key === "r") {
      BatteryService.refreshUsageChart()
      BatteryService.refreshSleepStats()
    } else if (key === "a") {
      ShellState.toggleStayAwake()
    } else if (key === "g") {
      ShellState.toggleLidGuard()
    }
  }

  Timer {
    id: confirmTimer
    interval: 4000
    repeat: false
    onTriggered: root.pendingAction = ""
  }

  FlyoutHeader {
    iconName: BatteryService.iconGlyph()
    iconActive: BatteryService.isCharging || (BatteryService.hasBattery && BatteryService.percentage > 20)
    titleText: BatteryService.hasBattery ? (BatteryService.percentage + "%") : "AC Power"
    subtitleText: BatteryService.hasBattery
      ? (BatteryService.isCharging ? "Charging" : (BatteryService.isFull ? "Fully charged" : "Discharging"))
      : "Plugged in"
  }

  // Open charge bar + inline telemetry directly on L0
  Column {
    visible: BatteryService.hasBattery
    width: parent.width
    spacing: Style.space2

    Rectangle {
      width: parent.width
      height: 10
      radius: Style.radiusFull
      color: Theme.applyAlpha(Theme.fgSurface, 0.12)

      Rectangle {
        visible: BatteryService.percentage > 0
        width: Math.min(parent.width, Math.max(4, parent.width * (BatteryService.percentage / 100.0)))
        height: parent.height
        radius: Style.radiusFull
        color: (!BatteryService.isCharging && BatteryService.percentage <= 20)
          ? Theme.error
          : Theme.primary

        Behavior on width {
          NumberAnimation { duration: Style.motionDefault; easing.type: Easing.OutCubic }
        }
      }
    }

    Text {
      visible: BatteryService.timeRemainingLabel !== ""
        || BatteryService.energyRateLabel !== ""
        || BatteryService.healthPercent >= 0
      width: parent.width
      text: {
        const parts = []
        if (BatteryService.timeRemainingLabel !== "") parts.push(BatteryService.timeRemainingLabel)
        if (BatteryService.energyRateLabel !== "") parts.push(BatteryService.energyRateLabel)
        if (BatteryService.healthPercent >= 0) parts.push("Health " + BatteryService.healthPercent + "%")
        return parts.join(" · ")
      }
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.textSm
      font.features: Style.tabularNums
    }

    // S0ix deep-sleep telemetry readout (only tinted when low)
    RowLayout {
      visible: BatteryService.lastSleep !== null
      width: parent.width
      spacing: Style.space2

      MaterialSymbol {
        text: "bedtime"
        iconSize: 14
        color: BatteryService.s0ixLow ? Theme.error : Theme.primary
      }

      Text {
        Layout.fillWidth: true
        text: BatteryService.sleepSummary
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: BatteryService.s0ixLow ? Theme.error : Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textXs
        font.features: Style.tabularNums
      }
    }
  }

  // Hairline above 24h chart
  Rectangle {
    visible: BatteryService.hasBattery
    width: parent.width
    height: 1
    color: Theme.strokeHairline
  }

  // Open 24-hour battery usage bar chart directly on L0
  Column {
    visible: BatteryService.hasBattery
    width: parent.width
    spacing: Style.space2

    RowLayout {
      width: parent.width

      Text {
        text: "Last 24h"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.textSm
        font.weight: Font.DemiBold
      }

      Item { Layout.fillWidth: true }

      Text {
        visible: BatteryService.usageChart.hasData
        text: BatteryHistory.formatDurationShort(BatteryService.usageChart.screen)
          + (BatteryService.usageChart.used > 0 ? (" · −" + Math.round(BatteryService.usageChart.used) + "%") : "")
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.textXs
        font.features: Style.tabularNums
      }
    }

    Row {
      id: barsRow
      width: parent.width
      height: 44
      spacing: 2

      readonly property real barWidth: Math.max(4, Math.floor((width - spacing * 23) / 24))

      Repeater {
        model: BatteryService.usageChart.columns

        delegate: Item {
          id: barCell
          required property var modelData
          required property int index

          readonly property bool hasLevel: modelData.level >= 0
          readonly property bool measured: !!modelData.measured
          readonly property bool plugged: !!modelData.mostlyPlugged
          readonly property real barFrac: hasLevel ? Math.max(0.06, modelData.level / 100.0) : 0.08

          width: barsRow.barWidth
          height: barsRow.height

          Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: Math.max(3, Math.round(parent.height * barCell.barFrac))
            radius: 2
            color: !barCell.hasLevel
              ? Theme.applyAlpha(Theme.fgSurface, 0.12)
              : (barCell.plugged ? Theme.primary : Theme.secondary)
            opacity: barCell.measured ? (barMouse.containsMouse ? 1.0 : 0.85) : 0.32
          }

          MouseArea {
            id: barMouse
            anchors.fill: parent
            hoverEnabled: true
          }

          TooltipTrigger {
            allowWhilePopupOpen: true
            placement: "above"
            tooltipTitle: BatteryHistory.formatHourRange(barCell.modelData.start)
              + (barCell.hasLevel
                ? (" · " + (barCell.measured ? "" : "~") + Math.round(barCell.modelData.level) + "%")
                : " · No data")
            tooltipRows: {
              const rows = []
              rows.push({ label: "Power", value: barCell.plugged ? "Plugged in" : "On battery" })
              if (barCell.modelData.screen > 0) {
                rows.push({ label: "Screen on", value: BatteryHistory.formatDurationShort(barCell.modelData.screen) })
              }
              if (barCell.modelData.used > 0) {
                rows.push({ label: "Used", value: barCell.modelData.used.toFixed(1) + "%" })
              }
              return rows
            }
          }
        }
      }
    }
  }

  // Hairline above profile & toggles
  Rectangle {
    width: parent.width
    height: 1
    color: Theme.strokeHairline
  }

  // Power profile switcher (flattened directly on L0 by Wave 2C)
  PowerProfileSection {
    width: parent.width
  }

  // Stay Awake & Lid Guard quick ghost/tonal chips
  RowLayout {
    width: parent.width
    spacing: Style.space2

    Rectangle {
      readonly property bool selected: root.navIndex === 0
      Layout.fillWidth: true
      implicitHeight: 34
      radius: Style.radiusMd
      color: ShellState.stayAwake
        ? Theme.surfaceActive
        : (awakeMouse.containsMouse ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08) : Theme.applyAlpha(Theme.fgSurface, 0.05))
      border.width: 0

      Row {
        anchors.centerIn: parent
        spacing: Style.space1 + 2

        MaterialSymbol {
          anchors.verticalCenter: parent.verticalCenter
          text: "coffee"
          iconSize: 16
          fill: ShellState.stayAwake ? 1 : 0
          color: ShellState.stayAwake ? Theme.fgPrimaryContainer : Theme.fgSurface
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: "Stay Awake"
          textFormat: Text.PlainText
          color: ShellState.stayAwake ? Theme.fgPrimaryContainer : Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.textSm
          font.weight: Font.Medium
        }
      }

      MouseArea {
        id: awakeMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: { root.cursorActive = true; root.selectedIndex = 0 }
        onClicked: ShellState.toggleStayAwake()
      }

      TooltipTrigger {
        allowWhilePopupOpen: true
        placement: "above"
        tooltipTitle: "Toggle Stay Awake (A)"
      }
    }

    Rectangle {
      readonly property bool selected: root.navIndex === 1
      Layout.fillWidth: true
      implicitHeight: 34
      radius: Style.radiusMd
      color: ShellState.lidGuardActive
        ? Theme.surfaceActive
        : (lidMouse.containsMouse ? Theme.stateLayer("transparent", Theme.fgSurface, 0.08) : Theme.applyAlpha(Theme.fgSurface, 0.05))
      border.width: 0

      Row {
        anchors.centerIn: parent
        spacing: Style.space1 + 2

        MaterialSymbol {
          anchors.verticalCenter: parent.verticalCenter
          text: ShellState.lidGuardActive ? "shield_lock" : "shield"
          iconSize: 16
          fill: ShellState.lidGuardActive ? 1 : 0
          color: ShellState.lidGuardActive ? Theme.fgPrimaryContainer : Theme.fgSurface
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: "Lid Guard"
          textFormat: Text.PlainText
          color: ShellState.lidGuardActive ? Theme.fgPrimaryContainer : Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: Style.textSm
          font.weight: Font.Medium
        }
      }

      MouseArea {
        id: lidMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: { root.cursorActive = true; root.selectedIndex = 1 }
        onClicked: ShellState.toggleLidGuard()
      }

      TooltipTrigger {
        allowWhilePopupOpen: true
        placement: "above"
        tooltipTitle: "Toggle Lid Guard (G)"
      }
    }
  }

  // Hairline above system stats strip
  Rectangle {
    width: parent.width
    height: 1
    color: Theme.strokeHairline
  }

  // Borderless 4-column typographic system stats strip
  GridLayout {
    width: parent.width
    columns: 4
    columnSpacing: Style.space1
    rowSpacing: 0

    Repeater {
      model: [
        { icon: "memory", label: "CPU", val: SystemStatsService.cpuPercent + "%" },
        { icon: "database", label: "RAM", val: SystemStatsService.ramUsedLabel },
        { icon: "thermostat", label: "Temp", val: SystemStatsService.tempLabel },
        { icon: "schedule", label: "Up", val: SystemStatsService.uptimeLabel }
      ]

      delegate: Item {
        id: statItem
        required property var modelData
        Layout.fillWidth: true
        implicitHeight: statCol.implicitHeight + Style.space1

        Column {
          id: statCol
          anchors.centerIn: parent
          spacing: 2

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: statItem.modelData.label
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.textXs
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: statItem.modelData.val
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.textSm
            font.weight: Font.DemiBold
            font.features: Style.tabularNums
          }
        }

        TooltipTrigger {
          allowWhilePopupOpen: true
          placement: "above"
          tooltipTitle: statItem.modelData.label + ": " + statItem.modelData.val
        }
      }
    }
  }

  // Hairline above power actions
  Rectangle {
    width: parent.width
    height: 1
    color: Theme.strokeHairline
  }

  // Power actions row (2-tap inline confirm for Reboot / Shut down)
  RowLayout {
    width: parent.width
    spacing: Style.space1

    Repeater {
      model: [
        { idx: 2, id: "lock", icon: "lock", label: "Lock", destructive: false },
        { idx: 3, id: "suspend", icon: "bedtime", label: "Sleep", destructive: false },
        { idx: 4, id: "reboot", icon: "restart_alt", label: "Reboot", destructive: true },
        { idx: 5, id: "poweroff", icon: "power_settings_new", label: "Off", destructive: true }
      ]

      delegate: Rectangle {
        id: pwrBtn
        required property var modelData
        readonly property bool selected: root.navIndex === modelData.idx
        readonly property bool armed: modelData.destructive && root.pendingAction === modelData.id

        Layout.fillWidth: true
        implicitHeight: 50
        radius: Style.radiusMd
        color: armed
          ? Theme.errorContainer
          : (pwrMouse.containsMouse || selected
            ? (modelData.destructive
              ? Theme.stateLayer("transparent", Theme.error, 0.14)
              : Theme.stateLayer("transparent", Theme.fgSurface, 0.08))
            : "transparent")
        border.width: 0

        Behavior on color {
          ColorAnimation { duration: Style.motionFast; easing.type: Easing.OutCubic }
        }

        Column {
          anchors.centerIn: parent
          spacing: 3

          MaterialSymbol {
            anchors.horizontalCenter: parent.horizontalCenter
            text: pwrBtn.armed ? "warning" : pwrBtn.modelData.icon
            iconSize: 18
            fill: pwrBtn.armed ? 1 : 0
            color: pwrBtn.armed
              ? Theme.fgErrorContainer
              : (pwrBtn.modelData.destructive ? Theme.error : Theme.fgSurface)
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: pwrBtn.armed ? "Confirm" : pwrBtn.modelData.label
            textFormat: Text.PlainText
            color: pwrBtn.armed
              ? Theme.fgErrorContainer
              : (pwrBtn.modelData.destructive ? Theme.error : Theme.fgSurfaceVariant)
            font.family: Style.fontFamily
            font.pixelSize: Style.textXs
            font.weight: pwrBtn.armed ? Font.Bold : Font.Medium
          }
        }

        MouseArea {
          id: pwrMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onEntered: { root.cursorActive = true; root.selectedIndex = pwrBtn.modelData.idx }
          onClicked: root.activateItem(pwrBtn.modelData.idx)
        }

        TooltipTrigger {
          allowWhilePopupOpen: true
          placement: "above"
          tooltipTitle: pwrBtn.armed
            ? ("Click again to " + pwrBtn.modelData.label.toLowerCase())
            : (pwrBtn.modelData.destructive ? (pwrBtn.modelData.label + " (click twice to confirm)") : pwrBtn.modelData.label)
        }
      }
    }
  }
}
