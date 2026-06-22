#!/bin/bash
# Tear down the AXUDP datapath.
set -uo pipefail
pkill -f 'kissattach .*axudp' 2>/dev/null || true
if [ -f /run/ax25ipd.pid ]; then
  kill "$(cat /run/ax25ipd.pid)" 2>/dev/null || true
  rm -f /run/ax25ipd.pid
fi
if ip link show ax0 >/dev/null 2>&1; then
  ip link set ax0 down 2>/dev/null || true
fi
echo "ax25-down complete"
