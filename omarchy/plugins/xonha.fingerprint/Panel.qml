import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Adapted from zimixin/omarchy-fingerprint (MIT) for system fprintd.
Panel {
  id: root
  moduleName: "xonha.fingerprint"
  ipcTarget: "xonha.fingerprint"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property color foreground: bar ? bar.foreground : Color.foreground
  readonly property color urgent: bar ? bar.urgent : Color.urgent
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string action: home + "/.config/omarchy/plugins/xonha.fingerprint/bin/fingerprint_device.py"

  property var readers: []
  property string selectedReader: ""
  property string preferredReader: ""
  property string selectedFinger: ""
  readonly property var hands: [
    ["left-little-finger", "left-ring-finger", "left-middle-finger", "left-index-finger", "left-thumb"],
    ["right-thumb", "right-index-finger", "right-middle-finger", "right-ring-finger", "right-little-finger"]
  ]
  readonly property bool fingerEnrolled: isEnrolled(selectedFinger)
  property bool statusReady: false

  function readerLabel(reader) {
    if (reader === "chipsailing") return "External Reader"
    if (reader === "synaptics") return "Internal Reader"
    return reader || "Desconhecido"
  }

  function selectedDevice() {
    for (var i = 0; i < readers.length; i++) {
      if (readers[i].reader === selectedReader) return readers[i]
    }
    return null
  }

  function totalPrints() {
    var count = 0
    for (var i = 0; i < readers.length; i++) count += Number(readers[i].count) || 0
    return count
  }

  function isEnrolled(finger) {
    var selected = selectedDevice()
    return !!selected && Array.isArray(selected.fingers) && selected.fingers.indexOf(finger) >= 0
  }

  function fingerLabel(finger) {
    var name = finger.replace(/^(left|right)-/, "").replace(/-finger$/, "")
    return name.charAt(0).toUpperCase() + name.slice(1)
  }

  function suggestedFinger() {
    var choices = ["right-index-finger", "right-thumb", "left-index-finger", "left-thumb"]
    for (var i = 0; i < choices.length; i++) {
      if (!isEnrolled(choices[i])) return choices[i]
    }
    return choices[0]
  }

  function moveFinger(dx, dy) {
    for (var hand = 0; hand < hands.length; hand++) {
      var index = hands[hand].indexOf(selectedFinger)
      if (index < 0) continue
      var row = Math.max(0, Math.min(hands.length - 1, hand + dy))
      selectedFinger = hands[row][Math.max(0, Math.min(hands[row].length - 1, index + dx))]
      return
    }
  }

  function moveReader(direction) {
    for (var i = 0; i < readers.length; i++) {
      if (readers[i].reader !== selectedReader) continue
      selectedReader = readers[(i + direction + readers.length) % readers.length].reader
      return
    }
  }

  function refresh() {
    if (!statusProc.running) statusProc.running = true
  }

  function applyStatus(content) {
    var data = null
    try { data = JSON.parse(String(content || "")) } catch (e) { return }
    if (!data || !Array.isArray(data.readers)) return
    readers = data.readers.filter(function(d) {
      return d.reader === "chipsailing" || d.reader === "synaptics"
    })
    preferredReader = data.preferred || ""
    statusReady = true
    if (!selectedDevice()) {
      selectedReader = readers.length ? (preferredReader || readers[0].reader) : ""
    }
    if (!selectedFinger) selectedFinger = suggestedFinger()
  }

  function open() { root.controller.show(); root.refresh() }
  function close() { root.controller.hide() }
  function toggle() { if (root.opened) root.close(); else root.open() }

  function runAction(kind) {
    if (!root.bar || !root.selectedDevice() || !root.selectedFinger) return
    // Enroll needs a free finger; every other action needs an enrolled one.
    if ((kind === "enroll") === root.fingerEnrolled) return
    root.close()
    var command = root.action + " " + kind + " --reader " + root.selectedReader
      + " --finger " + root.selectedFinger
    root.bar.run('omarchy-launch-floating-terminal-with-presentation "' + command + '"')
  }

  Process {
    id: statusProc
    command: [root.action, "status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyStatus(text)
    }
  }

  Timer {
    interval: 15000
    repeat: true
    running: true
    onTriggered: root.refresh()
  }

  Component.onCompleted: refresh()

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: ""
    labelVisible: false
    hasVisualContent: true
    fixedWidth: Style.bar.iconSlot
    fixedHeight: button.vertical ? Style.bar.iconSlot : -1
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.RightButton) root.refresh()
      else root.toggle()
    }

    Text {
      anchors.centerIn: parent
      text: ""
      color: root.statusReady && root.totalPrints() ? root.foreground : root.urgent
      font.family: root.fontFamily
      font.pixelSize: Style.bar.iconFont
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(360))
    contentHeight: panel.fittedContentHeight(column.implicitHeight, Style.space(620))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onActivateRequested: root.refresh()
      onMoveRequested: function(dx, dy) { root.moveFinger(dx, dy) }
      onTabRequested: function(direction) { root.moveReader(direction) }
      onDeleteRequested: root.runAction("delete")
      onTextKey: function(t) {
        if (t === "r" || t === "R") root.refresh()
        if (t === "v" || t === "V") root.runAction("verify")
        if (t === "e" || t === "E") root.runAction("enroll")
        if (t === "i" || t === "I") root.runAction("improve")
      }

      Column {
        id: column
        width: parent.width
        spacing: Style.space(8)

        Text {
          text: "Fingerprint Readers"
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.title
          font.bold: true
        }
        Text {
          width: parent.width
          text: !root.statusReady ? "Waiting for fprintd…"
            : root.readers.length === 0 ? "No reader connected"
            : root.preferredReader ? "Authentication: " + root.readerLabel(root.preferredReader)
            : "Enroll a fingerprint to authenticate"
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        PanelSectionHeader {
          width: parent.width
          text: "READERS"
          foreground: root.foreground
          fontFamily: root.fontFamily
        }

        Repeater {
          model: root.readers
          ReaderRow {
            width: column.width
            device: modelData
          }
        }

        PanelSectionHeader {
          width: parent.width
          text: "FINGER · " + root.readerLabel(root.selectedReader)
          foreground: root.foreground
          fontFamily: root.fontFamily
        }

        Repeater {
          model: root.hands
          Column {
            id: handColumn
            required property var modelData
            required property int index
            width: column.width
            spacing: Style.space(4)
            Text {
              textFormat: Text.PlainText
              text: handColumn.index === 0 ? "Left hand" : "Right hand"
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }
            Row {
              width: parent.width
              spacing: Style.space(4)
              Repeater {
                model: handColumn.modelData
                FingerChip {
                  required property string modelData
                  width: (handColumn.width - Style.space(4) * 4) / 5
                  finger: modelData
                }
              }
            }
          }
        }

        Row {
          width: parent.width
          spacing: Style.space(6)
          ActionTile {
            width: (parent.width - parent.spacing * 3) / 4
            label: "Enroll"
            hint: "E"
            enabled: !!root.selectedDevice() && !root.fingerEnrolled
            onClicked: root.runAction("enroll")
          }
          ActionTile {
            width: (parent.width - parent.spacing * 3) / 4
            label: "Verify"
            hint: "V"
            enabled: !!root.selectedDevice() && root.fingerEnrolled
            onClicked: root.runAction("verify")
          }
          ActionTile {
            width: (parent.width - parent.spacing * 3) / 4
            label: "Improve"
            hint: "I"
            enabled: !!root.selectedDevice() && root.fingerEnrolled
            onClicked: root.runAction("improve")
          }
          ActionTile {
            width: (parent.width - parent.spacing * 3) / 4
            label: "Delete"
            hint: "X"
            enabled: !!root.selectedDevice() && root.fingerEnrolled
            onClicked: root.runAction("delete")
          }
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: "Improve deletes the finger, enrolls it again covering more of its surface, then tests it."
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        Text {
          width: parent.width
          text: "When the dongle is connected, PAM uses the reader with the most enrolled fingerprints. "
            + "To prefer the dongle, enroll 2 fingerprints on it and 1 on the internal reader. Without the dongle, the internal reader is used."
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }
      }
    }
  }

  component ReaderRow: Rectangle {
    id: row
    property var device: ({})
    height: details.implicitHeight + Style.space(16)
    radius: Style.cornerRadius
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b,
                   root.selectedReader === device.reader ? 0.13 : 0.05)
    border.width: 1
    border.color: root.selectedReader === device.reader ? root.foreground : root.dim

    Column {
      id: details
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Style.space(10)
      anchors.rightMargin: Style.space(10)
      spacing: Style.space(3)
      Text {
        text: root.readerLabel(row.device.reader) + " · " + row.device.count + " fingerprint(s)"
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: true
      }
      Text {
        width: parent.width
        text: row.device.fingers && row.device.fingers.length
          ? row.device.fingers.join(", ") : "No fingerprints enrolled"
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }
    }
    MouseArea {
      anchors.fill: parent
      onClicked: root.selectedReader = row.device.reader
    }
  }

  component FingerChip: Rectangle {
    id: chip
    property string finger: ""
    readonly property bool enrolled: root.isEnrolled(finger)
    readonly property bool current: root.selectedFinger === finger
    height: Style.space(30)
    radius: Style.cornerRadius
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, enrolled ? 0.18 : 0.03)
    border.width: current ? 2 : 1
    border.color: current ? root.foreground : root.dim

    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: (chip.enrolled ? "✓ " : "") + root.fingerLabel(chip.finger)
      color: chip.enrolled || chip.current ? root.foreground : root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: chip.enrolled
    }
    MouseArea {
      anchors.fill: parent
      onClicked: root.selectedFinger = chip.finger
    }
  }

  component ActionTile: Rectangle {
    id: tile
    property string label: ""
    property string hint: ""
    signal clicked()
    height: Style.space(42)
    radius: Style.cornerRadius
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.07)
    border.width: 1
    border.color: root.dim
    opacity: enabled ? 1 : 0.45

    Column {
      anchors.centerIn: parent
      spacing: Style.space(2)
      Text {
        text: tile.label
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: true
      }
      Text {
        text: tile.hint
        color: root.dim
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
      }
    }
    MouseArea {
      anchors.fill: parent
      enabled: tile.enabled
      onClicked: tile.clicked()
    }
  }
}
