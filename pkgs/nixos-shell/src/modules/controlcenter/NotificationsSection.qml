pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../components"
import "../../services"

Rectangle {
  implicitHeight: notifCol.implicitHeight + Style.spacingMd * 2
  radius: Style.cardRadius
  color: Theme.surfaceContainerLow
  border.width: 1
  border.color: ShellState.notificationsOpen ? Theme.primary : Theme.outlineVariant

  Column {
    id: notifCol
    anchors.fill: parent
    anchors.margins: Style.spacingMd
    spacing: Style.spacingSm

    RowLayout {
      width: parent.width
      spacing: Style.spacingSm

      Text {
        text: "Notifications"
        textFormat: Text.PlainText
        color: Theme.fgSurface
        font.family: Style.fontFamily
        font.pixelSize: Style.fontSizeBody
        font.weight: Font.DemiBold
      }

      Rectangle {
        visible: NotificationService.historyCount > 0
        Layout.preferredWidth: Math.max(20, countTxt.implicitWidth + 10)
        Layout.preferredHeight: 18
        radius: 9
        color: Theme.primaryContainer

        Text {
          id: countTxt
          anchors.centerIn: parent
          text: String(NotificationService.historyCount)
          textFormat: Text.PlainText
          color: Theme.fgPrimaryContainer
          font.family: Style.monoFamily
          font.pixelSize: 10
          font.weight: Font.Bold
        }
      }

      Item { Layout.fillWidth: true }

      IconButton {
        visible: NotificationService.historyCount > 0
        iconText: "󰎟"
        labelText: "Clear"
        horizontalPadding: 8
        onClicked: NotificationService.clearHistory()
      }
    }

    Text {
      visible: NotificationService.historyCount === 0
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      topPadding: Style.spacingSm
      bottomPadding: Style.spacingSm
      text: ShellState.dndEnabled ? "Do Not Disturb is active" : "No recent notifications"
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
        implicitHeight: histCardCol.implicitHeight + Style.spacingSm * 2
        radius: Style.chipRadius
        color: Theme.surfaceContainer
        border.width: 1
        border.color: urgency === 2 ? Theme.error : Theme.outlineVariant

        Column {
          id: histCardCol
          anchors.fill: parent
          anchors.margins: Style.spacingSm
          spacing: 4

          RowLayout {
            width: parent.width
            spacing: Style.spacingXs

            Text {
              Layout.fillWidth: true
              text: histCard.appName + " · " + histCard.timeLabel
              textFormat: Text.PlainText
              elide: Text.ElideRight
              color: histCard.urgency === 2 ? Theme.error : Theme.primary
              font.family: Style.fontFamily
              font.pixelSize: 10
              font.weight: Font.DemiBold
            }

            IconButton {
              iconText: "󰅖"
              iconPixelSize: 12
              horizontalPadding: 4
              onClicked: NotificationService.dismissHistoryItem(histCard.notifId)
            }
          }

          Text {
            visible: histCard.summary !== ""
            width: parent.width
            text: histCard.summary
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            color: Theme.fgSurface
            font.family: Style.fontFamily
            font.pixelSize: Style.fontSizeBody
            font.weight: Font.DemiBold
          }

          Text {
            visible: histCard.body !== ""
            width: parent.width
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
