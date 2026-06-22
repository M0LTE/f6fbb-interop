#!/usr/bin/env bash
# Interop validation: bring up the linbpq peer (Q0BPQ) and drive an AXUDP
# connect to the F6FBB guest (Q0FBB-1), asserting F6FBB answers with its FBB SID.
# Requires the guest already booted in tap mode (run/run-vm.sh NET=tap).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NAME="${NAME:-f6fbb-validator}"
IMAGE="${IMAGE:-m0lte/linbpq:latest}"

echo ">> (re)starting linbpq validator container ($IMAGE, --network host, BPQMail)"
docker rm -f "$NAME" >/dev/null 2>&1 || true
docker run -d --name "$NAME" --network host \
  -v "$ROOT/validator/data:/data" "$IMAGE" mail >/dev/null

echo ">> waiting for linbpq node telnet (127.0.0.1:8010)"
for _ in $(seq 1 30); do
  if (exec 3<>/dev/tcp/127.0.0.1/8010) 2>/dev/null; then exec 3>&- 3<&-; break; fi
  sleep 1
done

echo ">> driving AXUDP connect Q0BPQ -> Q0FBB-1"
set +e
python3 "$ROOT/validator/bpq_connect.py" 127.0.0.1 8010 admin changeme Q0FBB-1 2
rc=$?
set -e

echo ">> ---- linbpq container log (tail) ----"
docker logs "$NAME" 2>&1 | tail -25 || true
echo ">> validation exit code: $rc"
exit $rc
