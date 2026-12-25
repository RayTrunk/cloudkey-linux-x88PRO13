#!/bin/bash
# Build the Seekwave EA6621Q (SV6160) WiFi/BT driver (GPL-2.0) out of tree
# against our kernel build directory and pack the stripped modules.
#
# Usage: build-ea6621q.sh <driver-src> <kernel-build-dir> <out-dir>
# Result: <out-dir>/ea6621q-<krel>.tgz with updates/ea6621q/*.ko
# Install on the box: tar xzf ... -C /usr/lib/modules/<krel> && depmod -a
set -euo pipefail

SRC=$(realpath "$1"); KBUILD=$(realpath "$2"); OUT=$(realpath -m "$3")
export ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- TMPDIR=/var/tmp

KREL=$(cat "$KBUILD/include/config/kernel.release")
# our fixes from patches/ea6621q, applied once (a second run finds them applied)
for p in "$(dirname "$(realpath "$0")")"/../patches/ea6621q/*.patch; do
	[ -f "$p" ] || continue
	if patch -d "$SRC" -p1 -R -s -f --dry-run < "$p" > /dev/null 2>&1; then continue; fi
	patch -d "$SRC" -p1 -s -N < "$p"
done
# warnings contain the names of header files: without the path of the build machine
KSRC=$(realpath "$KBUILD/source" 2> /dev/null || echo "$KBUILD")
make -C "$KBUILD" M="$SRC" KCFLAGS="-fmacro-prefix-map=$KSRC/=" -j"$(nproc)" modules

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
DEST="$STAGE/updates/ea6621q"
mkdir -p "$DEST" "$OUT"
for ko in skw_sdio skw_bootcoms skw skwbt; do
    f=$(find "$SRC" -name "$ko.ko" | head -n1)
    [ -n "$f" ] || { echo "missing module $ko.ko" >&2; exit 1; }
    "${CROSS_COMPILE}strip" --strip-debug -o "$DEST/$ko.ko" "$f"
done

vm=$(modinfo -F vermagic "$DEST/skw.ko")
case "$vm" in "$KREL "*) ;; *) echo "vermagic mismatch: $vm" >&2; exit 1 ;; esac

tar czf "$OUT/ea6621q-$KREL.tgz" -C "$STAGE" updates
sha256sum "$OUT/ea6621q-$KREL.tgz"
