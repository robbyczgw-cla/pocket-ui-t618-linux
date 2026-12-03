# pocket-ui OS Linux Kernel for Anbernic RG Rotate (Unisoc T618 / UMS512)

> **Pre-alpha test build, use at your own risk: no warranty, and no responsibility for damage, lost data or a reflash. Back up your games and saves first.** This kernel is free software under the GNU General Public License v2.0 and is distributed WITHOUT ANY WARRANTY; see [LICENSE](LICENSE).

pocket-ui OS for the RG Rotate runs on beebono's Linux port for the T618. This repository holds the exact kernel source of our card, the few changes we add on top (a D-pad pull-up fix, and thwonp's newer Wi-Fi driver backported to 7.1 with a few extra patches from our RG556 work), and a script that rebuilds it byte for byte. Thanks to beebono and thwonp.

This repository contains the complete GPL-2.0 source and reproducible build scripts for the Linux kernel on the **pocket-ui OS** pre-alpha card for the **Anbernic RG Rotate** (Unisoc T618 / UMS512). It includes the patch series, kernel configuration, device tree overlay, and a build script that rebuilds the kernel, device tree, and all modules, then verifies each file against the card.

It builds **beebono's ROCKNIX T618 kernel** using the exact setup from beebono's ROCKNIX release `beta-20260818`, with three pocket-ui additions: a device tree overlay that gives every gamepad button pin the pull-up configuration stock Android uses, a device tree overlay that keeps the last DRAM page out of Linux's hands, and four Wi-Fi modules rebuilt with newer Wi-Fi driver code (patches `0012`-`0021`).

## What Is on the Card

| File on the card | What it is | Built from |
| :--- | :--- | :--- |
| `KERNEL` (FAT partition) | Arm64 `Image`, Linux `7.1.0-rc1`, with ROCKNIX's initramfs built in | `beebono/linux-mainline-sprd` + `patches/series` + `configs/rgrotate_defconfig` |
| `device_trees/ums512-rg-rotate.dtb` (FAT partition) | RG Rotate device tree | beebono's tree from the same source, plus `dts/rgrotate-joypad-pulls.dtso` and `dts/rgrotate-memory.dtso` |
| `usr/lib/kernel-overlays/base/lib/modules/7.1.0-rc1/` (in `SYSTEM`) | 298 in-tree modules, `mali-bifrost/mali_kbase.ko` and `kernel/fs/erofs/erofs.ko` | Same tree; `wcn_bsp.ko`, `sc23xx_wlan.ko`, `sc23xx_wlan_sdio.ko`, and `sc23xx_wlan_sipc.ko` with the Wi-Fi patches; `btsprdsdio.ko` with patch `0022`; `sprd-audcp-boot.ko` with patches `0023`-`0024`; `mali_kbase.ko` from `beebono/mali_kbase`; `erofs.ko` with `configs/erofs.fragment` |

`expected/card.sha256` lists the SHA-256 checksum of each shipped file.

## Base Kernel Version

- **Kernel tree**: [`beebono/linux-mainline-sprd`](https://github.com/beebono/linux-mainline-sprd) commit `464b3e7bf45bb300e190339977abba36c8078e1f` (Linux 7.1.0-rc1 with Unisoc UMS512 support and the RG Rotate device tree). `scripts/build.sh` downloads GitHub's archive of that commit (SHA-256 `a60f023990f9f44c129d770b8c41774c28aa57269ff6f1e60c9ecf8f3f36b2d3`).
- **Patch series**: 24 patches in `patches/series`: `0001`-`0011` match beebono's ROCKNIX build (8 from ROCKNIX's `linux` package and 3 RG Rotate patches from beebono), `0012`-`0021` are the Wi-Fi backport `0022` is the Bluetooth power-off fix and `0023`-`0024` the audio DSP boot fix (all below). Each carries an `Origin:` trailer; see [CREDITS.md](CREDITS.md).
- **Configuration**: `configs/rgrotate_defconfig` matches the configuration built into the shipped `KERNEL` (`/proc/config.gz`) byte for byte.
- **EROFS module**: beebono's configuration has no EROFS, but the handheld's stock Android keeps its vendor partition as EROFS, and the card's first start reads the Wi-Fi and Bluetooth settings files from it. `configs/erofs.fragment` lists the only options added for `erofs.ko`; `scripts/build.sh` builds that one module after everything else, so `KERNEL` and the other modules stay unchanged.
- **GPU driver**: [`beebono/mali_kbase`](https://github.com/beebono/mali_kbase) commit `3248d9d67ca16376e094bb73a0e1e54b153fc8a7` (Arm Mali Bifrost r54p2), built the same way as ROCKNIX's `mali-bifrost` package.
- **Release string**: `Linux version 7.1.0-rc1 (@8d05f28f7fef) (aarch64-rocknix-linux-gnu-gcc-15.2.0 (GCC) 15.2.0, GNU ld (GNU Binutils) 2.47.20260726) #1 SMP PREEMPT Tue Aug 18 10:57:15 UTC 2026`

## Gamepad Pull-Up Overlay

Without this overlay, D-pad LEFT, D-pad RIGHT, A, X, and SELECT have no pull-up at all, and START has one only during sleep. On those lines, pressing D-pad LEFT causes D-pad RIGHT to fire for 40 to 70 ms. `dts/rgrotate-joypad-pulls.dtso` gives every gamepad button pin the same configuration stock Android uses: a 20k pull-up, and an input with pull-up during sleep (except D-pad LEFT, which has no sleep pull-up, matching stock). The card's `ums512-rg-rotate.dtb` is beebono's device tree with this overlay applied via `fdtoverlay`; nothing else in the tree changes.

## DRAM Size Overlay

beebono's tree declares `0xc0000000` bytes of DRAM at `0x80000000`; stock Android declares `0xbffff000`, one 4 KiB page less. That last page (`0x13ffff000`) is not spare: something outside Linux writes it, and handing it to the page allocator gives rare, page-sized data corruption (files read or written with a 4 KiB block of zeros). `dts/rgrotate-memory.dtso` sets the memory node to `0xbffff000`, the same change as crackerjacques' commit `a44c9e3b14` in `thwonp/linux-mainline-sprd` ("arm64: dts: sprd: rg-rotate: do not claim the last DRAM page"). The U-Boot in this boot chain passes the memory node to Linux unchanged. On the card, `dmesg` then reports `Memory: .../3145724K` instead of `3145728K`.

## The Wi-Fi Backport

Patches `0012`-`0021` change only `drivers/net/wireless/unisoc` and `drivers/net/wireless/sprdwcn`, which build as modules, so `KERNEL` stays beebono's byte for byte. `0012` brings the Wi-Fi driver changes of `thwonp/linux-mainline-sprd` (Linux 7.2) to this 7.1 tree; `0013`-`0021` are pocket-ui's Wi-Fi patches from the RG556 kernel, which uses the same SC2355 driver (TCP ACK filtering, receive through threaded NAPI with GRO, batched transmit without a copy, and more).

## The Bluetooth Power-Off Fix

On beebono's tree nothing tells the Bluetooth firmware that Bluetooth is going down, so every power-off waits out a 30 s timeout while holding the WCN power lock (Wi-Fi start/stop waits too), and the Bluetooth RAM stays powered. Patch `0022` is thwonp's commit `e718956edd` from `thwonp/linux-mainline-sprd` (`rotate-fixes`), unchanged: it sends the firmware's own "Bluetooth off" command on shutdown and reruns the setup on every power-on (`HCI_QUIRK_NON_PERSISTENT_SETUP`). It changes only `drivers/bluetooth/btsprd_hci.c`, built into `btsprdsdio.ko`; `KERNEL` and every other module stay the same.

## The Audio DSP Boot Fix

`sprd-audcp-boot.ko` releases the audio subsystem (AUDCP) and registers its power domain right away. The subsystem only powers up on a wake event, so a consumer of the AGCP bus that probes the moment the domain appears (the AGCP DMA controller, on another CPU) can write its clock gates too early, which raises an SError. A busy boot console used to hide the race. Patches `0023` and `0024` are Noxwell's commits `8a03a4c613` and `f707b6e24c` from `beebono/linux-mainline-sprd`, unchanged: the module wakes the subsystem the vendor way (`agdsp_access_enable()`, a built-in export in this kernel), keeps that vote, and waits until the PMU reports it up before registering the domain. Only `sprd-audcp-boot.ko` changes; `KERNEL` and every other module stay the same.

## Building from Source

### Prerequisites (Debian 13 "trixie")

```sh
sudo apt-get install build-essential bc bison flex libssl-dev libelf-dev lzop openssl perl \
    python3 cpio curl wget ca-certificates xz-utils bzip2 m4 libc6-dev-arm64-cross
```

Three host details affect the generated kernel configuration, so the build host needs to match them (otherwise `.config` changes and `scripts/build.sh` stops):

- OpenSSL 3.5 or newer (`CONFIG_OPENSSL_SUPPORTS_ML_DSA=y`), included in Debian 13.
- An aarch64 C library (`libc6-dev-arm64-cross`) for the compiler's link test (`CONFIG_CC_CAN_LINK=y`); it is used only for that check.
- No `pahole` and no `rustc` (`CONFIG_PAHOLE_VERSION=0`, `CONFIG_RUSTC_VERSION=0`); `scripts/build.sh` hides both automatically.

### Toolchain

The kernel is built with **GCC 15.2.0** and **GNU Binutils 2.47**, using ROCKNIX's T618 target settings (`aarch64-rocknix-linux-gnu`, `--with-arch=armv8.2-a+crc+crypto`). `scripts/build-toolchain.sh` builds this exact toolchain into `build/toolchain/` from the official GNU release tarballs (verified by SHA-256), and `scripts/build.sh` runs it automatically if a matching compiler is not already installed. Building the toolchain takes about 20 minutes on 6 cores.

### The Initramfs

The shipped `KERNEL` embeds ROCKNIX's initramfs. Because beebono's ROCKNIX build creates it from userspace packages (BusyBox, the GNU C library, util-linux, e2fsprogs, and others), this repository takes it as an input rather than building it. Pass `scripts/build.sh` either a cpio file or a shipped `KERNEL` to extract it from:

```sh
# from the KERNEL file on the card's FAT partition (or in beebono's release image)
./scripts/build.sh --initramfs-from /path/to/KERNEL

# or from a cpio file
./scripts/build.sh --initramfs initramfs.cpio
```

Full sources for everything in the initramfs are included in the card's source bundle alongside the image download, and their build recipes live in [`beebono/distribution`](https://github.com/beebono/distribution) at commit `5b15a0c695f795e4dbf347ea246d8cbd31bf8769`.

### Build

```sh
./scripts/build.sh --initramfs-from /path/to/KERNEL
```

To make `mali_kbase.ko` and `erofs.ko` byte-identical as well, build in the same directory path ROCKNIX's CI used (that path is embedded in both modules). The easiest way is with a container, matching our own verification:

```sh
docker run --rm -v "$PWD":/src -v /path/to/KERNEL:/in/KERNEL:ro \
  -v "$PWD/build/rocknix":/home/runner/work/distribution/distribution/build.ROCKNIX-T618.aarch64/build \
  debian:trixie-slim bash -c 'apt-get update && apt-get install -y --no-install-recommends build-essential bc bison flex \
    libssl-dev libelf-dev lzop openssl perl python3 cpio curl wget ca-certificates xz-utils bzip2 m4 \
    libc6-dev-arm64-cross && cd /src && ./scripts/build.sh --initramfs-from /in/KERNEL \
    --work /home/runner/work/distribution/distribution/build.ROCKNIX-T618.aarch64/build'
```

The script downloads and verifies the kernel tree, `mali_kbase`, and `wireless-regdb` 2026.05.30 (each SHA-256 is checked by the script), applies `patches/series`, builds `Image`, all in-tree modules, and the device tree, applies the overlay, builds `mali_kbase.ko`, strips the modules with `strip --strip-debug` just as ROCKNIX does, and writes everything to `build/out/`:

```
build/out/KERNEL
build/out/ums512-rg-rotate.dtb            (the card's tree)
build/out/ums512-rg-rotate.beebono.dtb    (beebono's tree, without the overlays)
build/out/modules/7.1.0-rc1/...
build/out/SHA256SUMS
```

At the end, it compares every output file against `expected/card.sha256` and reports how many match byte for byte.

Useful options: `--work DIR` (build directory, default `build/work`), `--out DIR` (output directory, default `build/out`; only the files listed above are replaced), `--target-libc DIR`, and `--jobs N`.

## Reproducibility

Verified in a clean `debian:trixie-slim` container using the command above, starting from a fresh checkout of this repository:

- **`KERNEL`**: byte-identical to the card's `KERNEL` (SHA-256 `4d80a6897df2eecbe092f693b5ae67a3f02aa5f7a2096a312e3491499a6873a3`, which is also the `KERNEL` from beebono's release image).
- **`ums512-rg-rotate.dtb`**: byte-identical to the card's device tree, and the tree before the overlays (`ums512-rg-rotate.beebono.dtb`) is byte-identical to beebono's.
- **Modules**: all 299 modules are byte-identical (298 in-tree modules after `strip --strip-debug`, plus `mali_kbase.ko` when built in ROCKNIX's CI directory). Built in another directory, `mali_kbase.ko` differs only in the source paths it embeds.
- **`modules.builtin`, `modules.builtin.modinfo`**: byte-identical.
- **Not compared**: `modules.order` (ROCKNIX writes its own in packaging order, including `mali_kbase`) and the `depmod` index files, which ROCKNIX generates when assembling `SYSTEM`.

Alongside the same compiler and configuration, three details make this reproducible:

- `.config` stays identical to the configuration built into `KERNEL`, including ROCKNIX's `CONFIG_INITRAMFS_SOURCE` value; the build passes `initramfs.cpio` via a `make` command-line override.
- The initramfs is compressed with `lzop -9` as before, and `scripts/lzop-fixed-mtime.py` writes the original build timestamp into the lzop header (the compressed data comes directly from `lzop`).
- The version banner uses the original host name, an empty user name, build number 1, and the original build timestamp.

The verified run used Debian 13's lzop 1.04 (LZO 2.10) and gzip 1.13. If your result differs, check the compiler banner first (`aarch64-rocknix-linux-gnu-gcc-15.2.0 --version`), then verify that `.config` did not change (`scripts/build.sh` stops if it does).

## How the Card Uses It

The card's FAT partition (labeled `ROCKNIX`) holds `KERNEL` and `device_trees/ums512-rg-rotate.dtb`, both referenced by beebono's unchanged `extlinux/extlinux.conf`. The modules live inside the `SYSTEM` squashfs image on the same partition under `usr/lib/kernel-overlays/base/lib/modules/7.1.0-rc1/`.

## Required Runtime Firmware (Not Included)

No proprietary Unisoc firmware files are included in this repository or on the card. At runtime, the drivers load the files already present in every RG Rotate's internal storage (the pocket-ui card copies them read-only on its second boot):

- **Audio DSP**: `agdsp.bin`
- **Power firmware**: `sprd/pm_sys.bin`
- **Wi-Fi and Bluetooth modem and config**: `wcnmodem.bin`, `sprd/wifi_board_config.ini`, `sprd/bt_configure_pskey.ini`, and `sprd/bt_configure_rf.ini`

The Wi-Fi regulatory database is not one of them: it comes from upstream `wireless-regdb` and is built into `KERNEL`.

## Known Pre-Alpha Issues

- **Standby**: draws more power than stock Android (a full battery lasts about two days asleep).
- **Recovery mode**: holding Volume Down while powering on starts ROCKNIX's recovery mode from the initramfs, which exposes internal storage as writable to a connected computer. Please do not use it with this card.

## License and Credits

- **Kernel, patches, device tree overlay, and scripts**: licensed under the **GNU General Public License v2.0** (see [LICENSE](LICENSE) and per-file headers). The overlay (`dts/rgrotate-joypad-pulls.dtso`) is dual-licensed `GPL-2.0 OR MIT`.
- **Full attribution**: see [CREDITS.md](CREDITS.md) for every upstream source and a complete per-patch origin table. `scripts/check-origins.py` verifies the table against the patches.

Maintained by Robby Czesany (`robbyczgw-cla`).

## How This Is Made

This kernel repository is built and maintained with the help of AI coding agents. Every change is reviewed, tested on a real RG Rotate, and credited to its sources before it lands here.
