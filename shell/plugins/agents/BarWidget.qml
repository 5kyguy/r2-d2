import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// The agents bar widget: the robot glyph, urgent when any subscription's
// limits are nearly spent, opening the usage panel. Left click toggles the
// panel; right click forces a refresh. Ported from omarchy's agents panel.
BarWidget {
  id: root
  moduleName: "r2-d2.agents"

  // The record-watching service. Everything the panel shows flows from here;
  // the refresh timer inside it keeps the records current while the glyph
  // sits in the bar.
  Main {
    id: service
    settings: root.settings
  }

  // A subscription is nearly spent when any limit window is at 80% or a
  // prepaid balance is out of credit. "Waiting for auth" and its kin are
  // trouble, not urgency: they show in the panel, not in the bar.
  readonly property bool anyUrgent: {
    var list = service.signedInProviders
    for (var i = 0; i < list.length; i++) {
      var p = list[i]
      if (!p) continue
      if (p.usageStatusText === "Out of credits") return true
      var limits = p.limits || []
      for (var j = 0; j < limits.length; j++) {
        var percent = Number(limits[j] && limits[j].percent)
        if (isFinite(percent) && percent >= 0.8) return true
      }
    }
    return false
  }

  // The glyph stays out of the bar until there is something to show, rather
  // than sitting there dimmed.
  readonly property bool hasContent: service.providers.length > 0

  // The glyph fills more slot than it paints a mark for, at both
  // orientations: horizontally it is a text label in a padded slot, so the
  // dot takes the label width; vertically it is one icon-sized line.
  readonly property real openPanelIndicatorWidth: button.labelWidth
  readonly property real openPanelIndicatorHeight: Math.max(Style.space(10), Math.round(Style.bar.iconSlot * 0.55))

  // ---- Popup host. Shape contract for shell.summon/hide/toggle: the
  //      panel's own open/close/toggle, forwarded to the loaded content.
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false

  function open() {
    if (panelLoader.item && typeof panelLoader.item.open === "function") panelLoader.item.open()
  }

  function close() {
    if (panelLoader.item && typeof panelLoader.item.close === "function") panelLoader.item.close()
  }

  function togglePanel() {
    if (panelLoader.item && typeof panelLoader.item.toggle === "function") panelLoader.item.toggle()
  }

  function refreshNow() { service.refresh() }

  // Forwarded so this widget can stand in for the panel as the bar's popout
  // identity: Bar.requestPopout prefers closeForPopoutSwitch over close, and
  // the panel tells the bar when it is closing for one.
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false
  function closeForPopoutSwitch() {
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
  }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("service" in target) target.service = service
    if ("anchorItem" in target) target.anchorItem = button
    if ("hostWidget" in target) target.hostWidget = root
  }

  onBarChanged: injectPanel()

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  IpcHandler {
    target: "r2-d2.agents"

    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.togglePanel() }
    function refresh(): void { root.broadcast("refreshNow") }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.vertical ? "" : "󰚩"
    labelVisible: !root.vertical
    hasVisualContent: root.hasContent
    fixedHeight: root.vertical ? Style.bar.iconSlot : -1
    keepSpace: false
    active: root.anyUrgent
    tooltipText: root.tooltipSummary
    horizontalMargin: 8.5
    onPressed: function(b) {
      if (b === Qt.RightButton) root.refreshNow()
      else root.togglePanel()
    }

    // The glyph is centered by the button's own label machinery on
    // horizontal bars; a vertical bar draws it through the same OpticalGlyph
    // path the clock uses.
    OpticalGlyph {
      visible: root.vertical && root.hasContent
      anchors.centerIn: parent
      width: button.width
      height: Style.bar.iconSlot
      text: "󰚩"
      fontFamily: button.fontFamily
      fontSize: button.fontSize
      color: root.anyUrgent ? button.activeColor : button.foreground
    }
  }

  // What the glyph says on hover: each subscription's fullest meter.
  readonly property string tooltipSummary: {
    var list = service.signedInProviders
    var parts = []
    for (var i = 0; i < list.length && parts.length < 4; i++) {
      var p = list[i]
      if (!p) continue
      var limits = p.limits || []
      var best = -1
      for (var j = 0; j < limits.length; j++) {
        var percent = Number(limits[j] && limits[j].percent)
        if (isFinite(percent) && percent > best) best = percent
      }
      if (best >= 0) parts.push(p.providerName + " " + Math.round(best * 100) + "%")
    }
    if (parts.length === 0) return "AI agent usage"
    return "Agents  ·  " + parts.join("  ·  ")
  }
}
