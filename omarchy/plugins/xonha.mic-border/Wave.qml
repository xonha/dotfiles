import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Round waves that keep moving, either in the middle of the screen or growing from
// one of its sides. The surface covers only the wave, so the compositor redraws
// little on each frame.
PanelWindow {
  id: wave

  required property var service
  required property var targetScreen
  // "left", "right" or "center"
  required property string place

  readonly property bool centered: place === "center"
  // Fractions of the screen height. The quiet depth is what reminds that the
  // microphone is open while nobody speaks.
  readonly property real span: centered ? 0.30 : 0.20
  readonly property real quietDepth: centered ? 0.028 : 0.034
  readonly property real loudDepth: centered ? 0.085 : 0.13

  readonly property int reach: Math.ceil(targetScreen.height * loudDepth)
  readonly property int along: Math.round(targetScreen.height * span)

  screen: targetScreen
  visible: shape.opacity > 0
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "xonha-mic-border"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  // Clicks go through to whatever is below.
  mask: Region {}

  // With neither side anchored the surface is centered.
  anchors {
    top: true
    left: wave.place === "left"
    right: wave.place === "right"
  }
  margins.top: Math.round(targetScreen.height * service.seam - implicitHeight / 2)
  implicitWidth: centered ? along : reach
  implicitHeight: centered ? reach * 2 : along

  ShaderEffect {
    id: shape
    anchors.fill: parent
    opacity: wave.service.shown ? 1 : 0
    Behavior on opacity {
      NumberAnimation { duration: Style.duration(wave.service.shown ? 180 : 120); easing.type: Easing.OutCubic }
    }

    readonly property color tint: Commons.Color.flatColor("red", "#f38ba8")
    readonly property vector2d size: Qt.vector2d(width, height)
    // Cubed, so normal speech reaches a third of the way and only a loud voice the rest.
    readonly property real depth: wave.targetScreen.height
      * (wave.quietDepth + (wave.loudDepth - wave.quietDepth) * Math.pow(wave.service.level, 3))
    readonly property real phase: wave.service.phase
    readonly property real side: wave.centered ? 0 : (wave.place === "left" ? -1 : 1)
    fragmentShader: Qt.resolvedUrl("shaders/wave.frag.qsb")
  }
}
