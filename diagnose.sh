#!/bin/sh

set -u

echo "=== HS-201P Fan Monitor v0.1.7 ==="

OPTIONS=/data/options.json

if [ ! -f "$OPTIONS" ]; then
    echo "ERROR: options.json missing"
    exit 1
fi

MODE=$(python3 -c '
import json
with open("/data/options.json") as f:
    print(json.load(f).get("diagnostic_mode", "monitor"))
')

CONFIRMED=$(python3 -c '
import json
with open("/data/options.json") as f:
    print(str(json.load(f).get("confirm_hardware_read", False)).lower())
')

echo "Diagnostic mode: $MODE"
echo "Hardware read confirmed: $CONFIRMED"

if [ "$MODE" = "once" ]; then
    if [ "$CONFIRMED" != "true" ]; then
        echo "Hardware read blocked: confirmation required"
        exit 0
    fi

    echo "=== One-shot SMBus read ==="
    echo "Target: /dev/i2c-0, 0x54, 0xF0"

    ENABLE_SMBUS_READ=1 python3 /fan_read.py
    result=$?

    echo "One-shot read exit code: $result"
    echo "One-shot diagnostic finished"
    exit "$result"
fi

if [ "$MODE" != "monitor" ]; then
    echo "Invalid diagnostic mode"
    exit 2
fi

echo "Monitoring only: no SMBus transactions"

running=1
sleep_pid=""

stop_monitor() {
    running=0
    echo "Stopping monitor..."

    if [ -n "$sleep_pid" ]; then
        kill "$sleep_pid" 2>/dev/null || true
    fi
}

trap 'stop_monitor' TERM INT

while [ "$running" -eq 1 ]; do
    echo "=== $(date -u '+%Y-%m-%d %H:%M:%S UTC') ==="

    if [ -c /dev/i2c-0 ]; then
        echo "I2C device: present"
    else
        echo "I2C device: missing"
    fi

    found=0

    for h in /sys/class/hwmon/hwmon*; do
        [ "$running" -eq 1 ] || break
        [ -f "$h/name" ] || continue
        [ "$(cat "$h/name")" = "coretemp" ] || continue

        found=1

        for t in "$h"/temp*_input; do
            [ -f "$t" ] || continue

            raw=$(cat "$t" 2>/dev/null) || continue

            case "$raw" in
                ''|*[!0-9]*)
                    echo "Invalid CPU temperature: $raw"
                    continue
                    ;;
            esac

            if [ "$raw" -ge 0 ] && [ "$raw" -le 110000 ]; then
                echo "CPU $(basename "$t"): $((raw / 1000)) C"
            else
                echo "CPU temperature out of range: $raw"
            fi
        done
    done

    [ "$found" -eq 1 ] || echo "CPU sensor: not found"
    echo "=== Check complete ==="

    [ "$running" -eq 1 ] || break

    sleep 30 &
    sleep_pid=$!
    wait "$sleep_pid" || true
    sleep_pid=""
done

echo "Monitor stopped cleanly"
exit 0
