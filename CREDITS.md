# Third-Party Credits and Provenance

This document records the upstream sources and provenance for every part of the pocket-ui OS Linux kernel for the Anbernic RG Rotate (Unisoc T618 / UMS512). The kernel on the alpha3 card (tag `rgrotate-alpha3`) is built from beebono's Linux 7.1 tree and ROCKNIX T618 build recipe of release `beta-20260818`, plus pocket-ui's series of patches `0001`-`0032`, the device tree overlays in `dts/` and a few built-in-only configuration changes in `configs/rgrotate_defconfig`. On top of beebono's own patches the series adds the Wi-Fi backport (`0012`-`0021`), the codec waiting for the audio DSP (`0025`-`0026`) and USB and charging fixes (`0027`-`0032`); the overlays add the memory, touch interrupt, key debounce, swivel sensor, thermal trip, display clock and gamepad pull-up fixes. `0022`-`0024` are optional drop-ins and not part of the card's kernel. Who wrote what is in the tables below.

Each patch in `patches/` keeps its original `From:` author and carries one `Origin:` trailer stating whether it is **ours**, **derived**, or **ported**, along with the source repository and commit. Patches `0001`-`0011` are **ported** and applied byte for byte as in beebono's build; the only addition is a mail header with the `Origin:` trailer in front of or inside each file. Patches `0012`-`0021` are the card's Wi-Fi backport (**derived** and **ours**), `0025`-`0032` are **ours** or **ported** as listed per patch. `scripts/check-origins.py` verifies that every trailer matches its row in the table below.

## Upstream and Community Sources

| Project / Repository | What this kernel uses from it | License | URL |
| :--- | :--- | :--- | :--- |
| **`beebono/linux-mainline-sprd`** | Kernel tree: Linux 7.1.0-rc1 with Unisoc UMS512 (T618) support and the RG Rotate device tree, commit `464b3e7bf45bb300e190339977abba36c8078e1f`. Downloaded by `scripts/build.sh` rather than copied into this repository; full authorship is in its git history. | GPL-2.0 (with Linux-syscall-note) | https://github.com/beebono/linux-mainline-sprd |
| **`beebono/distribution`** (branch `rg-rotate`, release `beta-20260818`, commit `5b15a0c695f795e4dbf347ea246d8cbd31bf8769`) | Kernel configuration (`configs/rgrotate_defconfig`, matching the config built into the shipped `KERNEL`), T618 device patches `0009`-`0011`, the build recipe followed by `scripts/build.sh` (ROCKNIX's `linux` and `mali-bifrost` packages), and the initramfs built into `KERNEL`. | GPL-2.0 (build system); component licenses for packages | https://github.com/beebono/distribution |
| **`ROCKNIX/distribution`** | Kernel patches `0001`-`0008` from ROCKNIX's `linux` package (`packages/linux/patches/mainline` and `7.0`), as carried in beebono's fork. | GPL-2.0 | https://github.com/ROCKNIX/distribution |
| **`beebono/mali_kbase`** | Arm Mali Bifrost GPU kernel driver r54p2, commit `3248d9d67ca16376e094bb73a0e1e54b153fc8a7`, built as `mali_kbase.ko`. Downloaded by `scripts/build.sh`. | GPL-2.0 (`product/kernel/license.txt`) | https://github.com/beebono/mali_kbase |
| **wireless-regdb** `2026.05.30` | `regulatory.db` and `regulatory.db.p7s`, built into `KERNEL` via `CONFIG_EXTRA_FIRMWARE`. Downloaded by `scripts/build.sh`. | ISC-style (`LICENSE` in the tarball) | https://git.kernel.org/pub/scm/linux/kernel/git/sforshee/wireless-regdb.git |
| **`thwonp/linux-mainline-sprd`** (branch `rotate-fixes`) | Wi-Fi driver changes since beebono's tree, backported to 7.1 in patch `0012` (commit `8dd3fac9562f89065b6022a6dcfd32f13e8645d4`; upstream commits and their authors, among them thwonp, crackerjacques and jackheinlein, are listed in the patch) | GPL-2.0 | https://github.com/thwonp/linux-mainline-sprd |
| **Unisoc / Spreadtrum vendor kernel 5.4** (`weikaizhi4/android_kernel_ums9620`) | Reference for the SC2355 Wi-Fi stack (`sc2355` `wlan_combo`) in patches `0013`-`0015` and the vendor behaviour named in `0018`-`0021` (Copyright (C) Spreadtrum Communications Inc. / Unisoc, Inc.) | GPL-2.0 | https://github.com/weikaizhi4/android_kernel_ums9620 |
| **pocket-ui RG556 kernel** (`robbyczgw-cla/pocket-ui-t820-linux`) | Patches `0013`-`0017` are its RG556 patches `0059`, `0060`, `0066`, `0067` and `0073`; `0018`-`0021` were written for the RG556 too. The RG556 has the same SC2355 Wi-Fi driver; `0013` and `0015` were adapted to this tree (cfg80211 API, context) | GPL-2.0 | https://github.com/robbyczgw-cla/pocket-ui-t820-linux |
| **GNU Binutils 2.47**, **GCC 15.2.0** | Cross toolchain (`scripts/build-toolchain.sh`); not part of any shipped file. | GPL-3.0 | https://www.gnu.org/software/binutils/ and https://gcc.gnu.org/ |

## Initramfs Built Into KERNEL

The shipped `KERNEL` embeds ROCKNIX's initramfs (`init`, BusyBox, parts of the GNU C library, util-linux, e2fsprogs, dosfstools, avfs with libfuse, console fonts, and ROCKNIX's boot splash), built by beebono's ROCKNIX build. It is not stored in this repository. Its recipes and scripts live in `beebono/distribution` at the commit above, and the source for every included package is in the card's source bundle alongside the image download. `scripts/build.sh` takes it as an input (`--initramfs-from KERNEL` extracts it from a shipped `KERNEL`).

## Our Files and Build Helpers

- `dts/rgrotate-joypad-pulls.dtso` (`Copyright (c) 2026 Robby Czesany`, `GPL-2.0 OR MIT`): gives every RG Rotate gamepad button pin the pull-up configuration stock Android uses. Without it, D-pad LEFT, D-pad RIGHT, A, X, and SELECT have no pull-up, and pressing LEFT causes RIGHT to fire for 40 to 70 ms. Register values match beebono's dump of the stock Android pin configuration in `beebono/rg-rotate-linux` (`docs/dvfs-working-regmaps/stock_pinconf_pins.txt`).
- `dts/rgrotate-memory.dtso` (`GPL-2.0`): declares one 4 KiB page less DRAM, as stock Android does. The same change as `thwonp/linux-mainline-sprd` commit `a44c9e3b140c5402c0855fbcd7b3490987cd804f` by crackerjacques ("arm64: dts: sprd: rg-rotate: do not claim the last DRAM page", GPL-2.0), applied here as an overlay on beebono's tree.
- `dts/rgrotate-touch-irq.dtso` (`GPL-2.0`): wires the Goodix GT911 touch panel's interrupt (`ap_gpio 144`) so the driver stops polling it. The same change as `thwonp/linux-mainline-sprd` commit `eeb83f0d0387fe8840e36fafa1b16348278019a8` by crackerjacques ("arm64: dts: sprd: rg-rotate: wire the goodix touchscreen IRQ", GPL-2.0), applied here as an overlay on beebono's tree.
- `dts/rgrotate-key-debounce.dtso` (`GPL-2.0`): debounces every key for 15 ms instead of 2 ms. The values of `thwonp/plorpOS` commit `d308607fd925e722822f791722180393d7fa4e8d` by Thwonp ("Rotate: 15 ms key debounce, so a release no longer bounces into a second press"), applied here as an overlay on beebono's tree.
- `dts/rgrotate-hall-eic.dtso` (`GPL-2.0`): moves the swivel's hall switch to the always-on EIC (`eic_async` 15), so opening the swivel can wake the RG Rotate from deep sleep. The same change as `thwonp/linux-mainline-sprd` commit `8dd3fac9562f89065b6022a6dcfd32f13e8645d4` by Thwonp ("arm64: dts: sprd: rg-rotate: hall switch on the EIC, so opening wakes from deep sleep", GPL-2.0), applied here as an overlay on beebono's tree.
- `dts/rgrotate-thermal-trips.dtso` (`GPL-2.0`): raises the passive thermal trip of all 11 zones from 70 C to 85 C (hysteresis 2 C). The same change as crackerjacques' patch "arm64: dts: sprd: ums512: raise the thermal passive trip to 85 C" (`armbian/build`, `patch/kernel/archive/sprd-ums512-7.3/general-sprd-ums512-thermal-raise-passive-trip.patch`, GPL-2.0), applied here as an overlay on beebono's tree.
- `dts/rgrotate-display-clks.dtso` (`GPL-2.0`): addresses the DSI PHY power-down bit in `PMU_APB` and parents the DPU's DPI clock on `TWPLL 153.6 MHz`. The same changes as `beebono/linux-mainline-sprd` commits `02284a23194ca577beb3e3af21ffb9409bccd7c2` and `99bc6d8c130f6da718b1db4c0e3f23ccdde712e9` by Noxwell (GPL-2.0), applied here as an overlay on beebono's 7.1 tree.
- `scripts/build.sh`, `scripts/build-toolchain.sh`, `scripts/extract-initramfs.py`, `scripts/lzop-fixed-mtime.py`, and `scripts/check-origins.py` (`Copyright (c) 2026 Robby Czesany`, `GPL-2.0-only`).
- `mali/Makefile` (`Copyright (C) 2023 JELOS`, `GPL-2.0`): unchanged top-level Makefile from ROCKNIX's `mali-bifrost` package (`projects/ROCKNIX/packages/linux-drivers/mali-bifrost/sources/Makefile` in `beebono/distribution` at the commit above), which ROCKNIX copies into the `mali_kbase` tree.
- `expected/card.sha256`: SHA-256 checksums of the shipped card files that `scripts/build.sh` rebuilds.

## Per-Patch Origin and License Table

All 21 patches in `patches/series` apply in order with `patch -p1` on top of `beebono/linux-mainline-sprd` `464b3e7b`: `0001`-`0011` in the order of beebono's ROCKNIX build (`mainline/`, then `7.0/`, then `devices/T618/patches/linux/`), then the Wi-Fi backport `0012`-`0021`, which changes only the Wi-Fi modules.

| Patch | Subject | Origin | Source / Reference | Author | License |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `0001` | input: add input-polldev driver | **ported** | beebono/distribution @ 5b15a0c695f7 (`packages/linux/patches/mainline/0002`, added in ROCKNIX/distribution 9f1fab30f6bb) | brooksytech | GPL-2.0 |
| `0002` | pwm: add pwm_set_period | **ported** | beebono/distribution @ 5b15a0c695f7 (`packages/linux/patches/mainline/0003`, added in ROCKNIX/distribution 9f1fab30f6bb) | brooksytech | GPL-2.0 |
| `0003` | input: adc-keys: redirect keycode 316 to rocknix-joypad | **ported** | beebono/distribution @ 5b15a0c695f7 (`packages/linux/patches/mainline/0004`, added in ROCKNIX/distribution 9f1fab30f6bb) | spycat88 | GPL-2.0 |
| `0004` | Bluetooth: btrtl: Add the support for RTL8733BU | **ported** | beebono/distribution @ 5b15a0c695f7 (`packages/linux/patches/mainline/0005`, added in ROCKNIX/distribution 9f1fab30f6bb) | spycat88 | GPL-2.0 |
| `0005` | hid-playstation: expose DualSense Edge Fn and back paddles | **ported** | beebono/distribution @ 5b15a0c695f7 (`packages/linux/patches/mainline/0006`, added in ROCKNIX/distribution ae737a981ed3) | Anze | GPL-2.0 |
| `0006` | drm/msm/dpu: hardware resource cleanup on mode changes (7 patches in one file) | **ported** | beebono/distribution @ 5b15a0c695f7 (`packages/linux/patches/7.0/0010`, added in ROCKNIX/distribution c40c72ac4220) | JS Deck | GPL-2.0 |
| `0007` | init: initramfs: silence the unpack warning | **ported** | beebono/distribution @ 5b15a0c695f7 (`packages/linux/patches/7.0/9998`, added in ROCKNIX/distribution a5970d2e6240) | ROCKNIX (commit author `rocknix`) | GPL-2.0 |
| `0008` | tools: perf: fix the Rust build error on Linux 7.0 | **ported** | beebono/distribution @ 5b15a0c695f7 (`packages/linux/patches/7.0/9999`, added in ROCKNIX/distribution 58201c794ebd) | ROCKNIX (commit author `rocknix`) | GPL-2.0 |
| `0009` | Input: goodix: do not load the config from disk | **ported** | beebono/distribution @ 5b15a0c695f7 (`devices/T618/patches/linux/000`, added in beebono/distribution 0da29299963a) | Noxwell (beebono) | GPL-2.0 |
| `0010` | power: supply: sc27xx_fuel_gauge: name the supply "battery" | **ported** | beebono/distribution @ 5b15a0c695f7 (`devices/T618/patches/linux/001`, added in beebono/distribution 0da29299963a) | Noxwell (beebono) | GPL-2.0 |
| `0011` | arm64: dts: sprd: ums512-rg-rotate: LED colour and function names | **ported** | beebono/distribution @ 5b15a0c695f7 (`devices/T618/patches/linux/002`, added in beebono/distribution 0da29299963a) | Noxwell (beebono) | GPL-2.0 |
| `0012` | wifi: sc23xx, sprdwcn: backport thwonp's rotate-fixes Wi-Fi changes to 7.1 | **derived** | thwonp/linux-mainline-sprd @ 8dd3fac956 (rotate-fixes Wi-Fi changes since beebono/linux-mainline-sprd 464b3e7) | Robby Czesany (backport; upstream authors listed in the patch) | GPL-2.0 |
| `0013` | wifi: sc23xx: report signal and bitrate via get_station | **derived** | weikaizhi4/android_kernel_ums9620 @ dfab7ff34 (sc2355 wlan_combo get_station) | Robby Czesany | GPL-2.0 |
| `0014` | wifi: sc23xx: sdio: drop queued TCP ACKs that a newer ACK supersedes | **derived** | weikaizhi4/android_kernel_ums9620 @ dfab7ff34 (sc2355 tcp_ack.c) | Robby Czesany | GPL-2.0 |
| `0015` | wifi: sc23xx/sdiohal: keep the SDIO bus untouched across system sleep | **derived** | beebono/linux-mainline-sprd @ 7651e5c25 & weikaizhi4/android_kernel_ums9620 (sc2355) | Robby Czesany | GPL-2.0 |
| `0016` | wifi: sdiohal: park RX while the SDIO bus is suspended | **ours** | pocket-ui RG556 SDIO suspend RX parking | Robby Czesany | GPL-2.0 |
| `0017` | wifi: sc23xx: fire-and-forget disable firmware roaming on interface open | **ours** | pocket-ui RG556 Wi-Fi roaming mitigation | Robby Czesany | GPL-2.0 |
| `0018` | wifi: sc23xx: deliver RX data via threaded NAPI and GRO | **ours** | pocket-ui RG556 Wi-Fi set C | Robby Czesany | GPL-2.0 |
| `0019` | wifi: sc23xx: reorder: do not push the hole timeout out on every frame | **ours** | pocket-ui RG556 Wi-Fi set C | Robby Czesany | GPL-2.0 |
| `0020` | wifi: sc23xx: sdio: run the data TX thread at nice -20 like the vendor | **ours** | pocket-ui RG556 Wi-Fi set C | Robby Czesany | GPL-2.0 |
| `0021` | wifi: sc23xx: sdio: send data frames in batches without a copy | **ours** | pocket-ui RG556 Wi-Fi set C | Robby Czesany | GPL-2.0 |
| `0025` | ASoC: sprd-codec: wait for the audio DSP, take the AGDSP vote first | **ours** | pocket-ui kit/t618-kernel2-next patch 0014 (same approach as crackerjacques' 736addef62) | Robby Czesany | GPL-2.0 |
| `0026` | ASoC: sprd-codec: hold the audio DSP by a managed device link | **ours** | pocket-ui kit/t618-kernel2-next patch 0015 | Robby Czesany | GPL-2.0 |
| `0027` | usb: musb: sprd: ask the engine to clear an aborted channel | **ported** | crackerjacques/linux-mainline-sprd @ e10af23d78d8f6bdb5387b13d16a9073fcfa2fe1 (unchanged) | crackerjacques | GPL-2.0 |
| `0028` | usb: musb: sprd_dma: abort a still-busy channel instead of BUG() | **ported** | thwonp/linux-mainline-sprd @ 2d9b47356450e4eb0274a8356357b936a76ad322 (unchanged) | thwonp | GPL-2.0 |
| `0029` | power: supply: bq2415x: charge again when the OTG VBUS regulator is disabled | **ported** | thwonp/linux-mainline-sprd @ 27f1712f71c7a7c12dc2ef280fa841df07dfaf08 (unchanged) | thwonp | GPL-2.0 |
| `0030` | power: supply: bq2415x: boost off at shutdown | **ported** | thwonp/linux-mainline-sprd @ fedeb60b65055aacc35f4231692f808748c5de31 (unchanged) | thwonp | GPL-2.0 |
| `0031` | power: supply: bq2415x: tell the regulator core how slow the boost is | **ported** | crackerjacques/linux-mainline-sprd @ 7fb7ca4ed292192f4981f444fe39e02c545e52ee (unchanged) | crackerjacques (Tomonori Nakagawa) | GPL-2.0 |
| `0032` | usb: typec: tcpm: sc27xx: do not latch vbus_on when the boost fails | **ported** | crackerjacques/linux-mainline-sprd @ e5b6608fd8bad799acc506ee9c0eb4a1a6f26b0d (unchanged) | crackerjacques | GPL-2.0 |

Paths in the Source / Reference column are relative to `projects/ROCKNIX/` in `beebono/distribution`. Patch `0006` touches the Qualcomm `drm/msm` driver, which this configuration does not build; it is kept here because beebono's build applies it.

## Drop-in patches (not part of the card's modules)

These patches live in `patches/dropins/`. They are not applied by `scripts/build.sh`; each builds one module that pocket-ui ships as an optional drop-in on top of the card (the card itself carries beebono's module).

| Patch | Subject | Kind | Source | Author | License |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `dropins/0022` | Bluetooth: btsprdsdio: stop the firmware's BT side on power-off | **ported** | thwonp/linux-mainline-sprd @ e718956edd4befd7cc71a5aed518eeef74066e73 (branch `rotate-fixes`, unchanged) | thwonp | GPL-2.0 |
| `dropins/0023` | soc: sprd: audcp-boot: wait for the subsystem to power up before exposing it | **ported** | beebono/linux-mainline-sprd @ 8a03a4c613c95cf7cb045247b5759187309c1dd9 (branch `emmc-cfw`, unchanged) | Noxwell (beebono) | GPL-2.0 |
| `dropins/0024` | soc: sprd: audcp-boot: wake the subsystem before exposing it | **ported** | beebono/linux-mainline-sprd @ f707b6e24ccdab6c481a287542687b42e2e91c84 (branch `emmc-cfw`, unchanged) | Noxwell (beebono) | GPL-2.0 |
