# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 echo_toolbox contributors
# Echo Dot 2 (biscuit, MT8163) TWRP board configuration.

COMMON_PATH := device/amazon/mt8163-echo

include $(COMMON_PATH)/arch/$(DEVICE_ARCH).mk

# Device traits (overridden by the per-device BoardConfig.mk).
DEVICE_HAS_SCREEN ?= false
DEVICE_HAS_LEDS ?= true
DEVICE_USES_AB ?= true

# Kernel geometry for the MT8163 eMMC boot chain. The kernel itself is supplied
# locally from the user's official OTA (never committed).
BOARD_KERNEL_CMDLINE ?= bootopt=64S3,32N2,32N2 androidboot.selinux=permissive
BOARD_KERNEL_BASE ?= 0x40000000
BOARD_KERNEL_OFFSET ?= 0
BOARD_KERNEL_PAGESIZE ?= 2048
BOARD_RAMDISK_OFFSET ?= 0x06000000
BOARD_MKBOOTIMG_ARGS ?= --base $(BOARD_KERNEL_BASE) --kernel_offset 0x00008000 \
    --ramdisk_offset $(BOARD_RAMDISK_OFFSET) --second_offset 0x00f00000 \
    --tags_offset 0x08000000

DEVICE_KERNEL_IMAGE ?= zImage-dtb
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilts/$(DEVICE_KERNEL_IMAGE)

# Partitions.
BOARD_FLASH_BLOCK_SIZE := 131072
BOARD_BOOTIMAGE_PARTITION_SIZE := 16777216
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 16777216

# Platform.
TARGET_BOARD_PLATFORM := mt8163
TARGET_BOOTLOADER_BOARD_NAME := mt8163
TARGET_NO_BOOTLOADER := true

# Recovery. Dot 2 partitions are ext4; skipping the f2fs tools and optional
# shell/editor/timezone payloads keeps the image within the 16 MiB recovery
# partition (the screenless amazon-oss recovery build links the 2 MiB ubsan
# runtime and the 6 MiB stock arm32 OTA kernel is part of the same image).
RECOVERY_VARIANT := twrp
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := false

# TWRP.
TW_EXCLUDE_TWRPAPP := true
TW_EXCLUDE_SUPERSU := true
TW_NO_HAPTICS := true
TW_EXCLUDE_PYTHON := true
TW_EXCLUDE_NANO := true
TW_EXCLUDE_BASH := true
TW_EXCLUDE_TZDATA := true
TW_INCLUDE_CRYPTO ?= false
TW_NO_LEGACY_PROPS ?= true

ifeq ($(DEVICE_HAS_SCREEN),true)
TARGET_RECOVERY_PIXEL_FORMAT ?= "RGBX_8888"
TW_THEME ?= landscape_mdpi
TW_ROTATION ?= 90
RECOVERY_TOUCHSCREEN_SWAP_XY ?= true
RECOVERY_TOUCHSCREEN_FLIP_Y ?= true
else
TW_NO_SCREEN_UI := true
endif

ifeq ($(DEVICE_HAS_LEDS),true)
TW_STATUS_NOTIFY := true
TW_STATUS_HOOK := /sbin/led-status.sh
endif

ifeq ($(DEVICE_USES_AB),true)
AB_OTA_UPDATER := true
AB_OTA_PARTITIONS := boot system
PRODUCT_STATIC_BOOT_CONTROL_HAL := bootctrl_amzn
TARGET_RECOVERY_DEVICE_MODULES := update_engine_sideload
BOARD_BUILD_SYSTEM_ROOT_IMAGE := true
TW_INCLUDE_BCBTOOL := true
TW_DEFAULT_BACKUP_LIST ?= "/system_root;/data;/boot;"
endif

TARGET_RECOVERY_DEVICE_DIRS := $(COMMON_PATH) $(DEVICE_PATH)
ALLOW_MISSING_DEPENDENCIES := true
