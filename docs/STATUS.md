# Status

See [TODO.md](TODO.md) for the checklist and [TIMELINE.md](TIMELINE.md) for
the phased plan and gates. This page records only what is confirmed or
unknown right now.

## Kernel strategy (summary)

- **Phase 1 (current):** stock **5.15 GKI** kernel + vendor `.ko` modules and
  firmware from the private dumps repo `CodeVortax/rmx3830-dumps`. Goal: a
  working, testable boot fast.
- **Phase 2 (future):** **mainline Linux 7.1** from
  [`CodeVortax/kernel-port`](https://github.com/CodeVortax/kernel-port),
  in-tree drivers, no vendor modules. The packaging stays the same; only the
  kernel inputs change.

## Confirmed (read from a real device)
- Kernel version (`5.15.178-android13-8-gabf75819a85e-ab569`), board name,
  A/B + dynamic partitions, eMMC controller path
- Boot image header versions, load addresses, sizes, partition sizes
- Module list and load order (`modules.load.recovery` in `vendor_boot`)
- Kernel options listed in DEVICE.md
- Bootloader unlocked (`verifiedbootstate=orange`, `veritymode=disabled`)
- Slots A and B hold identical stock images
- Root (`su`, Magisk) is available on the running system
- Private dumps assembled and pushed to `CodeVortax/rmx3830-dumps`
  (images, vendor modules, `/vendor_dlkm`, `/odm/firmware`)
- Automated test build works: workflow run
  [50517796726](https://github.com/CodeVortax/nura-realme-c51/actions/runs/50517796726)
  built `init_boot.img` and published pre-release
  `nura-rmx3830-5.15-test-3`. The CI image SHA-256 matches a local build
  (`2e7f77d1…`), so the initramfs packaging is reproducible.

## Built but untested
- Test `init_boot` (busybox + `tools/initramfs/init`, USB NCM + ACM + telnet)
- `vbmeta` copy with verification disabled (flags = 3) — **opt-in only**
  (`PATCH_VBMETA=1`); the default build leaves vbmeta untouched
- CI workflow `.github/workflows/build-nura-test.yml` (init_boot package +
  optional pmbootstrap rootfs, published as a pre-release)

## Unknown / open
- Whether the bootloader merges the `init_boot` ramdisk with the `vendor_boot` ramdisk the way stock Android does
  (the plan depends on it)
- Whether the bootloader falls back to the other slot after failed boots
- How `pmbootstrap` should flash `init_boot` (needs a `deviceinfo` flash method / manual `fastboot flash init_boot`)
- Whether the rootfs targets built by `pmbootstrap` can be flashed without wiping the shared `userdata`
- GPU (Mali, proprietary): software rendering expected
- Modem, camera, audio: out of scope for first boot
- Display output before the DRM driver loads: no framebuffer console is guaranteed

## Not possible yet
- Switching active slot without a PC (`fastboot set_active`)

## Findings from the stock bootloader log (uboot_log)
- Generic ramdisk in `boot` is empty; the bootloader loads `init_boot` (3110766 B) plus the vendor ramdisk (36140521 B).
- Bootloader unlocked: boot image verification skipped, AVB errors allowed. Current `init_boot` already fails verify (0x3) and still boots.
- A/B metadata is AOSP `BCAB` at `misc` offset 2048: A prio 14 tries 1 successful 0, B prio 15 tries 1 successful 1 (booted B).
- Kernel config: no DEVTMPFS, FB, USER_NS or CGROUP_PIDS; DRM present, no fbcon. NCM/ECM/ACM gadget functions present.
- Unverified: whether the bootloader decrements `tries_remaining` (automatic fallback to the other slot).
