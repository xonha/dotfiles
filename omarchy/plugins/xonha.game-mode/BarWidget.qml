import QtQuick
import QtQml.Models
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Ui

// Game mode: one click runs ~/.config/scripts/display_mode.sh toggle, which
// switches the Samsung between 4K60 and 1080p85. hypr/four_zones.lua turns the
// six zones off whenever the Samsung runs below 4K, so the zones follow the mode
// whether it was changed here, by SUPER + CTRL + G, or by a Steam launch option.
BarWidget {
  id: root
  moduleName: "xonha.game-mode"

  readonly property var samsung: {
    var monitors = Hyprland.monitors.values
    for (var i = 0; i < monitors.length; i++) {
      if (String(monitors[i].description || "").indexOf("U32J59x") >= 0) return monitors[i]
    }
    return null
  }
  readonly property var ipc: samsung ? samsung.lastIpcObject : null
  readonly property bool gameMode: !!ipc && ipc.width > 0 && ipc.width < 3840

  visible: !!samsung
  implicitWidth: visible ? button.implicitWidth : 0
  implicitHeight: visible ? button.implicitHeight : 0

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // A mode change resizes the screen; read the monitor again when it does.
  Instantiator {
    model: Quickshell.screens
    delegate: Connections {
      required property var modelData
      target: modelData
      function onGeometryChanged() { Hyprland.refreshMonitors() }
    }
  }

  Process {
    id: toggle
    command: [Quickshell.env("HOME") + "/.config/scripts/display_mode.sh", "toggle"]
    onExited: Hyprland.refreshMonitors()
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F0B82}"
    active: root.gameMode
    tooltipText: toggle.running ? strings.t("tooltip.switching")
      : root.gameMode ? strings.t("tooltip.on") : strings.t("tooltip.off")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton && !toggle.running) toggle.running = true
    }
  }
}
