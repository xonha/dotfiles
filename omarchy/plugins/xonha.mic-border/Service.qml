import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.Commons

// Glows along the bottom and up the sides of every screen while the microphone is open, whether or not an app
// is listening. Open means what config/scripts/mute-microphone.sh takes it to
// mean: at least one capture source is not muted. The glow swells with the level
// of the microphone; with reduced motion it stays still.
Item {
  id: root

  property bool previewing: false
  readonly property bool shown: !gameMode && (previewing || microphoneOpen)

  // Game mode runs the Samsung below 4K (config/scripts/display_mode.sh). No
  // border and no listening then, on any screen.
  readonly property bool gameMode: Quickshell.screens.some(function(s) {
    return s.model === "U32J59x" && s.width * s.devicePixelRatio < 3840
  })

  // 0..1, one turn of the glow around the screen.
  property real phase: 0

  // 0..1, how loud the microphone is.
  property real level: 0
  // Loudest peak since the last frame.
  property real pendingPeak: 0

  readonly property var microphones: {
    var nodes = Pipewire.nodes ? Pipewire.nodes.values : []
    return nodes.filter(function(n) { return n && !n.isStream && !n.isSink && n.audio })
  }

  readonly property bool microphoneOpen: microphones.some(function(n) {
    return n.ready && n.audio && !n.audio.muted
  })

  // The default source is the one apps record; any other open one stands in when
  // it is muted. Bluetooth is left out: listening to a headset can switch it to
  // its low quality call profile.
  readonly property var meteredMicrophone: {
    var open = microphones.filter(function(n) {
      return n.ready && !n.audio.muted && String(n.name).indexOf("bluez") !== 0
    })
    var preferred = Pipewire.defaultAudioSource
    return open.indexOf(preferred) >= 0 ? preferred : (open[0] || null)
  }

  // Quickshell reports the peak as its cube root, so 60 * log10 is decibels.
  // -45 dBFS is a quiet room and -20 is normal speech, which fills the range.
  function loudness(peak) {
    return peak > 0 ? Math.max(0, Math.min(1, (60 * Math.log(peak) / Math.LN10 + 45) / 25)) : 0
  }

  function step(interval) {
    phase = (phase + interval / 6000) % 1
    // A preview while muted has nothing to hear, so it sweeps the whole range.
    var target = meter.enabled ? loudness(pendingPeak)
      : (previewing ? 0.5 - 0.5 * Math.cos(phase * 6 * Math.PI) : 0)
    pendingPeak = meter.enabled ? meter.peak : 0
    // Rises almost at once with a syllable and falls back before the next one.
    level += (target - level) * (target > level ? 0.7 : 0.22)
  }

  PwNodePeakMonitor {
    id: meter
    node: root.meteredMicrophone
    enabled: root.shown && !!root.meteredMicrophone && !Style.reduceMotion
    onPeakChanged: root.pendingPeak = Math.max(root.pendingPeak, peak)
  }

  // Mute is only known for tracked nodes.
  PwObjectTracker { objects: root.microphones }

  // 30 fps is plenty for a slow glow and halves what a 60 Hz animation costs.
  Timer {
    interval: 33
    repeat: true
    running: root.shown && !Style.reduceMotion
    onTriggered: root.step(interval)
  }

  Timer {
    id: previewTimer
    interval: 6000
    onTriggered: root.previewing = false
  }

  ShellIpc {
    target: "mic-border"
    function preview(): string { root.previewing = true; previewTimer.restart(); return "ok" }
    function status(): string { return (root.microphoneOpen ? "open" : "muted") + (root.gameMode ? ", hidden by game mode" : "") }
  }

  Variants {
    model: Quickshell.screens

    Scope {
      id: frame
      required property var modelData

      EdgeStrip { service: root; targetScreen: frame.modelData; edge: "bottom" }
      EdgeStrip { service: root; targetScreen: frame.modelData; edge: "left" }
      EdgeStrip { service: root; targetScreen: frame.modelData; edge: "right" }
    }
  }
}
