#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 echo_toolbox contributors
# build_biscuit_twrp_source.sh — build the Echo Dot 2 (biscuit, MT8163)
# TWRP recovery image from pinned OmniROM/TWRP 9 sources + our own device tree.
#
# Run inside an Ubuntu 20.04/22.04 Android-9 build environment (or the project's
# bwrap rootfs) with the pinned build packages installed. Nothing is committed:
# the OTA kernel and generated recovery.img stay local.
#
# Usage:
#   twrp/build/build_biscuit_twrp_source.sh WORK DEST
#       --boot-image PATH [--ramdisk-out PATH] [--no-sync] [--jobs N]
#
# WORK is the persistent source/build tree (10-20 GB); DEST receives
# recovery.img and the resolved repo manifest.xml.

set -euo pipefail

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo_root=$(CDPATH= cd -- "$script_dir/../.." && pwd)

if [ "$#" -lt 2 ]; then
    sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//' >&2
    exit 2
fi
work=$1
dest=$2
shift 2
boot_image=""
ramdisk_out=""
no_sync=0
jobs=$(nproc 2>/dev/null || echo 4)
while [ "$#" -gt 0 ]; do
    case "$1" in
        --boot-image) boot_image=${2:-}; shift 2 ;;
        --ramdisk-out) ramdisk_out=${2:-}; shift 2 ;;
        --no-sync) no_sync=1; shift ;;
        --jobs) jobs=${2:-4}; shift 2 ;;
        -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown option: $1" >&2; exit 2 ;;
    esac
done
mkdir -p "$work" "$dest"
work=$(CDPATH= cd -- "$work" && pwd)
dest=$(CDPATH= cd -- "$dest" && pwd)
src="$work/src"
export PATH="$work/bin:$PATH"

repo_launcher="$work/bin/repo"
if [ ! -x "$repo_launcher" ]; then
    mkdir -p "$work/bin"
    curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o "$repo_launcher"
    chmod +x "$repo_launcher"
fi

if [ "$no_sync" = 0 ] && [ ! -d "$src/.repo" ]; then
    mkdir -p "$src"
    (
        cd "$src"
        repo init -q --depth=1 \
            -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_omni.git \
            -b twrp-9.0
        mkdir -p .repo/local_manifests
        cp "$repo_root/twrp/device-tree-biscuit/local_manifest.xml" \
            .repo/local_manifests/echo-biscuit.xml
    )
fi
if [ "$no_sync" = 0 ]; then
    (
        cd "$src"
        repo sync -q -c -j"$jobs" --no-tags --no-clone-bundle --force-sync
    )
fi
[ -f "$src/build/envsetup.sh" ] || {
    echo "missing TWRP source tree at $src (run without --no-sync first)" >&2
    exit 1
}

# Install our tracked device tree into the build tree.
rm -rf "$src/device/amazon/mt8163-echo"
mkdir -p "$src/device/amazon"
cp -a "$repo_root/twrp/device-tree-biscuit" "$src/device/amazon/mt8163-echo"
mkdir -p "$src/device/amazon/mt8163-echo/biscuit/prebuilts"

if [ -z "$boot_image" ]; then
    boot_image="${BISCUIT_BOOT_IMAGE:-$HOME/.cache/echo-build/biscuit/ota-restore/boot.img}"
fi
[ -f "$boot_image" ] || {
    echo "missing OTA boot.img: $boot_image" >&2
    echo "Pass --boot-image PATH (boot.img extracted from a pinned Fire OS 8888 OTA)." >&2
    exit 1
}
python3 - "$repo_root/twrp/build" "$boot_image" \
    "$src/device/amazon/mt8163-echo/biscuit/prebuilts/zImage-dtb" <<'PY'
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import package_biscuit_bootimg as p
kernel, info = p.extract_ota_kernel(Path(sys.argv[2]))
Path(sys.argv[3]).write_bytes(kernel)
print("kernel", info["kernel_size"], info["kernel_sha256"])
PY

cd "$src"
# OmniROM's envsetup sources vendor/omni/build/envsetup.sh and lunch invokes
# roomservice.py to look up device dependencies; that helper exits non-zero for
# this local-only device tree (no omni.dependencies / Gerrit entry), which is
# harmless but must not abort the script under `set -e`.
set +e
set +u
# shellcheck disable=SC1091
. build/envsetup.sh
lunch omni_biscuit-eng
lunch_rc=$?
if [ "${TARGET_PRODUCT:-}" != omni_biscuit ]; then
    echo "lunch did not select omni_biscuit (rc=$lunch_rc)" >&2
    exit 1
fi
# TWRP's install step does not prune files removed by BoardConfig changes from
# the recovery staging root; clear it so the ramdisk matches the current config.
rm -rf "$src/out/target/product/biscuit/recovery"
# envsetup.sh/gettop are not `set -u` clean; keep nounset off during make.
mka recoveryimage -j"$jobs"
build_rc=$?
if [ "$build_rc" -ne 0 ]; then
    echo "TWRP recoveryimage build failed (rc=$build_rc)" >&2
    exit "$build_rc"
fi
set -u

cp "$src/out/target/product/biscuit/recovery.img" "$dest/recovery.img"
(
    cd "$src"
    repo manifest -r -o "$dest/manifest.xml"
)
if [ -n "$ramdisk_out" ]; then
    mkdir -p "$(dirname "$ramdisk_out")"
    python3 "$repo_root/twrp/build/extract_biscuit_ramdisk.py" \
        "$dest/recovery.img" --out "$ramdisk_out" \
        --json-out "${ramdisk_out%.gz}.json"
fi
echo "built $dest/recovery.img"
sha256sum "$dest/recovery.img"
