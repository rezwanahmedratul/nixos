import QtQuick
import QtQuick.Layouts
import "../../../components"
import "../../../services"

Column {
  id: promptCol

  property bool enterprise: false
  property string identityValue: ""
  property string passwordValue: ""
  property bool showPassword: false

  signal identityEdited(string value)
  signal passwordEdited(string value)
  signal toggleShowPassword()
  signal submitted()
  signal cancelled()

  width: parent ? parent.width : 340
  spacing: 5

  Rectangle {
    visible: promptCol.enterprise
    width: parent.width
    height: 32
    radius: Style.roundingMd
    color: Theme.surfaceContainerHigh

    TextInput {
      id: idInput
      anchors.fill: parent
      anchors.leftMargin: 10
      anchors.rightMargin: 10
      verticalAlignment: TextInput.AlignVCenter
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeBody
      text: promptCol.identityValue
      onTextChanged: promptCol.identityEdited(text)
      onAccepted: pwInput.forceActiveFocus()
      Keys.onEscapePressed: promptCol.cancelled()

      Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: !idInput.text
        text: "Identity (user@domain)"
        color: Theme.fgSurfaceVariant
        font: idInput.font
      }
    }
  }

  RowLayout {
    width: parent.width
    spacing: 6

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: 32
      radius: Style.roundingMd
      color: Theme.surfaceContainerHigh

      TextInput {
        id: pwInput
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 30
        verticalAlignment: TextInput.AlignVCenter
        echoMode: promptCol.showPassword ? TextInput.Normal : TextInput.Password
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeBody
        text: promptCol.passwordValue
        onTextChanged: promptCol.passwordEdited(text)
        onAccepted: promptCol.submitted()
        Keys.onEscapePressed: promptCol.cancelled()

        Text {
          anchors.verticalCenter: parent.verticalCenter
          visible: !pwInput.text
          text: "Password"
          color: Theme.fgSurfaceVariant
          font: pwInput.font
        }
      }

      IconButton {
        anchors.right: parent.right
        anchors.rightMargin: 2
        anchors.verticalCenter: parent.verticalCenter
        iconText: promptCol.showPassword ? "visibility_off" : "visibility"
        iconPixelSize: 15
        baseColor: "transparent"
        onClicked: promptCol.toggleShowPassword()
      }
    }

    IconButton {
      iconText: "arrow_forward"
      active: promptCol.passwordValue.length > 0 && (!promptCol.enterprise || promptCol.identityValue.length > 0)
      onClicked: promptCol.submitted()
    }
  }
}
