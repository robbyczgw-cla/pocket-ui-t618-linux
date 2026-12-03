#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (c) 2026 Robby Czesany
#
# Builds the RG Rotate kernel of the pocket-ui OS alpha card from source and compares every
# result with what the card ships (expected/card.sha256):
#   KERNEL                      arm64 Image with ROCKNIX's initramfs built in
#   ums512-rg-rotate.dtb        the card's device tree (beebono's tree + the overlays in dts/, OVERLAYS below)
#   modules/7.1.0-rc1/          all in-tree modules and mali_kbase.ko, stripped as ROCKNIX ships them, and erofs.ko
#                               (configs/erofs.fragment, the one module the card adds to beebono's)
#
# Usage: scripts/build.sh --initramfs FILE.cpio | --initramfs-from KERNEL   [options]
#   --initramfs FILE.cpio    the initramfs to build in (newc cpio, uncompressed)
#   --initramfs-from KERNEL  cut it out of a shipped KERNEL first (scripts/extract-initramfs.py)
#   --work DIR               where the source trees are unpacked and built (default build/work).
#                            mali_kbase.ko records this path: it matches the card's only when DIR is
#                            ROCKNIX's build folder (README "Reproducibility").
#   --out DIR                results (default build/out)
#   --target-libc DIR        an aarch64 glibc with include/ and lib/ (default /usr/aarch64-linux-gnu,
#                            Debian/Ubuntu package libc6-dev-arm64-cross); only the kernel's
#                            "can the compiler link a program" probe uses it
#   --jobs N                 parallel jobs (default: nproc)
# Environment: JOBS, same as --jobs.
set -euo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
KV=464b3e7bf45bb300e190339977abba36c8078e1f        # beebono/linux-mainline-sprd
MV=3248d9d67ca16376e094bb73a0e1e54b153fc8a7        # beebono/mali_kbase
RV=2026.05.30                                      # wireless-regdb
KREL=7.1.0-rc1
SHIPPED_CPIO_SHA256=a0fff7d24a367c2ebee4228e6aee65055ef2368132b26b7900b4e693ba91eeee
# Build facts of the shipped KERNEL ("Linux version 7.1.0-rc1 (@8d05f28f7fef) (aarch64-rocknix-
# linux-gnu-gcc-15.2.0 (GCC) 15.2.0, GNU ld (GNU Binutils) 2.47.20260726) #1 SMP PREEMPT
# Tue Aug 18 10:57:15 UTC 2026") and the time in its initramfs lzop header.
BUILD_HOST=8d05f28f7fef
BUILD_TIMESTAMP="Tue Aug 18 10:57:15 UTC 2026"
INITRAMFS_LZOP_MTIME=1787050547                    # 2026-08-18 10:55:47 UTC

WORK=$REPO/build/work OUT=$REPO/build/out LIBC=/usr/aarch64-linux-gnu J=${JOBS:-$(nproc)}
CPIO= FROM=
while [ $# -gt 0 ]; do
  case $1 in
    --initramfs) CPIO=$2; shift 2 ;;
    --initramfs-from) FROM=$2; shift 2 ;;
    --work) WORK=$2; shift 2 ;;
    --out) OUT=$2; shift 2 ;;
    --target-libc) LIBC=$2; shift 2 ;;
    --jobs) J=$2; shift 2 ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done
die() { echo "build.sh: $*" >&2; exit 1; }
[ -n "$CPIO$FROM" ] || die "give --initramfs FILE.cpio or --initramfs-from KERNEL (README: \"The initramfs\")"
DL=$REPO/build/dl TOOLS=$REPO/build/bin
mkdir -p "$WORK" "$OUT" "$DL" "$TOOLS"
WORK=$(cd "$WORK" && pwd -P) OUT=$(cd "$OUT" && pwd -P) REPO=$(cd "$REPO" && pwd -P)
inside() { case "$1/" in "$2"/*) return 0 ;; esac; return 1; }   # $1 is $2 or below it
inside "$REPO" "$OUT" && die "--out must not contain the repository"
inside "$OUT" "$WORK" || inside "$WORK" "$OUT" && die "--out and --work must not contain each other"
inside "$OUT" "$REPO" && ! inside "$OUT" "$REPO/build" && die "--out inside the repository must be below build/"
[ -d "$LIBC" ] && LIBC=$(cd "$LIBC" && pwd)

# ---- host checks ---------------------------------------------------------------------------
export PATH=$REPO/build/toolchain/bin:$PATH
CC=aarch64-rocknix-linux-gnu-gcc-15.2.0
command -v $CC >/dev/null || JOBS=$J "$REPO/scripts/build-toolchain.sh"
command -v $CC >/dev/null || die "$CC not found"
# the exact compiler and linker of the shipped KERNEL
[ "$($CC --version | head -1)" = "aarch64-rocknix-linux-gnu-gcc-15.2.0 (GCC) 15.2.0" ] || die "$CC is not GCC 15.2.0"
[ "$(aarch64-rocknix-linux-gnu-ld --version | head -1)" = "GNU ld (GNU Binutils) 2.47.20260726" ] || die "aarch64-rocknix-linux-gnu-ld is not binutils 2.47"
[ -f "$($CC -print-libgcc-file-name)" ] || die "$CC has no libgcc.a (incomplete toolchain)"
for t in bc bison flex lzop openssl perl python3 cpio curl make; do
  command -v $t >/dev/null || die "missing host tool: $t"
done
# The shipped config was made on a host with OpenSSL >= 3.5 (CONFIG_OPENSSL_SUPPORTS_ML_DSA=y)
# and a compiler that can link a program (CONFIG_CC_CAN_LINK=y); other hosts change .config.
openssl list -key-managers 2>/dev/null | grep -q ML-DSA-87 || die "OpenSSL >= 3.5 needed (ML-DSA-87)"
[ -f "$LIBC/include/stdio.h" ] && [ -f "$LIBC/lib/libc.a" ] || die "no aarch64 glibc at $LIBC (--target-libc)"
# The version banner of the shipped KERNEL: an empty user name (whoami), and the build time that
# the kernel's final banner takes from `date` without arguments. KBUILD_BUILD_VERSION and
# KBUILD_BUILD_TIMESTAMP stay unset: the original build did not set them, so init/version.o has
# the short banner "# SMP PREEMPT " and only the final one gets "#1" and the time.
REAL_DATE=$(command -v date)
printf '#!/bin/sh\necho\n' > "$TOOLS/whoami"
printf '#!/bin/sh\n[ $# -eq 0 ] && { echo "%s"; exit 0; }\nexec %s "$@"\n' "$BUILD_TIMESTAMP" "$REAL_DATE" > "$TOOLS/date"
chmod +x "$TOOLS/whoami" "$TOOLS/date"

# ---- sources -------------------------------------------------------------------------------
fetch() { # file url sha256
  if [ ! -f "$DL/$1" ]; then curl -fsSL --retry 3 -o "$DL/$1.part" "$2"; mv "$DL/$1.part" "$DL/$1"; fi
  echo "$3  $DL/$1" | sha256sum -c --quiet || die "$1: wrong sha256"
}
fetch linux-$KV.tar.gz https://github.com/beebono/linux-mainline-sprd/archive/$KV.tar.gz \
  a60f023990f9f44c129d770b8c41774c28aa57269ff6f1e60c9ecf8f3f36b2d3
fetch mali-bifrost-$MV.tar.gz https://github.com/beebono/mali_kbase/archive/$MV.tar.gz \
  ee034167d66e0e3829f1552189677c304916cd39ea32e11861981ea4933ff1d1
fetch wireless-regdb-$RV.tar.xz https://www.kernel.org/pub/software/network/wireless-regdb/wireless-regdb-$RV.tar.xz \
  8a27bfc081bafed8c24dd70fab0d96f098e5a0bfcd08d3da672595f225ab8993

S=$WORK/linux-$KV M=$WORK/mali-bifrost-$MV
rm -rf "$S" "$M"
umask 022
tar -xzf "$DL/linux-$KV.tar.gz" -C "$WORK" && mv "$WORK/linux-mainline-sprd-$KV" "$S"
tar -xzf "$DL/mali-bifrost-$MV.tar.gz" -C "$WORK" && mv "$WORK/mali_kbase-$MV" "$M"
cp "$REPO/mali/Makefile" "$M/Makefile"      # ROCKNIX's mali-bifrost/sources/Makefile, copied in the same way
while read -r p; do
  case $p in ''|'#'*) continue ;; esac
  echo "patch $p"
  patch -d "$S" -p1 -s --no-backup-if-mismatch < "$REPO/patches/$p"
done < "$REPO/patches/series"
cp "$REPO/configs/rgrotate_defconfig" "$S/.config"
mkdir -p "$S/external-firmware"
tar -xJf "$DL/wireless-regdb-$RV.tar.xz" -C "$WORK"
cp "$WORK/wireless-regdb-$RV/regulatory.db" "$WORK/wireless-regdb-$RV/regulatory.db.p7s" "$S/external-firmware/"
if [ -n "$FROM" ]; then python3 -I "$REPO/scripts/extract-initramfs.py" "$FROM" "$S/initramfs.cpio"
else cp "$CPIO" "$S/initramfs.cpio"; fi
[ "$(sha256sum < "$S/initramfs.cpio" | cut -d' ' -f1)" = $SHIPPED_CPIO_SHA256 ] ||
  echo "note: this initramfs is not the shipped one, so KERNEL will differ from the card's"

# ---- build ---------------------------------------------------------------------------------
unset MAKEFLAGS MFLAGS MAKEOVERRIDES MAKELEVEL
export LC_ALL=C TZ=UTC PATH=$TOOLS:$PATH
export KBUILD_BUILD_USER= KBUILD_BUILD_HOST=$BUILD_HOST
unset KBUILD_BUILD_VERSION KBUILD_BUILD_TIMESTAMP
export LZOP_MTIME=$INITRAMFS_LZOP_MTIME REAL_LZOP=$(command -v lzop)
MK=(make ARCH=arm64 CROSS_COMPILE=aarch64-rocknix-linux-gnu- CC=$CC -j"$J"
    # .config keeps ROCKNIX's CONFIG_INITRAMFS_SOURCE (it is built into the KERNEL as text);
    # the build reads the initramfs from this file instead
    CONFIG_INITRAMFS_SOURCE=initramfs.cpio
    KLZOP="$REPO/scripts/lzop-fixed-mtime.py"
    # only for Kconfig's link probe (CONFIG_CC_CAN_LINK), never for kernel code
    USERCFLAGS="-isystem $LIBC/include" USERLDFLAGS="-B$LIBC/lib/ -L$LIBC/lib -static"
    # keep pahole and rustc out, as on the original build host (CONFIG_PAHOLE_VERSION=0, CONFIG_RUSTC_VERSION=0)
    PAHOLE=pahole-not-used RUSTC=rustc-not-used)
echo "building Image, modules and the device tree in $S"
DTC_FLAGS=-@ "${MK[@]}" -C "$S" Image modules sprd/ums512-rg-rotate.dtb > "$WORK/make.log" 2>&1 ||
  { tail -40 "$WORK/make.log"; die "kernel build failed (log: $WORK/make.log)"; }
cmp -s "$S/.config" "$REPO/configs/rgrotate_defconfig" ||
  { diff "$REPO/configs/rgrotate_defconfig" "$S/.config" | head || true; die ".config changed during the build (host probes, see README)"; }
echo "building mali_kbase in $M"
"${MK[@]}" KDIR="$S" -C "$M" CONFIG_MALI_MIDGARD=m CONFIG_MALI_PLATFORM_NAME=devicetree \
  CONFIG_MALI_REAL_HW=y CONFIG_MALI_DEVFREQ=y CONFIG_MALI_GATOR_SUPPORT=y > "$WORK/make-mali.log" 2>&1 ||
  { tail -40 "$WORK/make-mali.log"; die "mali_kbase build failed (log: $WORK/make-mali.log)"; }

# ---- results -------------------------------------------------------------------------------
# only what this script writes; anything else in --out stays
rm -rf "$OUT/KERNEL" "$OUT/ums512-rg-rotate.dtb" "$OUT/ums512-rg-rotate.beebono.dtb" "$OUT/modules" "$OUT/SHA256SUMS"
rm -rf "$WORK/mod"; mkdir -p "$OUT/modules"
cp "$S/arch/arm64/boot/Image" "$OUT/KERNEL"
cp "$S/arch/arm64/boot/dts/sprd/ums512-rg-rotate.dtb" "$OUT/ums512-rg-rotate.beebono.dtb"
# the card's tree: beebono's + the overlays in dts/, applied in this order
OVERLAYS=(rgrotate-joypad-pulls rgrotate-memory rgrotate-touch-irq rgrotate-key-debounce rgrotate-hall-eic rgrotate-thermal-trips rgrotate-display-clks)
DTBOS=()
for o in "${OVERLAYS[@]}"; do
  "$S/scripts/dtc/dtc" -q -@ -I dts -O dtb -o "$WORK/$o.dtbo" "$REPO/dts/$o.dtso"
  DTBOS+=("$WORK/$o.dtbo")
done
"$S/scripts/dtc/fdtoverlay" -i "$OUT/ums512-rg-rotate.beebono.dtb" -o "$OUT/ums512-rg-rotate.dtb" "${DTBOS[@]}"
"${MK[@]}" -C "$S" INSTALL_MOD_PATH="$WORK/mod" DEPMOD=true modules_install > "$WORK/make-install.log" 2>&1
rm -rf "$WORK/mod/lib/modules/$KREL/build" "$WORK/mod/lib/modules/$KREL/source"
mkdir -p "$WORK/mod/lib/modules/$KREL/mali-bifrost"
cp "$M/product/kernel/drivers/gpu/arm/midgard/mali_kbase.ko" "$WORK/mod/lib/modules/$KREL/mali-bifrost/"
find "$WORK/mod/lib/modules/$KREL" -name '*.ko' -exec aarch64-rocknix-linux-gnu-strip --strip-debug {} +
mv "$WORK/mod/lib/modules/$KREL" "$OUT/modules/"
# erofs.ko (configs/erofs.fragment): the one module the card carries beyond beebono's config. Built after everything above with
# only the fragment's options added (olddefconfig must change nothing else), then the config is put back.
echo "building erofs.ko (configs/erofs.fragment)"
cp "$S/.config" "$WORK/config.card"
while read -r l; do
  case $l in
    CONFIG_*=m) "$S/scripts/config" --file "$S/.config" --module "${l%%=*}" ;;
    "# CONFIG_"*" is not set") n=${l#\# }; "$S/scripts/config" --file "$S/.config" --disable "${n%% *}" ;;
  esac
done < "$REPO/configs/erofs.fragment"
"${MK[@]}" -C "$S" olddefconfig > "$WORK/make-erofs.log" 2>&1 || die "erofs: olddefconfig failed"
other=$(diff <(grep -v -E '^(# )?CONFIG_(EROFS_|XZ_DEC_MICROLZMA)' "$WORK/config.card") <(grep -v -E '^(# )?CONFIG_(EROFS_|XZ_DEC_MICROLZMA)' "$S/.config") | grep -c '^[<>]' || true)
[ "$other" = 0 ] || die "erofs: olddefconfig changed $other lines outside EROFS"
"${MK[@]}" -C "$S" modules_prepare >> "$WORK/make-erofs.log" 2>&1 && "${MK[@]}" -C "$S" M=fs/erofs modules >> "$WORK/make-erofs.log" 2>&1 ||
  { tail -40 "$WORK/make-erofs.log"; die "erofs build failed (log: $WORK/make-erofs.log)"; }
mkdir -p "$OUT/modules/$KREL/kernel/fs/erofs"
cp "$S/fs/erofs/erofs.ko" "$OUT/modules/$KREL/kernel/fs/erofs/erofs.ko"
aarch64-rocknix-linux-gnu-strip --strip-debug "$OUT/modules/$KREL/kernel/fs/erofs/erofs.ko"
cp "$WORK/config.card" "$S/.config"
# modules.order is made by modules_install in Kbuild order; ROCKNIX's SYSTEM has its own (packaging
# order, with mali_kbase), so it is left out, like the depmod index files ROCKNIX makes for SYSTEM.
rm -f "$OUT/modules/$KREL/modules.order"
(cd "$OUT" && find KERNEL ums512-rg-rotate.dtb ums512-rg-rotate.beebono.dtb modules -type f | LC_ALL=C sort | xargs sha256sum > SHA256SUMS)

# ---- compare with the card ----------------------------------------------------------------
same=0; differ=0; missing=0
while read -r sum file; do
  if [ ! -f "$OUT/$file" ]; then missing=$((missing + 1)); echo "missing  $file"
  elif [ "$(sha256sum < "$OUT/$file" | cut -d' ' -f1)" = "$sum" ]; then same=$((same + 1))
  else differ=$((differ + 1)); echo "DIFFERS  $file"; fi
done < "$REPO/expected/card.sha256"
extra=$(cd "$OUT" && sed 's/^[0-9a-f]*  //' SHA256SUMS | LC_ALL=C sort | comm -23 - <(sed 's/^[0-9a-f]*  //' "$REPO/expected/card.sha256" | LC_ALL=C sort))
[ -z "$extra" ] || echo "$extra" | sed 's/^/EXTRA    /'
echo "compared with the card (expected/card.sha256): $same byte-identical, $differ differ, $missing missing, $(printf '%s' "$extra" | grep -c . || true) extra"
echo "results: $OUT (SHA256SUMS)"
[ $differ -eq 0 ] && [ $missing -eq 0 ] && [ -z "$extra" ]
