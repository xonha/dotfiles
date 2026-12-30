import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// A peak that grows from one side of the screen towards the middle. The surface
// covers only the peak, so the compositor redraws little on each frame.
PanelWindow {
  id: peak

  required property var service
  required property var targetScreen
  required property string edge

  // Fractions of the screen height. The center is where the 4K window zones meet.
  readonly property real center: 0.514
  readonly property real span: 0.145
  readonly property real quietDepth: 0.009
  readonly property real loudDepth: 0.18

  screen: targetScreen
  visible: shape.opacity > 0
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "xonha-mic-border"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  // Clicks go through to whatever is below.
  mask: Region {}

  anchors {
    top: true
    left: peak.edge === "left"
    right: peak.edge === "right"
  }
  margins.top: Math.round(targetScreen.height * (center - span / 2))
  implicitWidth: Math.ceil(targetScreen.height * loudDepth)
  implicitHeight: Math.round(targetScreen.height * span)

  ShaderEffect {
    id: shape
    anchors.fill: parent
    opacity: peak.service.shown ? 1 : 0
    Behavior on opacity {
      NumberAnimation { duration: Style.duration(peak.service.shown ? 180 : 120); easing.type: Easing.OutCubic }
    }

    readonly property color tint: Commons.Color.flatColor("red", "#f38ba8")
    readonly property vector2d size: Qt.vector2d(width, height)
    // Cubed, so normal speech reaches a third of the way and only a loud voice the rest.
    readonly property real depth: peak.targetScreen.height
      * (peak.quietDepth + (peak.loudDepth - peak.quietDepth) * Math.pow(level, 3))
    readonly property real level: peak.service.level
    readonly property real phase: peak.service.phase
    readonly property real mirrored: peak.edge === "right" ? 1 : 0
    fragmentShader: Qt.resolvedUrl("shaders/peak.frag.qsb")
  }
}
