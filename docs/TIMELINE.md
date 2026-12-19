# Timeline — prepare, build, boot

Target dates, **not promises**. The order matters more than the dates: each
phase has an exit gate that must be evidenced before the next one starts.
Slip a date rather than skip a gate.

Last updated **2026-12-19**. Status: `DONE`, `WIP`, `TODO`, `BLOCKED`.

## Two kernel phases

- **Phase 1 (current):** stock **5.15 GKI** kernel + vendor `.ko` modules and
  firmware from the private dumps repo `CodeVortax/rmx3830-dumps`. Every phase
  through P3 runs here.
- **Phase 2 (future):** mainline **Linux 7.1** from
  [`CodeVortax/kernel-port`](https://github.com/CodeVortax/kernel-port),
  in-tree drivers, no vendor modules. Entered at P4 once the mainline kernel
  boots.

The build inputs stay switchable so Phase 2 is a swap, not a rewrite. See the
README section "Kernel strategy".

## At a glance

| Phase | Window (target) | Goal | Status |
|---|---|---|---|
| P0 | 2026-12-17 → 2026-12-19 | Facts, dumps, repo skeleton, safe tooling | **DONE** |
| P1 | 2026-12-20 → 2026-12-24 | Reproducible initramfs + backup/restore drill | **WIP** |
| P2 | 2026-12-27 → 2027-01-03 | First `init_boot` boot: USB NCM + telnet | **TODO** |
| P3 | 2027-01-04 → 2027-01-17 | `pmaports` device package builds | **TODO** |
| P4 | 2027-01-18 → 2027-01-31 | Kernel-route decision + 7.1 convergence spike | **TODO** |
| P5 | 2027-02-01 → 2027-02-21 | Display, touch, storage, USB on the chosen kernel | **TODO** |
| P6 | 2027-02-22 → 2027-03-31 | Daily-driver gaps (Wi-Fi/BT, modem, camera, GPU, audio) | **TODO** |

## Critical path

```
P0 facts/dumps
   └─> P1 safe build + verified backups
          └─> P2 first init_boot boot (USB NCM + telnet)
                 ├─> P3 pmaports packaging
                 └─> P4 kernel decision
                        ├─> (a/b) vendor 5.15 hardware enablement
                        └─> (c) mainline 7.1 convergence
                               └─> P5 display/touch/storage/USB
                                      └─> P6 daily driver
```

P2 is the hard gate: if the bootloader does not merge the `init_boot` ramdisk
with the `vendor_boot` ramdisk, the current approach is invalid and P3/P4
must be re-planned around a full `boot.img` ramdisk instead.

## P0 — Facts and skeleton (DONE, 2026-12-19)

Delivered:

- `docs/DEVICE.md`: board, kernel, partitions, eMMC path, panel, PMIC, UART.
- `docs/STATUS.md`: confirmed vs unknown, stock LK log findings, BCAB slots.
- `tools/dump-device.sh` (read-only dump), `tools/build-init-boot.sh`,
  `tools/nura-slot.sh`, `tools/initramfs/init`.
- `pmaports` skeletons for `device-realme-rmx3830` and
  `linux-realme-rmx3830`.
- Private dumps repo `CodeVortax/rmx3830-dumps` and the automated test-release
  workflow `.github/workflows/build-nura-test.yml`.

Exit gate: a fresh dump can be produced and the facts are traceable. **Met.**

## P1 — Safe, reproducible build (WIP, target 2026-12-24)

Work:

- Pin busybox-static version + SHA-256 (no `latest-stable` drift).
- Default build leaves vbmeta untouched (`PATCH_VBMETA=1` opt-in only).
- `tools/verify-dumps.sh` (sizes, header v4 magic, SHA-256, slot map).
- Full backup/restore drill on slot A with **no** functional change: flash a
  stock `init_boot_a` copy back, reboot, confirm Android still boots.
- Record `mkbootimg` version/commit.

Exit gate:

1. Two consecutive builds of `init_boot_nura.img` are byte-identical (or the
   difference is explained).
2. `sha256sum` of every dump is recorded outside the repo.
3. Restore drill returns the device to stock Android on slot A.

## P2 — First Nura initramfs boot (TODO, target 2027-01-03)

Work:

- Flash only `init_boot_a` (no vbmeta patch), reboot.
- Capture the full LK log and a screen photo.
- Confirm `nura:` lines in `console-ramoops-0` after returning to Android.
- USB NCM enumerates, `telnet 172.16.42.1` works, `/dev/watchdog` ping keeps
  the device alive.

Exit gate: a log showing `nura: init start` … `nura: ready: telnet
172.16.42.1`, plus a successful `telnet` session. If the WDT resets before
init, record the exact window and treat watchdog handling as a P2 blocker.

## P3 — pmaports packaging (TODO, target 2027-01-17)

Work:

- Fill every `TODO` in `deviceinfo`; decide the `init_boot` flash hook.
- Build `device-realme-rmx3830` with `pmbootstrap` on x86_64 against the
  Phase 1 (stock 5.15) inputs.
- Keep the kernel package empty of proprietary blobs; it stays a skeleton for
  Phase 2 (mainline 7.1).
- Cross-check header-v4 offsets with `kernel-port`'s packer.

Exit gate: `pmbootstrap build device-realme-rmx3830` succeeds and the
resulting package installs the same `init_boot` image that P2 validated.

## P4 — Kernel route + 7.1 spike (TODO, target 2027-01-31)

Work:

- D1 is recorded: Phase 1 = stock 5.15, Phase 2 = mainline 7.1. Re-confirm it
  here with the evidence from P2/P3.
- Boot the `kernel-port` `Image` + fixed `ums9230-hulk.dtb` with the Nura
  initramfs, no vendor `.ko`s, and capture the first `Linux version 7.` line
  and pstore.
- Freeze the vendor module set and document the 5.15 lock-in for Phase 1.

Exit gate: a decision with evidence, plus either a 7.1 kernel log or a
documented reason the 5.15 route continues.

## P5 — Hardware enablement (TODO, target 2027-02-21)

Work: panel + touch for the actual unit (`lcd_id`), eMMC + SD, USB
peripheral/host, FGU/charger, then the `kernel-port` in-tree driver set.

Exit gate: display console + touch + storage + USB on the chosen kernel,
with logs for each.

## P6 — Daily driver (TODO, target 2027-03-31)

Work: Wi-Fi/BT (Marlin3 Lite SDIO), GNSS, modem, camera, Panfrost, audio,
suspend/thermal.

Exit gate: each subsystem either works with logs or is explicitly declared
out of scope for the release.

## Risks that move the dates

| Risk | Impact | Mitigation |
|---|---|---|
| Bootloader does not merge `init_boot` + vendor ramdisk | P2 invalid, re-plan | Test early; fall back to full `boot.img` ramdisk |
| No microSD card / no PC at test time | P2/P5 slip | Keep the fastboot-only path; document SD-free steps |
| Watchdog reset before init | P2 blocked | Ping loop first; `kernel-port` WDT probe patch later |
| Two hardware units (ID23 FT8057P-S vs ID41 ICNL9916C) | P5 display work doubles | Identify unit by `lcd_id`; ship per-panel DTBs |
| Vendor blobs are 5.15-only | P6 blocked on mainline | Keep 5.15 route for those; mainline port is separate |
| A/B fallback unverified | Recovery risk | Never mark A successful; keep `fastboot set_active b` |
| Tester availability | All device gates slip | Batch changes; one flash session per phase |
