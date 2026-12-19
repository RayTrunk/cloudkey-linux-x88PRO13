#!/bin/bash
# Downloads the Seekwave EA6521QF/SV6160 WiFi/BT driver source (GPL-2.0) and its firmware
# from joilg/x88pro (Armbian extension ea6x21q) at a fixed commit and checks the checksums.
#
# Usage: fetch-seekwave.sh <out-dir>
# Result: <out-dir>/src (driver source for build-ea6621q.sh), <out-dir>/firmware (for rootfs/build.sh)
set -euo pipefail

COMMIT=54266daa699f0bc06962fc41821ce0ef735b06db
BASE="https://raw.githubusercontent.com/joilg/x88pro/$COMMIT/userpatches/extensions/ea6x21q"
OUT=$(realpath -m "${1:?out-dir is missing}")

SOURCE_SUM=f9fbd6e4c049368d99291703405395f9c36a0689aa9e2b4320b4da8af13b91e5
FIRMWARE_SUMS="3dd9aeda258dd278e0a0955adaa51c2893e58b5f8810e67dbce9ec6b13fb5fdf  EA6521QF_SEEKWAVE_R00005.bin
6137e0610a0468c0d11389267d31dd85ff7b5c5cb40d4d57112bd9b638cc8321  RAM_RW_KERNEL_DRAM.bin
9121b9486fd9c3c5243e1e98e2e9b3bf3e9db8d43603ea33a06e3713eecf8dd1  ROM_EXEC_KERNEL_IRAM.bin
a562b81206192cd993df1f4e0b0213819914f908e5424ee601023d25bbad9e33  sv6160.nvbin
1bb53545c5d67500c6141353b7ba8e2c8cb4b8b61d2f0835eec218f7a37efd44  sv6160lite.nvbin
1bb53545c5d67500c6141353b7ba8e2c8cb4b8b61d2f0835eec218f7a37efd44  sv6316.nvbin"

get() { curl -fL --retry 3 --proto '=https' -sS -o "$2" "$1"; }

mkdir -p "$OUT/firmware" "$OUT/src"
get "$BASE/source/ea6621q-1.0.tar.gz" "$OUT/ea6621q-1.0.tar.gz"
echo "$SOURCE_SUM  $OUT/ea6621q-1.0.tar.gz" | sha256sum -c --quiet
find "$OUT/src" -mindepth 1 -delete
tar -xzf "$OUT/ea6621q-1.0.tar.gz" -C "$OUT/src"

while read -r _ f; do
	get "$BASE/firmware/$f" "$OUT/firmware/$f"
done <<< "$FIRMWARE_SUMS"
(cd "$OUT/firmware" && sha256sum -c --quiet <<< "$FIRMWARE_SUMS")
echo "Seekwave driver and firmware in $OUT"
