import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons

// One side of the frame. Four thin surfaces instead of a fullscreen one, so the
// compositor redraws only the edges on each frame.
PanelWindow {
  id: strip

  required property var service
  required property var targetScreen
  required property string edge

  readonly property int thickness: 48
  readonly property bool horizontal: edge === "top" || edge === "bottom"

  screen: targetScreen
  visible: glow.opacity > 0
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "xonha-mic-border"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  // Clicks go through to whatever is below.
  mask: Region {}

  anchors {
    top: strip.edge !== "bottom"
    bottom: strip.edge !== "top"
    left: strip.edge !== "right"
    right: strip.edge !== "left"
  }
  // The side strips stop where the top and bottom ones begin.
  margins {
    top: strip.horizontal ? 0 : strip.thickness
    bottom: strip.horizontal ? 0 : strip.thickness
  }
  implicitWidth: thickness
  implicitHeight: thickness

  ShaderEffect {
    id: glow
    anchors.fill: parent
    opacity: strip.service.shown ? 1 : 0
    Behavior on opacity {
      NumberAnimation { duration: Style.duration(strip.service.shown ? 180 : 120); easing.type: Easing.OutCubic }
    }

    readonly property color tint: Color.flatColor("red", "#f38ba8")
    readonly property vector2d stripSize: Qt.vector2d(width, height)
    readonly property vector2d screenSize: Qt.vector2d(strip.targetScreen.width, strip.targetScreen.height)
    readonly property vector2d origin: Qt.vector2d(
      strip.edge === "right" ? screenSize.x - strip.thickness : 0,
      strip.edge === "bottom" ? screenSize.y - strip.thickness : (strip.horizontal ? 0 : strip.thickness))
    readonly property real thickness: strip.thickness
    readonly property real phase: strip.service.phase
    readonly property real level: strip.service.level
    fragmentShader: Qt.resolvedUrl("shaders/glow.frag.qsb")
  }
}
