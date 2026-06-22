#!/usr/bin/env bash
# FBB first-init. On its first run xfbbd creates data files (statis.dat,
# dirmes.sys, inf.sys, satel.dat, ETAT.SYS, ...), prompting "create? (Y/N)" for
# each on the sysop console. We run it once here answering Y, so the files are
# baked into the image and the RUNTIME xfbbd needs no prompts (plain blocking
# stdin). xfbbd reads the console with read(0,256), which gulps a whole burst and
# uses only the first byte, so the Y answers must be PACED one-per-read.
#
# Needs the ax25 + mkiss kernel modules on the BUILD host (this is an AX.25
# project) so xfbbd completes init (binds Q0FBB-1) and all files get created.
# Idempotent.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
R="$ROOT/work/rootfs"
F="$R/usr/local/var/ax25/fbb"

if sudo test -s "$F/statis.dat" && sudo test -s "$F/dirmes.sys" && sudo test -s "$F/inf.sys"; then
  echo "FBB data files already present; skipping first-init."
  exit 0
fi

sudo modprobe ax25 mkiss 2>/dev/null || echo "WARN: could not load ax25/mkiss on build host"
sudo mount -t proc proc "$R/proc" 2>/dev/null
sudo mount --rbind /dev "$R/dev" 2>/dev/null; sudo mount --make-rslave "$R/dev" 2>/dev/null
sudo mount -t devpts devpts "$R/dev/pts" -o rw,newinstance,ptmxmode=0666,mode=620,gid=5 2>/dev/null
sudo sh -c "rm -f $R/dev/ptmx; ln -s pts/ptmx $R/dev/ptmx"
cleanup(){ sudo pkill -9 xfbbd ax25ipd kissattach 2>/dev/null; sudo pkill -9 -f 'sleep infinity' 2>/dev/null
           sudo umount -R -l "$R/dev/pts" "$R/dev" "$R/proc" 2>/dev/null; }
trap cleanup EXIT

echo ">> first-init: bringing up AX.25 chain + running xfbbd with a paced Y-feeder"
sudo chroot "$R" /bin/bash <<'EOS'
set +e
stdbuf -oL /usr/sbin/ax25ipd -f -c /etc/ax25/ax25ipd.conf >/run/axout 2>&1 &
sleep 1; PTS=$(grep -oE "/dev/pts/[0-9]+" /run/axout | head -1)
[ -n "$PTS" ] && /usr/sbin/kissattach "$PTS" axudp >/dev/null 2>&1
cd /usr/local/var/ax25/fbb
# Paced feeder: one "Y" every 0.4s (so each prompt's read(0) sees exactly one),
# then block so xfbbd does not busy-spin once prompts are done.
( for _ in $(seq 1 150); do echo Y; sleep 0.4; done; exec sleep infinity ) | /usr/local/sbin/xfbbd >/tmp/fbbinit.log 2>&1 &
for i in $(seq 1 75); do grep -qi Q0FBB /proc/net/ax25 2>/dev/null && break; sleep 1; done
if grep -qi Q0FBB /proc/net/ax25 2>/dev/null; then echo ">> Q0FBB-1 bound; init complete after ${i}s"; else echo ">> WARN: port not bound after ${i}s"; fi
ls -la statis.dat dirmes.sys inf.sys ETAT.SYS sat/satel.dat 2>/dev/null
pkill -9 xfbbd 2>/dev/null; pkill -9 -f 'sleep infinity' 2>/dev/null
EOS
echo "FBB_FIRSTINIT_DONE"
