#!/bin/sh

echo "=== HS-201P Fan Monitor v0.1.5 ==="
echo "Monitoring mode"

running=1
sleep_pid=""

stop_monitor() {
    echo "Stopping monitor..."
    running=0

    if [ -n "$sleep_pid" ]; then
        kill "$sleep_pid" 2>/dev/null || true
    fi
}

trap 'stop_monitor' TERM INT

echo "=== Initial I2C diagnostic ==="
python3 /fan_read.py || echo "I2C diagnostic reported a failure"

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
