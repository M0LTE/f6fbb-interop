#!/usr/bin/env bash
# Build Linux $KVER as a QEMU-bootable bzImage with in-kernel AX.25 built-in.
# Runs natively on the host (fast); produces artifacts/bzImage-$KVER.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/work"
KVER="${KVER:-6.18.36}"
SRC="$WORK/linux-$KVER"
JOBS="${JOBS:-$(nproc)}"

cd "$WORK"
[ -d "$SRC" ] || { echo ">> extracting linux-$KVER ..."; tar xf "linux-$KVER.tar.xz"; }

# Hard sanity check: prove this tree really still contains the AX.25 stack.
for d in net/ax25 net/netrom net/rose drivers/net/hamradio; do
  [ -d "$SRC/$d" ] || { echo "FATAL: $d missing -- $KVER does NOT contain AX.25"; exit 1; }
done
echo ">> confirmed in-kernel AX.25 present in $KVER (net/ax25, netrom, rose, hamradio)"

cd "$SRC"
make defconfig
scripts/kconfig/merge_config.sh -m .config "$ROOT/config/kernel-ax25.fragment"
make olddefconfig

echo "=== resolved AX.25-relevant config ==="
for s in HAMRADIO AX25 AX25_DAMA_SLAVE NETROM ROSE MKISS PACKET \
         VIRTIO_BLK VIRTIO_NET EXT4_FS SERIAL_8250_CONSOLE; do
  printf '  CONFIG_%s=%s\n' "$s" "$(scripts/config --state "$s" 2>/dev/null || echo '?')"
done

echo ">> building bzImage with -j$JOBS ..."
make -j"$JOBS" bzImage
mkdir -p "$ROOT/artifacts"
cp -v arch/x86/boot/bzImage "$ROOT/artifacts/bzImage-$KVER"
echo "KERNEL_BUILD_OK $KVER -> artifacts/bzImage-$KVER"
