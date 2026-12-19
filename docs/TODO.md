# TODO — Nura on Realme C51 (RMX3830)

Living checklist. Status: `[x]` done/verified, `[~]` in progress, `[ ]` open,
`[!]` blocked. Last updated **2026-12-19**.

Rules for this list:

- Nothing here is a promise. A box is only ticked when the evidence is written
  down (command + output, file + line, or a device log).
- Unverified hardware behaviour stays in [`STATUS.md`](STATUS.md) under
  "Unknown", not here as a fact.
- No stock images, `.ko` files or firmware are committed (see `.gitignore`).
- The device is only written by the person holding it. Scripts in `tools/`
  must stay reviewable and must print exactly what they will write.

The mainline 7.1 effort lives in
[`CodeVortax/kernel-port`](https://github.com/CodeVortax/kernel-port); this
repo is the **Nura userspace / packaging** side. See
[`TIMELINE.md`](TIMELINE.md) for dates and gates.

**Phase 1 (current):** stock **5.15 GKI** kernel + vendor `.ko` modules from
the private dumps repo `CodeVortax/rmx3830-dumps`. **Phase 2 (future):**
mainline **Linux 7.1** from `CodeVortax/kernel-port`.

---

## 0. Decisions that gate everything

- [x] **D1 - kernel route.** Decided as two phases:
  - **Phase 1 (current):** (a) stock 5.15 GKI `Image` + vendor `.ko` set from
    the private dumps repo. Fast route to a testable boot.
  - **Phase 2 (future):** (c) mainline Linux 7.1 `Image` + DTB from
    `kernel-port`, in-tree drivers, no vendor modules.
  - (b) building the Realme/Unisoc 5.15 source drop stays an optional fallback.
  - Trade-off: (a) can load the stock vendor `.ko` set but locks the port to
    5.15; (c) is the long-term target but needs the in-tree drivers.
  - Keep the build inputs switchable so Phase 2 is a swap, not a rewrite.
- [ ] **D2 — slot strategy.** Confirm whether A/B fallback actually
  decrements `tries_remaining` on this LK build (see STATUS "Unknown").
  Until confirmed: slot A = test, slot B = Android fallback, never mark A
  successful from the test flow.
- [ ] **D3 — vbmeta.** Keep verification **enabled**. The bootloader is
  already unlocked (`verifiedbootstate=orange`) and the current `init_boot`
  fails verify (0x3) yet still boots, so a patched vbmeta may be
  unnecessary. Test `init_boot_a` alone first. Do **not** ship a vbmeta
  patch as the default.
- [ ] **D4 — display/touch route.** Vendor 5.15: stock panel/touch `.ko`s.
  Mainline 7.1: in-tree panel driver + ChipOne SPI/I2C work tracked in
  `kernel-port`. Do not assume the two units share a panel
  (`lcd_id=ID23` FT8057P-S vs `lcd_id=ID41` ICNL9916C-INX).
- [ ] **D5 — convergence.** Decide when Nura starts consuming
  `kernel-port` artefacts (`Image`, `ums9230-hulk.dtb`, `boot.img`) instead
  of the stock kernel.

## 1. Build and repo hygiene

- [x] Dump and document boot images, load addresses, module order
  (`docs/DEVICE.md`, `docs/STATUS.md`).
- [x] Assemble the private dumps repo `CodeVortax/rmx3830-dumps` (images,
  vendor_boot + vendor_dlkm modules, `/odm/firmware`).
- [x] Inject `PRIVATE_DUMPS_TOKEN` / `PRIVATE_DUMPS_REPO` into this repo.
- [x] Add `.github/workflows/build-nura-test.yml` (target selector, pre-release
  packaging with `TESTER_README.txt`).
- [x] Trigger the first test build and record the run URL in `STATUS.md`
  (run 50517796726, pre-release `nura-rmx3830-5.15-test-3`).
- [x] Minimal initramfs (`tools/initramfs/init`) with module load, USB NCM,
  telnet and watchdog ping.
- [x] Slot helper with `status` / `try` / `restore` and BCAB CRC check.
- [ ] Pin the busybox-static APK version **and** verify its SHA-256 instead
  of grepping `latest-stable` (`tools/build-init-boot.sh`).
- [ ] Make the vbmeta patch opt-in only (`PATCH_VBMETA=1`) and print a loud
  warning; default build must leave verification alone. **Done in this
  commit, still untested on hardware.**
- [ ] Add `tools/verify-dumps.sh`: sizes, header magic/version, SHA-256 of
  every `dumps/*.img`, and a readable summary. Read-only.
- [ ] Record the exact `mkbootimg` version/commit used (`MKBOOTIMG=`), since
  header-v4 padding is version-sensitive.
- [ ] Add a `work/` cleanup target and keep `work/` out of git (already in
  `.gitignore`).
- [ ] Decide whether GitHub Actions may build the initramfs (no kernel
  build, no secrets). Optional; Termux must stay build-free.

## 2. First boot — stock 5.15 kernel + Nura initramfs

Entry: D1 = (a), D2/D3 decided, backups verified.

- [ ] Re-dump the **active** slot and keep both slots' `boot`, `init_boot`,
  `vendor_boot`, `misc` (read-only).
- [ ] Verify the bootloader really merges the `init_boot` ramdisk with the
  `vendor_boot` ramdisk on this LK build (the whole plan depends on it).
- [ ] Build `init_boot_nura.img` with the pinned busybox and **without** a
  vbmeta patch.
- [ ] Flash only `init_boot_a`, reboot, capture the full LK log + a photo.
- [ ] Confirm `nura:` lines in `/dev/kmsg` and, after returning to Android,
  in `/sys/fs/pstore/console-ramoops-0`.
- [ ] Bring up USB NCM (`usb0` = `172.16.42.1`) and `telnet`.
- [ ] Check watchdog behaviour: does the LK-enabled WDT reset the boot before
  the ping loop starts? If yes, document the window and whether
  `nowayout`/`/dev/watchdog` ping is enough.
- [ ] Confirm the Android fallback to slot B after a failed A boot, or
  document that recovery requires fastboot.
- [ ] Write the result (pass/fail + logs) into `STATUS.md`.

## 3. pmaports / Nura packaging

- [ ] Resolve every `TODO` in
  `pmaports/device/testing/device-realme-rmx3830/deviceinfo`
  (`init_boot` flag, cmdline, DTB location).
- [ ] Decide how `pmaports` flashes `init_boot` (standard `fastboot` flash
  hook vs manual step in `docs/BUILD.md`).
- [ ] Fill in `linux-realme-rmx3830/APKBUILD` once D1 is decided; no
  proprietary `Image` in the package source.
- [ ] Keep the `nonfree-firmware` subpackage empty (manifest only, no
  blobs); document the dump path.
- [ ] Build the device package with `pmbootstrap` on an x86_64 host and
  record the exact version.
- [ ] Add a `deviceinfo_flash_offset_*` cross-check against `kernel-port`'s
  packer (`scripts/pack-fork-images.sh`) so both produce header-v4 images
  with the same offsets.

## 4. Hardware enablement (vendor 5.15 route)

- [ ] Identify the panel on the unit under test from `/proc/cmdline`
  (`lcd_id`) and the touch controller; do not assume FT8057P-S.
- [ ] Confirm eMMC (`sdio3`, 8-bit) and SD card (`sdio0`) probe and mount.
- [ ] USB peripheral mode (NCM/ACM) and host mode (OTG) both work.
- [ ] Battery/FGU reporting is sane (stock `sc27xx_fgu`).
- [ ] Charger (SGM41512) reports the right state; no thermal surprises.
- [ ] Document which vendor `.ko`s are mandatory for each subsystem.

## 5. Convergence with `kernel-port` (mainline 7.1)

- [ ] Boot the `kernel-port` `Image` + fixed `ums9230-hulk.dtb` with the
  Nura initramfs (no vendor `.ko`s) and capture the first `Linux version 7.`
  line.
- [ ] Replace the vendor module loop with in-tree drivers (clock, pinctrl,
  PMIC, SDHCI, USB PHY/MUSB, watchdog).
- [ ] Add `CONFIG_SPRD_WATCHDOG` + a probe that either keeps the WDT running
  or stops it, so userspace is not reset before init.
- [ ] Move from `init_boot`/vendor ramdisk to a normal `boot.img` +
  initramfs once the 7.1 kernel boots.
- [ ] Reuse `kernel-port`'s tester ladder for regressions (backup → flash →
  log → restore).

## 6. Daily-driver gaps (later, explicit non-goals for first boot)

- [ ] Wi-Fi/BT: external Marlin3 Lite SDIO (`sdio1`), firmware from
  `/odm/firmware`, mainline `brcmfmac`-style driver not yet ported.
- [ ] Modem: vendor-only on 5.15; out of scope until a mainline path exists.
- [ ] Camera: vendor ISP/CSI; out of scope.
- [ ] GPU: Panfrost on 7.1; Mali `kbase` is 5.15-only.
- [ ] Audio: SC2730 codec + speaker path; no speaker amp in the stock C51 DT.
- [ ] GNSS: Marlin3 Lite; firmware + userspace stack needed.
- [ ] Suspend/resume and thermal throttling.

## 7. Documentation

- [ ] After every device test: update `STATUS.md` (confirmed / unknown) and
  attach the log path.
- [ ] Keep `DEVICE.md` strictly to facts read from the device.
- [ ] Keep this file and `TIMELINE.md` in sync when a gate slips.
- [ ] Link new findings to the matching `kernel-port` doc instead of
  duplicating them.
