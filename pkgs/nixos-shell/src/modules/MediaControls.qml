pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services"

PanelWindow {
  id: mcWindow

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "nixos-media-controls"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: mcWindow.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
  visible: HyprlandService.isFocusedScreen(mcWindow.screen) && ShellState.mediaControlsOpen

  property real displayPosition: 0
  property bool seeking: false
  property real seekPreviewRatio: 0

  readonly property real displayProgress: {
    if (seeking) return seekPreviewRatio
    if (MediaService.length <= 0) return 0
    return Math.max(0, Math.min(1, displayPosition / MediaService.length))
  }

  function clamp01(value) {
    return Math.max(0, Math.min(1, value))
  }

  function playerLabel(player, index) {
    if (!player) return "Player " + (index + 1)
    return String(player.identity || player.desktopEntry || ("Player " + (index + 1)))
  }

  onVisibleChanged: {
    if (visible) {
      seeking = false
      displayPosition = MediaService.position
      enterAnim.restart()
      Qt.callLater(function() { popupScope.forceActiveFocus() })
    } else {
      seeking = false
      enterAnim.stop()
    }
  }

  Connections {
    target: MediaService

    function onPositionChanged() {
      if (!mcWindow.seeking) {
        mcWindow.displayPosition = MediaService.position
      }
    }

    function onActivePlayerChanged() {
      mcWindow.seeking = false
      mcWindow.displayPosition = MediaService.position
    }
  }

  Timer {
    id: positionTimer
    interval: 500
    repeat: true
    running: mcWindow.visible
      && MediaService.activePlayer !== null
      && MediaService.isPlaying
      && MediaService.length > 0
      && !mcWindow.seeking
    onTriggered: {
      const p = MediaService.activePlayer
      const raw = p && p.positionSupported ? Number(p.position) : NaN
      const live = isFinite(raw) && raw >= 0 ? raw : MediaService.position
      const next = live > mcWindow.displayPosition + 0.1 ? live : (mcWindow.displayPosition + 0.5)
      mcWindow.displayPosition = Math.min(MediaService.length, next)
    }
  }

  ParallelAnimation {
    id: enterAnim

    NumberAnimation {
      target: cardSurface
      property: "opacity"
      from: 0
      to: 1
      duration: Style.motionEnterMs
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Style.curveEmphasizedDecel
    }

    NumberAnimation {
      target: cardSurface
      property: "scale"
      from: 0.95
      to: 1.0
      duration: Style.motionEnterMs
      easing.type: Easing.BezierSpline
      easing.bezierCurve: Style.curveExpressiveDefaultSpatial
    }
  }

  // Transparent click-outside dismissal layer
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: ShellState.closeMediaControls()
  }

  FocusScope {
    id: popupScope
    focus: mcWindow.visible
    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.topMargin: Style.barHeight + Style.barMarginTop + Style.spacingSm
    width: Math.min(420, Math.max(300, mcWindow.width - Style.spacingLg * 2))
    height: cardContent.implicitHeight + Style.spacingLg * 2

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape) {
        ShellState.closeMediaControls()
        event.accepted = true
      } else if (event.key === Qt.Key_Space && MediaService.activePlayer !== null) {
        MediaService.playPause()
        event.accepted = true
      }
    }

    Rectangle {
      id: cardSurface
      anchors.fill: parent
      radius: Style.roundingXl
      color: Theme.layer1
      border.width: 1
      border.color: Theme.applyAlpha(Theme.outlineVariant, 0.65)
      transformOrigin: Item.Top
      clip: true

      Behavior on color {
        enabled: Theme.animateColors
        ColorAnimation { duration: Style.colorTransitionMs; easing.type: Easing.InOutCubic }
      }

      // Absorb clicks inside the card so click-outside does not dismiss
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      }

      ColumnLayout {
        id: cardContent
        anchors {
          top: parent.top
          left: parent.left
          right: parent.right
          margins: Style.spacingLg
        }
        spacing: Style.spacingMd

        // Multi-player switcher strip
        Flickable {
          id: switcherFlick
          visible: MediaService.selectablePlayers.length > 1
          Layout.fillWidth: true
          Layout.preferredHeight: switcherRow.implicitHeight
          contentWidth: switcherRow.implicitWidth
          contentHeight: switcherRow.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          Row {
            id: switcherRow
            spacing: Style.spacingXs

            Repeater {
              model: MediaService.selectablePlayers

              delegate: Rectangle {
                id: playerPill
                required property var modelData
                required property int index

                readonly property bool selected: index === MediaService.selectedPlayerIndex
                readonly property bool hovered: playerMouse.containsMouse

                implicitWidth: pillRow.implicitWidth + 16
                implicitHeight: 26
                radius: Style.roundingFull
                color: selected
                  ? Theme.primaryContainer
                  : (hovered ? Theme.layer2Hover : Theme.layer2)
                border.width: 1
                border.color: selected
                  ? Theme.applyAlpha(Theme.primary, 0.55)
                  : Theme.applyAlpha(Theme.outlineVariant, 0.45)

                Behavior on color {
                  enabled: Theme.animateColors
                  ColorAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveEffects }
                }

                Row {
                  id: pillRow
                  anchors.centerIn: parent
                  spacing: 4

                  MaterialSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    text: playerPill.modelData && playerPill.modelData.isPlaying ? "play_arrow" : "music_note"
                    iconSize: 13
                    fill: playerPill.modelData && playerPill.modelData.isPlaying ? 1 : 0
                    color: playerPill.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                  }

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 120)
                    text: mcWindow.playerLabel(playerPill.modelData, playerPill.index)
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: playerPill.selected ? Theme.fgPrimaryContainer : Theme.fgSurfaceVariant
                    font.family: Style.fontFamily
                    font.pixelSize: Style.fontSizeSm
                    font.weight: playerPill.selected ? Font.DemiBold : Font.Medium
                  }
                }

                MouseArea {
                  id: playerMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: MediaService.selectPlayer(playerPill.index)
                }
              }
            }
          }
        }

        // Empty state
        ColumnLayout {
          visible: MediaService.activePlayer === null
          Layout.fillWidth: true
          Layout.topMargin: Style.spacingSm
          Layout.bottomMargin: Style.spacingSm
          spacing: Style.spacingSm

          Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 52
            Layout.preferredHeight: 52
            radius: Style.roundingFull
            color: Theme.layer2

            MaterialSymbol {
              anchors.centerIn: parent
              text: "music_off"
              iconSize: 24
              color: Theme.fgSurfaceVariant
            }
          }

          Text {
            Layout.alignment: Qt.AlignHCenter
            text: "No active media player"
            textFormat: Text.PlainText
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: 14
            font.weight: Font.DemiBold
          }

          Text {
            Layout.alignment: Qt.AlignHCenter
            text: "Start playing audio or video to control it here"
            textFormat: Text.PlainText
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeBody
          }
        }

        // Active player metadata + seek bar + transport controls
        ColumnLayout {
          visible: MediaService.activePlayer !== null
          Layout.fillWidth: true
          spacing: Style.spacingMd

          // Artwork & track metadata
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.spacingMd

            Rectangle {
              id: artBox
              readonly property bool artReady: MediaService.artUrl !== "" && artImage.status === Image.Ready

              Layout.preferredWidth: 84
              Layout.preferredHeight: 84
              radius: Style.roundingMd
              color: Theme.layer2
              border.width: 1
              border.color: Theme.applyAlpha(Theme.outlineVariant, 0.45)
              clip: true

              Image {
                id: artImage
                anchors.fill: parent
                source: MediaService.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                visible: false
                layer.enabled: artBox.artReady
              }

              Rectangle {
                id: artMask
                anchors.fill: parent
                radius: Style.roundingMd
                visible: false
                layer.enabled: artBox.artReady
                layer.smooth: true
              }

              MultiEffect {
                anchors.fill: artImage
                source: artImage
                visible: artBox.artReady
                maskEnabled: true
                maskSource: artMask
              }

              MaterialSymbol {
                visible: !artBox.artReady
                anchors.centerIn: parent
                text: "music_note"
                iconSize: 32
                color: Theme.primary
              }
            }

            ColumnLayout {
              Layout.fillWidth: true
              Layout.alignment: Qt.AlignVCenter
              spacing: 4

              Rectangle {
                visible: MediaService.identity !== ""
                implicitWidth: badgeRow.implicitWidth + 12
                implicitHeight: 20
                radius: Style.roundingFull
                color: Theme.layer2
                border.width: 1
                border.color: Theme.applyAlpha(Theme.outlineVariant, 0.45)

                Row {
                  id: badgeRow
                  anchors.centerIn: parent
                  spacing: 4

                  MaterialSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    text: MediaService.isPlaying ? "graphic_eq" : "music_note"
                    iconSize: 12
                    color: Theme.primary
                  }

                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 180)
                    text: MediaService.identity
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.primary
                    font.family: Style.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                  }
                }
              }

              Text {
                Layout.fillWidth: true
                text: MediaService.title !== "" ? MediaService.title : (MediaService.identity || "Unknown Title")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.Wrap
                color: Theme.fgSurface
                font.family: Style.fontFamily
                font.pixelSize: 15
                font.weight: Font.DemiBold
              }

              Text {
                visible: MediaService.artist !== ""
                Layout.fillWidth: true
                text: MediaService.artist
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.fgSurfaceVariant
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeBody
                font.weight: Font.Medium
              }

              Text {
                visible: MediaService.album !== ""
                Layout.fillWidth: true
                text: MediaService.album
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.applyAlpha(Theme.fgSurfaceVariant, 0.82)
                font.family: Style.fontFamily
                font.pixelSize: Style.fontSizeSm
              }
            }
          }

          // Seek bar & timestamps
          ColumnLayout {
            visible: MediaService.length > 0 || MediaService.positionSupported
            Layout.fillWidth: true
            spacing: 2

            Item {
              id: seekTrack
              Layout.fillWidth: true
              Layout.preferredHeight: 20

              Rectangle {
                id: railBg
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: (MediaService.canSeek && (seekMouse.containsMouse || mcWindow.seeking)) ? 6 : 4
                radius: Style.roundingFull
                color: Theme.layer2

                Behavior on height {
                  NumberAnimation { duration: Style.motionFastMs; easing.type: Easing.OutCubic }
                }

                Rectangle {
                  anchors.left: parent.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  width: parent.width * mcWindow.displayProgress
                  radius: Style.roundingFull
                  color: MediaService.canSeek ? Theme.primary : Theme.applyAlpha(Theme.primary, 0.65)
                }
              }

              Rectangle {
                id: seekThumb
                visible: MediaService.canSeek
                width: seekMouse.pressed ? 14 : 12
                height: width
                radius: Style.roundingFull
                color: Theme.primary
                border.width: 2
                border.color: Theme.layer1
                anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(seekTrack.width - width, railBg.width * mcWindow.displayProgress - width / 2))

                Behavior on width {
                  NumberAnimation { duration: Style.motionFastMs; easing.type: Easing.OutCubic }
                }
              }

              MouseArea {
                id: seekMouse
                anchors.fill: parent
                enabled: MediaService.canSeek
                hoverEnabled: true
                cursorShape: MediaService.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor

                onPressed: function(mouse) {
                  mcWindow.seeking = true
                  mcWindow.seekPreviewRatio = mcWindow.clamp01(width > 0 ? mouse.x / width : 0)
                }
                onPositionChanged: function(mouse) {
                  if (pressed) {
                    mcWindow.seekPreviewRatio = mcWindow.clamp01(width > 0 ? mouse.x / width : 0)
                  }
                }
                onReleased: function(mouse) {
                  const ratio = mcWindow.clamp01(width > 0 ? mouse.x / width : 0)
                  const target = ratio * MediaService.length
                  MediaService.seekTo(target)
                  mcWindow.displayPosition = target
                  mcWindow.seeking = false
                }
                onCanceled: {
                  mcWindow.seeking = false
                }
              }
            }

            RowLayout {
              Layout.fillWidth: true

              Text {
                text: MediaService.formatTime(
                  mcWindow.seeking
                    ? mcWindow.seekPreviewRatio * MediaService.length
                    : mcWindow.displayPosition
                )
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.monoFamily
                font.pixelSize: Style.fontSizeSm
              }

              Item { Layout.fillWidth: true }

              Text {
                text: MediaService.length > 0 ? MediaService.formatTime(MediaService.length) : "--:--"
                textFormat: Text.PlainText
                color: Theme.fgSurfaceVariant
                font.family: Style.monoFamily
                font.pixelSize: Style.fontSizeSm
              }
            }
          }

          // Transport controls
          Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: Style.spacingMd

            Rectangle {
              id: prevBtn
              anchors.verticalCenter: parent.verticalCenter
              width: 40
              height: 40
              radius: Style.roundingFull
              color: prevMouse.containsMouse && MediaService.canGoPrevious
                ? Theme.layer2Hover
                : Theme.layer2
              opacity: MediaService.canGoPrevious ? 1.0 : 0.42
              scale: prevMouse.pressed && MediaService.canGoPrevious ? 0.94 : 1.0

              Behavior on color {
                enabled: Theme.animateColors
                ColorAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveEffects }
              }

              Behavior on scale {
                NumberAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveFastSpatial }
              }

              MaterialSymbol {
                anchors.centerIn: parent
                text: "skip_previous"
                iconSize: 22
                color: Theme.fgSurface
              }

              MouseArea {
                id: prevMouse
                anchors.fill: parent
                enabled: MediaService.canGoPrevious
                hoverEnabled: true
                cursorShape: MediaService.canGoPrevious ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: MediaService.previous()
              }
            }

            Rectangle {
              id: playBtn
              anchors.verticalCenter: parent.verticalCenter
              width: 52
              height: 48
              radius: MediaService.isPlaying ? Style.roundingMd : Style.roundingFull
              color: playMouse.containsMouse && MediaService.canTogglePlaying
                ? Qt.lighter(Theme.primary, 1.08)
                : Theme.primary
              opacity: MediaService.canTogglePlaying ? 1.0 : 0.48
              scale: playMouse.pressed && MediaService.canTogglePlaying ? 0.94 : 1.0

              Behavior on radius {
                NumberAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveDefaultSpatial }
              }

              Behavior on color {
                enabled: Theme.animateColors
                ColorAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveEffects }
              }

              Behavior on scale {
                NumberAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveFastSpatial }
              }

              MaterialSymbol {
                anchors.centerIn: parent
                text: MediaService.isPlaying ? "pause" : "play_arrow"
                iconSize: 26
                fill: 1
                color: Theme.fgPrimary
              }

              MouseArea {
                id: playMouse
                anchors.fill: parent
                enabled: MediaService.canTogglePlaying
                hoverEnabled: true
                cursorShape: MediaService.canTogglePlaying ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: MediaService.playPause()
              }
            }

            Rectangle {
              id: nextBtn
              anchors.verticalCenter: parent.verticalCenter
              width: 40
              height: 40
              radius: Style.roundingFull
              color: nextMouse.containsMouse && MediaService.canGoNext
                ? Theme.layer2Hover
                : Theme.layer2
              opacity: MediaService.canGoNext ? 1.0 : 0.42
              scale: nextMouse.pressed && MediaService.canGoNext ? 0.94 : 1.0

              Behavior on color {
                enabled: Theme.animateColors
                ColorAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveEffects }
              }

              Behavior on scale {
                NumberAnimation { duration: Style.motionFastMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.curveExpressiveFastSpatial }
              }

              MaterialSymbol {
                anchors.centerIn: parent
                text: "skip_next"
                iconSize: 22
                color: Theme.fgSurface
              }

              MouseArea {
                id: nextMouse
                anchors.fill: parent
                enabled: MediaService.canGoNext
                hoverEnabled: true
                cursorShape: MediaService.canGoNext ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: MediaService.next()
              }
            }
          }
        }
      }
    }
  }
}
