pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"
import "../services/internal/CaptureMath.js" as CaptureMath

// Fullscreen capture overlay:
// - frozen frame background with carved 4-rect dark veil
// - crosshair guides + window hover snap + selection handles + WxH badge
// - top center hint pill
// - live colour loupe in colour mode
// - floating M3 Expressive bottom toolbar pill + shutter FAB
PanelWindow {
  id: overlay

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  screen: HyprlandService.focusedOutput
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-capture"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: CaptureService.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  visible: CaptureService.open || CaptureService.countdownActive

  property bool dragging: false
  property bool hasSelection: false
  property real startX: 0
  property real startY: 0
  property real curX: 0
  property real curY: 0
  property real mouseX: width / 2
  property real mouseY: height / 2
  property color pickedColor: "#ffffff"
  property var hoveredWin: null

  readonly property bool hasLiveRect: hasSelection || dragging
  readonly property var liveRect: CaptureMath.normalizeRect(startX, startY, curX, curY)
  readonly property real selX: hasLiveRect ? liveRect.x : (hoveredWin ? Number(hoveredWin.x) : 0)
  readonly property real selY: hasLiveRect ? liveRect.y : (hoveredWin ? Number(hoveredWin.y) : 0)
  readonly property real selW: hasLiveRect ? liveRect.w : (hoveredWin ? Number(hoveredWin.w) : 0)
  readonly property real selH: hasLiveRect ? liveRect.h : (hoveredWin ? Number(hoveredWin.h) : 0)
  readonly property bool showCutout: (hasLiveRect && selW >= 4 && selH >= 4) || (!hasLiveRect && hoveredWin !== null && CaptureService.mode !== "colour")
  readonly property string mode: CaptureService.mode
  readonly property string target: CaptureService.target

  readonly property string hintText: CaptureMath.hintTextFor(mode, target)

  function formatColor(c) {
    return CaptureMath.formatColor(c, CaptureService.format)
  }

  function findWindowAt(px, py) {
    return CaptureMath.findWindowAt(CaptureService.windows, px, py)
  }

  component ToolbarChip: Rectangle {
    id: chip
    property bool active: false
    property string iconName: ""
    property string labelText: ""
    property bool showLabel: true
    property int chipHeight: 32
    property int iconSize: 15
    property int labelSize: 11
    property int hPad: 18
    property int maxLabelWidth: 0
    property color activeBg: Theme.primaryContainer
    property color activeFg: Theme.fgPrimaryContainer
    property color inactiveIconColor: Theme.fgSurfaceVariant
    property color inactiveLabelColor: Theme.fgSurface
    property color hoverBg: Theme.lucidTileHover
    signal activated()

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    height: chip.chipHeight
    implicitWidth: chip.showLabel ? (chipRow.implicitWidth + chip.hPad) : chip.chipHeight
    radius: chip.chipHeight / 2
    color: chip.active
      ? chip.activeBg
      : (chipMouse.containsMouse ? chip.hoverBg : "transparent")

    Row {
      id: chipRow
      anchors.centerIn: parent
      spacing: chip.iconName !== "" && chip.showLabel ? 5 : 0

      MaterialSymbol {
        visible: chip.iconName !== ""
        anchors.verticalCenter: parent.verticalCenter
        text: chip.iconName
        iconSize: chip.iconSize
        fill: chip.active ? 1 : 0
        color: chip.active ? chip.activeFg : chip.inactiveIconColor
      }

      Text {
        visible: chip.showLabel
        anchors.verticalCenter: parent.verticalCenter
        width: chip.maxLabelWidth > 0 ? Math.min(implicitWidth, chip.maxLabelWidth) : implicitWidth
        elide: chip.maxLabelWidth > 0 ? Text.ElideRight : Text.ElideNone
        text: chip.labelText
        textFormat: Text.PlainText
        font.family: Style.fontFamily
        font.pixelSize: chip.labelSize
        font.weight: chip.active ? Font.Bold : Font.Medium
        color: chip.active ? chip.activeFg : chip.inactiveLabelColor
      }
    }

    MouseArea {
      id: chipMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: chip.activated()
    }
  }

  function samplePixel(px, py) {
    const canvas = colorCanvasLoader.item as Canvas
    if (!canvas || !canvas.available || freezeImg.status !== Image.Ready) return
    const ctx = canvas.getContext("2d")
    if (!ctx) return
    const ix = Math.max(0, Math.min(overlay.width - 1, Math.floor(px)))
    const iy = Math.max(0, Math.min(overlay.height - 1, Math.floor(py)))
    try {
      const d = ctx.getImageData(ix, iy, 1, 1).data
      overlay.pickedColor = Qt.rgba(d[0] / 255.0, d[1] / 255.0, d[2] / 255.0, 1.0)
    } catch (e) {}
  }

  function confirmCapture() {
    if (overlay.mode === "colour") {
      const fmt = overlay.formatColor(overlay.pickedColor)
      CaptureService.copyColor(fmt, fmt)
      return
    }
    if (overlay.hasSelection && overlay.selW >= 4 && overlay.selH >= 4) {
      CaptureService.submitRect({ x: overlay.selX, y: overlay.selY, w: overlay.selW, h: overlay.selH })
    } else if (overlay.hoveredWin && overlay.target === "window") {
      CaptureService.submitRect(overlay.hoveredWin)
    } else {
      CaptureService.submitRect(null)
    }
  }

  function _handleOpen() {
    overlay.dragging = false
    overlay.hasSelection = false
    overlay.hoveredWin = null
    if (colorCanvasLoader.item) {
      const canvas = colorCanvasLoader.item as Canvas
      if (canvas) canvas.requestPaint()
    }
    Qt.callLater(function() { keyScope.forceActiveFocus() })
  }

  Component.onCompleted: {
    if (CaptureService.open) _handleOpen()
  }

  Connections {
    target: CaptureService
    function onOpenChanged() {
      if (CaptureService.open) {
        overlay._handleOpen()
      }
    }
  }

  // Countdown badge (shown after overlay hides when timerSeconds > 0)
  Item {
    anchors.fill: parent
    visible: CaptureService.countdownActive

    Rectangle {
      anchors.centerIn: parent
      width: 120
      height: 120
      radius: 60
      color: Theme.lucidShellBg
      border.width: 2
      border.color: Theme.primary

      Text {
        anchors.centerIn: parent
        text: String(CaptureService.countdownRemaining)
        textFormat: Text.PlainText
        font.family: Style.fontFamily
        font.pixelSize: 54
        font.weight: Font.Bold
        color: Theme.primary
      }
    }
  }

  FocusScope {
    id: keyScope
    anchors.fill: parent
    visible: CaptureService.open
    focus: CaptureService.open

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape) {
        CaptureService.cancel()
        event.accepted = true
      } else if (event.key === Qt.Key_S) {
        CaptureService.setMode("shot")
        event.accepted = true
      } else if (event.key === Qt.Key_R) {
        CaptureService.setMode("record")
        event.accepted = true
      } else if (event.key === Qt.Key_T) {
        CaptureService.setMode("text")
        event.accepted = true
      } else if (event.key === Qt.Key_Q) {
        CaptureService.setMode("qr")
        event.accepted = true
      } else if (event.key === Qt.Key_C) {
        CaptureService.setMode("colour")
        event.accepted = true
      } else if (event.key === Qt.Key_E) {
        CaptureService.markup = !CaptureService.markup
        event.accepted = true
      } else if (event.key === Qt.Key_W) {
        CaptureService.setTarget("window")
        event.accepted = true
      } else if (event.key === Qt.Key_Tab) {
        CaptureService.setTarget(CaptureService.target === "region" ? "window" : "region")
        event.accepted = true
      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
        overlay.confirmCapture()
        event.accepted = true
      }
    }

    // Frozen desktop background
    Image {
      id: freezeImg
      anchors.fill: parent
      cache: false
      asynchronous: false
      fillMode: Image.Stretch
      source: CaptureService.freezePath !== "" ? ("file://" + CaptureService.freezePath) : ""
      onStatusChanged: {
        if (status === Image.Ready && colorCanvasLoader.item) {
          const canvas = colorCanvasLoader.item as Canvas
          if (canvas) canvas.requestPaint()
        }
      }
    }

    // Hidden canvas allocated only while Colour mode is active
    Loader {
      id: colorCanvasLoader
      active: CaptureService.open && CaptureService.mode === "colour"
      sourceComponent: Canvas {
        width: overlay.width
        height: overlay.height
        visible: false
        onPaint: {
          const ctx = getContext("2d")
          if (!ctx || freezeImg.status !== Image.Ready) return
          ctx.drawImage(freezeImg, 0, 0, width, height)
        }
        Component.onCompleted: {
          if (freezeImg.status === Image.Ready) requestPaint()
        }
      }
    }

    // 4-rect dimmed veil carving a clear cutout around active selection / window
    Rectangle {
      visible: !overlay.showCutout
      anchors.fill: parent
      color: Qt.rgba(0, 0, 0, 0.34)
    }

    Rectangle {
      visible: overlay.showCutout
      x: 0; y: 0
      width: parent.width
      height: Math.max(0, overlay.selY)
      color: Qt.rgba(0, 0, 0, 0.42)
    }
    Rectangle {
      visible: overlay.showCutout
      x: 0; y: overlay.selY + overlay.selH
      width: parent.width
      height: Math.max(0, parent.height - (overlay.selY + overlay.selH))
      color: Qt.rgba(0, 0, 0, 0.42)
    }
    Rectangle {
      visible: overlay.showCutout
      x: 0; y: overlay.selY
      width: Math.max(0, overlay.selX)
      height: overlay.selH
      color: Qt.rgba(0, 0, 0, 0.42)
    }
    Rectangle {
      visible: overlay.showCutout
      x: overlay.selX + overlay.selW
      y: overlay.selY
      width: Math.max(0, parent.width - (overlay.selX + overlay.selW))
      height: overlay.selH
      color: Qt.rgba(0, 0, 0, 0.42)
    }

    // Crosshair guides (LucidShot style)
    Rectangle {
      visible: !overlay.dragging && !overlay.hasSelection
      x: overlay.mouseX
      y: 0
      width: 1
      height: parent.height
      color: Theme.applyAlpha(Theme.primary, 0.65)
    }
    Rectangle {
      visible: !overlay.dragging && !overlay.hasSelection
      x: 0
      y: overlay.mouseY
      width: parent.width
      height: 1
      color: Theme.applyAlpha(Theme.primary, 0.65)
    }

    // Selection / hovered window highlight frame
    Rectangle {
      visible: overlay.showCutout
      x: overlay.selX
      y: overlay.selY
      width: overlay.selW
      height: overlay.selH
      color: "transparent"
      border.width: 2
      border.color: Theme.primary
      radius: (!overlay.hasLiveRect && overlay.hoveredWin) ? 10 : 2

      // Corner handles (when region selected or dragging)
      Rectangle { visible: overlay.hasLiveRect; x: -4; y: -4; width: 9; height: 9; radius: 4.5; color: Theme.primary }
      Rectangle { visible: overlay.hasLiveRect; x: parent.width - 5; y: -4; width: 9; height: 9; radius: 4.5; color: Theme.primary }
      Rectangle { visible: overlay.hasLiveRect; x: -4; y: parent.height - 5; width: 9; height: 9; radius: 4.5; color: Theme.primary }
      Rectangle { visible: overlay.hasLiveRect; x: parent.width - 5; y: parent.height - 5; width: 9; height: 9; radius: 4.5; color: Theme.primary }
    }

    // Size or window title pill badge
    Rectangle {
      visible: overlay.showCutout
      x: Math.max(12, Math.min(overlay.width - width - 12, overlay.selX))
      y: overlay.selY >= 34 ? (overlay.selY - 30) : (overlay.selY + 8)
      implicitWidth: badgeRow.implicitWidth + 16
      height: 24
      radius: 12
      color: Theme.lucidShellBg
      border.width: 1
      border.color: Theme.glassBorder

      Row {
        id: badgeRow
        anchors.centerIn: parent
        spacing: 6

        Text {
          text: overlay.hasLiveRect
            ? (Math.round(overlay.selW) + " × " + Math.round(overlay.selH))
            : (overlay.hoveredWin ? (String(overlay.hoveredWin.cls || overlay.hoveredWin.title || "Window")) : "")
          textFormat: Text.PlainText
          font.family: Style.monoFamily
          font.pixelSize: 11
          font.weight: Font.Bold
          color: Theme.fgSurface
        }
      }
    }

    // Colour picker live loupe pill
    Rectangle {
      visible: overlay.mode === "colour"
      x: Math.min(overlay.width - width - 16, overlay.mouseX + 20)
      y: Math.min(overlay.height - height - 16, overlay.mouseY + 20)
      implicitWidth: loupeRow.implicitWidth + 20
      height: 36
      radius: 18
      color: Theme.lucidShellBg
      border.width: 1
      border.color: Theme.glassBorder

      Row {
        id: loupeRow
        anchors.centerIn: parent
        spacing: 8

        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: 20
          height: 20
          radius: 10
          color: overlay.pickedColor
          border.width: 1.5
          border.color: Theme.fgSurface
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: overlay.formatColor(overlay.pickedColor)
          textFormat: Text.PlainText
          font.family: Style.monoFamily
          font.pixelSize: 12
          font.weight: Font.Bold
          color: Theme.fgSurface
        }
      }
    }

    // Main interaction area behind top hint & bottom toolbar
    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.CrossCursor
      acceptedButtons: Qt.LeftButton | Qt.RightButton

      onPositionChanged: function(mouse) {
        overlay.mouseX = mouse.x
        overlay.mouseY = mouse.y
        if (overlay.mode === "colour") {
          overlay.samplePixel(mouse.x, mouse.y)
          return
        }
        if (overlay.dragging) {
          overlay.curX = mouse.x
          overlay.curY = mouse.y
        } else {
          overlay.hoveredWin = overlay.findWindowAt(mouse.x, mouse.y)
        }
      }

      onPressed: function(mouse) {
        if (mouse.button === Qt.RightButton) {
          CaptureService.cancel()
          return
        }
        if (overlay.mode === "colour") {
          overlay.samplePixel(mouse.x, mouse.y)
          const fmt = overlay.formatColor(overlay.pickedColor)
          CaptureService.copyColor(fmt, fmt)
          return
        }
        overlay.startX = mouse.x
        overlay.startY = mouse.y
        overlay.curX = mouse.x
        overlay.curY = mouse.y
        overlay.dragging = true
        overlay.hasSelection = false
        overlay.hoveredWin = null
      }

      onReleased: function(mouse) {
        if (!overlay.dragging) return
        overlay.dragging = false
        const w = Math.abs(mouse.x - overlay.startX)
        const h = Math.abs(mouse.y - overlay.startY)
        if (w < 6 && h < 6) {
          // Single click: snap-capture hovered window if present
          const win = overlay.findWindowAt(mouse.x, mouse.y)
          if (win) {
            CaptureService.submitRect(win)
          }
          return
        }
        overlay.curX = mouse.x
        overlay.curY = mouse.y
        overlay.hasSelection = true
        // In text/qr/record mode or non-markup quick shot, capture immediately on release
        if (overlay.mode === "text" || overlay.mode === "qr" || overlay.mode === "record" || (overlay.mode === "shot" && !CaptureService.markup && CaptureService.timerSeconds === 0)) {
          CaptureService.submitRect({ x: overlay.selX, y: overlay.selY, w: overlay.selW, h: overlay.selH })
        }
      }
    }

    // Top-center hint pill (LucidShot style)
    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.top: parent.top
      anchors.topMargin: Style.barHeight + Style.barTopMargin + 14
      implicitWidth: hintRow.implicitWidth + 28
      height: 36
      radius: 18
      color: Theme.lucidShellBg
      border.width: 1
      border.color: Theme.glassBorder

      Row {
        id: hintRow
        anchors.centerIn: parent
        spacing: 8

        MaterialSymbol {
          anchors.verticalCenter: parent.verticalCenter
          text: "info"
          iconSize: 16
          color: Theme.primary
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: overlay.hintText
          textFormat: Text.PlainText
          font.family: Style.fontFamily
          font.pixelSize: 12
          font.weight: Font.DemiBold
          color: Theme.fgSurface
        }
      }
    }

    // Floating M3 Expressive bottom toolbar stack (LucidShot style)
    Column {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 42
      spacing: 10
      z: 5

      // Recording audio / mic / webcam options bar (record mode only)
      Column {
        visible: CaptureService.mode === "record"
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 8

        Rectangle {
          anchors.horizontalCenter: parent.horizontalCenter
          height: 44
          implicitWidth: recOptsRow.implicitWidth + 16
          radius: 22
          color: Theme.lucidShellBg
          border.width: 1
          border.color: Theme.glassBorder

          Row {
            id: recOptsRow
            anchors.centerIn: parent
            spacing: 4

            Repeater {
              model: [
                { id: "system", icon: "volume_up", label: "System" },
                { id: "mic_and_system", icon: "podcasts", label: "Mic + System" },
                { id: "mic", icon: "mic", label: "Mic" },
                { id: "none", icon: "volume_off", label: "No Audio" }
              ]

              delegate: ToolbarChip {
                required property var modelData
                active: CaptureService.recordAudioMode === String(modelData.id)
                iconName: String(modelData.icon)
                labelText: String(modelData.label)
                onActivated: {
                  const next = String(modelData.id)
                  CaptureService.recordAudioMode = next
                  if (next === "mic" || next === "mic_and_system") {
                    CaptureService.refreshMics()
                  }
                }
              }
            }

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: 1
              height: 20
              color: Theme.lucidDivider
            }

            ToolbarChip {
              active: CaptureService.recordWebcam
              iconName: CaptureService.recordWebcam ? "videocam" : "videocam_off"
              labelText: "Webcam"
              onActivated: CaptureService.recordWebcam = !CaptureService.recordWebcam
            }
          }
        }

        // Microphone selector chips (shown when a mic audio mode is active and mics are available)
        Rectangle {
          visible: (CaptureService.recordAudioMode === "mic" || CaptureService.recordAudioMode === "mic_and_system")
            && CaptureService.availableMics.length > 0
          anchors.horizontalCenter: parent.horizontalCenter
          height: 38
          implicitWidth: Math.min(overlay.width - 64, micRow.implicitWidth + 16)
          radius: 19
          color: Theme.lucidShellBg
          border.width: 1
          border.color: Theme.glassBorder
          clip: true

          Row {
            id: micRow
            anchors.centerIn: parent
            spacing: 4

            Repeater {
              model: CaptureService.availableMics

              delegate: ToolbarChip {
                required property var modelData
                active: CaptureService.recordMicDevice === String(modelData.id)
                chipHeight: 28
                hPad: 24
                maxLabelWidth: 196
                labelText: String(modelData.label)
                activeBg: Theme.primary
                activeFg: Theme.fgPrimary
                onActivated: CaptureService.recordMicDevice = String(modelData.id)
              }
            }
          }
        }
      }

      // Main pill toolbar + shutter FAB
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 10

        // Main pill toolbar
        Rectangle {
        height: 58
        implicitWidth: tbRow.implicitWidth + 16
        radius: 29
        color: Theme.lucidShellBg
        border.width: 1
        border.color: Theme.glassBorder

        Row {
          id: tbRow
          anchors.centerIn: parent
          spacing: 4

          // Mode buttons
          Repeater {
            model: [
              { id: "shot", icon: "screenshot_region", label: "Screenshot" },
              { id: "record", icon: "screen_record", label: "Record" },
              { id: "text", icon: "text_fields", label: "Text" },
              { id: "qr", icon: "qr_code_scanner", label: "QR" },
              { id: "colour", icon: "colorize", label: "Colour" }
            ]

            delegate: ToolbarChip {
              required property var modelData
              active: CaptureService.mode === String(modelData.id)
              chipHeight: 42
              iconSize: 19
              labelSize: 12
              hPad: 24
              iconName: String(modelData.icon)
              labelText: String(modelData.label)
              showLabel: active
              onActivated: CaptureService.setMode(String(modelData.id))

              Behavior on implicitWidth { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            }
          }

          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 24
            color: Theme.lucidDivider
          }

          // Region / Window segment (non-colour modes)
          Repeater {
            model: CaptureService.mode !== "colour" ? [
              { id: "region", icon: "crop_free" },
              { id: "window", icon: "select_window" }
            ] : []

            delegate: Rectangle {
              id: segBtn
              required property var modelData
              readonly property bool active: CaptureService.target === String(modelData.id)
              anchors.verticalCenter: parent.verticalCenter
              width: 38
              height: 38
              radius: segBtn.active ? 12 : 19
              color: segBtn.active
                ? Theme.primary
                : (segMouse.containsMouse ? Theme.lucidTileHover : "transparent")

              MaterialSymbol {
                anchors.centerIn: parent
                text: String(segBtn.modelData.icon)
                iconSize: 18
                color: segBtn.active ? Theme.fgPrimary : Theme.fgSurfaceVariant
              }

              MouseArea {
                id: segMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: CaptureService.setTarget(String(segBtn.modelData.id))
              }
            }
          }

          // HEX / RGB / HSL segments (colour mode)
          Repeater {
            model: CaptureService.mode === "colour" ? ["hex", "rgb", "hsl"] : []

            delegate: ToolbarChip {
              required property string modelData
              active: CaptureService.format === modelData
              chipHeight: 34
              hPad: 16
              labelText: modelData.toUpperCase()
              activeBg: Theme.primary
              activeFg: Theme.fgPrimary
              inactiveLabelColor: Theme.fgSurfaceVariant
              onActivated: CaptureService.format = modelData
            }
          }

          Rectangle {
            visible: CaptureService.mode === "shot"
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 24
            color: Theme.lucidDivider
          }

          // Markup toggle (opens in Satty)
          ToolbarChip {
            visible: CaptureService.mode === "shot"
            active: CaptureService.markup
            chipHeight: 38
            iconSize: 18
            iconName: "edit"
            showLabel: false
            onActivated: CaptureService.markup = !CaptureService.markup
          }

          // Self-timer toggle
          Rectangle {
            visible: CaptureService.mode === "shot"
            anchors.verticalCenter: parent.verticalCenter
            width: 38
            height: 38
            radius: 19
            color: CaptureService.timerSeconds > 0
              ? Theme.primaryContainer
              : (tmMouse.containsMouse ? Theme.lucidTileHover : "transparent")

            MaterialSymbol {
              anchors.centerIn: parent
              text: "timer"
              iconSize: 18
              color: CaptureService.timerSeconds > 0 ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
            }

            Rectangle {
              visible: CaptureService.timerSeconds > 0
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              anchors.margins: 2
              implicitWidth: tmBadge.implicitWidth + 6
              height: 14
              radius: 7
              color: Theme.primary

              Text {
                id: tmBadge
                anchors.centerIn: parent
                text: String(CaptureService.timerSeconds)
                textFormat: Text.PlainText
                font.family: Style.fontFamily
                font.pixelSize: 9
                font.weight: Font.Bold
                color: Theme.fgPrimary
              }
            }

            MouseArea {
              id: tmMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: CaptureService.cycleTimer()
            }
          }

          // Close button
          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 38
            height: 38
            radius: 19
            color: closeBtnMouse.containsMouse ? Theme.applyAlpha(Theme.error, 0.25) : "transparent"

            MaterialSymbol {
              anchors.centerIn: parent
              text: "close"
              iconSize: 18
              color: closeBtnMouse.containsMouse ? Theme.error : Theme.fgSurfaceVariant
            }

            MouseArea {
              id: closeBtnMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: CaptureService.cancel()
            }
          }
        }
      }

      // Separate circular/squircle shutter FAB
      Rectangle {
        width: 58
        height: 58
        radius: fabMouse.pressed ? 18 : 22
        color: Theme.primary

        Behavior on radius { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        MaterialSymbol {
          anchors.centerIn: parent
          text: CaptureService.mode === "record" ? "videocam"
            : (CaptureService.mode === "text" ? "text_fields"
            : (CaptureService.mode === "qr" ? "qr_code_scanner"
            : (CaptureService.mode === "colour" ? "colorize" : "photo_camera")))
          iconSize: 24
          fill: 1
          color: Theme.fgPrimary
        }

        MouseArea {
          id: fabMouse
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: overlay.confirmCapture()
        }
      }
      }
    }
  }
}
