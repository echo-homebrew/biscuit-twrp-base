#!/sbin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Echo Toolbox recovery status hook (independent implementation).
# TWRP's TW_STATUS_HOOK calls: led-status.sh STATE OPERATION PROGRESS
# The animation loop reads "STATE PROGRESS OPERATION" from /tmp/led.state.

state=${1:-idle}
operation=${2:-none}
progress=${3:-0}
staging="/tmp/led.state.new.$$"

printf '%s %s %s\n' "$state" "$progress" "$operation" > "$staging" || exit 1
mv -f "$staging" /tmp/led.state
