#!/usr/bin/env bash
# Pack the configured rootfs into a raw ext4 image that QEMU boots directly.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/work"; ROOTFS="$WORK/rootfs"
IMG="$ROOT/artifacts/f6fbb-guest.ext4"
SIZE="${SIZE:-3072M}"

echo ">> cleaning build scratch + caches from rootfs"
sudo rm -rf "$ROOTFS/build"
sudo rm -rf "$ROOTFS/var/cache/apt/archives/"*.deb 2>/dev/null || true
sudo rm -rf "$ROOTFS/var/lib/apt/lists/"* 2>/dev/null || true
sudo rm -f  "$ROOTFS/etc/resolv.conf"   # guest manages its own

echo ">> building ext4 image ($SIZE) prepopulated from rootfs"
rm -f "$IMG"
# mkfs.ext4 -d populates the filesystem directly from a directory tree.
sudo mkfs.ext4 -q -F -L f6fbbroot -d "$ROOTFS" "$IMG" "$SIZE"
sudo chown "$(id -un):$(id -gn)" "$IMG"
echo "IMAGE_OK -> $IMG"
ls -la "$IMG"
