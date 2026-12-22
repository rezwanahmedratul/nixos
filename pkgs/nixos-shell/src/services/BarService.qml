pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
  id: root

  readonly property bool transparent: true
  readonly property bool declarativeDefault: true
  readonly property bool hasOverride: false
  readonly property string lastError: ""

  readonly property IpcHandler _ipc: IpcHandler {
    target: "bar"

    function status(): string {
      return JSON.stringify({
        transparent: true,
        alwaysTransparent: true
      })
    }
  }
}
