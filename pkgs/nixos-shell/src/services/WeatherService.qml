pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property string curlBin: Quickshell.env("NIXOS_CURL_BIN") || "curl"

  property bool loading: false
  property bool hasData: false
  property string lastError: ""
  property string cityLabel: ""
  property string condition: ""
  property string weatherCode: "113"
  property string iconName: "partly_cloudy_day"
  property string tempLabel: ""
  readonly property string shortTempLabel: tempLabel.replace(/[CF]$/i, "")
  property string feelsLikeLabel: ""
  property string humidityLabel: ""
  property string windLabel: ""
  property string uvLabel: ""
  property string precipLabel: ""
  property string sunriseLabel: ""
  property string sunsetLabel: ""
  property string lastUpdated: ""
  property var _rawData: null

  function _iconForCode(code) {
    const c = String(code || "113")
    if (c === "113") return "sunny"
    if (c === "116") return "partly_cloudy_day"
    if (c === "119" || c === "122") return "cloud"
    if (c === "143" || c === "248" || c === "260") return "foggy"
    if (["176", "263", "266", "293", "296", "299", "302", "305", "308", "353", "356", "359"].indexOf(c) >= 0) return "rainy"
    if (["179", "182", "185", "227", "230", "281", "284", "311", "314", "317", "320", "323", "326", "329", "332", "335", "338", "350", "362", "365", "368", "371", "374", "377"].indexOf(c) >= 0) return "weather_snowy"
    if (["200", "386", "389", "392", "395"].indexOf(c) >= 0) return "thunderstorm"
    return "partly_cloudy_day"
  }

  function _applyData(d) {
    if (!d || !d.current_condition || !d.current_condition.length) {
      lastError = "Unexpected weather response"
      return
    }
    _rawData = d
    const cur = d.current_condition[0]
    const area = (d.nearest_area && d.nearest_area.length > 0) ? d.nearest_area[0] : null
    const astro = (d.weather && d.weather.length > 0 && d.weather[0].astronomy && d.weather[0].astronomy.length > 0)
      ? d.weather[0].astronomy[0]
      : null
    const useF = SettingsService.weatherFahrenheit

    weatherCode = String(cur.weatherCode || "113")
    iconName = _iconForCode(weatherCode)
    condition = (cur.weatherDesc && cur.weatherDesc.length > 0) ? String(cur.weatherDesc[0].value || "") : ""
    cityLabel = SettingsService.weatherCity
      ? SettingsService.weatherCity
      : (area && area.areaName && area.areaName.length > 0 ? String(area.areaName[0].value || "Local") : "Local")

    if (useF) {
      tempLabel = String(cur.temp_F || "0") + "°F"
      feelsLikeLabel = String(cur.FeelsLikeF || "0") + "°F"
      windLabel = String(cur.windspeedMiles || "0") + " mph"
      precipLabel = String(cur.precipInches || "0") + " in"
    } else {
      tempLabel = String(cur.temp_C || "0") + "°C"
      feelsLikeLabel = String(cur.FeelsLikeC || "0") + "°C"
      windLabel = String(cur.windspeedKmph || "0") + " km/h"
      precipLabel = String(cur.precipMM || "0") + " mm"
    }

    humidityLabel = String(cur.humidity || "0") + "%"
    uvLabel = String(cur.uvIndex || "0")
    sunriseLabel = astro ? String(astro.sunrise || "") : ""
    sunsetLabel = astro ? String(astro.sunset || "") : ""
    lastUpdated = Qt.formatDateTime(new Date(), "HH:mm")
    hasData = true
    lastError = ""
  }

  function refresh() {
    if (fetchProc.running) return false
    loading = true
    const city = String(SettingsService.weatherCity || "").trim()
    const url = "https://wttr.in/" + (city ? encodeURIComponent(city) : "") + "?format=j1"
    fetchProc.command = [curlBin, "-fsSL", "--max-time", "8", url]
    fetchProc.running = true
    return true
  }

  Component.onCompleted: {
    if (SettingsService.barShowWeather) {
      startupTimer.start()
    }
  }

  readonly property Timer _startupTimer: Timer {
    id: startupTimer
    interval: 1500
    repeat: false
    onTriggered: root.refresh()
  }

  readonly property Timer _pollTimer: Timer {
    interval: Math.max(5, SettingsService.weatherIntervalMin) * 60 * 1000
    running: SettingsService.barShowWeather
    repeat: true
    onTriggered: root.refresh()
  }

  readonly property Connections _settingsConn: Connections {
    target: SettingsService
    function onWeatherFahrenheitChanged() {
      if (root._rawData) root._applyData(root._rawData)
    }
    function onWeatherCityChanged() {
      if (SettingsService.barShowWeather) root.refresh()
    }
  }

  readonly property Process _fetchProc: Process {
    id: fetchProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        const raw = String(text || "").trim()
        if (!raw) return
        try {
          root._applyData(JSON.parse(raw))
        } catch (e) {
          root.lastError = "Weather parse error"
        }
      }
    }
    onExited: function(exitCode) {
      root.loading = false
      if (exitCode !== 0 && !root.hasData) {
        root.lastError = "Offline"
      }
    }
  }

  readonly property IpcHandler _ipc: IpcHandler {
    target: "weatherData"
    function status(): string {
      return JSON.stringify({
        hasData: root.hasData,
        loading: root.loading,
        city: root.cityLabel,
        temp: root.tempLabel,
        condition: root.condition,
        icon: root.iconName,
        lastError: root.lastError
      })
    }
    function refresh(): string {
      return root.refresh() ? "ok" : "busy"
    }
  }
}
