# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 echo_toolbox contributors
# Echo Dot 2 (biscuit, MT8163/eMMC) TWRP board configuration.

DEVICE_PATH := device/amazon/mt8163-echo/biscuit
DEVICE_ARCH := arm

DEVICE_HAS_SCREEN := false
DEVICE_HAS_LEDS := true
DEVICE_USES_AB := true

# Kernel from the user's official 8888 OTA (32-bit, loaded via the amonet/kaeru
# fastboot chain). Supplied locally during the build; never committed.
BOARD_KERNEL_CMDLINE := bootopt=64S3,32N2,32N2 androidboot.selinux=permissive
BOARD_RAMDISK_OFFSET := 0x06000000
DEVICE_KERNEL_IMAGE := zImage-dtb

TARGET_USE_CUSTOM_LUN_FILE_PATH := /sys/devices/platform/mt_usb/musb-hdrc.0.auto/gadget/lun%d/file
RECOVERY_SDCARD_ON_DATA := true

TW_OTA_ASSERT_DEVICES := biscuit,biscuit_puffin
TW_DEVICE_VERSION := echo-toolbox
TW_INCLUDE_CRYPTO := false
TW_NO_LEGACY_PROPS := true

include device/amazon/mt8163-echo/BoardConfigCommon.mk
