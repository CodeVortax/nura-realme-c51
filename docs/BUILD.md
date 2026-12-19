# Build / flash / recover

Phase 1 builds on the **stock 5.15 GKI kernel + vendor `.ko` modules**. The
proprietary inputs come from the private repository
**`CodeVortax/rmx3830-dumps`** (or your own dump). Phase 2 will swap the kernel
for the mainline 7.1 build from `CodeVortax/kernel-port`.

## 1. Get the dumps

CI uses the `PRIVATE_DUMPS_TOKEN` secret. Locally, with an authenticated `gh`:

```sh
gh repo clone CodeVortax/rmx3830-dumps dumps
```

Layout: `images/` (boot/init_boot/vendor_boot/vbmeta/dtbo/misc), `modules/vendor_boot`
(the `.ko` set loaded by the initramfs), `modules/vendor_dlkm`, `firmware/odm`.
See its `README.md` for details.

No dumps repo access? Dump your own device (root):

```sh
sh tools/dump-device.sh
```

## 2. Build test images

```sh
# default: no vbmeta patching, uses dumps/images/init_boot_b.img
sh tools/build-init-boot.sh

# explicit image / dumps dir
DUMPS_DIR=dumps sh tools/build-init-boot.sh
sh tools/build-init-boot.sh dumps/images/init_boot_b.img

# only if the unlocked bootloader still refuses the image (test the default first)
PATCH_VBMETA=1 sh tools/build-init-boot.sh dumps/images/init_boot_b.img dumps/images/vbmeta_a.img
```

Output: `work/init_boot_nura.img` (and, only with `PATCH_VBMETA=1`,
`work/vbmeta_a_patched.img`).

> The bootloader is already unlocked (`verifiedbootstate=orange`,
> `veritymode=disabled`) and the current `init_boot` fails verify yet boots, so
> try the image **without** a vbmeta patch first. Verification stays enabled
> unless you explicitly opt in.

Requires: `python3`, `mkbootimg` (`MKBOOTIMG=/path/to/mkbootimg.py`), `curl`,
`cpio`, `gzip`, `tar`. Optional pinning:
`BUSYBOX_APK=busybox-static-...apk BUSYBOX_SHA256=<hex>`.

## 3. Automated test packages (CI)

`.github/workflows/build-nura-test.yml` runs on every push to `main` and on
demand:

```sh
gh workflow run build-nura-test.yml -f target=init-boot-usb-shell
gh run list --workflow build-nura-test.yml
```

Targets: `init-boot-usb-shell` (default), `console-rootfs`, `phosh`, `xfce4`.
The workflow clones the private dumps with `PRIVATE_DUMPS_TOKEN`, builds the
Nura `init_boot` (and a `pmbootstrap` rootfs for the non-init targets), then
publishes `nura-rmx3830-5.15-test-<run>.zip` as a **pre-release** with a
`TESTER_README.txt` inside.

## 4. Flash (slot A only, Android stays on B)

Needs a root shell or fastboot:

```sh
fastboot getvar current-slot          # expect b
fastboot set_active a                # prefer slot A for one boot
fastboot flash init_boot_a work/init_boot_nura.img
# only if you built it and the default image is rejected:
# fastboot flash vbmeta_a work/vbmeta_a_patched.img
fastboot reboot
```

For slot A to use the matching kernel, write the stock-slot kernel to
`boot_a` as well (see STATUS).

## 5. Observe

- USB: the phone enumerates an NCM gadget; on the host
  `ip addr add 172.16.42.2/24 dev usb0; ip link set usb0 up`, then
  `telnet 172.16.42.1`. An ACM serial port (`/dev/ttyACM0`, 115200) is also
  exposed as a shell.
- After returning to Android: `/sys/fs/pstore/console-ramoops-0`, search for
  `nura:`.

## 6. Recover

```sh
fastboot set_active b
```

Restore slot A from the dumps if needed (`dd` the saved `bak_*_a.img` files back).
