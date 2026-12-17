#!/usr/bin/env bash
# gpu-quick-check.sh: a quick health check for an NVIDIA GPU node.
#
# Looks at GPU count, driver, persistence mode, ECC and row remapping, PCIe link
# width, temperature, and recent Xid errors in the kernel log. Prints PASS/WARN/
# FAIL per check.
#
# MIT License. Copyright (c) 2026 Minda Shewangizaw.
# https://github.com/mshew001/gpu-cluster-health-check
#
# Exit codes: 0 = PASS, 1 = WARN, 2 = FAIL, 3 = nvidia-smi missing or bad option.

set -uo pipefail

VERSION="1.0"
EXPECTED_GPUS=""
TEMP_WARN=85

usage() {
    cat <<EOF
Usage: $(basename "$0") [options]

  -n, --expected-gpus N   Warn/fail if the GPU count is not N
  -t, --temp-warn C       Warn at or above this temperature (default ${TEMP_WARN})
  -h, --help              Show this help
      --version           Show version

Run with sudo so the kernel log can be read.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -n|--expected-gpus) [[ $# -ge 2 ]] || { echo "error: $1 needs a value" >&2; exit 3; }; EXPECTED_GPUS="$2"; shift 2 ;;
        -t|--temp-warn)     [[ $# -ge 2 ]] || { echo "error: $1 needs a value" >&2; exit 3; }; TEMP_WARN="$2"; shift 2 ;;
        -h|--help)          usage; exit 0 ;;
        --version)          echo "$VERSION"; exit 0 ;;
        *)                  echo "error: unknown option $1" >&2; usage >&2; exit 3 ;;
    esac
done

if ! command -v nvidia-smi >/dev/null 2>&1; then
    echo "error: nvidia-smi not found. Is the NVIDIA driver installed?" >&2
    exit 3
fi

N_FAIL=0
N_WARN=0
say() {
    case "$1" in
        FAIL) N_FAIL=$((N_FAIL + 1)) ;;
        WARN) N_WARN=$((N_WARN + 1)) ;;
    esac
    printf '[%-4s] %-18s %s\n' "$1" "$2" "$3"
}
trim() { local v="$1"; v="${v#"${v%%[![:space:]]*}"}"; v="${v%"${v##*[![:space:]]}"}"; printf '%s' "$v"; }
is_num() { [[ "$1" =~ ^[0-9]+([.][0-9]+)?$ ]]; }

echo "gpu-quick-check v${VERSION} on $(hostname -s 2>/dev/null || hostname), $(date -u '+%F %T UTC')"
echo "--------------------------------------------------------------"

DRIVER="$(nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null | head -n1)"
if [[ -z "$DRIVER" ]]; then
    say FAIL "driver" "nvidia-smi did not return a driver version"
else
    say PASS "driver" "driver $DRIVER"
fi

COUNT="$(nvidia-smi -L 2>/dev/null | grep -c '^GPU ')"
if [[ "$COUNT" -eq 0 ]]; then
    say FAIL "gpu_count" "no GPUs visible"
elif [[ -n "$EXPECTED_GPUS" && "$COUNT" -ne "$EXPECTED_GPUS" ]]; then
    say FAIL "gpu_count" "$COUNT GPU(s) visible, expected $EXPECTED_GPUS"
else
    say PASS "gpu_count" "$COUNT GPU(s) visible"
fi

while IFS=',' read -r idx pm ecc unc remap temp wmax wid; do
    idx="$(trim "$idx")"; pm="$(trim "$pm")"; ecc="$(trim "$ecc")"; unc="$(trim "$unc")"
    remap="$(trim "$remap")"; temp="$(trim "$temp")"; wid="$(trim "$wid")"; wmax="$(trim "$wmax")"
    [[ -n "$idx" ]] || continue

    if [[ "$pm" == "Enabled" ]]; then
        say PASS "persistence" "GPU $idx: enabled"
    else
        say WARN "persistence" "GPU $idx: $pm"
    fi

    if [[ "$ecc" == "Enabled" ]]; then
        if is_num "$unc" && [[ "${unc%.*}" -gt 0 ]]; then
            say FAIL "ecc" "GPU $idx: $unc uncorrectable ECC error(s) since driver load"
        else
            say PASS "ecc" "GPU $idx: ECC on, no uncorrectable errors"
        fi
    elif [[ "$ecc" == "Disabled" ]]; then
        say WARN "ecc" "GPU $idx: ECC supported but disabled"
    fi

    [[ "$remap" == "Yes" ]] && say FAIL "row_remap" "GPU $idx: row remapping failure"

    if is_num "$temp"; then
        if [[ "${temp%.*}" -ge "$TEMP_WARN" ]]; then
            say WARN "temperature" "GPU $idx: $temp C"
        else
            say PASS "temperature" "GPU $idx: $temp C"
        fi
    fi

    if is_num "$wid" && is_num "$wmax"; then
        if [[ "${wid%.*}" -lt "${wmax%.*}" ]]; then
            say FAIL "pcie_width" "GPU $idx: x$wid, max x$wmax"
        else
            say PASS "pcie_width" "GPU $idx: x$wid"
        fi
    fi
done < <(nvidia-smi --query-gpu=index,persistence_mode,ecc.mode.current,ecc.errors.uncorrected.volatile.total,remapped_rows.failure,temperature.gpu,pcie.link.width.max,pcie.link.width.current --format=csv,noheader,nounits 2>/dev/null)

# Kernel log: Xid errors. journalctl works for some users where dmesg is restricted.
KLOG=""
if command -v journalctl >/dev/null 2>&1; then
    KLOG="$(journalctl -k -b --no-pager 2>/dev/null || true)"
fi
if [[ -z "$KLOG" ]]; then
    KLOG="$(dmesg 2>/dev/null || true)"
fi

if [[ -z "$KLOG" ]]; then
    say INFO "xid" "kernel log not readable; run with sudo"
else
    XIDS="$(grep -E 'NVRM: Xid' <<< "$KLOG" || true)"
    if [[ -z "$XIDS" ]]; then
        say PASS "xid" "no Xid errors in the kernel log"
    else
        n="$(wc -l <<< "$XIDS")"
        codes="$(sed -n 's/.*Xid ([^)]*): \([0-9]\+\).*/\1/p' <<< "$XIDS" | sort -n | uniq -c | awk '{printf "Xid %s x%s; ", $2, $1}')"
        if grep -qE 'Xid \(PCI:[^)]*\): (48|64|74|79|92|94|95|119|120)\b' <<< "$XIDS"; then
            say FAIL "xid" "$n Xid line(s): $codes"
        else
            say WARN "xid" "$n Xid line(s): $codes"
        fi
        echo "       last Xid lines:"
        tail -n 3 <<< "$XIDS" | sed 's/^/       /'
    fi
    if grep -qi 'fallen off the bus' <<< "$KLOG"; then
        say FAIL "off_bus" "kernel log says a GPU has fallen off the bus"
    fi
fi

echo "--------------------------------------------------------------"
if [[ "$N_FAIL" -gt 0 ]]; then
    echo "Result: FAIL ($N_FAIL fail, $N_WARN warn)"; exit 2
elif [[ "$N_WARN" -gt 0 ]]; then
    echo "Result: WARN (0 fail, $N_WARN warn)"; exit 1
else
    echo "Result: PASS (0 fail, 0 warn)"; exit 0
fi
