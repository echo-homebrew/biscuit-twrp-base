#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 echo_toolbox contributors
"""Package a standard Android boot image for Echo Dot 2 (biscuit) TWRP.

Combines an open-source TWRP ramdisk base with the user's locally supplied
MT8163 kernel (raw zImage-dtb, or the kernel extracted from the official OTA
boot.img) into a recovery.img suitable for `fastboot flash recovery`.

The OTA kernel is local-only and is never committed. The default layout matches
the tested MT8163/amonet-kaeru fastboot chain:
  base 0x40000000, kernel +0x8000, ramdisk +0x06000000,
  second +0x00f00000, tags +0x08000000, page size 2048.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
from pathlib import Path

PAGE = 2048
BASE = 0x40000000
KERNEL_OFFSET = 0x00008000
RAMDISK_OFFSET = 0x06000000
SECOND_OFFSET = 0x00F00000
TAGS_OFFSET = 0x08000000
OS_VERSION = 0x20040134  # Android 9.0.0 boot image header value
CMDLINE = "bootopt=64S3,32N2,32N2 androidboot.selinux=permissive"
IMAGE_NAME = "biscuit-twrp"
MTK_MAGIC = bytes.fromhex("88168858")


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def pad(data: bytes, page: int = PAGE) -> bytes:
    return data + b"\x00" * ((-len(data)) % page)


def extract_ota_kernel(boot_image: Path) -> tuple[bytes, dict]:
    raw = boot_image.read_bytes()
    if raw[:8] != b"ANDROID!":
        raise ValueError(f"{boot_image} is not an Android boot image")
    kernel_size = struct.unpack_from("<I", raw, 8)[0]
    page = struct.unpack_from("<I", raw, 36)[0]
    if page <= 0 or page & (page - 1):
        raise ValueError(f"unsupported boot image page size: {page}")
    if page + kernel_size > len(raw):
        raise ValueError("kernel section exceeds boot image size")
    section = raw[page:page + kernel_size]
    stripped = False
    if section[:4] == MTK_MAGIC and section[8:14] == b"KERNEL":
        section = section[0x200:]
        stripped = True
    if section[0x24:0x28] != bytes.fromhex("18286f01"):
        raise ValueError("extracted kernel is not an ARM zImage")
    info = {
        "boot_image": str(boot_image.resolve()),
        "boot_image_sha256": sha256(raw),
        "kernel_size": len(section),
        "kernel_sha256": sha256(section),
        "mtk_header_stripped": stripped,
    }
    return section, info


def kernel_from_path(path: Path) -> tuple[bytes, dict]:
    data = path.read_bytes()
    if data[:4] == MTK_MAGIC and data[8:14] == b"KERNEL":
        data = data[0x200:]
    if len(data) < 0x28 or data[0x24:0x28] != bytes.fromhex("18286f01"):
        raise ValueError(f"{path} is not a raw ARM zImage-dtb")
    return data, {
        "kernel_file": str(path.resolve()),
        "kernel_size": len(data),
        "kernel_sha256": sha256(data),
    }


def validate_ramdisk(data: bytes) -> None:
    if data[:3] != b"\x1f\x8b\x08":
        raise ValueError("ramdisk is not a gzip archive")


def android_id(kernel: bytes, ramdisk: bytes) -> bytes:
    digest = hashlib.sha1()
    for chunk in (kernel, ramdisk, b"", b""):
        digest.update(chunk)
        digest.update(struct.pack("<I", len(chunk)))
    return digest.digest()


def build_image(kernel: bytes, ramdisk: bytes) -> bytes:
    if len(kernel) < 0x28 or kernel[0x24:0x28] != bytes.fromhex("18286f01"):
        raise ValueError("kernel is not a raw ARM zImage-dtb")
    validate_ramdisk(ramdisk)
    kernel_addr = BASE + KERNEL_OFFSET
    ramdisk_addr = BASE + RAMDISK_OFFSET
    second_addr = BASE + SECOND_OFFSET
    tags_addr = BASE + TAGS_OFFSET
    header = bytearray(PAGE)
    header[:8] = b"ANDROID!"
    struct.pack_into("<I", header, 8, len(kernel))
    struct.pack_into("<I", header, 12, kernel_addr)
    struct.pack_into("<I", header, 16, len(ramdisk))
    struct.pack_into("<I", header, 20, ramdisk_addr)
    struct.pack_into("<I", header, 24, 0)
    struct.pack_into("<I", header, 28, second_addr)
    struct.pack_into("<I", header, 32, tags_addr)
    struct.pack_into("<I", header, 36, PAGE)
    struct.pack_into("<I", header, 40, 0)
    struct.pack_into("<I", header, 44, OS_VERSION)
    header[48:64] = IMAGE_NAME.encode("ascii").ljust(16, b"\x00")
    cmdline = CMDLINE.encode("ascii") + b"\x00"
    header[64:64 + len(cmdline)] = cmdline
    header[576:608] = android_id(kernel, ramdisk) + b"\x00" * 12
    return bytes(header) + pad(kernel) + pad(ramdisk)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    kernel_group = ap.add_mutually_exclusive_group(required=True)
    kernel_group.add_argument("--boot-image", type=Path,
                              help="official OTA boot.img (MT8163 kernel extracted and MTK header stripped)")
    kernel_group.add_argument("--kernel", type=Path,
                              help="raw ARM zImage-dtb kernel")
    ap.add_argument("--ramdisk", type=Path, required=True,
                    help="gzip/newc TWRP ramdisk archive")
    ap.add_argument("--out", type=Path, required=True,
                    help="output recovery image path (local-only if OTA kernel is used)")
    ap.add_argument("--manifest", type=Path,
                    help="optional JSON metadata path (default: <out>.json beside --out)")
    args = ap.parse_args(argv)

    try:
        if args.boot_image:
            kernel, source_info = extract_ota_kernel(args.boot_image.expanduser())
        else:
            kernel, source_info = kernel_from_path(args.kernel.expanduser())
        ramdisk = args.ramdisk.expanduser().read_bytes()
        image = build_image(kernel, ramdisk)
        out = args.out.expanduser()
        out.parent.mkdir(parents=True, exist_ok=True)
        tmp = out.with_name(out.name + ".part")
        tmp.write_bytes(image)
        tmp.replace(out)
        manifest = {
            "kind": "biscuit-twrp-recovery-img",
            "format": "android-boot-v0",
            "target": "biscuit",
            "page_size": PAGE,
            "base": f"{BASE:#x}",
            "kernel_offset": f"{KERNEL_OFFSET:#x}",
            "kernel_addr": f"{BASE + KERNEL_OFFSET:#x}",
            "ramdisk_offset": f"{RAMDISK_OFFSET:#x}",
            "ramdisk_addr": f"{BASE + RAMDISK_OFFSET:#x}",
            "second_addr": f"{BASE + SECOND_OFFSET:#x}",
            "tags_addr": f"{BASE + TAGS_OFFSET:#x}",
            "os_version": f"{OS_VERSION:#x}",
            "cmdline": CMDLINE,
            "image_name": IMAGE_NAME,
            "image_size": len(image),
            "image_sha256": sha256(image),
            "ramdisk_size": len(ramdisk),
            "ramdisk_sha256": sha256(ramdisk),
            **source_info,
            "local_only": True,
            "note": "Contains a kernel extracted from the user's official OTA or supplied locally; never commit.",
        }
        manifest_path = args.manifest.expanduser() if args.manifest else out.with_suffix(".json")
        manifest_path.parent.mkdir(parents=True, exist_ok=True)
        manifest_path.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
        print(f"RECOVERY {out.resolve()}\nSIZE {len(image)}\nSHA256 {manifest['image_sha256']}")
        print(f"KERNEL {source_info['kernel_size']} {source_info['kernel_sha256']}")
        print(f"RAMDISK {len(ramdisk)} {manifest['ramdisk_sha256']}")
        return 0
    except (OSError, ValueError) as error:
        print(f"ERROR {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
