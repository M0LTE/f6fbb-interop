#!/bin/bash
# Boot-time self-test: prove AXUDP <-> kernel-AX.25 <-> F6FBB is up, dump
# diagnostics, and (if rig.oneshot is on the kernel cmdline) power off so an
# automated file-console boot terminates cleanly.
exec >/dev/console 2>&1
echo "######## RIG-SELFTEST BEGIN ########"
# Wait (up to ~40s) for xfbbd to finish its -i check and bind Q0FBB-1 in the
# kernel AX.25 socket table — that is the real "BBS is listening" signal.
for _ in $(seq 1 90); do grep -qi 'Q0FBB' /proc/net/ax25 2>/dev/null && break; sleep 1; done

ok=1
echo "-- kernel --"; uname -r
echo "-- ax0 --"; ip -br addr show ax0 2>/dev/null || { echo "FAIL: ax0 missing"; ok=0; }
echo "-- udp/10093 --"; ss -lunH 2>/dev/null | grep -q ':10093' && echo "OK: ax25ipd udp/10093 listening" || { echo "FAIL: udp/10093 not listening"; ok=0; }
echo "-- /proc/net/ax25 --"; cat /proc/net/ax25 2>/dev/null || echo "(none)"
echo "-- procs --"; pgrep -a ax25ipd || { echo "FAIL: ax25ipd not running"; ok=0; }
pgrep -a xfbbd || { echo "FAIL: xfbbd not running"; ok=0; }
echo "-- services --"; systemctl is-active ax25-up.service xfbbd.service 2>/dev/null
if grep -qi Q0FBB /proc/net/ax25 2>/dev/null; then echo "OK: Q0FBB-1 listening in /proc/net/ax25"; else echo "FAIL: Q0FBB-1 not listening"; ok=0; fi
[ "$ok" = 1 ] && echo "######## RIG-SELFTEST RESULT=PASS ########" || echo "######## RIG-SELFTEST RESULT=FAIL ########"

echo "==== DIAGNOSTICS ===="
echo "---- ax25-up.service ----"; systemctl --no-pager -l status ax25-up.service 2>&1 | sed -n '1,20p'
echo "---- ax25ipd output (/run/ax25ipd.out) ----"; cat /run/ax25ipd.out 2>/dev/null
echo "---- xfbbd.service ----"; systemctl --no-pager status xfbbd.service 2>&1 | sed -n '1,12p'
echo "---- /var/log/fbb.log (tail) ----"; tail -n 15 /var/log/fbb.log 2>/dev/null
echo "######## RIG-SELFTEST END ########"

if grep -qw rig.oneshot /proc/cmdline; then
  echo "(rig.oneshot set -> powering off)"
  systemctl poweroff --no-block 2>/dev/null || poweroff -f
fi
