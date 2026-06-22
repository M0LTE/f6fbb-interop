#!/bin/bash
# Bring up the AXUDP <-> kernel-AX.25 datapath:
#   ax25ipd (UDP/10093) <-> /dev/ptmx <-> kissattach -> ax0 (kernel AX.25)
set -euo pipefail
CONF=/etc/ax25/ax25ipd.conf
OUT=/run/ax25ipd.out
: > "$OUT"

# ax25ipd daemonizes by default; -f keeps it foreground so we own the pid and
# can read the Unix98 slave pty it prints. stdbuf -oL defeats block-buffering
# to the redirected file.
stdbuf -oL /usr/sbin/ax25ipd -f -c "$CONF" >"$OUT" 2>&1 &
echo $! >/run/ax25ipd.pid

PTS=""
for _ in $(seq 1 100); do
  PTS=$(grep -oE '/dev/pts/[0-9]+' "$OUT" | head -n1 || true)
  [ -n "$PTS" ] && break
  pgrep -x ax25ipd >/dev/null || break        # ax25ipd died early
  sleep 0.1
done
if [ -z "$PTS" ]; then
  echo "ERROR: ax25ipd did not report a slave pty. Its output was:" >&2
  cat "$OUT" >&2 || true
  exit 1
fi
echo "ax25ipd slave pty: $PTS"

# KISS line discipline -> ax0, callsign from the 'axudp' axports entry.
/usr/sbin/kissattach "$PTS" axudp
/usr/sbin/kissparms -p axudp -t 50 -l 50 -s 50 -r 10 2>/dev/null || true

ip -brief link show ax0 || true
echo "ax25-up complete"
