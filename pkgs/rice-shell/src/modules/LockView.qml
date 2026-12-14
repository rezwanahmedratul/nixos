pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import "../components"
import "../services"

Item {
  id: root

  readonly property string activeWallpaper: LockService.backgroundPath || Theme.activeWallpaper || Theme.pendingWallpaper || ""
  readonly property bool hasError: LockService.failureMessage.length > 0
  readonly property bool inputEnabled: LockService.lockRequested
  readonly property bool authenticatingPassword: LockService.authenticatingPassword
  readonly property bool fingerprintConfigured: LockService.fingerprintConfigured
  readonly property int fieldWidth: 380
  readonly property int fieldHeight: 62
  readonly property int fieldFontSize: 16
  readonly property int passwordDotFontSize: 20
  readonly property int passwordDotLetterSpacing: 3
  readonly property real fingerprintReserve: fingerprintConfigured ? Math.round(fingerprintIcon.implicitWidth + 14) : 0
  readonly property real passwordDotScale: dotMetrics.advanceWidth > 0
    ? Math.min(1, (passwordInput.width - 4) / dotMetrics.advanceWidth)
    : 1
  readonly property bool showPasswordCursor: inputEnabled && !authenticatingPassword && !hasError

  property bool _syncingPasswordText: false

  function fileUrl(path) {
    if (!path) return ""
    const raw = String(path)
    if (raw.indexOf("file://") === 0) return raw + "?v=" + LockService.backgroundVersion
    const encoded = raw.split("/").map(encodeURIComponent).join("/")
    return "file://" + encoded + "?v=" + LockService.backgroundVersion
  }

  function forcePasswordFocus() {
    passwordInput.forceActiveFocus()
  }

  function syncPasswordText() {
    if (passwordInput.text === LockService.enteredPassword) return
    _syncingPasswordText = true
    passwordInput.text = LockService.enteredPassword
    _syncingPasswordText = false
  }

  Component.onCompleted: {
    syncPasswordText()
    if (inputEnabled) Qt.callLater(forcePasswordFocus)
  }

  Connections {
    target: LockService
    function onEnteredPasswordChanged() {
      root.syncPasswordText()
    }
    function onLockRequestedChanged() {
      if (LockService.lockRequested) Qt.callLater(root.forcePasswordFocus)
    }
  }

  SystemClock {
    id: lockClock
    precision: SystemClock.Minutes
  }

  TextMetrics {
    id: dotMetrics
    font.family: Style.fontFamily
    font.pixelSize: root.passwordDotFontSize
    font.letterSpacing: root.passwordDotLetterSpacing
    text: "●".repeat(passwordInput.text.length)
  }

  Rectangle {
    anchors.fill: parent
    color: Theme.surface

    Image {
      id: wallpaperImage
      anchors.fill: parent
      source: LockService.locked ? root.fileUrl(root.activeWallpaper) : ""
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: false
      sourceSize.width: width
      sourceSize.height: height
    }

    MultiEffect {
      anchors.fill: wallpaperImage
      source: wallpaperImage
      autoPaddingEnabled: false
      blurEnabled: wallpaperImage.status === Image.Ready
      blur: 1.0
      blurMax: 64
      blurMultiplier: 1.0
      contrast: -0.06
    }

    Rectangle {
      anchors.fill: parent
      color: Qt.rgba(Theme.scrim.r, Theme.scrim.g, Theme.scrim.b, 0.36)
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      onClicked: {
        LockService.runWake()
        root.forcePasswordFocus()
      }
      onPositionChanged: LockService.runWake()
    }

    Column {
      anchors.centerIn: parent
      spacing: 24

      Column {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 4

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: Qt.formatDateTime(lockClock.date, "HH:mm")
          textFormat: Text.PlainText
          color: Theme.fgSurface
          font.family: Style.fontFamily
          font.pixelSize: 68
          font.weight: Font.DemiBold
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          text: Qt.formatDateTime(lockClock.date, "dddd, MMMM d")
          textFormat: Text.PlainText
          color: Theme.fgSurfaceVariant
          font.family: Style.fontFamily
          font.pixelSize: 16
          font.weight: Font.Medium
        }
      }

      Rectangle {
        id: inputField
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.fieldWidth
        height: root.fieldHeight
        radius: 31
        clip: true
        color: Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.88)
        border.width: 2
        border.color: root.hasError ? Theme.error : Theme.primary

        Behavior on border.color {
          enabled: Theme.animateColors
          ColorAnimation { duration: Style.hoverTransitionMs; easing.type: Easing.OutCubic }
        }

        TextInput {
          id: passwordInput
          anchors.fill: parent
          anchors.topMargin: 4
          anchors.bottomMargin: 4
          anchors.leftMargin: 22 + root.fingerprintReserve
          anchors.rightMargin: 22 + root.fingerprintReserve
          verticalAlignment: TextInput.AlignVCenter
          horizontalAlignment: TextInput.AlignHCenter
          activeFocusOnPress: true
          clip: true
          enabled: root.inputEnabled && !root.authenticatingPassword
          readOnly: root.authenticatingPassword
          echoMode: TextInput.Password
          passwordCharacter: "\u25CF"
          passwordMaskDelay: 0
          color: Theme.fgSurface
          selectionColor: Theme.primaryContainer
          selectedTextColor: Theme.fgPrimaryContainer
          font.family: Style.fontFamily
          font.pixelSize: text.length > 0 ? Math.max(1, Math.floor(root.passwordDotFontSize * root.passwordDotScale)) : root.fieldFontSize
          font.letterSpacing: text.length > 0 ? root.passwordDotLetterSpacing * root.passwordDotScale : 0
          cursorVisible: activeFocus && root.showPasswordCursor && text.length > 0
          cursorDelegate: Rectangle {
            width: 2
            color: Theme.primary
            visible: passwordInput.cursorVisible
          }

          onTextChanged: {
            if (!root._syncingPasswordText) LockService.setEnteredPassword(text)
            if (text.length > 0) {
              LockService.runWake()
              if (root.hasError) LockService.clearFailure()
            }
          }

          onAccepted: {
            const submitted = LockService.enteredPassword
            LockService.setEnteredPassword("")
            if (submitted.length > 0) LockService.submitPassword(submitted)
          }

          Keys.onPressed: function(event) {
            LockService.runWake()
            if (event.key === Qt.Key_Escape || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_U)) {
              LockService.setEnteredPassword("")
              event.accepted = true
            }
          }
        }

        Text {
          anchors.fill: passwordInput
          textFormat: Text.PlainText
          text: root.authenticatingPassword
            ? "Checking..."
            : (root.hasError ? LockService.failureMessage : "Enter Password")
          visible: passwordInput.text.length === 0
          color: root.authenticatingPassword
            ? Theme.fgSurface
            : (root.hasError ? Theme.error : Theme.fgSurfaceVariant)
          font.family: Style.fontFamily
          font.pixelSize: root.fieldFontSize
          font.italic: !root.authenticatingPassword && root.hasError
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
          elide: Text.ElideRight
        }

        Text {
          id: fingerprintIcon
          objectName: "fingerprintIndicator"
          anchors.right: parent.right
          anchors.rightMargin: 18
          anchors.verticalCenter: parent.verticalCenter
          visible: root.fingerprintConfigured
          text: "󰈷"
          textFormat: Text.PlainText
          color: LockService.fingerprintAuthenticating ? Theme.primary : Theme.fgSurfaceVariant
          font.family: Style.monoFamily
          font.pixelSize: 20
          horizontalAlignment: Text.AlignHCenter
          verticalAlignment: Text.AlignVCenter
        }
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.fingerprintConfigured
        text: LockService.fingerprintAuthenticating
          ? "Touch fingerprint sensor or enter password"
          : "Fingerprint ready"
        textFormat: Text.PlainText
        color: Theme.fgSurfaceVariant
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeSm
      }
    }
  }
}
