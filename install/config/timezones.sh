#!/bin/bash

# Keep the timezone chosen during archinstall. If the clock is still on UTC
# and tzupdate is installed, detect the local zone from the network. A failed
# lookup must not abort the install.

timezone=""
if r2-d2-cmd-present timedatectl; then
  timezone=$(timedatectl show -p Timezone --value 2>/dev/null || true)
fi

if [[ -z $timezone && -e /etc/localtime ]]; then
  timezone=$(readlink -f /etc/localtime)
  timezone=${timezone#/usr/share/zoneinfo/}
fi

if [[ -z $timezone || $timezone == UTC || $timezone == Etc/UTC ]]; then
  if r2-d2-cmd-present tzupdate; then
    sudo tzupdate || true
  fi
fi
