import QtQuick
import Quickshell
import Quickshell.Io

// The display side of agent usage, ported from omarchy's agents panel and
// cut down to what one machine needs: it discovers the records
// r2-d2-agent-usage-update writes to ~/.local/state/r2-d2/agents/usage/,
// watches them for changes, maps them to display lines, and runs the usage
// update on a timer. The cross-device sync, drag ordering, and account
// switching of the upstream panel are deliberately left out.
Item {
  id: root
  visible: false

  // The widget's inline shell.json entry, handed in by BarWidget.qml.
  property var settings: ({})

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string usageDir: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/r2-d2/agents/usage"

  // ------------------------------------------------------------- discovery

  property var agentIds: []
  property var agents: []
  property int dataRevision: 0

  Process {
    id: listProcess
    running: false
    command: ["find", root.usageDir, "-maxdepth", "1", "-name", "*.json", "-printf", "%f\n"]

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyAgentListing(text)
    }
  }

  function rescanAgents() {
    if (!listProcess.running) listProcess.running = true
  }

  function applyAgentListing(output) {
    var ids = []
    var lines = String(output || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var name = lines[i].trim()
      if (name.slice(-5) === ".json") ids.push(name.slice(0, -5))
    }
    ids.sort()
    // Same list, same objects: reassigning the model would tear down every
    // FileView just to build identical ones.
    if (JSON.stringify(ids) !== JSON.stringify(agentIds)) agentIds = ids
  }

  Instantiator {
    id: agentInstantiator
    model: root.agentIds

    delegate: Agent {
      required property var modelData
      agentId: modelData
      path: root.usageDir + "/" + modelData + ".json"
      onRecordChanged: root.recordsChanged()
    }

    onObjectAdded: (index, object) => root.rebuildAgents()
    onObjectRemoved: (index, object) => root.rebuildAgents()
  }

  // Each record's FileView follows its file on its own; this catches the ones
  // whose watch was lost when an update replaced the file underneath them.
  function reloadRecords() {
    for (var i = 0; i < agents.length; i++)
      if (agents[i]) agents[i].reload()
  }

  function rebuildAgents() {
    var result = []
    for (var i = 0; i < agentInstantiator.count; i++) {
      var agent = agentInstantiator.objectAt(i)
      if (agent) result.push(agent)
    }
    agents = result
    recordsChanged()
  }

  function recordsChanged() {
    dataRevision++
    scheduleLimitsRetry()
  }

  // A collector that could not reach its limits endpoint at all — typically
  // the seconds after login before the network is up — writes retryAdvised
  // into its record. Honor it with one sooner try instead of waiting out the
  // full refresh interval; a run that reaches the endpoint clears the flag.
  // Only the advising agents rerun, so an outage at one provider does not
  // put every other collector on a 30-second treadmill.
  property var retryAgentIds: []

  Timer {
    id: limitsRetry
    interval: 30000
    repeat: false
    onTriggered: root.runUpdate("limits", root.retryAgentIds)
  }

  function scheduleLimitsRetry() {
    var advising = []
    for (var i = 0; i < agents.length; i++) {
      var record = agents[i] ? agents[i].record : null
      if (record && record.retryAdvised === true && providerEnabled(String(record.id || "")))
        advising.push(String(record.id))
    }
    retryAgentIds = advising
    if (advising.length > 0) limitsRetry.restart()
    else limitsRetry.stop()
  }

  Component.onCompleted: rescanAgents()

  // -------------------------------------------------------------- refresh

  property int refreshIntervalSec: {
    var n = Number(setting("refreshIntervalSec", 900))
    return isFinite(n) && n >= 30 ? Math.round(n) : 900
  }
  property string pendingUpdateKind: ""

  Timer {
    interval: root.refreshIntervalSec * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.runUpdate("normal")
  }

  Process {
    id: updateProcess
    running: false
    onExited: root.finishUpdate()

    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (text.trim() !== "") console.warn("agents", text.trim())
    }
  }

  function finishUpdate() {
    rescanAgents()
    reloadRecords()
    // An update whose records only bumped updatedAt won't emit recordChanged;
    // still re-arm any advised limits retry once the reloaded files land.
    Qt.callLater(scheduleLimitsRetry)
    if (pendingUpdateKind !== "") {
      var kind = pendingUpdateKind
      pendingUpdateKind = ""
      runUpdate(kind)
    }
  }

  function updateCommand(kind, agentIds) {
    var command = ["r2-d2-agent-usage-update"]
    if (kind === "force") command.push("--force")
    if (kind === "limits") command.push("--limits-only")
    var providers = settings && settings.providers ? settings.providers : {}
    for (var id in providers) {
      if (providers[id] && providers[id].enabled === false) command.push("--except", id)
    }
    if (agentIds) {
      for (var i = 0; i < agentIds.length; i++) command.push(agentIds[i])
    }
    return command
  }

  function runUpdate(kind, agentIds) {
    if (updateProcess.running) {
      // Collapse queued requests to one full rerun; a forced refresh outranks
      // the cheaper kinds it might have been queued behind.
      if (kind === "force" || root.pendingUpdateKind === "") root.pendingUpdateKind = kind
      return
    }
    updateProcess.command = updateCommand(kind, agentIds)
    updateProcess.running = true
  }

  function refresh() { runUpdate("force") }

  // Opening the panel wants the numbers that go stale on the wire, not
  // another walk over every transcript on disk — the collectors reuse their
  // recent scans in this mode.
  function refreshLimits() { runUpdate("limits") }

  // ------------------------------------------------------------ providers

  // An agent earns a place in the panel by having actually produced numbers
  // on this machine. With nothing to show, the whole module collapses out
  // of the bar rather than sitting there dimmed.
  property var providers: {
    var rev = dataRevision
    var result = []
    for (var i = 0; i < agents.length; i++) {
      var record = agents[i] ? agents[i].record : null
      if (!record || !record.id) continue
      var id = String(record.id)
      if (!providerEnabled(id)) continue
      var display = displayProvider(record)
      if (providerHasData(display)) result.push(display)
    }
    return result
  }

  // All-time keeps a quiet day from hiding an agent; today's counts admit a
  // machine whose only source is history.jsonl, which knows nothing older. A
  // signed-in agent with a plan shows before its first numbers arrive, so a
  // lapsed sign-in still has somewhere to say so.
  function providerHasData(p) {
    return numberValue(p.totalPrompts) > 0 || numberValue(p.totalSessions) > 0
      || numberValue(p.activeDays) > 0 || numberValue(p.todayPrompts) > 0
      || numberValue(p.todaySessions) > 0 || (p.limits && p.limits.length > 0)
      || (p.accounts && p.accounts.length > 0) || !!p.balance || !!p.spend
      || (p.ready === true && p.tierLabel !== "")
      || p.usageStatusText !== ""
  }

  // A signed-in agent whose limits are paused or unreachable stays visible.
  function providerSignedOut(p) {
    if (p.usageStatusText === "Waiting for auth" || p.usageStatusText === "Sign-in expired")
      return true
    return p.ready !== true && p.usageStatusText === "" && p.limits.length === 0
      && p.tierLabel === "" && !p.balance
  }

  property var signedInProviders: providers.filter(function(p) { return !providerSignedOut(p) })
  property var signedOutProviders: providers.filter(function(p) { return providerSignedOut(p) })

  // A prepaid agent's credit ledger.
  function balanceValue(raw) {
    if (!raw || typeof raw !== "object") return null
    var remaining = Number(raw.remaining)
    var funded = Number(raw.funded)
    if (!isFinite(remaining) || remaining < 0) return null
    return {
      remaining: remaining,
      funded: isFinite(funded) && funded > 0 ? funded : 0,
      spent: Math.max(0, Number(raw.spent) || 0),
      currency: String(raw.currency || "USD"),
      estimated: raw.estimated === true
    }
  }

  function displayProvider(record) {
    return {
      providerId: String(record.id),
      providerName: String(record.name || record.id),
      ready: record.ready === true,
      usageStatusText: String(record.usageStatusText || ""),
      authHelpText: String(record.authHelpText || ""),

      limits: Array.isArray(record.limits) ? record.limits : [],
      limitsStale: record.limitsStale === true,
      limitsFetchedAt: numberValue(record.limitsFetchedAt),
      tierLabel: String(record.tierLabel || ""),
      accountName: String(record.accountName || ""),
      balance: balanceValue(record.balance),

      todayPrompts: numberValue(record.todayPrompts),
      todaySessions: numberValue(record.todaySessions),
      todayTotalTokens: numberValue(record.todayTotalTokens),
      todayTokensByModel: record.todayTokensByModel || ({}),
      recentDays: record.recentDays || [],
      totalPrompts: numberValue(record.totalPrompts),
      totalSessions: numberValue(record.totalSessions),
      activeDays: numberValue(record.activeDays),
      modelUsage: record.modelUsage || ({}),
      hasLocalStats: record.hasLocalStats !== false,
      hasPromptStats: record.hasPromptStats !== false
    }
  }

  function providerEnabled(id) {
    if (!settings || !settings.providers || !settings.providers[id]) return true
    return settings.providers[id].enabled !== false
  }

  function numberValue(value) {
    var n = Number(value || 0)
    return isFinite(n) ? Math.round(n) : 0
  }

  // The newest record's stamp, for the panel's "updated Xm ago" line.
  readonly property real lastUpdateMs: {
    var rev = dataRevision
    var best = 0
    for (var i = 0; i < agents.length; i++) {
      var record = agents[i] ? agents[i].record : null
      if (!record || !record.updatedAt) continue
      var ms = new Date(String(record.updatedAt)).getTime()
      if (isFinite(ms) && ms > best) best = ms
    }
    return best
  }

  function setting(name, fallback) {
    var value = settings ? settings[name] : undefined
    return value === undefined || value === null ? fallback : value
  }
}
