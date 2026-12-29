#!/sbin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Echo Toolbox Echo Dot 2 12-LED ring backend (independent implementation).

LED_COUNT=12
_et_ring_dir=/sys/bus/i2c/devices/0-003f

led_show() {
    # led-common.sh passes 12 RGB triplets (36 numbers); the ring driver
    # expects one line of 72 hex digits (RRGGBB per LED, in ring order).
    _et_rgb=$(printf '%02x%02x%02x' "$@")
    printf '%s\n' "$_et_rgb" > "$_et_ring_dir/frame"
}
