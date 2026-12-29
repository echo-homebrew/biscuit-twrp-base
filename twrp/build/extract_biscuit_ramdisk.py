#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 echo_toolbox contributors
"""Extract the gzip/newc TWRP ramdisk from a built biscuit recovery.img.

The source build may emit a gzip or LZMA-compressed ramdisk depending on the
TWRP build configuration; this helper normalizes it to a deterministic gzip/newc
archive for the tracked open-source ramdisk base.
"""
from __future__ import annotations

import argparse
import gzip
import hashlib
import json
import lzma
import struct
import sys
from pathlib import Path


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def extract_ramdisk(image_path: Path) -> tuple[bytes, bytes, dict]:
    raw = image_path.read_bytes()
    if raw[:8] != b"ANDROID!":
        raise ValueError(f"{image_path} is not an Android boot image")
    kernel_size = struct.unpack_from("<I", raw, 8)[0]
    ramdisk_size = struct.unpack_from("<I", raw, 16)[0]
    page = struct.unpack_from("<I", raw, 36)[0]
    if page <= 0 or page & (page - 1) or page > 65536:
        raise ValueError(f"unsupported page size: {page}")
    ramdisk_off = page + ((kernel_size + page - 1) // page) * page
    ramdisk = raw[ramdisk_off:ramdisk_off + ramdisk_size]
    if len(ramdisk) != ramdisk_size:
        raise ValueError("ramdisk section is truncated")
    compression = "unknown"
    if ramdisk[:3] == b"\x1f\x8b\x08":
        decompressed = gzip.decompress(ramdisk)
        compression = "gzip"
    else:
        try:
            decompressed = lzma.decompress(ramdisk)
            compression = "lzma"
        except lzma.LZMAError as error:
            raise ValueError("ramdisk is neither gzip nor LZMA") from error
    if decompressed[:6] not in (b"070701", b"070702"):
        raise ValueError("decompressed ramdisk is not newc cpio")
    normalized = gzip.compress(decompressed, compresslevel=9, mtime=0)
    info = {
        "source_image": str(image_path.resolve()),
        "source_image_sha256": sha256(raw),
        "source_compression": compression,
        "uncompressed_size": len(decompressed),
        "uncompressed_sha256": sha256(decompressed),
        "ramdisk_size": len(normalized),
        "ramdisk_sha256": sha256(normalized),
    }
    return normalized, decompressed, info


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path, help="TWRP recovery.img to extract")
    parser.add_argument("--out", type=Path, required=True,
                        help="output gzip/newc ramdisk archive")
    parser.add_argument("--json-out", type=Path,
                        help="optional JSON metadata output")
    args = parser.parse_args(argv)
    try:
        normalized, _raw, info = extract_ramdisk(args.image)
        args.out.parent.mkdir(parents=True, exist_ok=True)
        tmp = args.out.with_name(args.out.name + ".part")
        tmp.write_bytes(normalized)
        tmp.replace(args.out)
        if args.json_out:
            args.json_out.parent.mkdir(parents=True, exist_ok=True)
            args.json_out.write_text(json.dumps(info, indent=2, sort_keys=True) + "\n")
        print(f"RAMDISK {args.out} size={len(normalized)} sha256={info['ramdisk_sha256']}")
        print(f"UNCOMPRESSED size={info['uncompressed_size']} sha256={info['uncompressed_sha256']}")
        return 0
    except (OSError, ValueError, lzma.LZMAError) as error:
        print(f"ERROR {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
