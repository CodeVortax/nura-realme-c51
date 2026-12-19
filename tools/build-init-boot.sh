#!/bin/sh
# Build a Nura test init_boot image for the Realme C51 (RMX3830).
#
# Phase 1 uses the stock 5.15 GKI kernel and the vendor .ko set from the
# private dumps repo (or a local dump); this script only rebuilds init_boot.
#
# Usage:
#   sh tools/build-init-boot.sh [stock init_boot image] [stock vbmeta image]
#   DUMPS_DIR=dumps sh tools/build-init-boot.sh
#   PATCH_VBMETA=1 sh tools/build-init-boot.sh dumps/images/init_boot_b.img dumps/images/vbmeta_a.img
#
# By default this leaves Android verified boot alone: no vbmeta is written or
# patched.  PATCH_VBMETA=1 is an explicit, test-only opt-in; the target
# bootloader is already unlocked, so try the default image first.
#
# Env:
#   DUMPS_DIR        where the private dumps are (default: dumps)
#   MKBOOTIMG        path to AOSP mkbootimg.py (default: $HOME/mkbootimg/mkbootimg.py)
#   PATCH_VBMETA     0 (default) or 1
#   BUSYBOX_APK      pin a specific busybox-static apk filename
#   BUSYBOX_SHA256   expected SHA-256 of that apk
#   BUSYBOX_BIN      use a local static busybox binary instead of downloading
#   OUT              output dir (default: work)
#   SOURCE_DATE_EPOCH fixed timestamp for reproducible packing (default: 0)
set -eu

DUMPS_DIR=${DUMPS_DIR:-dumps}
INIT_BOOT=${1:-$DUMPS_DIR/images/init_boot_b.img}
MKBOOTIMG=${MKBOOTIMG:-$HOME/mkbootimg/mkbootimg.py}
PATCH_VBMETA=${PATCH_VBMETA:-0}
BUSYBOX_APK=${BUSYBOX_APK:-}
BUSYBOX_SHA256=${BUSYBOX_SHA256:-}
BUSYBOX_BIN=${BUSYBOX_BIN:-}
OUT=${OUT:-work}
SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-0}
export SOURCE_DATE_EPOCH

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

[ -f "$INIT_BOOT" ] || {
    echo "missing stock init_boot: $INIT_BOOT" >&2
    echo "clone the private dumps (gh repo clone CodeVortax/rmx3830-dumps $DUMPS_DIR) or dump your device" >&2
    exit 1
}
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
print(f'stock init_boot: header v4 ok ({p})')
PY

if [ "$PATCH_VBMETA" = 1 ]; then
    VBMETA=${2:-$DUMPS_DIR/images/vbmeta_a.img}
    [ -f "$VBMETA" ] || { echo "PATCH_VBMETA=1 needs a stock vbmeta image: $VBMETA" >&2; exit 1; }
    echo "WARNING: PATCH_VBMETA=1 disables verity/verification in a copy of vbmeta." >&2
    echo "         Test-only. Do not keep this image on the device." >&2
else
    VBMETA=
    [ -z "${2:-}" ] || echo "note: second argument ignored (PATCH_VBMETA is not 1)" >&2
fi

rm -rf "$OUT/rd" "$OUT/bb"
mkdir -p "$OUT/rd" "$OUT/bb"

if [ -n "$BUSYBOX_BIN" ]; then
    cp "$BUSYBOX_BIN" "$OUT/rd/busybox"
    echo "busybox: $BUSYBOX_BIN" >&2
else
    URL=https://dl-cdn.alpinelinux.org/alpine/latest-stable/main/aarch64
    if [ -n "$BUSYBOX_APK" ]; then
        B=$BUSYBOX_APK
    else
        B=$(curl -fsSL "$URL/" | grep -o 'busybox-static-[0-9][^"]*\.apk' | head -1)
        [ -n "$B" ] || { echo "could not resolve busybox-static" >&2; exit 1; }
        echo "resolved busybox: $B (pin with BUSYBOX_APK=... BUSYBOX_SHA256=...)" >&2
    fi
    curl -fsSL -o "$OUT/bb/$B" "$URL/$B"
    if [ -n "$BUSYBOX_SHA256" ]; then
        echo "$BUSYBOX_SHA256  $OUT/bb/$B" | sha256sum -c -
    fi
    tar -xzf "$OUT/bb/$B" -C "$OUT/bb" 2>/dev/null
    cp "$OUT/bb/bin/busybox.static" "$OUT/rd/busybox"
fi
chmod 755 "$OUT/rd/busybox"
cp "$ROOT/tools/initramfs/init" "$OUT/rd/init"
chmod 755 "$OUT/rd/init"

# Vendor modules come from the stock vendor_boot ramdisk, not from this image.

# Deterministic archive: fixed mtime/owner and sorted entries.
find "$OUT/rd" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
( cd "$OUT/rd" && find . -mindepth 1 | LC_ALL=C sort | cpio -o -H newc -R 0:0 --reproducible 2>/dev/null | gzip -9 -n > "../ramdisk.gz" )

python3 "$MKBOOTIMG" --header_version 4 --ramdisk "$OUT/ramdisk.gz" -o "$OUT/init_boot_nura.img"

if [ -n "$VBMETA" ]; then
    python3 - "$VBMETA" "$OUT/vbmeta_a_patched.img" <<'PY'
import sys
src, dst = sys.argv[1], sys.argv[2]
d = bytearray(open(src, 'rb').read())
assert d[:4] == b'AVB0', 'not an AVB0 vbmeta image'
d[120:124] = (3).to_bytes(4, 'big')   # disable verity + verification
open(dst, 'wb').write(d)
PY
fi

ls -l "$OUT/init_boot_nura.img"
[ -z "$VBMETA" ] || ls -l "$OUT/vbmeta_a_patched.img"
sha256sum "$OUT/init_boot_nura.img"
