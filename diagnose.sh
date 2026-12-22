#!/bin/sh

echo "=== HS-201P Fan Monitor ==="
echo "Diagnostic mode: no I2C transactions"

echo "=== I2C device ==="
ls -l /dev/i2c-0 2>&1

echo "=== I2C open test ==="
if ( exec 3</dev/i2c-0 ); then
    echo "I2C open: OK"
else
    echo "I2C open: FAILED"
fi

echo "=== CPU temperature ==="
for h in /sys/class/hwmon/hwmon*; do
    if [ -f "$h/name" ] && [ "$(cat "$h/name")" = "coretemp" ]; then
        for t in "$h"/temp*_input; do
            [ -f "$t" ] && cat "$t"
        done
    fi
done

echo "=== Diagnostic finished ==="
