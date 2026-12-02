#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (c) 2026 Robby Czesany
"""Cut the built-in initramfs out of an arm64 kernel Image whose initramfs was
compressed with lzop (CONFIG_INITRAMFS_COMPRESSION_LZO), and decode it with
liblzo2 via ctypes (no lzop binary needed).

Usage: extract-initramfs.py KERNEL OUT.cpio
Tries every lzop magic in KERNEL (the first hits are the decompressor's own
tables) and keeps the first stream that decodes to a newc cpio."""
import ctypes
import struct
import sys

MAGIC = b"\x89LZO\x00\r\n\x1a\n"
lzo = ctypes.CDLL("liblzo2.so.2")


def decode(d, p):
    assert d[p:p + 9] == MAGIC
    p += 9
    ver, _libver = struct.unpack(">HH", d[p:p + 4])
    p += 4
    if ver < 0x0900:
        raise ValueError("not an lzop header")
    if ver >= 0x0940:
        p += 2  # version needed to extract
    p += 1  # method
    if ver >= 0x0940:
        p += 1  # level
    flags, = struct.unpack(">I", d[p:p + 4])
    p += 4
    if flags & 0x800:
        p += 4  # filter
    p += 8  # mode, mtime_low
    if ver >= 0x0940:
        p += 4  # mtime_high
    p += 1 + d[p]  # name
    p += 4  # header checksum
    if flags & 0x40:
        el, = struct.unpack(">I", d[p:p + 4])
        p += 4 + el + 4
    out = bytearray()
    while True:
        dl, = struct.unpack(">I", d[p:p + 4])
        p += 4
        if dl == 0:
            return bytes(out)
        sl, = struct.unpack(">I", d[p:p + 4])
        p += 4
        if dl > 64 * 1024 * 1024 or sl > dl or p + sl > len(d):
            raise ValueError("implausible lzop block")
        p += 4 * ((1 if flags & 0x1 else 0) + (1 if flags & 0x100 else 0))
        if sl < dl:
            p += 4 * ((1 if flags & 0x2 else 0) + (1 if flags & 0x200 else 0))
            dst = ctypes.create_string_buffer(dl)
            n = ctypes.c_size_t(dl)
            r = lzo.lzo1x_decompress_safe(d[p:p + sl], ctypes.c_size_t(sl),
                                          dst, ctypes.byref(n), None)
            if r != 0 or n.value != dl:
                raise ValueError("lzo error %d" % r)
            out += dst.raw[:dl]
        else:
            out += d[p:p + sl]
        p += sl


def newc_ok(data):
    """True if data is a complete newc cpio archive ending in TRAILER!!!."""
    p = 0
    while p + 110 <= len(data):
        if data[p:p + 6] not in (b"070701", b"070702"):
            return False
        try:
            fsize = int(data[p + 54:p + 62], 16)
            nsize = int(data[p + 94:p + 102], 16)
        except ValueError:
            return False
        if nsize < 1 or data[p + 110 + nsize - 1:p + 110 + nsize] != b"\0":
            return False
        name = data[p + 110:p + 110 + nsize - 1]
        p = (p + 110 + nsize + 3) & ~3
        p = (p + fsize + 3) & ~3
        if name == b"TRAILER!!!":
            return p <= len(data) + 3
    return False


d = open(sys.argv[1], "rb").read()
p = d.find(MAGIC)
while p != -1:
    try:
        data = decode(d, p)
        if newc_ok(data):
            open(sys.argv[2], "wb").write(data)
            print("initramfs lzop stream at offset %d, %d bytes" % (p, len(data)))
            sys.exit(0)
    except (ValueError, IndexError, MemoryError, struct.error):
        pass
    p = d.find(MAGIC, p + 1)
sys.exit("no lzop-compressed cpio found")
