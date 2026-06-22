#!/usr/bin/env bash
# Boot the F6FBB-on-kernel guest under QEMU.
#
# Env knobs:
#   NET=tap|user   tap (default): bridge f6fbbr0 192.168.76.1/24 + tap (AXUDP
#                  interop); user: simple user-net w/ UDP/10093 hostfwd (boot test)
#   CONSOLE=stdio|file   stdio (default, interactive) or file -> artifacts/boot.log
#   MEM, SMP       guest memory (MB) / vcpus
# Uses KVM if /dev/kvm is present, else falls back to TCG (software emulation).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KVER="${KVER:-6.18.36}"
KERNEL="$ROOT/artifacts/bzImage-$KVER"
IMG="$ROOT/artifacts/f6fbb-guest.ext4"
NET="${NET:-tap}"; CONSOLE="${CONSOLE:-stdio}"
BR="${BR:-f6fbbr0}"; TAP="${TAP:-f6tap0}"
MEM="${MEM:-1024}"; SMP="${SMP:-2}"

[ -r "$KERNEL" ] || { echo "missing $KERNEL (run build/10-kernel.sh)"; exit 1; }
[ -r "$IMG" ]    || { echo "missing $IMG (run build/60-image.sh)"; exit 1; }

if [ -e /dev/kvm ] && [ -w /dev/kvm ]; then
  ACCEL=(-machine accel=kvm -cpu host); echo ">> acceleration: KVM (native)"
else
  ACCEL=(-machine accel=tcg -cpu max);  echo ">> acceleration: TCG (no /dev/kvm; software emulation - slow)"
fi

MAC=52:54:00:f6:fb:b2
case "$NET" in
  user) NETDEV=(-netdev "user,id=n0,hostfwd=udp::10093-:10093"
                -device "virtio-net-pci,netdev=n0,mac=$MAC") ; SUDO="" ;;
  tap)
    echo ">> ensuring bridge $BR (192.168.76.1/24) + tap $TAP"
    sudo ip link show "$BR"  >/dev/null 2>&1 || sudo ip link add "$BR" type bridge
    sudo ip -4 addr show dev "$BR" | grep -q 192.168.76.1 || sudo ip addr add 192.168.76.1/24 dev "$BR"
    sudo ip link set "$BR" up
    sudo ip link show "$TAP" >/dev/null 2>&1 || sudo ip tuntap add dev "$TAP" mode tap user root
    sudo ip link set "$TAP" master "$BR"; sudo ip link set "$TAP" up
    NETDEV=(-netdev "tap,id=n0,ifname=$TAP,script=no,downscript=no"
            -device "virtio-net-pci,netdev=n0,mac=$MAC") ; SUDO="sudo" ;;
  *) echo "unknown NET=$NET"; exit 1 ;;
esac

case "$CONSOLE" in
  stdio) CON=(-nographic) ;;
  file)  CON=(-display none -serial "file:$ROOT/artifacts/boot.log") ;;
  *) echo "unknown CONSOLE=$CONSOLE"; exit 1 ;;
esac

APPEND="root=/dev/vda rw console=ttyS0 net.ifnames=0"
# ONESHOT=1 -> guest runs the boot self-test then powers off (clean automated runs)
[ -n "${ONESHOT:-}" ] && APPEND="$APPEND rig.oneshot"

exec $SUDO qemu-system-x86_64 \
  "${ACCEL[@]}" -smp "$SMP" -m "$MEM" \
  -kernel "$KERNEL" \
  -append "$APPEND" \
  -drive "file=$IMG,if=virtio,format=raw" \
  "${NETDEV[@]}" \
  "${CON[@]}"
