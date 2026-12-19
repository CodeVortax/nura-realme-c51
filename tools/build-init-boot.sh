#!/bin/sh
# Build a Nura test init_boot image for the Realme C51 (RMX3830).
#
# Usage:
#   sh tools/build-init-boot.sh <stock init_boot image>
#   PATCH_VBMETA=1 sh tools/build-init-boot.sh <stock init_boot image> <stock vbmeta image>
#
# By default this leaves Android verified boot alone: no vbmeta is written or
# patched.  PATCH_VBMETA=1 is an explicit, test-only opt-in; the target
# bootloader is already unlocked, so try the default image first.
#
# Needs: curl, tar, cpio, gzip, python3 and AOSP mkbootimg
# (set MKBOOTIMG=/path/to/mkbootimg.py).
# Optional: BUSYBOX_APK=<pinned apk filename>, BUSYBOX_SHA256=<hex digest>.
set -eu

INIT_BOOT=${1:?usage: $0 <stock init_boot image> [stock vbmeta image]}
MKBOOTIMG=${MKBOOTIMG:-$HOME/mkbootimg/mkbootimg.py}
PATCH_VBMETA=${PATCH_VBMETA:-0}
BUSYBOX_APK=${BUSYBOX_APK:-}
BUSYBOX_SHA256=${BUSYBOX_SHA256:-}

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

[ -f "$MKBOOTIMG" ] || { echo "missing mkbootimg: $MKBOOTIMG" >&2; exit 1; }

# The stock image is only used to sanity-check that we are looking at a
# header-v4 init_boot (no kernel); the new image is rebuilt from scratch.
python3 - "$INIT_BOOT" <<'PY'
import struct, sys
p = sys.argv[1]
with open(p, 'rb') as f:
    h = f.read(4096)
if h[:8] != b'ANDROID!':
    sys.exit(f'{p}: not an Android boot image')
hv = struct.unpack_from('<I', h, 40)[0]
if hv != 4:
    sys.exit(f'{p}: header_version={hv}, expected 4')
print(f'stock init_boot: header v4, {len(h)} B header')
PY

if [ "$PATCH_VBMETA" = 1 ]; then
    VBMETA=${2:?PATCH_VBMETA=1 needs the stock vbmeta image as the second argument}
    echo "WARNING: PATCH_VBMETA=1 disables verity/verification in a copy of vbmeta." >&2
    echo "         Test-only. Do not keep this image on the device." >&2
else
    VBMETA=
    [ -z "${2:-}" ] || echo "note: second argument ignored (PATCH_VBMETA is not 1)" >&2
fi

rm -rf work/rd work/bb
mkdir -p work/rd work/bb
cd work

URL=https://dl-cdn.alpinelinux.org/alpine/latest-stable/main/aarch64
if [ -n "$BUSYBOX_APK" ]; then
    B=$BUSYBOX_APK
else
    B=$(curl -fsSL "$URL/" | grep -o 'busybox-static-[0-9][^"]*\.apk' | head -1)
    [ -n "$B" ] || { echo "could not resolve busybox-static" >&2; exit 1; }
    echo "resolved busybox: $B (pin with BUSYBOX_APK=... BUSYBOX_SHA256=...)" >&2
fi
curl -fsSL -o "$B" "$URL/$B"
if [ -n "$BUSYBOX_SHA256" ]; then
    echo "$BUSYBOX_SHA256  $B" | sha256sum -c -
fi
tar -xzf "$B" -C bb 2>/dev/null
cp bb/bin/busybox.static rd/busybox
chmod 755 rd/busybox
cp "$ROOT/tools/initramfs/init" rd/init
chmod 755 rd/init

# Vendor modules come from the stock vendor_boot ramdisk, not from this image.
( cd rd && find . | cpio -o -H newc -R 0:0 2>/dev/null | gzip -9 > ../ramdisk.gz )

python3 "$MKBOOTIMG" --header_version 4 --ramdisk ramdisk.gz -o init_boot_nura.img

if [ -n "$VBMETA" ]; then
    python3 - "$VBMETA" <<'PY'
import sys
d = bytearray(open(sys.argv[1], 'rb').read())
assert d[:4] == b'AVB0', 'not an AVB0 vbmeta image'
d[120:124] = (3).to_bytes(4, 'big')   # disable verity + verification
open('vbmeta_a_patched.img', 'wb').write(d)
PY
fi

ls -l init_boot_nura.img
[ -z "$VBMETA" ] || ls -l vbmeta_a_patched.img
