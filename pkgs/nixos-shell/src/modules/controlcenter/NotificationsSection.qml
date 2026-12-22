pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Item {
  implicitHeight: notifCol.implicitHeight

  Column {
    id: notifCol
    width: parent.width
    spacing: 6

    Text {
      visible: NotificationService.historyCount === 0
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      topPadding: Style.spacingMd
      bottomPadding: Style.spacingMd
      text: ShellState.dndEnabled ? "Silenced" : "No notifications"
      textFormat: Text.PlainText
      color: Theme.fgSurfaceVariant
      font.family: Style.fontFamily
      font.pixelSize: Style.fontSizeSm
    }

    Repeater {
      model: NotificationService.historyModel

      delegate: Rectangle {
        id: histCard
        required property int notifId
        required property string appName
        required property string summary
        required property string body
        required property string image
        required property int urgency
        required property string timeLabel
        required property string actionsJson

        width: notifCol.width
        implicitHeight: histCardCol.implicitHeight + 18
        radius: Style.roundingMd
        color: Theme.surfaceContainerLow
        border.width: 0

        Column {
          id: histCardCol
          anchors.fill: parent
          anchors.leftMargin: 12
          anchors.rightMargin: 8
          anchors.topMargin: 9
          anchors.bottomMargin: 9
          spacing: 3

          RowLayout {
            width: parent.width
            spacing: 6

            Text {
              Layout.fillWidth: true
              text: histCard.summary !== "" ? histCard.summary : histCard.appName
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: histCard.urgency === 2 ? Theme.error : Theme.fgSurface
              font.family: Style.fontFamily
              font.pixelSize: Style.fontSizeBody
              font.weight: Font.DemiBold
            }

            Text {
              visible: histCard.timeLabel !== ""
              text: histCard.timeLabel
              textFormat: Text.PlainText
              color: Theme.fgSurfaceVariant
              font.family: Style.fontFamily
              font.pixelSize: 10
              opacity: 0.75
            }

            IconButton {
              iconText: "close"
              iconPixelSize: 13
              horizontalPadding: 3
              baseColor: "transparent"
              contentColor: Theme.fgSurfaceVariant
              onClicked: NotificationService.dismissHistoryItem(histCard.notifId)
            }
          }

          Text {
            visible: histCard.body !== ""
            width: parent.width
            rightPadding: 20
            text: histCard.body
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            color: Theme.fgSurfaceVariant
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeSm
          }

          Row {
            readonly property var parsedActions: NotificationService.parseActions(histCard.actionsJson)
            visible: parsedActions.length > 0
            topPadding: 4
            spacing: Style.spacingXs

            Repeater {
              model: parent.parsedActions

              delegate: IconButton {
                required property var modelData
                labelText: String(modelData.text || "Open")
                labelPixelSize: Style.fontSizeSm
                horizontalPadding: 8
                baseColor: Theme.surfaceContainerHighest
                onClicked: NotificationService.invokeAction(histCard.notifId, modelData.identifier)
              }
            }
          }
        }
      }
    }
  }
}
