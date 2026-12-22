#!/bin/sh

echo "=== HS-201P Fan Monitor v0.1.2 ==="
echo "Monitoring only: no SMBus transactions"

trap 'echo "Monitor stopped"; exit 0' TERM INT

while true; do
    echo "=== $(date -u '+%Y-%m-%d %H:%M:%S UTC') ==="

    if [ -c /dev/i2c-0 ]; then
        echo "I2C device: present"
        if ( exec 3&lt;/dev/i2c-0 ); then
            echo "I2C read-only open: OK"
        else
            echo "I2C read-only open: FAILED"
        fi
    else
        echo "I2C device: missing"
    fi

    found=0
    for h in /sys/class/hwmon/hwmon*; do
        [ -f "$h/name" ] || continue
        [ "$(cat "$h/name")" = "coretemp" ] || continue
        found=1

        for t in "$h"/temp*_input; do
            [ -f "$t" ] || continue
            raw=$(cat "$t" 2>/dev/null) || continue

            case "$raw" in
                ''|*[!0-9]*) echo "Invalid CPU temperature: $raw"; continue ;;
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
    sleep 30
done
