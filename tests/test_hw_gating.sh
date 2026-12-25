#!/bin/bash

# Sandboxed hardware-gating checks for P1-9.
# Simulates HP ZBook AMD, generic AMD, generic Intel, and unknown VM hardware.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() {
  echo "PASS: $1"
  PASS=$((PASS + 1))
}

fail() {
  echo "FAIL: $1" >&2
  FAIL=$((FAIL + 1))
}

# Build a fake sysfs/proc tree for one hardware profile.
# Args: dir vendor product cpu_vendor chassis has_f23
make_hw() {
  local dir=$1 vendor=$2 product=$3 cpu=$4 chassis=$5 has_f23=$6
  mkdir -p "$dir/sys/class/dmi/id" "$dir/sys/class/input/event0/device/capabilities" "$dir/proc"
  printf '%s\n' "$vendor" >"$dir/sys/class/dmi/id/sys_vendor"
  printf '%s\n' "$product" >"$dir/sys/class/dmi/id/product_name"
  printf '%s\n' "$chassis" >"$dir/sys/class/dmi/id/chassis_type"
  if [[ -n $cpu ]]; then
    printf 'vendor_id\t: %s\n' "$cpu" >"$dir/proc/cpuinfo"
  else
    printf 'vendor_id\t: UnknownVendor\n' >"$dir/proc/cpuinfo"
  fi
  # Four 64-bit words, MSB first. KEY_F23 is bit 193 = word 3 from LSB, bit 1.
  if [[ $has_f23 == "1" ]]; then
    printf '0000000000000002 0000000000000000 0000000000000000 0000000000000000\n' \
      >"$dir/sys/class/input/event0/device/capabilities/key"
  else
    printf '0000000000000000 0000000000000000 0000000000000000 ffffffffffffffff\n' \
      >"$dir/sys/class/input/event0/device/capabilities/key"
  fi
}

# Copy helpers and rewrite absolute hardware paths into the fake tree.
install_hw_helpers() {
  local hwdir=$1 dest=$2
  local helper
  mkdir -p "$dest"
  for helper in r2-d2-hw-cpu-amd r2-d2-hw-cpu-intel r2-d2-hw-zbook r2-d2-hw-tested r2-d2-hw-copilot; do
    sed \
      -e "s|/sys/class/dmi/id|$hwdir/sys/class/dmi/id|g" \
      -e "s|/sys/class/input|$hwdir/sys/class/input|g" \
      -e "s|/proc/cpuinfo|$hwdir/proc/cpuinfo|g" \
      "$ROOT/bin/$helper" >"$dest/$helper"
    chmod +x "$dest/$helper"
  done
}

setup_stubs() {
  local stub=$1
  mkdir -p "$stub/bin" "$stub/etc/keyd" "$stub/home/.config" "$stub/log"
  cat >"$stub/bin/sudo" <<'EOF'
#!/bin/bash
sandbox=${R2D2_TEST_SANDBOX:?}
rewrite() {
  local arg=$1
  if [[ $arg == /etc/* ]]; then
    printf '%s\n' "$sandbox$arg"
  else
    printf '%s\n' "$arg"
  fi
}
cmd=$1
shift
args=()
for arg in "$@"; do
  args+=("$(rewrite "$arg")")
done
case $cmd in
mkdir)
  /bin/mkdir "${args[@]}"
  ;;
cp)
  /bin/cp "${args[@]}"
  ;;
rm)
  /bin/rm "${args[@]}"
  ;;
tee)
  /usr/bin/tee "${args[@]}"
  ;;
systemctl)
  echo "systemctl ${args[*]}" >>"$sandbox/log/systemctl"
  ;;
*)
  echo "unexpected sudo $cmd ${args[*]}" >>"$sandbox/log/sudo-miss"
  exit 1
  ;;
esac
EOF
  cat >"$stub/bin/systemctl" <<'EOF'
#!/bin/bash
echo "systemctl $*" >>"${R2D2_TEST_SANDBOX:?}/log/systemctl"
exit 0
EOF
  cat >"$stub/bin/r2-d2-pkg-add" <<'EOF'
#!/bin/bash
echo "pkg-add $*" >>"${R2D2_TEST_SANDBOX:?}/log/pkg"
exit 0
EOF
  cat >"$stub/bin/r2-d2-pkg-aur-add" <<'EOF'
#!/bin/bash
echo "pkg-aur-add $*" >>"${R2D2_TEST_SANDBOX:?}/log/pkg"
exit 0
EOF
  chmod +x "$stub/bin/"*
}

run_helper() {
  local stub=$1 helper=$2
  PATH="$stub/bin:$PATH" "$stub/bin/$helper"
}

run_script() {
  local stub=$1 script=$2
  : >"$stub/log/pkg"
  : >"$stub/log/systemctl"
  R2D2_TEST_SANDBOX=$stub \
    R2D2_PATH=$ROOT \
    HOME=$stub/home \
    USER=tester \
    PATH="$stub/bin:$PATH" \
    bash "$script"
}

check_profile() {
  local name=$1 hwdir=$2 expect_zbook=$3 expect_ucode=$4 expect_makima=$5 expect_warn=$6
  local stub="$WORKDIR/stub-$name"
  setup_stubs "$stub"
  install_hw_helpers "$hwdir" "$stub/bin"

  if [[ $expect_zbook == "1" ]]; then
    if run_helper "$stub" r2-d2-hw-zbook; then
      pass "$name helper matches ZBook"
    else
      fail "$name helper matches ZBook"
    fi
  else
    if run_helper "$stub" r2-d2-hw-zbook; then
      fail "$name helper rejects ZBook"
    else
      pass "$name helper rejects ZBook"
    fi
  fi

  run_script "$stub" "$ROOT/install/config/keyd.sh"
  if [[ $expect_zbook == "1" ]]; then
    if grep -q 'include zbook-copilot' "$stub/etc/keyd/default.conf" &&
      grep -q 'leftshift+leftmeta = rightcontrol' "$stub/etc/keyd/zbook-copilot"; then
      pass "$name keyd applies ZBook Copilot remap"
    else
      fail "$name keyd applies ZBook Copilot remap"
    fi
  else
    if grep -q '^leftshift+leftmeta = rightcontrol' "$stub/etc/keyd/default.conf" ||
      [[ -f $stub/etc/keyd/zbook-copilot ]]; then
      fail "$name keyd leaves Super+Shift alone"
    else
      pass "$name keyd leaves Super+Shift alone"
    fi
    if grep -q 'capslock = leftmeta' "$stub/etc/keyd/default.conf"; then
      pass "$name keyd still maps Caps Lock to Super"
    else
      fail "$name keyd still maps Caps Lock to Super"
    fi
  fi

  run_script "$stub" "$ROOT/install/config/hardware/microcode.sh"
  if [[ -n $expect_ucode ]]; then
    if grep -qx "pkg-add $expect_ucode" "$stub/log/pkg"; then
      pass "$name installs $expect_ucode"
    else
      fail "$name installs $expect_ucode (log: $(cat "$stub/log/pkg"))"
    fi
  else
    if [[ -s $stub/log/pkg ]]; then
      fail "$name skips microcode (log: $(cat "$stub/log/pkg"))"
    else
      pass "$name skips microcode"
    fi
  fi

  run_script "$stub" "$ROOT/install/config/makima.sh"
  if [[ $expect_makima == "1" ]]; then
    if grep -qx 'pkg-aur-add makima-bin' "$stub/log/pkg"; then
      pass "$name installs makima for Copilot F23"
    else
      fail "$name installs makima for Copilot F23 (log: $(cat "$stub/log/pkg"))"
    fi
  else
    if grep -q 'makima-bin' "$stub/log/pkg" 2>/dev/null; then
      fail "$name skips makima"
    else
      pass "$name skips makima"
    fi
  fi

  warn_out=""
  if ! run_helper "$stub" r2-d2-hw-tested; then
    warn_out="Warning: R2-D2 is primarily tested on HP ZBook Ultra G1a (AMD). Other hardware may need extra setup."
  fi
  if [[ $expect_warn == "1" ]]; then
    if [[ $warn_out == *"HP ZBook Ultra G1a"* ]]; then
      pass "$name warns on untested hardware"
    else
      fail "$name warns on untested hardware"
    fi
  else
    if [[ -z $warn_out ]]; then
      pass "$name skips untested-hardware warning"
    else
      fail "$name skips untested-hardware warning"
    fi
  fi
}

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT

make_hw "$WORKDIR/zbook" "HP" "HP ZBook Ultra G1a 14 inch Mobile Workstation PC" "AuthenticAMD" "10" "0"
make_hw "$WORKDIR/amd" "Dell Inc." "XPS 15" "AuthenticAMD" "10" "1"
make_hw "$WORKDIR/intel" "LENOVO" "ThinkPad X1" "GenuineIntel" "10" "0"
make_hw "$WORKDIR/vm" "" "" "" "1" "0"

check_profile zbook "$WORKDIR/zbook" 1 amd-ucode 0 0
check_profile amd "$WORKDIR/amd" 0 amd-ucode 1 1
check_profile intel "$WORKDIR/intel" 0 intel-ucode 0 1
check_profile vm "$WORKDIR/vm" 0 "" 0 1

if grep -q 'default/keyd' "$ROOT/bin/r2-d2-config-sync-live"; then
  fail "r2-d2-config-sync-live still ignores default/keyd"
else
  pass "r2-d2-config-sync-live still ignores default/keyd"
fi

if grep -qx 'amd-ucode' "$ROOT/install/r2-d2-base.packages"; then
  fail "amd-ucode removed from base packages"
else
  pass "amd-ucode removed from base packages"
fi

if grep -q 'r2-d2-hw-tested' "$ROOT/install/preflight/guard.sh" &&
  grep -q 'HP ZBook Ultra G1a (AMD)' "$ROOT/install/preflight/guard.sh"; then
  pass "guard.sh warns on untested hardware"
else
  fail "guard.sh warns on untested hardware"
fi

echo
echo "$PASS passed, $FAIL failed"
((FAIL == 0))
