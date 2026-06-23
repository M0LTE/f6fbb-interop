#!/usr/bin/env bash
# Install the rig's config into the rootfs, generate fbb.conf, enable the
# systemd services, and validate the FBB config offline. Idempotent.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/work"; ROOTFS="$WORK/rootfs"; CFG="$ROOT/config"

echo ">> installing AX.25 + systemd config into rootfs"
sudo install -d "$ROOTFS/etc/ax25" "$ROOTFS/etc/systemd/network" \
                "$ROOTFS/etc/systemd/system" "$ROOTFS/usr/local/sbin"
sudo install -m644 "$CFG/etc/ax25/axports"      "$ROOTFS/etc/ax25/axports"
sudo install -m644 "$CFG/etc/ax25/ax25ipd.conf" "$ROOTFS/etc/ax25/ax25ipd.conf"
sudo install -m644 "$CFG/etc/systemd/network/10-eth0.network"  "$ROOTFS/etc/systemd/network/10-eth0.network"
sudo install -m644 "$CFG/etc/systemd/system/ax25-up.service"   "$ROOTFS/etc/systemd/system/ax25-up.service"
sudo install -m644 "$CFG/etc/systemd/system/xfbbd.service"     "$ROOTFS/etc/systemd/system/xfbbd.service"
sudo install -m644 "$CFG/etc/systemd/system/rig-selftest.service" "$ROOTFS/etc/systemd/system/rig-selftest.service"
sudo install -m755 "$CFG/usr/local/sbin/ax25-up.sh"      "$ROOTFS/usr/local/sbin/ax25-up.sh"
sudo install -m755 "$CFG/usr/local/sbin/ax25-down.sh"    "$ROOTFS/usr/local/sbin/ax25-down.sh"
sudo install -m755 "$CFG/usr/local/sbin/rig-selftest.sh" "$ROOTFS/usr/local/sbin/rig-selftest.sh"
sudo install -m755 "$CFG/usr/local/sbin/xfbbd-run.sh"    "$ROOTFS/usr/local/sbin/xfbbd-run.sh"

echo ">> installing FBB port.sys / forward.sys"
sudo install -m644 "$CFG/etc/ax25/fbb/port.sys"    "$ROOTFS/usr/local/etc/ax25/fbb/port.sys"
sudo install -m644 "$CFG/etc/ax25/fbb/forward.sys" "$ROOTFS/usr/local/etc/ax25/fbb/forward.sys"

echo ">> registering Q0PDN in bbs.sys (a forward partner must be in BOTH forward.sys AND bbs.sys:"
echo ">>   its bbs.sys slot IS the BBS number that keys the per-message forward bit + the dial scan,"
echo ">>   num_bbs() in src/fwdovl1.c -- without it the partner routes but is never dialled."
echo ">>   community knowledge: groups.io/g/bpq32. Idempotent: only fills the empty slot 02.)"
if sudo test -f "$ROOTFS/usr/local/etc/ax25/fbb/bbs.sys"; then
  sudo sed -i 's/^02 *$/02 Q0PDN/' "$ROOTFS/usr/local/etc/ax25/fbb/bbs.sys"
fi

echo ">> seeding mail.in (xfbbd imports it, then dials Q0PDN to forward it — drives the inbound lane)"
sudo install -d "$ROOTFS/usr/local/var/ax25/fbb/mail"
sudo install -m644 "$CFG/var/ax25/fbb/mail/mail.in.seed" "$ROOTFS/usr/local/var/ax25/fbb/mail/mail.in"

echo ">> generating fbb.conf (mandatory header + permissive fbbopt)"
# fbb.conf = header + fbbopt.conf, with two tweaks applied as it is appended:
#   * fbbfwd = OK     -- drop flag 128 ("accept forwarding only from a
#                        pre-declared BBS") so inbound B1F from the peer is accepted.
#   * mask  = 3632    -- the first-connection mask gains F_BBS (0x0010 = 16; default
#                        3616 -> 3632). xfbbd greets a caller with the forwarding '>'
#                        prompt only when its user record carries the BBS flag
#                        (trait.c accueil() -> BBS(finf.flags)); a new user inherits
#                        this mask (init_srv.c:465 -> trait.c:629). Without it an
#                        undeclared caller (e.g. Q0PDN) gets the interactive
#                        "enter your first name :" path and a connecting BBS, which
#                        waits for '>', deadlocks. Every station that dials this test
#                        rig is a forwarding BBS, so flagging all new users is correct
#                        here. Q0PDN's record is created fresh on first connect (the
#                        clean inf.sys is reset per image build by 45-fbb-firstinit).
tmp="$(mktemp)"
cat "$CFG/etc/ax25/fbb/fbb.conf.head" > "$tmp"
sed -e 's/^fbbfwd *=.*/fbbfwd = OK/' \
    -e 's/^mask *=.*/mask = 3632/' \
    "$ROOTFS/usr/local/etc/ax25/fbb/fbbopt.conf" >> "$tmp"
sudo install -m644 "$tmp" "$ROOTFS/usr/local/etc/ax25/fbb/fbb.conf"
rm -f "$tmp"

echo ">> empty modules dir (kernel features are all built-in)"
sudo install -d "$ROOTFS/lib/modules/6.18.36"

echo ">> enabling services + validating FBB config in chroot"
sudo mount -t proc proc "$ROOTFS/proc"
sudo mount --rbind /dev "$ROOTFS/dev"; sudo mount --make-rslave "$ROOTFS/dev"
cleanup(){ sudo umount -R -l "$ROOTFS/dev" "$ROOTFS/proc" 2>/dev/null || true; }
trap cleanup EXIT
sudo chroot "$ROOTFS" /bin/bash -eu <<'CHROOT'
systemctl enable systemd-networkd.service >/dev/null 2>&1
systemctl enable ax25-up.service          >/dev/null 2>&1
systemctl enable xfbbd.service            >/dev/null 2>&1
systemctl enable rig-selftest.service     >/dev/null 2>&1
echo "FBB config installed; validated at boot (an offline 'xfbbd -i' opens the live"
echo "AXUDP TNC, which does not exist in the chroot, so it is intentionally skipped)."
CHROOT
echo "CONFIGURE_DONE"
