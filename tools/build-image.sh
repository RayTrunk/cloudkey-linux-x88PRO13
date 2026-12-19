#!/bin/bash
# Builds the SD card image for the X88 Pro 13 from rootfs.tar and a bootloader area.
#
# Usage: build-image.sh ROOTFS_TAR BOOTLOADER_BIN OUT_IMG [ROOT_SIZE]
#   BOOTLOADER_BIN  sectors 64..32767 of a bootable RK3528 SD card: idbloader (RKNS, DDR init + SPL)
#                   at sector 64 and U-Boot (FIT) at sector 16384; U-Boot must support extlinux
#   ROOT_SIZE       size of the root filesystem, default 2G; cloudkey-firstboot grows it to the card
# Layout: GPT, one Linux partition from sector 32768 (16 MiB) labelled "rootfs".
# The random PARTUUID of that partition is written to /etc/fstab and /boot/extlinux/extlinux.conf.
set -euo pipefail
export PATH=/usr/sbin:/sbin:$PATH

TAR=$(realpath "${1:?rootfs.tar is missing}")
BL=$(realpath "${2:?bootloader area is missing}")
OUT=$(realpath -m "${3:?output image is missing}")
SIZE=${4:-2G}
START=32768			# first sector of the root partition
BL_SECTOR=64

[ "$(stat -c %s "$BL")" -eq $(( (START - BL_SECTOR) * 512 )) ] || { echo "bootloader area must be sectors $BL_SECTOR..$((START - 1))" >&2; exit 1; }
[ "$(head -c 4 "$BL")" = RKNS ] || { echo "no Rockchip idbloader (RKNS) at the start of $BL" >&2; exit 1; }
[ "$(od -An -tx1 -j $(( (16384 - BL_SECTOR) * 512 )) -N4 "$BL" | tr -d ' ')" = d00dfeed ] || { echo "no U-Boot FIT at sector 16384" >&2; exit 1; }

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
PARTUUID=$(cat /proc/sys/kernel/random/uuid)
DISKUUID=$(cat /proc/sys/kernel/random/uuid)

# --- root filesystem from the tarball, then put the PARTUUID into two files ---
# same features as the Armbian SD card that this U-Boot reads, without orphan_file
mke2fs -q -t ext4 -O ^orphan_file -L rootfs -d "$TAR" "$TMP/root.ext4" "$SIZE"
for f in etc/fstab boot/extlinux/extlinux.conf; do
	tar -xOf "$TAR" "./$f" | sed "s/@ROOT_PARTUUID@/$PARTUUID/g" > "$TMP/${f##*/}"
	grep -q "$PARTUUID" "$TMP/${f##*/}" || { echo "no @ROOT_PARTUUID@ in $f" >&2; exit 1; }
	d=${f%/*}
	debugfs -w "$TMP/root.ext4" -f - > /dev/null <<-END
		cd /$d
		rm ${f##*/}
		write $TMP/${f##*/} ${f##*/}
		sif ${f##*/} uid 0
		sif ${f##*/} gid 0
		sif ${f##*/} mode 0100644
	END
	debugfs -R "cat /$f" "$TMP/root.ext4" 2>/dev/null | cmp -s - "$TMP/${f##*/}" || { echo "writing $f into the filesystem failed" >&2; exit 1; }
done
e2fsck -fn "$TMP/root.ext4" > /dev/null

# --- disk: GPT, bootloader, partition ---
ROOT_BYTES=$(stat -c %s "$TMP/root.ext4")
rm -f "$OUT"
truncate -s $(( START * 512 + ROOT_BYTES + 1024 * 1024 )) "$OUT"	# 1 MiB for the backup GPT
sfdisk -q "$OUT" <<-END
	label: gpt
	label-id: $DISKUUID
	first-lba: 2048
	start=$START, size=$(( ROOT_BYTES / 512 )), type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, uuid=$PARTUUID, name=rootfs
END
dd if="$BL" of="$OUT" bs=512 seek=$BL_SECTOR conv=notrunc status=none
dd if="$TMP/root.ext4" of="$OUT" bs=4M seek=$(( START * 512 )) oflag=seek_bytes conv=notrunc status=none

sfdisk -d "$OUT"
echo "PARTUUID $PARTUUID"
sha256sum "$OUT"
echo IMAGE-OK
