pragma Singleton
import QtQuick
import "../services"

QtObject {
  id: root

  readonly property bool reduceMotion: StyleConfig.reduceMotion
  readonly property bool expressiveShapes: true
  readonly property bool jellyEnabled: !reduceMotion
  readonly property real jellyGain: 1.0
  readonly property bool glassEnabled: false
  readonly property real glassOpacity: 0.78

  readonly property int barHeight: SettingsService.barHeight
  readonly property bool barIsBottom: false
  readonly property int barTopMargin: StyleConfig.barTopMargin
  readonly property int barSideMargin: StyleConfig.barSideMargin
  readonly property int barSpacing: StyleConfig.barSpacing
  readonly property real barContentScale: StyleConfig.barContentScale
  readonly property int barPopupGap: StyleConfig.barPopupGap
  readonly property int barEdgeMargin: barTopMargin
  readonly property int barMarginHorizontal: 0
  readonly property int barMarginTop: 0
  // Canonical minimal radius scale (4 steps + pill)
  readonly property int radiusSm: 8
  readonly property int radiusMd: 12
  readonly property int radiusLg: 20
  readonly property int radiusSheet: 28
  readonly property int radiusFull: 9999

  // Canonical 4px spacing scale
  readonly property int space1: 4
  readonly property int space2: 8
  readonly property int space3: 12
  readonly property int space4: 16
  readonly property int space6: 24

  readonly property int pillHeight: Math.max(26, barHeight - 8)
  readonly property int pillRadius: Math.round(pillHeight / 2)
  readonly property int chipRadius: 16
  readonly property int cardRadius: 24
  readonly property int surfaceRadiusLg: radiusSheet
  readonly property int surfaceRadiusXl: radiusSheet
  readonly property int expressiveButtonRadius: 18
  readonly property int expressiveButtonRadiusPressed: 10
  readonly property int spacingXs: space1
  readonly property int spacingSm: 6
  readonly property int spacingMd: 10
  readonly property int spacingLg: 14

  // Legacy ii rounding aliases (flat screen edges per design; window rounding configurable)
  readonly property int roundingXs: Theme.roundingXs
  readonly property int roundingSm: radiusSm
  readonly property int roundingMd: radiusMd
  readonly property int roundingLg: Theme.roundingLg
  readonly property int roundingXl: Theme.roundingXl
  readonly property int roundingFull: radiusFull
  readonly property int screenRounding: Theme.screenRounding
  readonly property int windowRounding: SettingsService.rounding

  // Canonical typography & numeric alignment helpers
  readonly property string fontFamily: StyleConfig.font
  readonly property string monoFamily: "JetBrainsMono Nerd Font"
  readonly property string iconMaterial: "Material Symbols Rounded"
  readonly property int textXs: 10
  readonly property int textSm: 11
  readonly property int textBody: 13
  readonly property int textTitle: 15
  readonly property int textHero: 22
  readonly property int barIconSize: 16
  readonly property var tabularNums: ({ "tnum": 1 })
  readonly property int fontSizeSm: textSm
  readonly property int fontSizeBody: 12
  readonly property int fontSizeIcon: barIconSize

  // Motion & animation tokens
  function duration(ms) {
    if (root.reduceMotion) return 0
    const n = Number(ms)
    return isFinite(n) && n > 0 ? Math.round(n) : 0
  }

  readonly property int motionFast: duration(120)
  readonly property int motionDefault: duration(220)
  readonly property int motionSlow: duration(320)
  readonly property int colorTransitionMs: duration(260)
  readonly property int hoverTransitionMs: duration(140)
  readonly property int motionFastMs: duration(Theme.motionFastMs)
  readonly property int motionDefaultMs: duration(Theme.motionDefaultMs)
  readonly property int motionSlowMs: duration(Theme.motionSlowMs)
  readonly property int motionEnterMs: duration(Theme.motionEnterMs)
  readonly property int motionExitMs: duration(Theme.motionExitMs)
  readonly property int motionResizeMs: duration(Theme.motionResizeMs)
  readonly property list<real> curveExpressiveFastSpatial: Theme.curveExpressiveFastSpatial
  readonly property list<real> curveExpressiveDefaultSpatial: Theme.curveExpressiveDefaultSpatial
  readonly property list<real> curveExpressiveEffects: Theme.curveExpressiveEffects
  readonly property list<real> curveEmphasized: Theme.curveEmphasized
  readonly property list<real> curveEmphasizedDecel: Theme.curveEmphasizedDecel
  readonly property list<real> curveEmphasizedAccel: Theme.curveEmphasizedAccel
  readonly property list<real> curveStandardDecel: Theme.curveStandardDecel
}
