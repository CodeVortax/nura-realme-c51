# Nura on Realme C51 (RMX3830)

Work-in-progress port of **Nura** (formerly postmarketOS, renamed in September 2026) to the
**Realme C51 / RMX3830** (Unisoc T612 family, board `ums9230_hulk`).

> Status: **experimental, nothing has booted yet.** See [docs/STATUS.md](docs/STATUS.md)
> for what is confirmed and what is still a guess, [docs/TODO.md](docs/TODO.md) for
> the checklist and [docs/TIMELINE.md](docs/TIMELINE.md) for the phased plan.

## Kernel strategy

Two phases, one codebase. The build inputs are switchable so Phase 2 does not
require rewriting the packaging.

| Phase | Kernel | Modules / firmware | Status |
|---|---|---|---|
| **Phase 1** | **Stock 5.15 GKI** (`5.15.178-android13-8-...`) from the device's own `boot` partition | Vendor `.ko` set and firmware from the private dumps repo | **Current** |
| **Phase 2** | **Mainline Linux 7.1** from [`CodeVortax/kernel-port`](https://github.com/CodeVortax/kernel-port) | In-tree drivers; no vendor `.ko` modules | Future |

Phase 1 exists to get a bootable, testable system quickly: the stock kernel
already drives the hardware, so only the Nura initramfs has to be proven. Phase 2
replaces the kernel once the mainline port boots, at which point
`linux-realme-rmx3830` stops being a skeleton.

### Phase 1 approach

- Keep the **stock 5.15 GKI-style kernel** taken from the device's own `boot` partition.
- The vendor drivers (clock, PMIC, eMMC, touch, display, USB) are `.ko` files inside
  the stock `vendor_boot` ramdisk, so the Nura initramfs only needs to run `insmod`
  in the vendor's own order (`modules.load.recovery`).
- Replace only `init_boot` with a Nura/Alpine initramfs; leave `vendor_boot` untouched.
- Install on slot **A** and keep Android on slot **B** as the fallback.
- First milestone is not a GUI: **USB NCM + USB ACM serial + telnet on `172.16.42.1`**
  and kernel log lines prefixed `nura:`.

## Private dumps repo

The proprietary images, `.ko` modules and firmware are **not** in this repo
(see `.gitignore`). They live in the private repository
**`CodeVortax/rmx3830-dumps`**, consumed by CI through the
`PRIVATE_DUMPS_TOKEN` secret (and `PRIVATE_DUMPS_REPO` for the repo name).

To work locally:

```sh
gh repo clone CodeVortax/rmx3830-dumps dumps
sh tools/build-init-boot.sh dumps/images/init_boot_b.img
```

## Automated test packages

[`.github/workflows/build-nura-test.yml`](.github/workflows/build-nura-test.yml)
builds a test bundle on every push to `main`, or on demand with a target
selector (`init-boot-usb-shell`, `console-rootfs`, `phosh`, `xfce4`). Each run
publishes a **pre-release** on this repo's Releases page:

- `nura-rmx3830-5.15-test-<run>.zip` containing `init_boot.img`, an optional
  patched `vbmeta` / rootfs image, build logs and a `TESTER_README.txt` with
  exact `fastboot` steps, USB connection details and what to report back.

## Repo layout

| Path | What |
|---|---|
| `docs/DEVICE.md` | Hardware/partition facts collected from the device |
| `docs/STATUS.md` | Confirmed vs. unknown |
| `docs/BUILD.md` | Dump, build, flash, recover |
| `docs/TODO.md` | Living checklist, grouped by decision/gate |
| `docs/TIMELINE.md` | Phases with dates, gates and risks |
| `tools/dump-device.sh` | Collects boot images and module lists (root, run on the phone) |
| `tools/build-init-boot.sh` | Builds the test `init_boot` image + patched `vbmeta` |
| `tools/initramfs/init` | Minimal init: loads modules, brings up USB NCM/ACM + telnet |
| `pmaports/` | Skeleton `device-realme-rmx3830` and `linux-realme-rmx3830` packages |
| `.github/workflows/` | Automated test build + pre-release |

## Where this is going

Short version of [docs/TIMELINE.md](docs/TIMELINE.md):

1. **P1 (now):** reproducible initramfs, verified backups, no vbmeta patch by default.
2. **P2:** first `init_boot` boot on stock 5.15 — USB NCM/ACM + telnet, no GUI.
3. **P3:** build the `pmaports` device package around the stock 5.15 inputs.
4. **P4:** prove mainline 7.1 from `kernel-port` on the same initramfs.
5. **P5/P6:** display, touch, storage, USB, then Wi-Fi/BT, modem, camera, GPU.

The mainline 7.1 kernel work is **not** in this repo. It lives in
[`CodeVortax/kernel-port`](https://github.com/CodeVortax/kernel-port), which
produces `Image` and `ums9230-hulk.dtb`; this repo is the userspace/packaging
side that consumes them in Phase 2.

## Not in this repo

Stock images, `.ko` modules and firmware are proprietary and are **not** committed.
Use the private dumps repo, or dump them from your own device with
`tools/dump-device.sh`.

## Warning

Flashing can brick your device. Back up every partition you touch. Do not switch the active slot
without a way to run `fastboot set_active b`.
