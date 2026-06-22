#!/usr/bin/env bash
# Build a minimal Debian rootfs (native, no KVM needed) and apply base guest
# config: hostname, serial autologin, DHCP, fstab. AX.25/FBB build + service
# wiring happen in later scripts (20/30/50). Idempotent.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/work"; ROOTFS="$WORK/rootfs"
SUITE="${SUITE:-trixie}"
MIRROR="${MIRROR:-http://deb.debian.org/debian}"

if [ ! -e "$ROOTFS/etc/os-release" ]; then
  echo ">> debootstrap $SUITE (amd64) -> $ROOTFS"
  sudo debootstrap --arch=amd64 --variant=minbase \
    --include=systemd-sysv,udev,dbus,iproute2,iputils-ping,netbase,ca-certificates,locales,procps,kmod,nano,less,isc-dhcp-client,libc-bin \
    "$SUITE" "$ROOTFS" "$MIRROR"
else
  echo ">> rootfs already present, skipping debootstrap"
fi

echo ">> base guest config"
echo "f6fbb" | sudo tee "$ROOTFS/etc/hostname" >/dev/null
echo 'root:fbb' | sudo chroot "$ROOTFS" chpasswd

# NOTE: deliberately NO serial autologin. With a file-backed serial console the
# autologin shell reads EOF, exits, and the getty respawns in a tight loop that
# floods the console log. A plain "f6fbb login:" prompt (root / fbb) sits idle.

# DHCP on eth0 (QEMU user-net; kernel cmdline pins net.ifnames=0 -> eth0)
cat <<'EOF' | sudo tee "$ROOTFS/etc/systemd/network/10-eth0.network" >/dev/null
[Match]
Name=eth0
[Network]
DHCP=yes
EOF
sudo chroot "$ROOTFS" systemctl enable systemd-networkd >/dev/null 2>&1 || true

echo '/dev/vda / ext4 defaults 0 1' | sudo tee "$ROOTFS/etc/fstab" >/dev/null
echo "ROOTFS_BASE_OK"
