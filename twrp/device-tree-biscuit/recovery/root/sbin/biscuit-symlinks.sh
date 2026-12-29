#!/sbin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Echo Toolbox Echo Dot 2 (biscuit) recovery symlink helper.

PATH=/sbin:/system/sbin:/system/bin:/system/xbin
BYNAME=/dev/block/platform/bootdevice/by-name
SLOT=$(getprop ro.boot.slot_suffix 2>/dev/null)
case "$SLOT" in
    _a|_b) ;;
    *) SLOT=_a ;;
esac

# TWRP fstab aliases for the active A/B slot. Keep the raw by-name links intact;
# the toolbox backup/restore code handles real block nodes directly.
[ -b "$BYNAME/boot$SLOT" ] && ln -sf "$(readlink -f "$BYNAME/boot$SLOT")" /dev/block/current-boot
[ -b "$BYNAME/system$SLOT" ] && ln -sf "$(readlink -f "$BYNAME/system$SLOT")" /dev/block/current-system
exit 0
