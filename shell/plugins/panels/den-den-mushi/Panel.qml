import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "Model.js" as Model

// Den-den-mushi settings: the notification daemon's runtime settings as a
// bar-widget panel, in the shape of the network panel. The hero carries the
// do-not-disturb switch; the sections below carry the timeouts, history, and
// motion.
//
// State is read from `r2-d2-notification-settings get` and every change goes
// back through `set`/`reset`, then is re-read when the write exits. The rows
// therefore always show what the daemon is running, whoever moved it: this
// panel, a hand edit to settings.json, or another dashboard. Do not disturb
// rides the state file instead, so the bar icon follows it while closed.
Panel {
  id: root
  moduleName: "r2-d2.den-den-mushi"
  ipcTarget: "r2-d2.den-den-mushi"

  // The parsed report (Model.parseReport); null until the first read lands.
  property var report: null
  // True when the last read found no daemon on the bus.
  property bool unavailable: false
  // The field a write is in flight for. One write at a time, so two quick
  // clicks cannot interleave patches.
  property string pending: ""
  property bool dndBusy: false
  property bool dnd: false
  // A rejected write explains itself in the hero for a few seconds.
  property string notice: ""
  // Index into Model.ROWS; -1 is no cursor.
  property int cursorIndex: -1

  readonly property bool loaded: report !== null
  readonly property bool busy: pending !== "" || dndBusy
  readonly property bool cursorActive: cursorIndex >= 0
  readonly property bool marginPinned: Model.marginPinned(report)
  // What a newly pinned margin starts at: the gap it was following.
  readonly property int seedMargin: Style.gapsOut
  readonly property color fg: bar ? bar.foreground : Colors.foreground
  readonly property color dim: Qt.darker(fg, 1.4)
  readonly property string family: bar ? bar.fontFamily : Style.font.family

  readonly property string dndPath: {
    var state = Quickshell.env("XDG_STATE_HOME")
    if (!state) state = Quickshell.env("HOME") + "/.local/state"
    return state + "/den-den-mushi/dnd"
  }

  function fieldValue(key, fallback) {
    return Model.numberOr(report, key, fallback)
  }

  function fieldSource(key) {
    return Model.sourceOf(report, key)
  }

  function fieldBool(key) {
    return Model.boolOf(report, key)
  }

  function refresh() {
    if (!getProc.running) getProc.running = true
  }

  function applyReport(text) {
    var next = Model.parseReport(text)
    unavailable = next === null
    report = next
  }

  function write(kind, key, value) {
    if (busy || !loaded) return
    pending = key
    writeProc.command = kind === "set"
      ? ["r2-d2-notification-settings", "set", key, Model.setArg(key, value)]
      : ["r2-d2-notification-settings", "reset", key]
    writeProc.running = true
  }

  function setNumber(key, value) {
    write("set", key, Model.clamp(key, value))
  }

  function toggleBool(key) {
    write("set", key, !fieldBool(key))
  }

  function resetField(key) {
    write("reset", key)
  }

  // Pinning seeds the margin at the gap it was following; unpinning resets.
  function toggleMarginPin() {
    if (marginPinned) resetField("margin")
    else setNumber("margin", seedMargin)
  }

  function setDnd(on) {
    if (busy || !loaded) return
    dndBusy = true
    dndProc.command = ["r2-d2-notification-settings", "dnd", on ? "on" : "off"]
    dndProc.running = true
  }

  function applyDnd(raw) {
    var text = String(raw || "").trim().toLowerCase()
    dnd = text === "1" || text === "on" || text === "true"
  }

  // ---- keyboard cursor: one highlighted row, set by hover or by j/k ----

  function setCursor(row) {
    cursorIndex = Model.ROWS.indexOf(row)
  }

  function cursorOn(row) {
    return cursorIndex === Model.ROWS.indexOf(row)
  }

  function moveCursor(delta) {
    var count = Model.ROWS.length
    if (!cursorActive) cursorIndex = delta > 0 ? 0 : count - 1
    else cursorIndex = (cursorIndex + delta + count) % count
  }

  // h/l steps the number under the cursor, like a slider.
  function nudge(delta) {
    if (!cursorActive) return
    var key = Model.ROWS[cursorIndex]
    if (!Model.isField(key) || Model.isBool(key)) return
    // An unpinned margin follows the gaps; stepping it would pin it at a
    // surprise value, so the pin switch has to come first.
    if (key === "margin" && !marginPinned) return
    var spec = Model.FIELDS[key]
    setNumber(key, fieldValue(key, spec.from) + delta * spec.step)
  }

  // Enter flips whatever is under the cursor. Number rows take h/l instead:
  // typing into one needs the pointer, so Enter never pulls focus into a
  // text field where Esc would read as "close the panel".
  function activateCursor() {
    if (!cursorActive) return
    var key = Model.ROWS[cursorIndex]
    if (key === "dnd") setDnd(!dnd)
    else if (key === "margin") toggleMarginPin()
    else if (Model.isBool(key)) toggleBool(key)
  }

  function flash(message) {
    notice = message
    noticeTimer.restart()
  }

  onOpenedChanged: if (opened) {
    cursorIndex = -1
    refresh()
  }

  Process {
    id: getProc
    command: ["r2-d2-notification-settings", "get"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyReport(text)
    }
  }

  Process {
    id: writeProc
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (String(text || "") !== "") root.flash(String(text).trim())
    }
    onExited: function(exitCode) {
      root.pending = ""
      // Re-read on success and failure alike: a rejected patch puts the old
      // value back, and an accepted one is confirmed from the daemon rather
      // than assumed.
      root.refresh()
    }
  }

  Process {
    id: dndProc
    stdout: StdioCollector { waitForEnd: true }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (String(text || "") !== "") root.flash(String(text).trim())
    }
    onExited: function(exitCode) {
      root.dndBusy = false
      root.refresh()
    }
  }

  Timer {
    // The daemon emits SettingsChanged, but nothing here watches the bus; a
    // slow poll while open keeps the rows honest for changes made elsewhere,
    // the way the network panel re-reads its status.
    interval: 2000
    running: root.opened
    repeat: true
    onTriggered: if (!root.busy) root.refresh()
  }

  Timer {
    id: noticeTimer
    interval: 4000
    onTriggered: root.notice = ""
  }

  FileView {
    id: dndFile
    path: root.dndPath
    watchChanges: true
    printErrors: false
    onLoaded: root.applyDnd(text())
    onFileChanged: reload()
    onLoadFailed: root.dnd = false
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    accessibleName: "Notifications"
    tooltipText: "Notifications"
    // The button sizes this Item to the icon canvas; the plate runs 2px past
    // it on each side so the mark keeps the full canvas.
    iconComponent: Component {
      Item {
        PixelMark {
          anchors.centerIn: parent
          width: Style.bar.iconCanvas + 4
          height: width
        }
      }
    }
    onPressed: root.toggle()
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(380))
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onMoveRequested: function(dx, dy) {
        if (dy !== 0) root.moveCursor(dy)
        else if (dx !== 0) root.nudge(dx)
      }
      onActivateRequested: root.activateCursor()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
    }

    Column {
      id: column
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      spacing: Style.space(12)

      PanelHero {
        foreground: root.fg
        fontFamily: root.family
        title: "Notifications"
        meta: root.notice !== "" ? root.notice
          : root.unavailable ? "daemon not running"
          : Model.heroMeta(root.report, root.dnd)
        iconComponent: Component {
          PixelMark {
            width: Style.font.display
            height: width
          }
        }
        trailingControl: Component {
          ToggleSwitch {
            id: dndSwitch
            checked: root.dnd
            busy: root.dndBusy || !root.loaded
            hasCursor: root.cursorOn("dnd")
            foreground: root.fg
            onToggled: root.setDnd(!root.dnd)
            onHovered: function(on) { if (on) root.setCursor("dnd") }

            PanelToolTip {
              visible: dndSwitch.containsMouse
              text: root.dnd ? "Allow notifications" : "Silence notifications"
              fontFamily: root.family
            }
          }
        }
      }

      PanelSeparator {
        foreground: root.fg
      }

      Column {
        width: parent.width
        spacing: Style.space(6)

        PanelSectionHeader {
          text: "TIMEOUTS"
          foreground: root.fg
          fontFamily: root.family
        }

        NumberRow {
          key: "timeout_low_ms"
          label: "Low urgency"
        }

        NumberRow {
          key: "timeout_normal_ms"
          label: "Normal"
        }
      }

      PanelSeparator {
        foreground: root.fg
      }

      Column {
        width: parent.width
        spacing: Style.space(6)

        PanelSectionHeader {
          text: "HISTORY"
          foreground: root.fg
          fontFamily: root.family
        }

        NumberRow {
          key: "history_max"
          label: "Keep at most"
        }

        ToggleRow {
          key: "history_persist"
          label: "Keep history"
          description: "Saved across restarts"
          checked: root.fieldBool("history_persist")
          onClicked: root.toggleBool("history_persist")
        }
      }

      PanelSeparator {
        foreground: root.fg
      }

      Column {
        width: parent.width
        spacing: Style.space(6)

        PanelSectionHeader {
          text: "EFFECTS"
          foreground: root.fg
          fontFamily: root.family
        }

        ToggleRow {
          key: "motion"
          label: "Animations"
          description: "Slide and fade cards and the panel"
          checked: root.fieldBool("motion")
          onClicked: root.toggleBool("motion")
        }

        ToggleRow {
          key: "margin"
          label: "Pin screen margin"
          description: "A fixed inset from the screen edge instead of the gaps"
          checked: root.marginPinned
          onClicked: root.toggleMarginPin()
        }

        NumberRow {
          visible: root.marginPinned
          key: "margin"
          label: "Margin"
        }
      }
    }
  }

  // The pixel icon is near-black on transparency, so it sits on a faint white
  // plate to read on the dark bar. It dims while notifications are silenced.
  component PixelMark: Rectangle {
    radius: 3
    color: Qt.rgba(1, 1, 1, 0.72)
    opacity: root.dnd ? 0.4 : 1

    Image {
      anchors.centerIn: parent
      width: Style.bar.iconCanvas
      height: Style.bar.iconCanvas
      source: Qt.resolvedUrl("den-den-mushi.png")
      fillMode: Image.PreserveAspectFit
      smooth: false
      mipmap: false
    }
  }

  // A labeled number setting: name on the left, a reset when the field is
  // overridden, the spin box, and the unit.
  component NumberRow: RowLayout {
    id: numberRow
    required property string key
    required property string label

    readonly property var spec: Model.FIELDS[key]

    width: parent.width
    spacing: Style.space(8)
    enabled: root.loaded && root.pending === ""
    opacity: numberRow.enabled ? 1.0 : 0.45

    Text {
      textFormat: Text.PlainText
      text: numberRow.label
      color: root.fg
      font.family: root.family
      font.pixelSize: Style.font.subtitle
      font.bold: true
      elide: Text.ElideRight
      Layout.fillWidth: true
    }

    Button {
      visible: root.fieldSource(numberRow.key) === "override"
      text: "Reset"
      fontSize: Style.font.caption
      foreground: root.dim
      fontFamily: root.family
      horizontalPadding: Style.spacing.controlPaddingX
      verticalPadding: Style.spacing.controlPaddingY
      onClicked: root.resetField(numberRow.key)
      onHovered: function(on) { if (on) root.setCursor(numberRow.key) }
    }

    NumberField {
      id: numberField
      label: ""
      from: numberRow.spec.from
      to: numberRow.spec.to
      stepSize: numberRow.spec.step
      value: root.fieldValue(numberRow.key, numberRow.spec.from)
      foreground: root.fg
      accent: Colors.accent
      fontFamily: root.family
      fieldWidth: Style.spacing.numberFieldWidth
      displayOverride: root.loaded ? "" : "—"
      hasCursor: root.cursorOn(numberRow.key)
      onModified: function(value) { root.setNumber(numberRow.key, value) }
      onHovered: function(on) { if (on) root.setCursor(numberRow.key) }
    }

    Text {
      visible: numberRow.spec.unit !== "" && root.loaded
      textFormat: Text.PlainText
      text: numberRow.spec.unit
      color: root.dim
      font.family: root.family
      font.pixelSize: Style.font.bodySmall
      Layout.preferredWidth: Style.space(22)
    }

    // The spin box writes its own value on commit, which drops the binding
    // above. Hand it back whenever a read lands, so the box follows the
    // daemon again instead of freezing on what was typed.
    Connections {
      target: root
      function onReportChanged() {
        numberField.value = Qt.binding(function() {
          return root.fieldValue(numberRow.key, numberRow.spec.from)
        })
      }
    }
  }

  // A labeled switch row with a reset when the field is overridden. The
  // caller owns `checked` and flips it in response to `clicked()`.
  component ToggleRow: RowLayout {
    id: toggleRow
    property string key: ""
    property alias label: toggle.label
    property alias description: toggle.description
    property alias checked: toggle.checked
    signal clicked()

    width: parent.width
    spacing: Style.space(6)
    enabled: root.loaded && root.pending === ""
    opacity: toggleRow.enabled ? 1.0 : 0.45

    Toggle {
      id: toggle
      Layout.fillWidth: true
      hasCursor: root.cursorOn(toggleRow.key)
      foreground: root.fg
      accent: Colors.accent
      fontFamily: root.family
      onClicked: toggleRow.clicked()
      onHovered: function(on) { if (on) root.setCursor(toggleRow.key) }
    }

    Button {
      visible: root.fieldSource(toggleRow.key) === "override"
      text: "Reset"
      fontSize: Style.font.caption
      foreground: root.dim
      fontFamily: root.family
      horizontalPadding: Style.spacing.controlPaddingX
      verticalPadding: Style.spacing.controlPaddingY
      onClicked: root.resetField(toggleRow.key)
      onHovered: function(on) { if (on) root.setCursor(toggleRow.key) }
    }
  }
}
