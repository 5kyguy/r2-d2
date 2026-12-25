import QtQuick
import Quickshell.Io
import qs.Ui

BarWidget {
  id: root
  moduleName: "r2-d2.temperature"

  property string label: "--°C"
  property int degrees: -1
  readonly property bool barShown: !root.bar || root.bar.barHidden !== true
  property string sensorPath: ""
  property bool scanning: false
  property int hwmonIndex: 0
  property int labelIndex: 1
  property int zoneIndex: 0
  property string hwmonName: ""
  property string scanPhase: ""
  property string pendingLabel: ""
  property string pollPhase: ""
  property int lastTctlMilli: -1
  property int scanBackoffMs: 5000
  property int packageMilli: -1
  property int tdieMilli: -1
  property int tctlMilli: -1
  property int apuEdgeMilli: -1
  property bool gpuHasJunction: false
  property int gpuEdgeMilli: -1
  property int bestZoneMilli: -1
  property string packagePath: ""
  property string tdiePath: ""
  property string tctlPath: ""
  property string apuEdgePath: ""
  property string gpuEdgePath: ""
  property string bestZonePath: ""
  readonly property bool tctlFallbackReady: root.packagePath === "" && root.tdiePath === ""
      && root.tctlPath !== "" && root.apuEdgePath !== ""
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.label
    tooltipText: "Temperature"
    accessibleName: root.degrees < 0 ? "Temperature unavailable" : "Temperature " + root.degrees + "°C"
    horizontalMargin: 6
    onPressed: function() {
      if (root.bar) root.bar.run("r2-d2-launch-tui btop")
    }
  }

  function applyTemp(raw) {
    var milli = parseInt(String(raw || "").trim(), 10)
    if (!isFinite(milli)) return
    root.degrees = Math.trunc(milli / 1000)
    root.label = root.degrees + "°C"
  }

  function readProbe() {
    return String(scanFile.text() || "").trim()
  }

  function scheduleScanRetry() {
    if (!root.barShown) return
    retryTimer.interval = root.scanBackoffMs
    retryTimer.restart()
    root.scanBackoffMs = Math.min(root.scanBackoffMs * 2, 30000)
  }

  function startScan() {
    if (!root.barShown || root.scanning) return
    retryTimer.stop()
    root.scanning = true
    root.pollPhase = ""
    root.hwmonIndex = 0
    root.labelIndex = 1
    root.zoneIndex = 0
    root.hwmonName = ""
    root.pendingLabel = ""
    root.packageMilli = -1
    root.tdieMilli = -1
    root.tctlMilli = -1
    root.apuEdgeMilli = -1
    root.gpuHasJunction = false
    root.gpuEdgeMilli = -1
    root.bestZoneMilli = -1
    root.packagePath = ""
    root.tdiePath = ""
    root.tctlPath = ""
    root.apuEdgePath = ""
    root.gpuEdgePath = ""
    root.bestZonePath = ""
    root.scanPhase = "hwmon-name"
    root.probePath("/sys/class/hwmon/hwmon0/name")
  }

  function probePath(path) {
    if (scanFile.path !== path) scanFile.path = path
    scanFile.reload()
  }

  function rememberApuEdge() {
    if (root.hwmonName === "amdgpu" && root.gpuEdgeMilli >= 0 && !root.gpuHasJunction) {
      root.apuEdgeMilli = root.gpuEdgeMilli
      root.apuEdgePath = root.gpuEdgePath
    }
  }

  function nextHwmon() {
    root.rememberApuEdge()
    root.hwmonIndex += 1
    root.labelIndex = 1
    root.hwmonName = ""
    root.gpuHasJunction = false
    root.gpuEdgeMilli = -1
    root.gpuEdgePath = ""
    if (root.hwmonIndex >= 32) {
      root.finishHwmon()
      return
    }
    root.scanPhase = "hwmon-name"
    root.probePath("/sys/class/hwmon/hwmon" + root.hwmonIndex + "/name")
  }

  function scanLabels() {
    if (root.labelIndex > 16) {
      root.nextHwmon()
      return
    }
    root.scanPhase = "hwmon-label"
    root.probePath("/sys/class/hwmon/hwmon" + root.hwmonIndex + "/temp" + root.labelIndex + "_label")
  }

  function chooseSensor(path) {
    root.sensorPath = path
    root.scanning = false
    root.scanBackoffMs = 5000
    retryTimer.stop()
  }

  function finishHwmon() {
    var path = ""
    if (root.packagePath !== "") path = root.packagePath
    else if (root.tdiePath !== "") path = root.tdiePath
    else if (root.tctlPath !== "") path = root.tctlPath
    // Frozen Tctl is re-checked on every poll; keep both paths when present.
    if (root.tctlFallbackReady && root.tctlMilli === 100000
        && root.apuEdgeMilli >= 0 && root.apuEdgeMilli + 15000 < root.tctlMilli)
      path = root.apuEdgePath
    if (path !== "") {
      root.chooseSensor(path)
      return
    }
    root.scanPhase = "zone"
    root.zoneIndex = 0
    root.probePath("/sys/class/thermal/thermal_zone0/temp")
  }

  function nextZone() {
    root.zoneIndex += 1
    if (root.zoneIndex >= 32) {
      root.finishScan()
      return
    }
    root.scanPhase = "zone"
    root.probePath("/sys/class/thermal/thermal_zone" + root.zoneIndex + "/temp")
  }

  function finishScan() {
    root.scanning = false
    if (root.bestZonePath !== "") {
      root.chooseSensor(root.bestZonePath)
    } else {
      root.sensorPath = ""
      root.degrees = -1
      root.label = "--°C"
      root.scheduleScanRetry()
    }
  }

  function readTempPath(path) {
    if (tempFile.path !== path) tempFile.path = path
    tempFile.reload()
  }

  function pollTemp() {
    if (!root.barShown) return
    if (root.tctlFallbackReady) {
      root.pollPhase = "tctl"
      root.readTempPath(root.tctlPath)
      return
    }
    if (root.sensorPath === "") return
    root.pollPhase = ""
    root.readTempPath(root.sensorPath)
  }

  function applyPoll(raw) {
    if (!root.barShown) return
    var milli = parseInt(String(raw || "").trim(), 10)
    if (root.pollPhase === "tctl") {
      root.lastTctlMilli = isFinite(milli) ? milli : -1
      if (root.lastTctlMilli === 100000) {
        root.pollPhase = "edge"
        root.readTempPath(root.apuEdgePath)
        return
      }
      root.pollPhase = ""
      if (root.lastTctlMilli >= 0) root.applyTemp(String(root.lastTctlMilli))
      return
    }
    if (root.pollPhase === "edge") {
      root.pollPhase = ""
      if (isFinite(milli) && root.lastTctlMilli === 100000 && milli + 15000 < root.lastTctlMilli)
        root.applyTemp(String(milli))
      else if (root.lastTctlMilli >= 0)
        root.applyTemp(String(root.lastTctlMilli))
      return
    }
    root.applyTemp(raw)
  }

  function onScanLoaded() {
    if (!root.scanning || !root.barShown) return
    if (root.scanPhase === "hwmon-name") {
      root.hwmonName = root.readProbe()
      if (root.hwmonName === "coretemp" || root.hwmonName === "k10temp" || root.hwmonName === "amdgpu") {
        root.labelIndex = 1
        root.gpuHasJunction = false
        root.gpuEdgeMilli = -1
        root.gpuEdgePath = ""
        root.scanLabels()
      } else {
        root.nextHwmon()
      }
      return
    }
    if (root.scanPhase === "hwmon-label") {
      root.pendingLabel = root.readProbe()
      root.scanPhase = "hwmon-input"
      root.probePath("/sys/class/hwmon/hwmon" + root.hwmonIndex + "/temp" + root.labelIndex + "_input")
      return
    }
    if (root.scanPhase === "hwmon-input") {
      var label = root.pendingLabel
      var milli = parseInt(root.readProbe(), 10)
      if (isFinite(milli)) {
        var inputPath = "/sys/class/hwmon/hwmon" + root.hwmonIndex + "/temp" + root.labelIndex + "_input"
        if (root.hwmonName === "coretemp" && label.indexOf("Package") === 0) {
          root.packageMilli = milli
          root.packagePath = inputPath
        } else if (root.hwmonName === "k10temp") {
          if (label === "Tdie") {
            root.tdieMilli = milli
            root.tdiePath = inputPath
          } else if (label === "Tctl") {
            root.tctlMilli = milli
            root.tctlPath = inputPath
          }
        } else if (root.hwmonName === "amdgpu") {
          if (label === "edge") {
            root.gpuEdgeMilli = milli
            root.gpuEdgePath = inputPath
          } else if (label === "junction") {
            root.gpuHasJunction = true
          }
        }
      }
      root.labelIndex += 1
      root.scanLabels()
      return
    }
    if (root.scanPhase === "zone") {
      var zoneMilli = parseInt(root.readProbe(), 10)
      if (isFinite(zoneMilli) && zoneMilli > 1000 && zoneMilli < 150000 && zoneMilli !== 100000) {
        if (root.bestZoneMilli < 0 || zoneMilli > root.bestZoneMilli) {
          root.bestZoneMilli = zoneMilli
          root.bestZonePath = "/sys/class/thermal/thermal_zone" + root.zoneIndex + "/temp"
        }
      }
      root.nextZone()
    }
  }

  function onScanFailed() {
    if (!root.scanning || !root.barShown) return
    if (root.scanPhase === "hwmon-name") {
      root.nextHwmon()
      return
    }
    if (root.scanPhase === "hwmon-label" || root.scanPhase === "hwmon-input") {
      root.labelIndex += 1
      root.scanLabels()
      return
    }
    if (root.scanPhase === "zone") root.nextZone()
  }

  FileView {
    id: scanFile
    preload: true
    printErrors: false
    onLoaded: Qt.callLater(root.onScanLoaded)
    onLoadFailed: Qt.callLater(root.onScanFailed)
  }

  FileView {
    id: tempFile
    preload: true
    printErrors: false
    onLoaded: root.applyPoll(text())
    onLoadFailed: {
      if (!root.barShown) return
      root.sensorPath = ""
      root.pollPhase = ""
      root.scheduleScanRetry()
    }
  }

  Timer {
    id: pollTimer
    interval: 5000
    running: root.barShown && root.sensorPath !== "" && !root.scanning
    repeat: true
    triggeredOnStart: true
    onTriggered: root.pollTemp()
  }

  Timer {
    id: retryTimer
    interval: 5000
    repeat: false
    onTriggered: if (root.barShown && root.sensorPath === "") root.startScan()
  }

  onBarShownChanged: {
    if (!root.barShown) {
      root.scanning = false
      root.pollPhase = ""
      retryTimer.stop()
    } else if (root.sensorPath === "") {
      root.startScan()
    }
  }

  Component.onCompleted: if (root.barShown) root.startScan()
}
