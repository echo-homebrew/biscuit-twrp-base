# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 echo_toolbox contributors
# Echo Dot 2 (biscuit, MT8163) TWRP device tree.

LOCAL_PATH := $(call my-dir)

ifneq ($(filter biscuit,$(TARGET_DEVICE)),)
include $(call all-subdir-makefiles,$(LOCAL_PATH))
endif
