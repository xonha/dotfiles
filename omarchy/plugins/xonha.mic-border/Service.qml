import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.Commons

// Shows a moving wave on each side and in the middle of every screen while the
// microphone is open, whether or not an app is listening. Open means what
// config/scripts/mute-microphone.sh takes it to mean: at least one capture source
// is not muted. The waves grow with the level of the microphone and keep moving in
// silence, as a reminder that it is open; with reduced motion they stay small and
// still.
Item {
  id: root

  property bool previewing: false
  readonly property bool shown: !gameMode && (previewing || microphoneOpen)

  // Game mode runs the Samsung below 4K (config/scripts/display_mode.sh). No
  // waves and no listening then, on any screen.
  readonly property bool gameMode: Quickshell.screens.some(function(s) {
    return s.model === "U32J59x" && s.width * s.devicePixelRatio < 3840
  })

  // Where the 4K window zones meet, as a fraction of the screen height.
  readonly property real seam: 0.514

  // 0..1, one loop of the waves.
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
  // -45 dBFS is a quiet room, -20 is normal speech and -8, a loud voice, is the top.
  function loudness(peak) {
    return peak > 0 ? Math.max(0, Math.min(1, (60 * Math.log(peak) / Math.LN10 + 45) / 37)) : 0
  }

  function step(interval) {
    phase = (phase + interval / 12000) % 1
    // A preview while muted has nothing to hear, so it sweeps the whole range.
    var target = meter.enabled ? loudness(pendingPeak)
      : (previewing ? 0.5 - 0.5 * Math.cos(phase * 12 * Math.PI) : 0)
    pendingPeak = meter.enabled ? meter.peak : 0
    // Rises with a syllable and falls back slower, so the waves do not flicker.
    level += (target - level) * (target > level ? 0.5 : 0.16)
  }

  PwNodePeakMonitor {
    id: meter
    node: root.meteredMicrophone
    enabled: root.shown && !!root.meteredMicrophone && !Style.reduceMotion
    onPeakChanged: root.pendingPeak = Math.max(root.pendingPeak, peak)
  }

  // Mute is only known for tracked nodes.
  PwObjectTracker { objects: root.microphones }

  // 30 fps is plenty here and halves what a 60 Hz animation costs.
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

      Wave { service: root; targetScreen: frame.modelData; place: "left" }
      Wave { service: root; targetScreen: frame.modelData; place: "right" }
      Wave { service: root; targetScreen: frame.modelData; place: "center" }
    }
  }
}
