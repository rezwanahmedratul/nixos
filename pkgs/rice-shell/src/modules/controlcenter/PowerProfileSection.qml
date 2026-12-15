pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  visible: PowerProfileService.enabled
  enabled: PowerProfileService.enabled && PowerProfileService.profiles.length > 0
  implicitHeight: ppdCol.implicitHeight + Style.spacingMd * 2
  radius: Style.cardRadius
  color: Theme.surfaceContainerLow
  border.width: 1
  border.color: Theme.outlineVariant

  Column {
    id: ppdCol
    anchors.fill: parent
    anchors.margins: Style.spacingMd
    spacing: Style.spacingSm

    Text {
      text: "Power Profile"
      textFormat: Text.PlainText
      color: Theme.fgSurface
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeBody
      font.weight: Font.DemiBold
    }

    RowLayout {
      width: parent.width
      spacing: Style.spacingXs

      Repeater {
        model: PowerProfileService.profiles

        delegate: IconButton {
          required property string modelData
          Layout.fillWidth: true
          iconText: PowerProfileService.profileIcon(modelData)
          labelText: PowerProfileService.profileLabel(modelData)
          active: PowerProfileService.activeProfile === modelData
          baseColor: active ? Theme.primaryContainer : Theme.surfaceContainerHigh
          onClicked: PowerProfileService.setProfile(modelData)
        }
      }
    }
  }
}
