pragma Singleton
import QtQuick

QtObject {
  id: root

  readonly property int barHeight: 38
  readonly property int barMarginHorizontal: 10
  readonly property int barMarginTop: 6
  readonly property int pillHeight: 30
  readonly property int pillRadius: 15
  readonly property int chipRadius: 12
  readonly property int cardRadius: 16
  readonly property int spacingXs: 4
  readonly property int spacingSm: 6
  readonly property int spacingMd: 10
  readonly property int spacingLg: 14

  readonly property string fontFamily: "sans-serif"
  readonly property string monoFamily: "monospace"
  readonly property int fontSizeSm: 11
  readonly property int fontSizeBody: 12
  readonly property int fontSizeIcon: 14

  readonly property int colorTransitionMs: 260
  readonly property int hoverTransitionMs: 140
}
