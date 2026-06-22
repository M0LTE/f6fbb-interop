#!/usr/bin/env bash
# Fetch all upstream sources into work/. Idempotent.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/work"
KVER="${KVER:-6.18.36}"     # last 6.18 LTS point release that still ships net/ax25
FBBVER="${FBBVER:-7.0.11}"  # latest LinFBB (F6FBB) source release
mkdir -p "$WORK"
cd "$WORK"

if [ ! -f "linux-$KVER.tar.xz" ]; then
  echo ">> downloading linux-$KVER ..."
  curl -fSL --retry 3 -o "linux-$KVER.tar.xz" \
    "https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-$KVER.tar.xz"
fi

if [ ! -d linuxax25 ]; then
  echo ">> cloning ve7fet/linuxax25 (libax25, ax25-tools, ax25-apps) ..."
  git clone --depth 1 https://github.com/ve7fet/linuxax25.git
fi

if [ ! -f "fbb-$FBBVER.tar.gz" ]; then
  echo ">> downloading fbb-$FBBVER (LinFBB) ..."
  curl -fSL --retry 3 -o "fbb-$FBBVER.tar.gz" \
    "https://downloads.sourceforge.net/project/linfbb/fbb-$FBBVER.tar.gz"
fi

echo ">> sources ready in $WORK:"
ls -la
