#!/usr/bin/env bash
# Build the AX.25 userland (ve7fet: libax25, ax25-tools, ax25-apps) and LinFBB
# INSIDE the Debian rootfs chroot, so all binaries match the guest's glibc/ABI.
# Native amd64-on-amd64 chroot (no qemu-user needed). Idempotent.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/work"; ROOTFS="$WORK/rootfs"
FBBVER="${FBBVER:-7.0.11}"

echo ">> staging sources into rootfs /build"
sudo mkdir -p "$ROOTFS/build"
sudo rsync -a --delete --exclude '.git' "$WORK/linuxax25/"      "$ROOTFS/build/linuxax25/"
sudo rsync -a --delete            "$WORK/fbb-$FBBVER/"          "$ROOTFS/build/fbb-$FBBVER/"
sudo cp /etc/resolv.conf "$ROOTFS/etc/resolv.conf"

echo ">> mounting pseudo-filesystems for chroot"
sudo mount -t proc proc "$ROOTFS/proc"
sudo mount --rbind /sys "$ROOTFS/sys"; sudo mount --make-rslave "$ROOTFS/sys"
sudo mount --rbind /dev "$ROOTFS/dev"; sudo mount --make-rslave "$ROOTFS/dev"
cleanup() { sudo umount -R -l "$ROOTFS/dev" "$ROOTFS/sys" "$ROOTFS/proc" 2>/dev/null || true; }
trap cleanup EXIT

sudo chroot "$ROOTFS" /usr/bin/env FBBVER="$FBBVER" /bin/bash -euxo pipefail <<'CHROOT'
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
    build-essential autoconf automake libtool pkg-config m4 \
    zlib1g-dev libncurses-dev

# --- ve7fet AX.25 suite: libax25 first (provides -lax25 + headers) ---
for comp in libax25 ax25tools ax25apps; do
  cd "/build/linuxax25/$comp"
  ./autogen.sh
  ./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var CFLAGS="-g -O2 -fcommon"
  make -j"$(nproc)"
  make install
done
ldconfig

# --- LinFBB (F6FBB). gcc-14 promotes several warnings to errors; relax them
#     for this 2021-era C so the build completes. Use the shipped ./configure. ---
cd "/build/fbb-$FBBVER"
FBBCFLAGS="-g -O2 -fcommon \
 -Wno-error=implicit-function-declaration -Wno-error=implicit-int \
 -Wno-error=incompatible-pointer-types -Wno-error=int-conversion \
 -Wno-error=return-mismatch -Wno-error=format-security"
./configure --disable-x-utils CFLAGS="$FBBCFLAGS"
make -j"$(nproc)"
make install
make installconf
ldconfig

echo "=== installed binaries ==="
ls -l /usr/sbin/ax25ipd /usr/sbin/ax25d /usr/sbin/kissattach /usr/sbin/axparms
ls -l /usr/local/sbin/xfbbd
echo "CHROOT_BUILD_OK"
CHROOT

echo "BUILD_IN_CHROOT_DONE"
