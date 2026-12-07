// Pure helpers for the den-den-mushi settings panel: no QML, so the parsing
// and patch building run under node for tests.
//
// The report is what `r2-d2-notification-settings get` prints, the control
// API's `Settings` JSON: `{field: {value, source}}` per changeable field.
// `value` is a number, a boolean, or null — the margin's null means "follow
// the gaps". `source` is "default", "config", or "override".

// The changeable fields. `from`/`to` mirror the daemon's clamp for each, and
// `step` is what a nudge or the spin buttons move by. The `bool` fields take
// true/false; the rest are whole numbers.
var FIELDS = {
  timeout_low_ms: {from: 1, to: 600000, step: 500, unit: "ms"},
  timeout_normal_ms: {from: 1, to: 600000, step: 500, unit: "ms"},
  history_max: {from: 0, to: 10000, step: 10, unit: ""},
  history_persist: {bool: true},
  motion: {bool: true},
  margin: {from: 0, to: 200, step: 1, unit: "px"}
}

// Rows in keyboard order: the hero's do-not-disturb switch, then every field
// top to bottom as the panel lays them out.
var ROWS = ["dnd", "timeout_low_ms", "timeout_normal_ms", "history_max",
  "history_persist", "motion", "margin"]

function isField(key) {
  return Object.prototype.hasOwnProperty.call(FIELDS, key)
}

function isBool(key) {
  return isField(key) && FIELDS[key].bool === true
}

function clamp(key, n) {
  if (!isField(key) || isBool(key)) return n
  var spec = FIELDS[key]
  return Math.min(spec.to, Math.max(spec.from, Math.round(n)))
}

// The report as the panel reads it, or null when it is not one. Every field
// has to be present; a partial report would leave rows guessing.
function parseReport(text) {
  var raw = null
  try {
    raw = JSON.parse(String(text || ""))
  } catch (e) {
    return null
  }
  if (!raw || typeof raw !== "object") return null
  var report = {}
  for (var key in FIELDS) {
    var field = raw[key]
    if (!field || typeof field !== "object") return null
    report[key] = {
      value: field.value === undefined ? null : field.value,
      source: String(field.source || "default")
    }
  }
  return report
}

// The one-field patch `set` sends, as the CLI types it: "true"/"false" or a
// number, already clamped to the field's range so the panel never asks for
// what the daemon would only trim.
function setArg(key, value) {
  if (isBool(key)) return value ? "true" : "false"
  return String(clamp(key, value))
}

// The value a number field shows. The margin's null is "follow the gaps";
// the panel shows the seed it would pin at instead of an empty box.
function numberOr(report, key, fallback) {
  var value = report && report[key] ? report[key].value : null
  return typeof value === "number" ? value : fallback
}

function sourceOf(report, key) {
  return report && report[key] ? report[key].source : ""
}

function boolOf(report, key) {
  return !!(report && report[key] && report[key].value === true)
}

// The margin is pinned when it has a number; null follows the gaps.
function marginPinned(report) {
  return report && report.margin && typeof report.margin.value === "number"
}

function formatMs(ms) {
  if (ms % 1000 === 0) return (ms / 1000) + "s"
  return (ms / 1000).toFixed(1) + "s"
}

// One line under the hero title. Silenced wins because it is the state that
// matters most; otherwise it is what history keeps and how long cards stay.
function heroMeta(report, dnd) {
  if (!report) return "loading"
  if (dnd) return "do not disturb"
  var kept = report.history_max.value
  var history = kept === 0 ? "no history" : kept + " kept"
  return history + " · " + formatMs(report.timeout_low_ms.value)
    + " / " + formatMs(report.timeout_normal_ms.value)
}
