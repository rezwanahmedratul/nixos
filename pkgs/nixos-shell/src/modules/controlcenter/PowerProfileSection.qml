pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  id: root

  readonly property bool cardBehind: StyleConfig.ccCardBehindBlocks
  readonly property int pad: cardBehind ? Style.space2 : 0

  visible: PowerProfileService.enabled
  enabled: PowerProfileService.enabled && PowerProfileService.profiles.length > 0
  implicitHeight: ppdRow.implicitHeight + pad * 2
  radius: Style.radiusLg
  color: cardBehind ? Theme.surfaceGroup : "transparent"
  border.width: 0

  RowLayout {
    id: ppdRow
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.margins: root.pad
    spacing: Style.space1

    Repeater {
      model: PowerProfileService.profiles

      delegate: IconButton {
        required property string modelData
        Layout.fillWidth: true
        iconText: PowerProfileService.profileIcon(modelData)
        labelText: PowerProfileService.profileLabel(modelData)
        active: PowerProfileService.activeProfile === modelData
        baseColor: active ? Theme.primary : Theme.surfaceInteractive
        hoverColor: active
          ? Theme.stateLayer(Theme.primary, Theme.fgPrimary, 0.10)
          : Theme.surfaceInteractiveHover
        contentColor: active ? Theme.fgPrimary : Theme.fgSurface
        onClicked: PowerProfileService.setProfile(modelData)
      }
    }
  }
}
