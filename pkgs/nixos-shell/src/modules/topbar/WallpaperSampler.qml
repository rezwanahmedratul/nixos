import QtQuick
import "../../services"
import "../../services/internal/PathHelpers.js" as PathHelpers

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

  // Relative luminance of TopBar's dark (#141218) and light (#f5f2f7) ink.
  readonly property real _darkInkLum: _relativeLuminance(0x14, 0x12, 0x18)
  readonly property real _lightInkLum: _relativeLuminance(0xf5, 0xf2, 0xf7)

  visible: false
  width: 96
  height: 6
  renderStrategy: Canvas.Cooperative

  function _srgbToLinear(c) {
    const v = c / 255.0
    return v <= 0.04045 ? (v / 12.92) : Math.pow((v + 0.055) / 1.055, 2.4)
  }

  function _relativeLuminance(r, g, b) {
    return 0.2126 * _srgbToLinear(r) + 0.7152 * _srgbToLinear(g) + 0.0722 * _srgbToLinear(b)
  }

  function _contrastRatio(l1, l2) {
    const hi = Math.max(l1, l2)
    const lo = Math.min(l1, l2)
    return (hi + 0.05) / (lo + 0.05)
  }

  function _preferDarkInk(bgLum) {
    const darkContrast = _contrastRatio(bgLum, _darkInkLum)
    const lightContrast = _contrastRatio(bgLum, _lightInkLum)
    return darkContrast >= lightContrast
  }

  function _sampleZoneLuminance(imgData, imgW, imgH, xStartFrac, xEndFrac) {
    const x0 = Math.max(0, Math.min(imgW - 1, Math.floor(Math.max(0, Math.min(1, xStartFrac)) * imgW)))
    const x1 = Math.max(x0 + 1, Math.min(imgW, Math.ceil(Math.max(0, Math.min(1, xEndFrac)) * imgW)))
    let sum = 0
    let count = 0
    for (let y = 0; y < imgH; y++) {
      for (let x = x0; x < x1; x++) {
        const idx = (y * imgW + x) * 4
        sum += _relativeLuminance(imgData[idx], imgData[idx + 1], imgData[idx + 2])
        count++
      }
    }
    return count > 0 ? (sum / count) : (Theme.isDarkMode ? 0.05 : 0.85)
  }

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

    // Match BackdropCanvas.qml (Image.PreserveAspectCrop) exactly.
    const scrW = Math.max(1, sampleWidth || 1920)
    const scrH = Math.max(1, sampleHeight || 1200)
    const scrAspect = scrW / scrH
    const imgAspect = natW / natH

    let sx = 0
    let sy = 0
    let sw = natW
    let sh = natH
    if (imgAspect > scrAspect) {
      sw = natH * scrAspect
      sx = (natW - sw) / 2
    } else if (imgAspect < scrAspect) {
      sh = natW / scrAspect
      sy = (natH - sh) / 2
    }

    const barFrac = Math.max(0.01, Math.min(0.25, stripHeight / scrH))
    const barSh = Math.max(1, sh * barFrac)

    ctx.drawImage(_loadedUrl, sx, sy, sw, barSh, 0, 0, width, height)

    try {
      const imgData = ctx.getImageData(0, 0, width, height).data
      const globalLum = _sampleZoneLuminance(imgData, width, height, 0.0, 1.0)
      const lLum = _sampleZoneLuminance(imgData, width, height, 0.0, leftEndFrac)
      const cLum = _sampleZoneLuminance(imgData, width, height, centerStartFrac, centerEndFrac)
      const rLum = _sampleZoneLuminance(imgData, width, height, rightStartFrac, 1.0)

      topStripLuminance = globalLum
      leftLuminance = lLum
      centerLuminance = cLum
      rightLuminance = rLum

      useDarkFg = _preferDarkInk(globalLum)
      leftUseDarkFg = _preferDarkInk(lLum)
      centerUseDarkFg = _preferDarkInk(cLum)
      rightUseDarkFg = _preferDarkInk(rLum)
    } catch (e) {
      _fallbackToTheme()
    }
  }
}
