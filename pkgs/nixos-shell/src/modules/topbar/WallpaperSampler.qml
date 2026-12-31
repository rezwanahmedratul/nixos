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
  property real stripOffsetY: 0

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
  property string _probeUrl: ""
  property bool _pendingSample: false
  property string _sampledPath: ""
  property real _sampledWidth: 0
  property real _sampledHeight: 0
  property real _sampledStripHeight: 0
  property real _sampledStripOffsetY: 0
  property var _stripPixels: null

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

  function _releaseImages(urlToUnload) {
    if (urlToUnload) {
      unloadImage(urlToUnload)
    }
    if (_loadedUrl === urlToUnload) _loadedUrl = ""
    if (_probeUrl === urlToUnload) _probeUrl = ""
  }

  function _recomputeZones() {
    if (!_stripPixels) return
    const fallbackLum = Theme.isDarkMode ? 0.05 : 0.85
    const globalLum = WallpaperMath.sampleZoneLuminance(_stripPixels, width, height, 0.0, 1.0, fallbackLum)
    const lLum = WallpaperMath.sampleZoneLuminance(_stripPixels, width, height, 0.0, leftEndFrac, fallbackLum)
    const cLum = WallpaperMath.sampleZoneLuminance(_stripPixels, width, height, centerStartFrac, centerEndFrac, fallbackLum)
    const rLum = WallpaperMath.sampleZoneLuminance(_stripPixels, width, height, rightStartFrac, 1.0, fallbackLum)

    topStripLuminance = globalLum
    leftLuminance = lLum
    centerLuminance = cLum
    rightLuminance = rLum

    useDarkFg = WallpaperMath.preferDarkInk(globalLum)
    leftUseDarkFg = WallpaperMath.preferDarkInk(lLum)
    centerUseDarkFg = WallpaperMath.preferDarkInk(cLum)
    rightUseDarkFg = WallpaperMath.preferDarkInk(rLum)
  }

  function _dimsChanged() {
    return sampleWidth !== _sampledWidth
      || sampleHeight !== _sampledHeight
      || stripHeight !== _sampledStripHeight
      || stripOffsetY !== _sampledStripOffsetY
  }

  function updateContrast() {
    const url = PathHelpers.fileUrl(wallpaperPath)
    if (!url) {
      _pendingSample = false
      _stripPixels = null
      _sampledPath = ""
      if (_loadedUrl) _releaseImages(_loadedUrl)
      _probeUrl = ""
      _fallbackToTheme()
      return
    }
    if (_stripPixels && _sampledPath === url && !_dimsChanged()) {
      _recomputeZones()
      return
    }
    if (_pendingSample && _loadedUrl === url) {
      requestPaint()
      return
    }
    if (_loadedUrl && _loadedUrl !== url) {
      unloadImage(_loadedUrl)
    }
    _pendingSample = true
    _loadedUrl = url
    _probeUrl = url
    loadImage(url)
  }

  // Hidden probe to obtain natural pixel dimensions for PreserveAspectCrop math;
  // cleared right after sampling so full wallpapers are not pinned in memory.
  readonly property Image _sizeProbe: Image {
    id: sizeProbe
    visible: false
    cache: false
    asynchronous: true
    source: samplerCanvas._probeUrl
    onStatusChanged: {
      if (status === Image.Ready && samplerCanvas._pendingSample && samplerCanvas._loadedUrl) {
        samplerCanvas.requestPaint()
      }
    }
  }

  onWallpaperPathChanged: updateContrast()
  onSampleWidthChanged: if (wallpaperPath && _dimsChanged()) updateContrast()
  onSampleHeightChanged: if (wallpaperPath && _dimsChanged()) updateContrast()
  onStripHeightChanged: if (wallpaperPath && _dimsChanged()) updateContrast()
  onStripOffsetYChanged: if (wallpaperPath && _dimsChanged()) updateContrast()
  onLeftEndFracChanged: _recomputeZones()
  onCenterStartFracChanged: _recomputeZones()
  onCenterEndFracChanged: _recomputeZones()
  onRightStartFracChanged: _recomputeZones()
  Component.onCompleted: updateContrast()
  onImageLoaded: if (_pendingSample) requestPaint()

  onPaint: {
    if (!_pendingSample || !_loadedUrl || !isImageLoaded(_loadedUrl)) return
    const natW = sizeProbe.implicitWidth
    const natH = sizeProbe.implicitHeight
    if (sizeProbe.status !== Image.Ready || natW <= 0 || natH <= 0) return

    const ctx = getContext("2d")
    ctx.clearRect(0, 0, width, height)

    const crop = WallpaperMath.cropRectForTopStrip(natW, natH, sampleWidth, sampleHeight, stripHeight)
    const scrW = Math.max(1, sampleWidth || 1920)
    const scrH = Math.max(1, sampleHeight || 1200)
    const scrAspect = scrW / scrH
    const imgAspect = natW / natH
    const fullSh = imgAspect < scrAspect ? (natW / scrAspect) : natH
    const maxSy = Math.max(0, natH - crop.sh)
    const offsetFrac = Math.max(0, Math.min(1, stripOffsetY / scrH))
    const sy = Math.max(0, Math.min(maxSy, crop.sy + fullSh * offsetFrac))
    ctx.drawImage(_loadedUrl, crop.sx, sy, crop.sw, crop.sh, 0, 0, width, height)

    const finishedUrl = _loadedUrl
    try {
      const imgData = ctx.getImageData(0, 0, width, height).data
      // Copy tiny 96x6 strip so full-resolution decoded wallpaper can be released immediately.
      const copy = new Array(imgData.length)
      for (let i = 0; i < imgData.length; i++) copy[i] = imgData[i]
      _stripPixels = copy
      _sampledPath = finishedUrl
      _sampledWidth = sampleWidth
      _sampledHeight = sampleHeight
      _sampledStripHeight = stripHeight
      _sampledStripOffsetY = stripOffsetY
      _pendingSample = false
      _recomputeZones()
    } catch (e) {
      _pendingSample = false
      _stripPixels = null
      _fallbackToTheme()
    }
    Qt.callLater(function() {
      samplerCanvas._releaseImages(finishedUrl)
    })
  }
}
