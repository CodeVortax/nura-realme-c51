# Device facts (RMX3830)

Facts read from a real device. Re-dumped 2026-12-19 on slot `_b`.

| Item | Value |
|---|---|
| Board | `ums9230_hulk` (androidboot.hardware) |
| Kernel | `5.15.178-android13-8-gabf75819a85e-ab569` (`uname -r`) |
| Userspace | Android 16 GSI (vendor partitions unchanged) |
| Partitioning | A/B, dynamic partitions (`super`) |
| Storage | eMMC on `soc/soc:ap-apb/201d0000.sdio` (driver `sdhci-sprd`) |
| Display | 720x1600, panel `lcd_ft8057p_s_ld_mipi_hd` (`lcd_name`), parameters passed by the bootloader via cmdline (`lcd_*`) |
| Touch | likely `focaltech_touch-modules` (not verified) |
| PMIC | SC2730 |
| GPU | Mali (`mali_kbase.ko`, proprietary, lives in `vendor_dlkm`) |
| Wi-Fi/BT | `unisoc_wcn_bsp`, `sprd_wlan_combo`, `cfg80211` (in `vendor_dlkm`) |
| Debug UART | bootloader passes `console=ttyS1,921600n8` in `/proc/cmdline`; the `vendor_boot` header cmdline says `console=ttyS1,115200n8` |
| Watchdog | enabled by the bootloader (`sprdboot.wdten=e551`, `androidboot.dswdten=enabled`) |

## Boot images (all header version 4)

Partition sizes and real content:

- `boot`: 64 MiB partition, kernel only (49,789,440 B Image), no ramdisk
- `init_boot`: 8 MiB partition, stock ramdisk ~2.6 MB (LZ4)
- `vendor_boot`: 100 MiB partition, ramdisk 36,103,096 B (contains the recovery-style tree
  and `lib/modules`), dtb 134,558 B
  - page size `0x1000`, kernel load `0x8000`, ramdisk load `0x5400000`, tags `0x100`, dtb `0x1f00000`
  - vendor cmdline: `console=ttyS1,115200n8 bootconfig`
  - Offsets above are the load addresses reported by `unpack_bootimg`; base is assumed 0.

Other partitions dumped for reference: `vbmeta_a/b` (1 MiB), `dtbo_a/b` (8 MiB), `misc` (1 MiB).

## Kernel config (from /proc/config.gz)

Built in: EXT4, F2FS, EROFS, FUSE, OVERLAY_FS, TMPFS, CONFIGFS_FS, USB_CONFIGFS, USB_LIBCOMPOSITE,
USB_F_NCM, USB_F_ACM, USB_F_FS, PSTORE, PSTORE_RAM, CGROUPS, NAMESPACES, DRM, WATCHDOG.
Not reported: DEVTMPFS, framebuffer console, USB RNDIS (the init falls back to a tmpfs /dev).

## Slot note

Slot A and B currently hold identical `boot`/`init_boot`/`vendor_boot` images
(verified by SHA-256). Slot A and B can carry different kernels. Use the kernel from the slot whose
version matches the modules in `vendor_boot`. Bootloader unlocked:
`verifiedbootstate=orange`, `veritymode=disabled`.
