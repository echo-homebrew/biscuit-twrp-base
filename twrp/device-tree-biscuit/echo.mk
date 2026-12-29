# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 echo_toolbox contributors
# Echo Dot 2 (biscuit, MT8163) TWRP product base.

$(call inherit-product, $(SRC_TARGET_DIR)/product/aosp_base.mk)

$(call inherit-product-if-exists, vendor/cm/config/common.mk)
$(call inherit-product-if-exists, vendor/omni/config/common.mk)
$(call inherit-product-if-exists, vendor/twrp/config/common.mk)

PRODUCT_BRAND := Amazon
PRODUCT_MANUFACTURER := Amazon
