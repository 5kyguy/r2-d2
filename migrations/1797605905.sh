#!/bin/bash

# Add the agents bar widget to the live shell.json, for installs whose bar
# layout predates it. Idempotent: does nothing when the widget is already
# there or shell.json is missing (a fresh install syncs the repo default).

SHELL_JSON="${XDG_CONFIG_HOME:-$HOME/.config}/r2-d2/shell.json"

if [[ ! -f $SHELL_JSON ]]; then
  exit 0
fi

if jq -e '(.bar.layout.right // []) | any(.id == "r2-d2.agents")' "$SHELL_JSON" >/dev/null 2>&1; then
  exit 0
fi

tmp=$(mktemp)
if jq '
  .bar.layout.right = (
    (.bar.layout.right // [])
    | if any(.id == "r2-d2.bluetooth") then
        reduce .[] as $item ([];
          if $item.id == "r2-d2.bluetooth" then . + [{"id": "r2-d2.agents"}, $item]
          else . + [$item] end)
      else
        . + [{"id": "r2-d2.agents"}]
      end
  )
' "$SHELL_JSON" >"$tmp" && jq -e . >/dev/null 2>&1 <"$tmp"; then
  mv "$tmp" "$SHELL_JSON"
  echo "Added r2-d2.agents to the bar layout"
else
  rm -f "$tmp"
  echo "Could not add r2-d2.agents to $SHELL_JSON" >&2
  exit 1
fi
