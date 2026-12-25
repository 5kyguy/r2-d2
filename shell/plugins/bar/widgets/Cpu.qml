import QtQuick
import Quickshell.Io
import qs.Ui

BarWidget {
  id: root
  moduleName: "r2-d2.cpu"

  property string label: "󰍛 --%"
  property int percent: -1
  readonly property bool barShown: !root.bar || root.bar.barHidden !== true
  property var prevCpu: null
  property bool sampling: false
  property bool awaitingStat: false
  property bool statInflight: false
  property bool resampleAfterInflight: false
  property int sampleGen: 0
  property int inflightGen: 0
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.label
    tooltipText: "CPU"
    accessibleName: root.percent < 0 ? "CPU unavailable" : "CPU " + root.percent + "%"
    horizontalMargin: 6
    onPressed: function() {
      if (root.bar) root.bar.run("r2-d2-launch-tui btop")
    }
  }

  // Sum user through steal only. guest and guest_nice are already inside user
  // and nice, matching the previous /proc/stat awk sampler.
  function parseCpu(raw) {
    var lines = String(raw || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var parts = lines[i].trim().split(/\s+/)
      if (parts[0] !== "cpu") continue
      var idle = parseInt(parts[4], 10) || 0
      var limit = Math.min(parts.length, 9)
      var total = 0
      for (var j = 1; j < limit; j++) total += parseInt(parts[j], 10) || 0
      return { idle: idle, total: total }
    }
    return null
  }

  function beginSample() {
    if (!root.barShown || root.sampling) return
    if (root.statInflight) {
      root.resampleAfterInflight = true
      return
    }
    root.sampleGen += 1
    root.inflightGen = root.sampleGen
    root.sampling = true
    root.prevCpu = null
    root.awaitingStat = true
    root.statInflight = true
    statFile.reload()
  }

  function finishInflight() {
    root.statInflight = false
    root.awaitingStat = false
    if (root.resampleAfterInflight && root.barShown) {
      root.resampleAfterInflight = false
      root.sampling = false
      root.beginSample()
      return true
    }
    root.resampleAfterInflight = false
    return false
  }

  function applyStat(raw) {
    var stale = root.inflightGen !== root.sampleGen
    if (root.finishInflight()) return
    if (stale || !root.sampling || !root.barShown) {
      root.sampling = false
      return
    }
    var sample = root.parseCpu(raw)
    if (!sample) {
      root.sampling = false
      return
    }
    if (root.prevCpu === null) {
      root.prevCpu = sample
      sampleGap.restart()
      return
    }
    var dt = sample.total - root.prevCpu.total
    if (dt <= 0) dt = 1
    var pct = Math.trunc((dt - (sample.idle - root.prevCpu.idle)) * 100 / dt)
    root.percent = pct
    root.label = "󰍛 " + pct + "%"
    root.sampling = false
    root.prevCpu = null
  }

  FileView {
    id: statFile
    path: "/proc/stat"
    preload: true
    printErrors: false
    onLoaded: root.applyStat(text())
    onLoadFailed: {
      if (root.finishInflight()) return
      root.sampling = false
    }
  }

  Timer {
    interval: 5000
    running: root.barShown
    repeat: true
    triggeredOnStart: true
    onTriggered: root.beginSample()
  }

  Timer {
    id: sampleGap
    interval: 200
    repeat: false
    onTriggered: {
      if (!root.barShown || !root.sampling) return
      if (root.statInflight) {
        root.resampleAfterInflight = true
        return
      }
      root.inflightGen = root.sampleGen
      root.awaitingStat = true
      root.statInflight = true
      statFile.reload()
    }
  }

  onBarShownChanged: {
    if (!root.barShown) {
      sampleGap.stop()
      root.sampleGen += 1
      root.sampling = false
      root.awaitingStat = false
      root.resampleAfterInflight = false
      root.prevCpu = null
    }
  }
}
