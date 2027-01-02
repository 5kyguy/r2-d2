# Agents panel

Usage, limits, and reset times for the machine's AI coding subscriptions, in
one bar widget. **Super + Alt + U** (or a left click on the bar glyph) opens
the panel; each subscription gets its mark, plan, one meter per limit window
with the time until it resets, and what this machine's own sessions add up
to. The glyph turns urgent when any limit window is 80% spent, and collapses
out of the bar entirely until some subscription has produced numbers.

Ported from Omarchy's agents panel (upstream `quattro` branch): the
collectors and their shared plumbing are near-verbatim, the panel chrome is
R2-D2's. The status vocabulary is the collectors' fixed English — "Waiting
for auth", "Sign-in expired", "Limits paused", "Out of credits" — shown
verbatim.

## Which agents appear

Whoever has written a record into `~/.local/state/r2-d2/agents/usage/`.
Six collectors ship: `claude`, `codex`, `grok`, `cursor`, `opencode`, and
`zai`. An agent stays hidden until it has something to show — a signed-in
subscription, limits, or local usage — so an unsigned-in CLI costs nothing
but a skipped collector. Adding an agent is adding a collector
(`r2-d2-agent-usage-<id>` printing the record JSON); the panel picks it up
on its own.

The panel lists **signed-in** subscriptions by default. Rows that only say
**Waiting for auth** or **Sign-in expired** (or are not ready with no plan
or limits) sit behind **Show signed-out** at the bottom of the panel (or press `s`).

- Claude limits need an OAuth login in `claude`; without one, local stats
  from `~/.claude/projects` sit under **Show signed-out**.
- Codex and Cursor read their CLIs' own sign-ins (`~/.codex`, Cursor's
  app state).
- OpenCode usage comes from its local message store; limits when its
  provider account exposes them.
- Z.ai token stats are keyless, but Coding Plan limits need a key: set
  `ZAI_API_KEY` in the environment, or save it as
  `~/.config/r2-d2/agents/zai.json` (`{"apiKey": "..."}`).

## The pipeline

`r2-d2-agent-usage-update` runs the collectors (two at a time, at idle CPU
and disk priority) and writes each record atomically into the usage
directory. The shell runs it every 15 minutes — `refreshIntervalSec` in the
widget's inline `shell.json` entry tunes that — and again, limits-only, when
the panel opens. A collector that cannot reach its limits endpoint at all
advises a retry, which the panel honors with a sooner attempt instead of
waiting out the full interval. Right-clicking the bar glyph, the ↻ in the
panel header, or `r2`-typing `r` inside the panel forces a full refresh.

Records are per-machine state, never synced. The panel only reads them; no
sign-in, account switching, or local-model management happens here.
