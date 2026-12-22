pragma Singleton
import QtQuick
import "../services"

QtObject {
  id: root

  readonly property int barHeight: SettingsService.barHeight
  readonly property int barMarginHorizontal: 0
  readonly property int barMarginTop: 0
  readonly property int pillHeight: Math.max(26, barHeight - 8)
  readonly property int pillRadius: 15
  readonly property int chipRadius: 12
  readonly property int cardRadius: 16
  readonly property int spacingXs: 4
  readonly property int spacingSm: 6
  readonly property int spacingMd: 10
  readonly property int spacingLg: 14

  // ii rounding tokens (flat screen edges per design; window rounding configurable)
  readonly property int roundingXs: Theme.roundingXs
  readonly property int roundingSm: Theme.roundingSm
  readonly property int roundingMd: Theme.roundingMd
  readonly property int roundingLg: Theme.roundingLg
  readonly property int roundingXl: Theme.roundingXl
  readonly property int roundingFull: Theme.roundingFull
  readonly property int screenRounding: 0
  readonly property int windowRounding: SettingsService.rounding

  readonly property string fontFamily: "Inter"
  readonly property string monoFamily: "JetBrainsMono Nerd Font"
  readonly property string iconMaterial: "Material Symbols Rounded"
  readonly property int fontSizeSm: 11
  readonly property int fontSizeBody: 12
  readonly property int fontSizeIcon: 16

  // Motion & animation tokens
  readonly property int colorTransitionMs: 260
  readonly property int hoverTransitionMs: 140
  readonly property int motionFastMs: Theme.motionFastMs
  readonly property int motionDefaultMs: Theme.motionDefaultMs
  readonly property int motionSlowMs: Theme.motionSlowMs
  readonly property int motionEnterMs: Theme.motionEnterMs
  readonly property int motionExitMs: Theme.motionExitMs
  readonly property int motionResizeMs: Theme.motionResizeMs
  readonly property list<real> curveExpressiveFastSpatial: Theme.curveExpressiveFastSpatial
  readonly property list<real> curveExpressiveDefaultSpatial: Theme.curveExpressiveDefaultSpatial
  readonly property list<real> curveExpressiveEffects: Theme.curveExpressiveEffects
  readonly property list<real> curveEmphasized: Theme.curveEmphasized
  readonly property list<real> curveEmphasizedDecel: Theme.curveEmphasizedDecel
  readonly property list<real> curveEmphasizedAccel: Theme.curveEmphasizedAccel
  readonly property list<real> curveStandardDecel: Theme.curveStandardDecel
}
