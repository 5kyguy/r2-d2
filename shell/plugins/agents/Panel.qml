import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui

// The agents usage popup: one line per AI subscription, with a meter per
// limit window, the time until it resets, and the plan, beside what the
// machine's own sessions add up to. Ported from omarchy's agents panel —
// the display vocabulary is the same (limits, balances, the fixed status
// texts), the chrome is r2-d2's.
//
// BarWidget.qml owns the bar glyph and hands this panel the button to
// anchor against and the Main.qml service that watches the records.
Panel {
  id: root
  moduleName: "r2-d2.agents"
  ipcTarget: "r2-d2.agents"
  manageIpc: false

  property var anchorItem: null

  // The bar tracks the widget mounted in its slot — BarWidget.qml — not this
  // nested panel, so everything the bar identifies a panel by has to be that
  // widget: the popout coordinator and switchPanelFrom both compare against
  // `slot.activeItem`.
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root

  // The Main.qml instance BarWidget.qml owns, injected alongside the anchor.
  property var service: null
  readonly property var providers: service ? service.providers : []
  property bool showSignedOutAgents: false

  readonly property var panelProviders: {
    if (!service)
      return []
    if (showSignedOutAgents) return service.signedInProviders.concat(service.signedOutProviders)
    return service.signedInProviders
  }

  // The meters count down to real times, so the clock ticks while the panel
  // is open. Re-opening syncs it immediately.
  property real nowMs: Date.now()
  Timer {
    interval: 30000
    running: root.opened
    repeat: true
    onTriggered: root.nowMs = Date.now()
  }
  onOpenedChanged: {
    if (root.opened) {
      root.nowMs = Date.now()
      // Opening wants the numbers that go stale on the wire, not another
      // walk over every transcript on disk — the collectors reuse their
      // recent scans in this mode.
      if (root.service && typeof root.service.refreshLimits === "function") root.service.refreshLimits()
    }
  }

  function switchPanel(direction) {
    if (root.bar && typeof root.bar.switchPanelFrom === "function")
      return root.bar.switchPanelFrom(root.barIdentity, direction)
    return false
  }

  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color foreground: bar ? bar.barForeground : Colors.popups.text
  readonly property color dim: Colors.muted
  readonly property color urgent: Colors.urgent
  readonly property color accent: Colors.accent

  // ---------------------------------------------------------------- limits
  //
  // Both providers report the same shapes: a short rolling session window
  // and a long weekly one. Everything below normalizes them into one record
  // so the meters speak a single language. Ported from upstream.

  // Claude spells its windows out ("Session (5-hour)"), Codex abbreviates
  // them ("5h window", "30m window"). Both have to land on the same record.
  function windowIsLong(text) {
    return text.indexOf("week") >= 0 || text.indexOf("7-day") >= 0 || text.indexOf("seven") >= 0
      || text.indexOf("month") >= 0 || text.indexOf("30-day") >= 0
  }

  function windowSpanMs(label) {
    var text = String(label || "").toLowerCase()
    if (text.indexOf("month") >= 0 || text.indexOf("30-day") >= 0) return 30 * 24 * 3600 * 1000
    if (windowIsLong(text)) return 7 * 24 * 3600 * 1000
    var hours = text.match(/(\d+)\s*-?\s*h(?:our)?\b/)
    if (hours) return Number(hours[1]) * 3600 * 1000
    var minutes = text.match(/(\d+)\s*-?\s*m(?:in(?:ute)?s?)?\b/)
    if (minutes) return Number(minutes[1]) * 60 * 1000
    return 0
  }

  function windowTitle(label) {
    var text = String(label || "").toLowerCase()
    if (text.indexOf("month") >= 0) return "Monthly"
    if (windowIsLong(text)) return "Weekly"
    if (text.indexOf("session") >= 0 || windowSpanMs(label) > 0) return "Session"
    var plain = String(label || "").replace(/\s*\(.*\)\s*/, "").trim()
    return plain === "" ? "Limit" : plain
  }

  // A collector that already knows which window a limit belongs to says so,
  // and that beats reading it back out of the label: a model-scoped limit is
  // titled after its model, and a name like "Opus 5 (1M context)" would parse
  // as a one-minute window.
  function limitWindow(label, percent, resetAt, title) {
    var reset = new Date(String(resetAt || "")).getTime()
    var expired = isFinite(reset) && reset <= root.nowMs
    return {
      title: String(title || "") !== "" ? String(title) : windowTitle(label),
      percent: expired ? 0 : Number(percent),
      resetAt: expired ? "" : String(resetAt || "")
    }
  }

  function limitWindows(p) {
    if (!p) return []
    var out = []
    var list = p.limits || []
    for (var i = 0; i < list.length; i++) {
      var entry = list[i] || {}
      var percent = Number(entry.percent)
      if (percent >= 0) out.push(limitWindow(entry.label, percent, entry.resetsAt, entry.title))
    }
    return out
  }

  // A model-scoped window ("Fable Weekly") is its own allowance, but it runs
  // on the same clock as the window it's named for, so it's shown as a tick
  // on that row's meter, named in the row's tooltip. One with nothing to
  // attach to still gets its own row.
  function scopedPart(title) {
    var match = String(title || "").match(/^(.+) (Session|Weekly|Monthly)$/)
    return match ? { model: match[1], window: match[2] } : null
  }

  function displayWindows(p) {
    var windows = limitWindows(p)
    var out = []
    var byTitle = {}
    for (var i = 0; i < windows.length; i++) {
      if (scopedPart(windows[i].title)) continue
      windows[i].scoped = []
      out.push(windows[i])
      byTitle[windows[i].title] = windows[i]
    }
    for (var j = 0; j < windows.length; j++) {
      var part = scopedPart(windows[j].title)
      if (!part) continue
      var base = byTitle[part.window]
      if (base) {
        base.scoped.push({ title: part.model, percent: windows[j].percent, resetAt: windows[j].resetAt })
      } else {
        windows[j].scoped = []
        out.push(windows[j])
      }
    }
    return out
  }

  function resetMsFor(w) {
    if (!w || w.resetAt === "") return -1
    var ms = new Date(w.resetAt).getTime()
    return isFinite(ms) ? ms - root.nowMs : -1
  }

  function formatDuration(ms) {
    if (!(ms > 0)) return "now"
    var minutes = Math.floor(ms / 60000)
    var hours = Math.floor(minutes / 60)
    var days = Math.floor(hours / 24)
    if (days > 0) return days + "d " + (hours % 24) + "h"
    if (hours > 0) return hours + "h " + (minutes % 60) + "m"
    return Math.max(1, minutes) + "m"
  }

  function clamp01(v) {
    var n = Number(v)
    if (!isFinite(n)) return 0
    return Math.min(1, Math.max(0, n))
  }

  function percentText(percent) {
    return Math.round(clamp01(percent) * 100) + "%"
  }

  function formatTokenCount(n) {
    var v = Number(n || 0)
    if (v >= 1e9) return (Math.round(v / 1e8) / 10) + "B"
    if (v >= 1e6) return (Math.round(v / 1e5) / 10) + "M"
    if (v >= 1e3) return (Math.round(v / 100) / 10) + "K"
    return String(Math.round(v))
  }

  function formatMoney(value, currency) {
    var code = String(currency || "USD")
    var amount = Number(value || 0)
    var text = Math.abs(amount) >= 100 ? String(Math.round(amount)) : amount.toFixed(2)
    return code === "USD" ? "$" + text : text + " " + code
  }

  function ageText(ms) {
    if (!(ms > 0)) return ""
    var age = root.nowMs - ms
    if (!(age > 0)) return "just now"
    return formatDuration(age) + " ago"
  }

  function balanceText(b) {
    if (!b) return ""
    var text = formatMoney(b.remaining, b.currency)
    return b.estimated ? text + " (est.)" : text
  }

  // What a provider's own sessions add up to, as one quiet line.
  function statsText(p) {
    var parts = []
    if (Number(p.todayTotalTokens) > 0) parts.push("Today " + formatTokenCount(p.todayTotalTokens))
    var week = 0
    var days = p.recentDays || []
    for (var i = 0; i < days.length; i++) week += Number(days[i] && days[i].messageCount) || 0
    if (week > 0) parts.push("7d " + formatTokenCount(week))
    if (p.hasPromptStats !== false && Number(p.totalPrompts) > 0)
      parts.push(formatTokenCount(p.totalPrompts) + " prompts")
    return parts.join("  ·  ")
  }

  function rowTooltip(w, p) {
    var lines = []
    var resetMs = resetMsFor(w)
    var head = w.title + " · " + percentText(w.percent) + " used"
    if (resetMs > 0) head += " · resets in " + formatDuration(resetMs)
    lines.push(head)
    if (p && p.limitsStale === true) lines.push("Last measured " + ageText(p.limitsFetchedAt))
    var scoped = w.scoped || []
    for (var i = 0; i < scoped.length; i++)
      lines.push(scoped[i].title + " allowance: " + percentText(scoped[i].percent))
    return lines.join("\n")
  }

  // The agents' marks are drawn for dark surfaces; the -light twins are dark
  // variants for light surfaces, and claude's mark works on both.
  function surfaceIsLight() {
    var c = Colors.popups.background
    return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b > 0.55
  }

  function markSource(id) {
    var twins = { codex: true, cursor: true, grok: true, opencode: true, zai: true }
    var suffix = surfaceIsLight() && twins[id] ? "-light" : ""
    return Qt.resolvedUrl("assets/" + id + suffix + ".svg")
  }

  // A meter that fills with what has been spent. A tick on the track is a
  // model-scoped allowance running on the same clock.
  component Meter: Item {
    id: meter
    property real value: -1
    property bool alarming: false
    property var markers: []
    implicitHeight: Style.space(9)
    readonly property real fraction: root.clamp01(value)
    readonly property real trackHeight: Style.space(3)

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width
      height: meter.trackHeight
      radius: height / 2
      color: Style.selectedFillFor(Colors.foreground, Colors.accent, Colors.urgent)
    }

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: Math.round(parent.width * meter.fraction)
      height: meter.trackHeight
      radius: height / 2
      color: meter.alarming ? root.urgent : root.accent
      visible: meter.value >= 0 && meter.fraction > 0
    }

    Repeater {
      model: meter.markers

      delegate: Rectangle {
        required property var modelData
        anchors.verticalCenter: parent.verticalCenter
        x: Math.round(meter.width * root.clamp01(modelData.percent) - width / 2)
        width: Math.max(2, Style.space(1.5))
        height: parent.height
        radius: width / 2
        color: root.foreground
        visible: root.clamp01(modelData.percent) > 0
      }
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(340))
    contentHeight: panel.fittedContentHeight(listColumn.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent

      onMoveRequested: function(dx, dy) {
        var step = Style.space(72)
        if (dy !== 0) {
          var target = listScroll.contentY + dy * step
          listScroll.contentY = Math.max(0, Math.min(
            Math.max(0, listScroll.contentHeight - listScroll.height), target))
        }
        if (dx !== 0) root.switchPanel(dx > 0 ? 1 : -1)
      }
      onActivateRequested: if (root.service) root.service.refresh()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (t === "r" || t === "R") if (root.service) root.service.refresh()
        if (t === "s" || t === "S") root.showSignedOutAgents = !root.showSignedOutAgents
      }

      Flickable {
        id: listScroll
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        contentWidth: width
        contentHeight: listColumn.implicitHeight

        Column {
          id: listColumn
          width: listScroll.width
          spacing: Style.space(14)

          // ---- Header: title, data age, force refresh.
          RowLayout {
            width: parent.width
            spacing: Style.space(8)

            Text {
              text: "AGENTS"
              color: root.accent
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              font.weight: Font.ExtraBold
              font.letterSpacing: 1.4
              Layout.fillWidth: true
            }

            Text {
              text: root.service ? root.ageText(root.service.lastUpdateMs) : ""
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              visible: text !== ""
            }

            Text {
              id: refreshGlyph
              text: "↻"
              color: refreshHover.containsMouse ? root.accent : root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              MouseArea {
                id: refreshHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.service) root.service.refresh()
                PanelToolTip {
                  visible: refreshHover.containsMouse
                  text: "Force refresh"
                  fontFamily: root.fontFamily
                }
              }
            }
          }

          // ---- Empty state: no records have landed yet.
          Item {
            visible: root.panelProviders.length === 0
            width: parent.width
            height: Style.space(56)
            Text {
              anchors.centerIn: parent
              text: root.providers.length > 0 ? "No signed-in agents" : "No agent usage yet"
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }
          }

          // ---- One section per subscription.
          Repeater {
            model: root.panelProviders

            delegate: Column {
              id: section
              required property var modelData
              readonly property var p: modelData
              readonly property var windows: root.displayWindows(p)
              width: parent.width
              spacing: Style.space(5)

              // Name, plan, and any trouble. The status vocabulary is the
              // collectors' fixed English, shown verbatim in the urgent
              // color, so the same situation reads the same for every agent.
              RowLayout {
                width: parent.width
                spacing: Style.space(8)

                Item {
                  Layout.preferredWidth: Style.space(18)
                  Layout.preferredHeight: Style.space(18)
                  Image {
                    id: markImage
                    anchors.fill: parent
                    anchors.margins: Style.space(1)
                    source: root.markSource(section.p.providerId)
                    sourceSize: Qt.size(18, 18)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    visible: status !== Image.Error
                  }
                  Text {
                    anchors.centerIn: parent
                    text: "󰚩"
                    color: root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    visible: !markImage.visible
                  }
                }

                Text {
                  text: section.p.providerName
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.weight: Font.Bold
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                  Layout.maximumWidth: parent.width * 0.45
                }

                Text {
                  text: section.p.tierLabel
                  color: root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                  visible: section.p.tierLabel !== ""
                  Layout.maximumWidth: parent.width * 0.4
                }

                Item { Layout.fillWidth: true; Layout.preferredHeight: 1 }

                Text {
                  text: section.p.usageStatusText
                  color: root.urgent
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                  visible: section.p.usageStatusText !== ""
                  Layout.maximumWidth: parent.width * 0.55
                  horizontalAlignment: Text.AlignRight
                  PanelToolTip {
                    visible: statusHover.hovered && section.p.authHelpText !== ""
                    text: section.p.authHelpText
                    fontFamily: root.fontFamily
                  }
                  HoverHandler { id: statusHover }
                }
              }

              // What to do about the trouble, under the name.
              Text {
                width: parent.width
                text: section.p.authHelpText
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                wrapMode: Text.WordWrap
                visible: section.p.usageStatusText !== "" && section.p.authHelpText !== ""
              }

              // One row per limit window: title, meter, share spent, and
              // the time until it resets.
              Repeater {
                model: section.windows

                delegate: Item {
                  id: limitRow
                  required property var modelData
                  readonly property var w: modelData
                  width: parent.width
                  height: Math.max(limitTitle.implicitHeight, limitReset.implicitHeight)
                  HoverHandler { id: limitHover }

                  PanelToolTip {
                    visible: limitHover.hovered
                    text: root.rowTooltip(limitRow.w, section.p)
                    fontFamily: root.fontFamily
                  }

                  Text {
                    id: limitTitle
                    text: limitRow.w.title
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    elide: Text.ElideRight
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(parent.width * 0.34)
                  }

                  Meter {
                    anchors.left: limitTitle.right
                    anchors.leftMargin: Style.space(8)
                    anchors.right: limitShare.left
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    value: limitRow.w.percent
                    alarming: limitRow.w.percent >= 0.9
                    markers: limitRow.w.scoped || []
                  }

                  Text {
                    id: limitShare
                    text: root.percentText(limitRow.w.percent)
                    color: limitRow.w.percent >= 0.9 ? root.urgent : root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    anchors.right: limitReset.left
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                  }

                  Text {
                    id: limitReset
                    text: limitRow.w.resetAt === "" ? "" : root.formatDuration(root.resetMsFor(limitRow.w))
                    color: root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }
              }

              // A prepaid agent's credit ledger instead of limits.
              RowLayout {
                visible: !!section.p.balance
                width: parent.width
                spacing: Style.space(8)

                Text {
                  text: "Balance"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  Layout.preferredWidth: Math.round(parent.width * 0.34)
                  elide: Text.ElideRight
                }

                Meter {
                  Layout.fillWidth: true
                  value: section.p.balance && section.p.balance.funded > 0
                    ? section.p.balance.spent / section.p.balance.funded : -1
                  alarming: section.p.balance && section.p.balance.remaining <= 0
                }

                Text {
                  text: root.balanceText(section.p.balance)
                  color: section.p.balance && section.p.balance.remaining <= 0 ? root.urgent : root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                }
              }

              // What the machine's own sessions add up to.
              Text {
                width: parent.width
                text: root.statsText(section.p)
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                visible: text !== ""
              }
            }
          }

          Text {
            width: parent.width
            text: root.showSignedOutAgents ? "Hide signed-out" : (
              "Show signed-out (" + (service ? service.signedOutProviders.length : 0) + ")")
            color: signedOutToggle.containsMouse ? root.accent : root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            horizontalAlignment: Text.AlignHCenter
            visible: service && service.signedOutProviders.length > 0
            MouseArea {
              id: signedOutToggle
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.showSignedOutAgents = !root.showSignedOutAgents
            }
          }

          // ---- Footer: the hotkey, so it can be found again.
          Text {
            width: parent.width
            text: "SUPER + ALT + U"
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            horizontalAlignment: Text.AlignHCenter
            visible: root.panelProviders.length > 0
          }
        }
      }
    }
  }
}
