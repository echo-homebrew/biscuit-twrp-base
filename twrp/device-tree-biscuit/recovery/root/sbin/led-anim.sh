#!/sbin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Echo Toolbox recovery LED animation loop (independent implementation).

PATH=/sbin:/system/sbin:/system/bin:/system/xbin
. /sbin/led-common.sh

tick_delay=${LED_TICK_SECONDS:-0.1}
state=idle
progress=0
last_state=
frame=0

while :; do
    if [ -r /tmp/led.state ]; then
        next_state=
        next_progress=
        unused=
        read -r next_state next_progress unused < /tmp/led.state || true
        state=${next_state:-idle}
        progress=${next_progress:-0}
    fi

    if [ "$state" != "$last_state" ]; then
        last_state=$state
        frame=0
    fi

    led_render "$state" "$progress" "$frame"
    frame=$((frame + 1))
    sleep "$tick_delay"
done
