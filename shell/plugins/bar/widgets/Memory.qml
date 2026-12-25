import QtQuick
import Quickshell.Io
import qs.Ui

BarWidget {
  id: root
  moduleName: "r2-d2.memory"

  property string label: "  --%"
  property int percent: -1
  readonly property bool barShown: !root.bar || root.bar.barHidden !== true
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.label
    tooltipText: "Memory"
    accessibleName: root.percent < 0 ? "Memory unavailable" : "Memory " + root.percent + "%"
    horizontalMargin: 6
    onPressed: function() {
      if (root.bar) root.bar.run("r2-d2-launch-tui btop")
    }
  }

  function applyMeminfo(raw) {
    var total = 0
    var available = 0
    var lines = String(raw || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i]
      if (line.indexOf("MemTotal:") === 0) total = parseInt(line.split(/\s+/)[1], 10) || 0
      else if (line.indexOf("MemAvailable:") === 0) available = parseInt(line.split(/\s+/)[1], 10) || 0
    }
    var pct = 0
    if (total > 0) pct = Math.trunc((total - available) * 100 / total)
    root.percent = pct
    root.label = "  " + pct + "%"
  }

  FileView {
    id: memFile
    path: "/proc/meminfo"
    preload: true
    printErrors: false
    onLoaded: root.applyMeminfo(text())
  }

  Timer {
    interval: 2000
    running: root.barShown
    repeat: true
    triggeredOnStart: true
    onTriggered: memFile.reload()
  }
}
