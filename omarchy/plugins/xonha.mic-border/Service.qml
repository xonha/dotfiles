import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.Commons

// Glows around every screen while the microphone is open, whether or not an app
// is listening. Open means what config/scripts/mute-microphone.sh takes it to
// mean: at least one capture source is not muted.
Item {
  id: root

  property bool previewing: false
  readonly property bool shown: previewing || microphoneOpen

  // 0..1, one turn of the glow around the screen.
  property real phase: 0

  readonly property var microphones: {
    var nodes = Pipewire.nodes ? Pipewire.nodes.values : []
    return nodes.filter(function(n) { return n && !n.isStream && !n.isSink && n.audio })
  }

  readonly property bool microphoneOpen: microphones.some(function(n) {
    return n.ready && n.audio && !n.audio.muted
  })

  // Mute is only known for tracked nodes.
  PwObjectTracker { objects: root.microphones }

  // 30 fps is plenty for a slow glow and halves what a 60 Hz animation costs.
  Timer {
    interval: 33
    repeat: true
    running: root.shown && !Style.reduceMotion
    onTriggered: root.phase = (root.phase + interval / 6000) % 1
  }

  Timer {
    id: previewTimer
    interval: 6000
    onTriggered: root.previewing = false
  }

  ShellIpc {
    target: "mic-border"
    function preview(): string { root.previewing = true; previewTimer.restart(); return "ok" }
    function status(): string { return root.microphoneOpen ? "open" : "muted" }
  }

  Variants {
    model: Quickshell.screens

    Scope {
      id: frame
      required property var modelData

      EdgeStrip { service: root; targetScreen: frame.modelData; edge: "top" }
      EdgeStrip { service: root; targetScreen: frame.modelData; edge: "bottom" }
      EdgeStrip { service: root; targetScreen: frame.modelData; edge: "left" }
      EdgeStrip { service: root; targetScreen: frame.modelData; edge: "right" }
    }
  }
}
