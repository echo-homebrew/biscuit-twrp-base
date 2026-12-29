<!-- SPDX-License-Identifier: CC-BY-SA-4.0 -->
<!-- Copyright (c) 2026 slatter-git -->

# Echo Dot 2 (biscuit) public TWRP base ramdisk

This repository publishes the open-source TWRP userspace ramdisk used as the
base for the Echo Dot 2 (2nd Generation, `biscuit`, MT8163) recovery image. It
contains no Amazon firmware, kernel or OTA-derived binary.

- File: `echo-twrp-biscuit-ramdisk.gz`
- Size: `10158594` bytes
- SHA-256: `5135e6bbaae6d20f00cd1e03293f92082390da75c5a4fe4f336adf6018eda045`
- Format: gzip/newc cpio ramdisk
- Version: TWRP `3.7.0_9-echo-toolbox` (`omni_biscuit-eng`)

The base ramdisk is built from the pinned OmniROM/TWRP 9.0 manifest
(`f3f57994a2aa2c92303df24bb01caff6850f7463`) with
`amazon-oss/android_bootable_recovery` commit
`8493941882f70204a10c46f19bb30ebd13a6da89` (screenless UI and status hook),
`bengris32/bcbtool` commit `98506d322351850dab688687f2a3a948e64f3495`, and the
included `twrp/device-tree-biscuit/` tree. The device tree is
GPL-3.0-or-later (with retained Apache-2.0 SPDX headers in `arch/arm.mk` and
`bootctrl/`); see `LICENSE` and the headers in each file.

The Amazon OTA kernel is deliberately not part of this repository or release.
To package a bootable local recovery image, supply a `boot.img` extracted from
your own pinned Fire OS 8888 OTA and combine it with this ramdisk:

```sh
python3 twrp/build/package_biscuit_bootimg.py \
  --boot-image /path/to/ota/boot.img \
  --ramdisk twrp/base/echo-twrp-biscuit-ramdisk.gz \
  --out recovery.img
```

The packager strips the MTK `0x200` kernel header, verifies the raw ARM
zImage, and writes a standard Android boot v0 image with base `0x40000000`,
kernel address `0x40008000`, ramdisk address `0x46000000`, second address
`0x40f00000`, tags address `0x48000000`, page size `2048` and cmdline
`bootopt=64S3,32N2,32N2 androidboot.selinux=permissive`. To rebuild the
ramdisk from source, use `twrp/build/build_biscuit_twrp_source.sh` in an
Android 9 build environment with your own OTA `boot.img`.

The release asset `echo-twrp-biscuit-ramdisk.gz` has the same SHA-256 as the
tracked file above.
