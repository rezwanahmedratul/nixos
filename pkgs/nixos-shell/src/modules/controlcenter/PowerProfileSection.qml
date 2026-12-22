pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  visible: PowerProfileService.enabled
  enabled: PowerProfileService.enabled && PowerProfileService.profiles.length > 0
  implicitHeight: ppdRow.implicitHeight + Style.spacingSm * 2
  radius: Style.roundingLg
  color: Theme.surfaceContainerLow
  border.width: 0

  RowLayout {
    id: ppdRow
    anchors.fill: parent
    anchors.margins: Style.spacingSm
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
