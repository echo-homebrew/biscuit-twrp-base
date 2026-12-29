# Echo Dot 2 (biscuit, MT8163) TWRP device tree

This is the project's own TWRP 3.7.0_9-0 device configuration for the Echo Dot 2
(`biscuit`, RS03QR, MT8163 eMMC). It is used to build an open-source TWRP
userspace ramdisk from pinned OmniROM/TWRP 9 sources, then package a local
`recovery.img` with the kernel from the user's official Fire OS 8888 OTA.

The tree is intentionally independent of the upstream
`twrp_device_amazon_echo-mt8163` device tree for files that lacked license
headers. Board configuration, recovery init/fstab/symlink logic and the
project's LED scripts are original echo_toolbox implementations
(GPL-3.0-or-later). `arch/arm.mk` and `bootctrl/` are the Apache-2.0
TeamWin-licensed board/boot-control files already carried in the crumpet
device-tree snapshot; their SPDX/copyright headers are preserved.

## Contents

- `BoardConfigCommon.mk`, `biscuit/BoardConfig.mk` — arm32 MT8163 board config,
  standard Android boot-image layout (kernel `0x40008000`, ramdisk
  `0x46000000`, second `0x40f00000`, tags `0x48000000`, page 2048), A/B boot
  control, screenless UI and LED status hook.
- `recovery/root/etc/recovery.fstab` — eMMC A/B partitions, read-only system
  view, data/cache/persist and raw boot/chains/security partitions.
- `recovery/root/init.recovery.mt8163.rc` — MT8163 eMMC platform symlinks and
  recovery init; imports the project LED service.
- `recovery/root/init.recovery.leds.rc`, `init.recovery.led-service.rc`,
  `sbin/led*.sh` — the same Echo Toolbox 12-LED ring renderer and animation
  scripts used by the crumpet TWRP base (`/sys/bus/i2c/devices/0-003f`).
- `recovery/root/sbin/biscuit-symlinks.sh` — active-slot `current-boot` /
  `current-system` aliases without replacing real by-name block devices.
- `local_manifest.xml` — pinned `bootable/recovery` (amazon-oss Android 9 fork,
  screenless UI/LED status support) and `external/bcbtool` (BSD/GPL) projects
  on top of OmniROM TWRP 9.0.

## Building

The build needs an Ubuntu 20.04/22.04 Android-9 toolchain package set (or the
project's local build rootfs) and about 15-20 GB of disk. The source tree and
generated recovery image are local-only; the shipped tree contains no kernel.

```sh
# from the project root
./twrp/build/build_biscuit_twrp_source.sh WORK DEST \
  --boot-image ~/.cache/echo-build/biscuit/ota-restore/boot.img
# or pass --ota /path/to/update-kindle-biscuit_puffin-NS65751_user_8888_*.bin
```

The script syncs the pinned TWRP manifest and local projects, installs this
device tree as `device/amazon/mt8163-echo`, extracts the raw MT8163 zImage from
the OTA boot image, builds `omni_biscuit-eng` (`recoveryimage`), and writes
`DEST/recovery.img` + `DEST/manifest.xml`.

The generated recovery image contains the user's OTA kernel and is therefore
local-only. To package from the project's tracked ramdisk base instead, use:

```sh
python3 twrp/build/package_biscuit_bootimg.py \
  --boot-image ~/.cache/echo-build/biscuit/ota-restore/boot.img \
  --ramdisk twrp/base/echo-twrp-biscuit-ramdisk.gz \
  --out twrp/echo-twrp-biscuit.img
```

Then flash/boot it on an unlocked Dot 2 from fastboot with:

```sh
./run.sh biscuit-recovery --image twrp/echo-twrp-biscuit.img --execute
```

## Status

The source build succeeds on the pinned manifest (`omni_biscuit-eng`,
`mka recoveryimage`, 15.99 MB with the 6 MiB stock 8888 OTA kernel, under the
16 MiB recovery partition) and its normalized ramdisk is tracked as
`twrp/base/echo-twrp-biscuit-ramdisk.gz` (sha256 `5135e6bb…`). The local test
image packaged from it contains the OTA kernel and is gitignored
(`twrp/echo-twrp-biscuit.img`). Hardware validation of the rebuilt TWRP image on
the Dot 2 completed on 2026-12-21 (`a hardware test unit`, ramdisk `5135e6bb…`,
image `294e7284…`): root ADB, eMMC by-name partitions/sizes, 12-LED idle and
backup-progress animation, a verified 25-file raw backup and a non-destructive
restore write/read-back on `expdb`. Follow-ups found during validation were
resolved on 2026-12-22: `biscuit_tool.py` now captures the secondary GPT sector
(`gpt-backup.img`) reliably in Android/TWRP (fresh 26-entry backup verified), and
the unit's malformed `misc` BCB was repaired to canonical slot-A bytes with
readback matching the older backup copy.
