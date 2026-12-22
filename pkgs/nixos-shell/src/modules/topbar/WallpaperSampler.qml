import QtQuick
import "../../services"
import "../../services/internal/PathHelpers.js" as PathHelpers

Canvas {
  id: samplerCanvas

  property string wallpaperPath: ""
  property real sampleWidth: 1920
  property real stripHeight: 32
  property real topStripLuminance: Theme.isDarkMode ? 0.15 : 0.85
  property bool useDarkFg: !Theme.isDarkMode
  property string _loadedUrl: ""

  visible: false
  width: 48
  height: 6
  renderStrategy: Canvas.Cooperative

  function updateContrast() {
    const url = PathHelpers.fileUrl(wallpaperPath)
    if (!url) {
      useDarkFg = !Theme.isDarkMode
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

  onWallpaperPathChanged: updateContrast()
  onSampleWidthChanged: if (_loadedUrl) requestPaint()
  Component.onCompleted: updateContrast()
  onImageLoaded: requestPaint()

  onPaint: {
    if (!_loadedUrl || !isImageLoaded(_loadedUrl)) return
    const ctx = getContext("2d")
    ctx.clearRect(0, 0, width, height)

    const scrW = Math.max(1, sampleWidth || 1920)
    const scrH = Math.max(1, Math.round(scrW * 0.625))
    const barFrac = Math.max(0.02, Math.min(0.15, stripHeight / scrH))

    ctx.drawImage(_loadedUrl, 0, 0, width, height / barFrac)

    try {
      const imgData = ctx.getImageData(0, 0, width, height).data
      let sum = 0
      const count = width * height
      for (let i = 0; i < imgData.length; i += 4) {
        const r = imgData[i] / 255.0
        const g = imgData[i + 1] / 255.0
        const b = imgData[i + 2] / 255.0
        sum += 0.2126 * r + 0.7152 * g + 0.0722 * b
      }
      const lum = count > 0 ? (sum / count) : 0.2
      topStripLuminance = lum
      useDarkFg = lum > 0.56
    } catch (e) {
      useDarkFg = !Theme.isDarkMode
    }
  }
}
