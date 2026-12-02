#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (c) 2026 Robby Czesany
"""lzop with a fixed header time, for a reproducible built-in initramfs.

The kernel compresses the initramfs with `cat cpio | $(KLZOP) -9`. lzop stores the
time of its input in the header; for a pipe that is the time of the build. Used as
KLZOP=scripts/lzop-fixed-mtime.py, this runs the real lzop with the same arguments,
then writes LZOP_MTIME (seconds since 1970, UTC) into the header and fixes the
header checksum. The compressed data is untouched."""
import os
import struct
import subprocess
import sys
import zlib

MAGIC = b"\x89LZO\x00\r\n\x1a\n"
F_H_CRC32 = 0x1000
F_H_FILTER = 0x800

mtime = int(os.environ["LZOP_MTIME"])
out = subprocess.run([os.environ.get("REAL_LZOP", "lzop")] + sys.argv[1:],
                     stdin=sys.stdin.buffer, stdout=subprocess.PIPE, check=True).stdout
d = bytearray(out)
if d[:9] != MAGIC:
    sys.exit("lzop-fixed-mtime: no lzop header")
p = 9
ver, = struct.unpack(">H", d[p:p + 2])
if ver < 0x0940:
    sys.exit("lzop-fixed-mtime: lzop header version %#x not handled" % ver)
p += 2 + 2 + 2 + 1 + 1          # version, lib version, version needed, method, level
flags, = struct.unpack(">I", d[p:p + 4])
p += 4
if flags & F_H_FILTER:
    p += 4
p += 4                          # mode
struct.pack_into(">II", d, p, mtime & 0xFFFFFFFF, mtime >> 32)
p += 8
p += 1 + d[p]                   # name
hdr = bytes(d[9:p])
chk = zlib.crc32(hdr) if flags & F_H_CRC32 else zlib.adler32(hdr)
struct.pack_into(">I", d, p, chk & 0xFFFFFFFF)
sys.stdout.buffer.write(bytes(d))
