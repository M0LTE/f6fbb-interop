#!/usr/bin/env bash
# End-to-end interop test:
#   1. boot the guest in tap mode (bridge f6fbbr0 192.168.76.1/24)
#   2. wait for the guest boot self-test to PASS
#   3. bring up the linbpq peer (Q0BPQ) and drive an AXUDP connect to Q0FBB-1
#   4. tear the guest down
# KVM if /dev/kvm is present, else TCG (slow). Run in the background under TCG.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOG="$ROOT/artifacts/boot.log"
TIMEOUT_TICKS="${TIMEOUT_TICKS:-300}"   # *2s

rm -f "$LOG" "$ROOT/artifacts/qemu.out"
echo ">> booting guest (NET=tap) in background"
CONSOLE=file NET=tap MEM="${MEM:-1536}" SMP="${SMP:-2}" bash "$ROOT/run/run-vm.sh" \
  >"$ROOT/artifacts/qemu.out" 2>&1 &

echo ">> waiting for guest self-test (RIG-SELFTEST RESULT=)"
res=""
for _ in $(seq 1 "$TIMEOUT_TICKS"); do
  grep -qa 'RIG-SELFTEST RESULT=PASS' "$LOG" 2>/dev/null && { res=PASS; break; }
  grep -qaE 'RIG-SELFTEST RESULT=FAIL|Kernel panic' "$LOG" 2>/dev/null && { res=FAIL; break; }
  sleep 2
done
echo ">> guest self-test: ${res:-TIMEOUT}"

vrc=1
if [ "$res" = PASS ]; then
  echo ">> running AXUDP interop validation (linbpq Q0BPQ -> Q0FBB-1)"
  bash "$ROOT/validator/validate.sh"; vrc=$?
else
  echo ">> guest did not pass self-test; dumping last boot log lines:"
  tail -n 30 "$LOG" 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g'
fi

echo ">> tearing down guest + validator"
sudo pkill -9 qemu-system 2>/dev/null || true   # match by name; -f would match this script's own cmdline
docker rm -f f6fbb-validator >/dev/null 2>&1 || true
echo ">> interop exit code: $vrc"
exit "$vrc"
