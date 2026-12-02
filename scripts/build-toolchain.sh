#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (c) 2026 Robby Czesany
#
# Builds the cross compiler the shipped kernel was built with:
#   aarch64-rocknix-linux-gnu-gcc-15.2.0 (GCC) 15.2.0
#   GNU ld (GNU Binutils) 2.47.20260726   (the version string of the binutils 2.47 release)
# configured like ROCKNIX's gcc and binutils packages for the T618 (Cortex-A75/A55, so
# --with-arch=armv8.2-a+crc+crypto). Only the C compiler and libgcc are built, which is all a
# kernel build needs. The sources are the release tarballs from ftp.gnu.org, checked by hash.
#
# Usage: scripts/build-toolchain.sh [PREFIX]     (default: build/toolchain)
# Then:  export PATH=PREFIX/bin:$PATH
set -euo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
PREFIX=${1:-$REPO/build/toolchain}
DL=$REPO/build/dl
W=$REPO/build/toolchain-work
T=aarch64-rocknix-linux-gnu
J=${JOBS:-$(nproc)}
mkdir -p "$DL" "$W" "$PREFIX"
PREFIX=$(cd "$PREFIX" && pwd)

fetch() { # url sha256
  local f=$DL/${1##*/}
  if [ ! -f "$f" ]; then curl -fsSL --retry 3 -o "$f.part" "$1"; mv "$f.part" "$f"; fi
  echo "$2  $f" | sha256sum -c --quiet
}
fetch https://ftp.gnu.org/gnu/binutils/binutils-2.47.tar.xz \
  154ab23b60070e8f27013c22977f1129425d67d1e8acd6e13010e617811e4cff
fetch https://ftp.gnu.org/gnu/gcc/gcc-15.2.0/gcc-15.2.0.tar.xz \
  438fd996826b0c82485a29da03a72d71d6e3541a83ec702df4271f6fe025d24e

export LC_ALL=C
cd "$W"
if [ ! -x "$PREFIX/bin/$T-ld" ]; then
  rm -rf binutils-2.47 bu-build
  tar -xf "$DL/binutils-2.47.tar.xz"
  mkdir bu-build && cd bu-build
  ../binutils-2.47/configure --prefix="$PREFIX" --target=$T --disable-multilib --disable-nls \
    --disable-werror --disable-gdb --disable-gdbserver --disable-sim --disable-gprofng \
    --enable-ld=default --enable-gold --enable-plugins --enable-lto --with-sysroot=/ >/dev/null
  make -j"$J" >/dev/null
  make install >/dev/null
  cd .. && rm -rf binutils-2.47 bu-build
fi
export PATH=$PREFIX/bin:$PATH
if [ ! -x "$PREFIX/bin/$T-gcc-15.2.0" ]; then
  rm -rf gcc-15.2.0 gcc-build
  tar -xf "$DL/gcc-15.2.0.tar.xz"
  # GMP, MPFR, MPC and ISL in the versions gcc 15.2.0 names (the script checks their hashes)
  (cd gcc-15.2.0 && ./contrib/download_prerequisites >/dev/null)
  mkdir gcc-build && cd gcc-build
  ../gcc-15.2.0/configure --prefix="$PREFIX" --target=$T \
    --with-gnu-as --with-gnu-ld --enable-plugin --enable-lto --enable-ld=default \
    --with-linker-hash-style=gnu --disable-multilib --disable-nls --enable-checking=release \
    --without-ppl --without-cloog --disable-libada --disable-libmudflap --disable-libitm \
    --disable-libquadmath --disable-libgomp --disable-libmpx --disable-libssp --enable-__cxa_atexit \
    --disable-decimal-float --disable-gcov --enable-languages=c --disable-libatomic \
    --disable-libsanitizer --disable-shared --disable-threads --without-headers --with-newlib \
    --with-abi=lp64 --with-arch=armv8.2-a+crc+crypto >/dev/null
  make -j"$J" all-gcc all-target-libgcc >/dev/null
  make install-gcc install-target-libgcc >/dev/null
  cd .. && rm -rf gcc-15.2.0 gcc-build
fi
# a half-finished earlier run leaves files behind: check what is installed, not just that it exists
[ "$("$PREFIX/bin/$T-gcc-15.2.0" --version | head -1)" = "$T-gcc-15.2.0 (GCC) 15.2.0" ] &&
  [ "$("$PREFIX/bin/$T-ld" --version | head -1)" = "GNU ld (GNU Binutils) 2.47.20260726" ] &&
  [ -f "$PREFIX/lib/gcc/$T/15.2.0/libgcc.a" ] ||
  { echo "build-toolchain.sh: $PREFIX is incomplete; remove it and run again" >&2; exit 1; }
"$PREFIX/bin/$T-gcc-15.2.0" --version | head -1
"$PREFIX/bin/$T-ld" --version | head -1
echo "toolchain ready: export PATH=$PREFIX/bin:\$PATH"
