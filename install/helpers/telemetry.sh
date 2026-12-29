#!/bin/bash

R2D2_TELEMETRY_API="${R2D2_TELEMETRY_API:-https://skyguy.dev/api/r2d2}"
R2D2_TELEMETRY_CURL_TIMEOUT="${R2D2_TELEMETRY_CURL_TIMEOUT:-5}"

r2d2_telemetry_enabled() {
  [[ ${R2D2_TELEMETRY:-1} != 0 ]] && [[ ${R2D2_GUARD_DECLINED:-0} != 1 ]]
}

r2d2_telemetry_json_escape() {
  local value=$1
  value=${value//\\/\\\\}
  value=${value//\"/\\\"}
  value=${value//$'\n'/ }
  value=${value//$'\r'/ }
  printf '%s' "$value"
}

r2d2_telemetry_strip_home() {
  local text=$1
  if [[ -n ${HOME:-} ]]; then
    text=${text//$HOME/\$HOME}
  fi
  printf '%s' "$text"
}

r2d2_telemetry_cap() {
  local text=$1
  local max=${2:-200}
  if ((${#text} > max)); then
    text="${text:0:max-3}..."
  fi
  printf '%s' "$text"
}

r2d2_telemetry_cpu_name() {
  local name
  name=$(grep -m1 '^model name' /proc/cpuinfo 2>/dev/null | sed 's/^model name[[:space:]]*:[[:space:]]*//' || true)
  name=${name:-unknown}
  r2d2_telemetry_cap "$name" 120
}

r2d2_telemetry_post() {
  local endpoint=$1
  local payload=$2
  command -v curl &>/dev/null || return 0
  curl -fsS --max-time "$R2D2_TELEMETRY_CURL_TIMEOUT" -X POST \
    -H 'Content-Type: application/json' \
    -d "$payload" \
    "${R2D2_TELEMETRY_API}/${endpoint}" >/dev/null 2>&1 || true
}

r2d2_telemetry_install_seconds() {
  if [[ -n ${R2D2_INSTALL_SECONDS:-} ]] && [[ $R2D2_INSTALL_SECONDS =~ ^[0-9]+$ ]]; then
    printf '%s' "$R2D2_INSTALL_SECONDS"
    return 0
  fi
  if [[ -n ${R2D2_START_TIME:-} ]]; then
    local start end
    start=$(date -d "$R2D2_START_TIME" +%s 2>/dev/null || echo 0)
    end=$(date +%s)
    if ((start > 0 && end >= start)); then
      echo $((end - start))
      return 0
    fi
  fi
  return 1
}

r2d2_telemetry_build_fail_reason() {
  local exit_code=$1
  local script_part="" detail="" reason=""

  if [[ -n ${CURRENT_SCRIPT:-} ]]; then
    script_part=$CURRENT_SCRIPT
    if [[ -n ${R2D2_INSTALL:-} ]] && [[ $script_part == "$R2D2_INSTALL/"* ]]; then
      script_part="${script_part#"$R2D2_INSTALL/"}"
    elif [[ -n ${R2D2_PATH:-} ]] && [[ $script_part == "$R2D2_PATH/install/"* ]]; then
      script_part="${script_part#"$R2D2_PATH/install/"}"
    fi
  fi

  if [[ -f ${R2D2_INSTALL_LOG_FILE:-} ]]; then
    detail=$(tail -n 80 "$R2D2_INSTALL_LOG_FILE" 2>/dev/null | grep -E '^(ERROR:|Error:|error:|==> (ERROR:|error:))' | tail -n 1 | sed 's/^ERROR:[[:space:]]*//; s/^Error:[[:space:]]*//; s/^error:[[:space:]]*//; s/^==> ERROR:[[:space:]]*//; s/^==> error:[[:space:]]*//' || true)
    if [[ -z $detail ]]; then
      detail=$(tail -n 30 "$R2D2_INSTALL_LOG_FILE" 2>/dev/null | grep -E 'Failed:' | tail -n 1 | sed 's/.*Failed:[[:space:]]*//' || true)
    fi
  fi

  if [[ -z $detail ]]; then
    detail=${FAILED_COMMAND:-unknown}
  fi

  detail=$(r2d2_telemetry_strip_home "$detail")
  detail=$(r2d2_telemetry_cap "$detail" 160)

  if [[ -n $script_part ]]; then
    reason="${script_part}: ${detail} (exit ${exit_code})"
  else
    reason="${detail} (exit ${exit_code})"
  fi

  r2d2_telemetry_cap "$(r2d2_telemetry_strip_home "$reason")" 200
}

r2d2_telemetry_report_success() {
  r2d2_telemetry_enabled || return 0
  local seconds cpu payload
  seconds=$(r2d2_telemetry_install_seconds) || return 0
  ((seconds >= 1)) || return 0
  cpu=$(r2d2_telemetry_cpu_name)
  payload=$(printf '{"install_time":%s,"cpu_name":"%s"}' "$seconds" "$(r2d2_telemetry_json_escape "$cpu")")
  r2d2_telemetry_post "install" "$payload"
}

r2d2_telemetry_report_fail() {
  local exit_code=${1:-1}
  [[ ${R2D2_TELEMETRY_FAIL_SENT:-} == 1 ]] && return 0
  r2d2_telemetry_enabled || return 0

  local reason cpu payload
  if ((exit_code == 130 || exit_code == 143)); then
    reason=interrupted
  else
    reason=$(r2d2_telemetry_build_fail_reason "$exit_code")
  fi

  cpu=$(r2d2_telemetry_cpu_name)
  payload=$(printf '{"cpu_name":"%s","fail_reason":"%s"}' "$(r2d2_telemetry_json_escape "$cpu")" "$(r2d2_telemetry_json_escape "$reason")")
  r2d2_telemetry_post "fail" "$payload"
  export R2D2_TELEMETRY_FAIL_SENT=1
}