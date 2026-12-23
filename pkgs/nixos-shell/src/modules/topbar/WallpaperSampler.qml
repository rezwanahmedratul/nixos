import QtQuick
import "../../services"
import "../../services/internal/PathHelpers.js" as PathHelpers
import "../../services/internal/WallpaperMath.js" as WallpaperMath

Canvas {
  id: samplerCanvas

  property string wallpaperPath: ""
  property real sampleWidth: 1920
  property real sampleHeight: 1200
  property real stripHeight: 38

  // Normalized horizontal bounds (0..1) of the three TopBar zones.
  property real leftEndFrac: 0.28
  property real centerStartFrac: 0.36
  property real centerEndFrac: 0.64
  property real rightStartFrac: 0.68

  // Backward-compatible global properties + per-zone adaptive contrast flags.
  property real topStripLuminance: Theme.isDarkMode ? 0.05 : 0.85
  property real leftLuminance: topStripLuminance
  property real centerLuminance: topStripLuminance
  property real rightLuminance: topStripLuminance

  property bool useDarkFg: !Theme.isDarkMode
  property bool leftUseDarkFg: useDarkFg
  property bool centerUseDarkFg: useDarkFg
  property bool rightUseDarkFg: useDarkFg

  property string _loadedUrl: ""

  visible: false
  width: 96
  height: 6
  renderStrategy: Canvas.Cooperative

  function _fallbackToTheme() {
    const lum = Theme.isDarkMode ? 0.05 : 0.85
    const dark = !Theme.isDarkMode
    topStripLuminance = lum
    leftLuminance = lum
    centerLuminance = lum
    rightLuminance = lum
    useDarkFg = dark
    leftUseDarkFg = dark
    centerUseDarkFg = dark
    rightUseDarkFg = dark
  }

  function updateContrast() {
    const url = PathHelpers.fileUrl(wallpaperPath)
    if (!url) {
      _fallbackToTheme()
      return
    }
    if (_loadedUrl === url) {
      requestPaint()
      return
    }
    if (_loadedUrl) {
      unloadImage(_loadedUrl)
    }
    _loadedUrl = url
    loadImage(url)
  }

  // Hidden probe to obtain natural pixel dimensions for PreserveAspectCrop math.
  readonly property Image _sizeProbe: Image {
    id: sizeProbe
    visible: false
    cache: true
    asynchronous: true
    source: samplerCanvas._loadedUrl
    onStatusChanged: {
      if (status === Image.Ready && samplerCanvas._loadedUrl) {
        samplerCanvas.requestPaint()
      }
    }
  }

  onWallpaperPathChanged: updateContrast()
  onSampleWidthChanged: if (_loadedUrl) requestPaint()
  onSampleHeightChanged: if (_loadedUrl) requestPaint()
  onStripHeightChanged: if (_loadedUrl) requestPaint()
  onLeftEndFracChanged: if (_loadedUrl) requestPaint()
  onCenterStartFracChanged: if (_loadedUrl) requestPaint()
  onCenterEndFracChanged: if (_loadedUrl) requestPaint()
  onRightStartFracChanged: if (_loadedUrl) requestPaint()
  Component.onCompleted: updateContrast()
  onImageLoaded: requestPaint()

  onPaint: {
    if (!_loadedUrl || !isImageLoaded(_loadedUrl)) return
    const natW = sizeProbe.implicitWidth
    const natH = sizeProbe.implicitHeight
    if (sizeProbe.status !== Image.Ready || natW <= 0 || natH <= 0) return

    const ctx = getContext("2d")
    ctx.clearRect(0, 0, width, height)

    const crop = WallpaperMath.cropRectForTopStrip(natW, natH, sampleWidth, sampleHeight, stripHeight)
    ctx.drawImage(_loadedUrl, crop.sx, crop.sy, crop.sw, crop.sh, 0, 0, width, height)

    try {
      const imgData = ctx.getImageData(0, 0, width, height).data
      const fallbackLum = Theme.isDarkMode ? 0.05 : 0.85
      const globalLum = WallpaperMath.sampleZoneLuminance(imgData, width, height, 0.0, 1.0, fallbackLum)
      const lLum = WallpaperMath.sampleZoneLuminance(imgData, width, height, 0.0, leftEndFrac, fallbackLum)
      const cLum = WallpaperMath.sampleZoneLuminance(imgData, width, height, centerStartFrac, centerEndFrac, fallbackLum)
      const rLum = WallpaperMath.sampleZoneLuminance(imgData, width, height, rightStartFrac, 1.0, fallbackLum)

      topStripLuminance = globalLum
      leftLuminance = lLum
      centerLuminance = cLum
      rightLuminance = rLum

      useDarkFg = WallpaperMath.preferDarkInk(globalLum)
      leftUseDarkFg = WallpaperMath.preferDarkInk(lLum)
      centerUseDarkFg = WallpaperMath.preferDarkInk(cLum)
      rightUseDarkFg = WallpaperMath.preferDarkInk(rLum)
    } catch (e) {
      _fallbackToTheme()
    }
  }
}
