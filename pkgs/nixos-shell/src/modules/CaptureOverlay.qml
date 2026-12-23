pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

// Fullscreen LucidShot-inspired capture overlay.
// Matches /home/ratul/Github/lucid/assets/lucidshot.webp:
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
  readonly property real selX: hasLiveRect ? Math.min(startX, curX) : (hoveredWin ? Number(hoveredWin.x) : 0)
  readonly property real selY: hasLiveRect ? Math.min(startY, curY) : (hoveredWin ? Number(hoveredWin.y) : 0)
  readonly property real selW: hasLiveRect ? Math.abs(curX - startX) : (hoveredWin ? Number(hoveredWin.w) : 0)
  readonly property real selH: hasLiveRect ? Math.abs(curY - startY) : (hoveredWin ? Number(hoveredWin.h) : 0)
  readonly property bool showCutout: (hasLiveRect && selW >= 4 && selH >= 4) || (!hasLiveRect && hoveredWin !== null && CaptureService.mode !== "colour")
  readonly property string mode: CaptureService.mode
  readonly property string target: CaptureService.target

  readonly property string hintText: {
    if (mode === "colour") return "Click anywhere to copy colour"
    if (mode === "text") return "Drag over text to copy"
    if (mode === "record") return "Select area to record, or press Enter"
    if (target === "window") return "Click a window to capture"
    return "Drag to select, or click a window"
  }

  function hexByte(v) {
    const h = Math.max(0, Math.min(255, Math.round(v * 255))).toString(16)
    return h.length === 1 ? ("0" + h) : h
  }

  function formatColor(c) {
    const r = Math.round(c.r * 255)
    const g = Math.round(c.g * 255)
    const b = Math.round(c.b * 255)
    if (CaptureService.format === "rgb") {
      return "rgb(" + r + ", " + g + ", " + b + ")"
    }
    if (CaptureService.format === "hsl") {
      const h = Math.round((c.hslHue >= 0 ? c.hslHue : 0) * 360)
      const s = Math.round(c.hslSaturation * 100)
      const l = Math.round(c.hslLightness * 100)
      return "hsl(" + h + ", " + s + "%, " + l + "%)"
    }
    return "#" + hexByte(c.r) + hexByte(c.g) + hexByte(c.b)
  }

  function findWindowAt(px, py) {
    const wins = CaptureService.windows || []
    for (let i = 0; i < wins.length; i++) {
      const w = wins[i]
      if (px >= w.x && px <= w.x + w.w && py >= w.y && py <= w.y + w.h) {
        return w
      }
    }
    return null
  }

  function samplePixel(px, py) {
    if (!colorCanvas.available || freezeImg.status !== Image.Ready) return
    const ctx = colorCanvas.getContext("2d")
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

  Connections {
    target: CaptureService
    function onOpenChanged() {
      if (CaptureService.open) {
        overlay.dragging = false
        overlay.hasSelection = false
        overlay.hoveredWin = null
        colorCanvas.requestPaint()
        Qt.callLater(function() { keyScope.forceActiveFocus() })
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
        if (status === Image.Ready) colorCanvas.requestPaint()
      }
    }

    // Hidden canvas for pixel color sampling in Colour mode
    Canvas {
      id: colorCanvas
      width: overlay.width
      height: overlay.height
      visible: false
      onPaint: {
        const ctx = getContext("2d")
        if (!ctx || freezeImg.status !== Image.Ready) return
        ctx.drawImage(freezeImg, 0, 0, width, height)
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
        // In text mode or non-markup quick shot, capture immediately on release
        if (overlay.mode === "text" || overlay.mode === "record" || (overlay.mode === "shot" && !CaptureService.markup && CaptureService.timerSeconds === 0)) {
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

              delegate: Rectangle {
                id: audChip
                required property var modelData
                readonly property bool active: CaptureService.recordAudioMode === String(modelData.id)
                anchors.verticalCenter: parent.verticalCenter
                height: 32
                implicitWidth: audRow.implicitWidth + 18
                radius: 16
                color: audChip.active
                  ? Theme.primaryContainer
                  : (audMouse.containsMouse ? Theme.lucidTileHover : "transparent")

                Row {
                  id: audRow
                  anchors.centerIn: parent
                  spacing: 5

                  MaterialSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String(audChip.modelData.icon)
                    iconSize: 15
                    fill: audChip.active ? 1 : 0
                    color: audChip.active ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                  }

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String(audChip.modelData.label)
                    textFormat: Text.PlainText
                    font.family: Style.fontFamily
                    font.pixelSize: 11
                    font.weight: audChip.active ? Font.Bold : Font.Medium
                    color: audChip.active ? Theme.fgPrimaryContainer : Theme.fgSurface
                  }
                }

                MouseArea {
                  id: audMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    const next = String(audChip.modelData.id)
                    CaptureService.recordAudioMode = next
                    if (next === "mic" || next === "mic_and_system") {
                      CaptureService.refreshMics()
                    }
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

            Rectangle {
              id: camChip
              anchors.verticalCenter: parent.verticalCenter
              height: 32
              implicitWidth: camRow.implicitWidth + 18
              radius: 16
              color: CaptureService.recordWebcam
                ? Theme.primaryContainer
                : (camMouse.containsMouse ? Theme.lucidTileHover : "transparent")

              Row {
                id: camRow
                anchors.centerIn: parent
                spacing: 5

                MaterialSymbol {
                  anchors.verticalCenter: parent.verticalCenter
                  text: CaptureService.recordWebcam ? "videocam" : "videocam_off"
                  iconSize: 15
                  fill: CaptureService.recordWebcam ? 1 : 0
                  color: CaptureService.recordWebcam ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                }

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  text: "Webcam"
                  textFormat: Text.PlainText
                  font.family: Style.fontFamily
                  font.pixelSize: 11
                  font.weight: CaptureService.recordWebcam ? Font.Bold : Font.Medium
                  color: CaptureService.recordWebcam ? Theme.fgPrimaryContainer : Theme.fgSurface
                }
              }

              MouseArea {
                id: camMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: CaptureService.recordWebcam = !CaptureService.recordWebcam
              }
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

              delegate: Rectangle {
                id: micChip
                required property var modelData
                readonly property bool active: CaptureService.recordMicDevice === String(modelData.id)
                anchors.verticalCenter: parent.verticalCenter
                height: 28
                implicitWidth: Math.min(220, micTxt.implicitWidth + 24)
                radius: 14
                color: micChip.active
                  ? Theme.primary
                  : (micMouse.containsMouse ? Theme.lucidTileHover : "transparent")

                Text {
                  id: micTxt
                  anchors.centerIn: parent
                  width: Math.min(implicitWidth, 196)
                  elide: Text.ElideRight
                  text: String(micChip.modelData.label)
                  textFormat: Text.PlainText
                  font.family: Style.fontFamily
                  font.pixelSize: 11
                  font.weight: micChip.active ? Font.Bold : Font.Medium
                  color: micChip.active ? Theme.fgPrimary : Theme.fgSurface
                }

                MouseArea {
                  id: micMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: CaptureService.recordMicDevice = String(micChip.modelData.id)
                }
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
              { id: "colour", icon: "colorize", label: "Colour" }
            ]

            delegate: Rectangle {
              id: mBtn
              required property var modelData
              readonly property bool active: CaptureService.mode === String(modelData.id)
              anchors.verticalCenter: parent.verticalCenter
              height: 42
              implicitWidth: mBtn.active ? (mRow.implicitWidth + 24) : 42
              radius: 21
              color: mBtn.active
                ? Theme.primaryContainer
                : (mMouse.containsMouse ? Theme.lucidTileHover : "transparent")

              Behavior on implicitWidth { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

              Row {
                id: mRow
                anchors.centerIn: parent
                spacing: 6

                MaterialSymbol {
                  anchors.verticalCenter: parent.verticalCenter
                  text: String(mBtn.modelData.icon)
                  iconSize: 19
                  fill: mBtn.active ? 1 : 0
                  color: mBtn.active ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                }

                Text {
                  visible: mBtn.active
                  anchors.verticalCenter: parent.verticalCenter
                  text: String(mBtn.modelData.label)
                  textFormat: Text.PlainText
                  font.family: Style.fontFamily
                  font.pixelSize: 12
                  font.weight: Font.Bold
                  color: Theme.fgPrimaryContainer
                }
              }

              MouseArea {
                id: mMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: CaptureService.setMode(String(mBtn.modelData.id))
              }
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

            delegate: Rectangle {
              id: fmtBtn
              required property string modelData
              readonly property bool active: CaptureService.format === modelData
              anchors.verticalCenter: parent.verticalCenter
              implicitWidth: fmtTxt.implicitWidth + 16
              height: 34
              radius: 17
              color: fmtBtn.active ? Theme.primary : "transparent"

              Text {
                id: fmtTxt
                anchors.centerIn: parent
                text: fmtBtn.modelData.toUpperCase()
                textFormat: Text.PlainText
                font.family: Style.fontFamily
                font.pixelSize: 11
                font.weight: Font.Bold
                color: fmtBtn.active ? Theme.fgPrimary : Theme.fgSurfaceVariant
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: CaptureService.format = fmtBtn.modelData
              }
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
          Rectangle {
            visible: CaptureService.mode === "shot"
            anchors.verticalCenter: parent.verticalCenter
            width: 38
            height: 38
            radius: 19
            color: CaptureService.markup
              ? Theme.primaryContainer
              : (mkMouse.containsMouse ? Theme.lucidTileHover : "transparent")

            MaterialSymbol {
              anchors.centerIn: parent
              text: "edit"
              iconSize: 18
              color: CaptureService.markup ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
            }

            MouseArea {
              id: mkMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: CaptureService.markup = !CaptureService.markup
            }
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
            : (CaptureService.mode === "colour" ? "colorize" : "photo_camera"))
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
