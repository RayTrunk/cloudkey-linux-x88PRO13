#!/bin/bash
# Builds the cloudkey-linux-x88PRO13 kernel in WSL.
# Usage: build-kernel.sh <linux-tree> <build-dir> <output-dir>
#   <linux-tree>: Linux 7.3.6 with tools/apply-armbian-patches.sh applied
set -eu
T=$1 B=$2 O=$3
R=$(cd "$(dirname "$0")/.." && pwd)
export ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- TMPDIR=/var/tmp
export KBUILD_BUILD_USER=cloudkey-linux KBUILD_BUILD_HOST=x88PRO13
export LOCALVERSION=	# set (empty): no "+" for a git tree that is not on a tag
for p in "$R"/patches/linux/*.patch; do	# applied once; a tree that already has it is left as it is
	if git -C "$T" apply --check -R "$p" 2> /dev/null; then echo "already applied: ${p##*/}"
	else git -C "$T" apply "$p" && echo "applied: ${p##*/}"; fi
done
cp "$R/dts/rk3528-x88pro13.dts" "$T/arch/arm64/boot/dts/rockchip/"
grep -q rk3528-x88pro13.dtb "$T/arch/arm64/boot/dts/rockchip/Makefile" ||
	echo 'dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3528-x88pro13.dtb' >> "$T/arch/arm64/boot/dts/rockchip/Makefile"
mkdir -p "$B" "$O"
cp "$R/kernel/config" "$B/.config"
(cd "$T" && scripts/kconfig/merge_config.sh -m -O "$B" "$B/.config" "$R/kernel/x88pro13.config" > /dev/null)
make -C "$T" O="$B" olddefconfig > /dev/null
for o in $(grep -E '^CONFIG_' "$R/kernel/x88pro13.config" | cut -d= -f1); do	# fragment must survive olddefconfig
	grep -qxF "$(grep -E "^$o=" "$R/kernel/x88pro13.config")" "$B/.config" || { echo "config $o not applied" >&2; exit 1; }
done
make -C "$T" O="$B" -j"$(nproc)" Image modules rockchip/rk3528-x88pro13.dtb	# only our DTB: other boards' DTBs need the skipped patches
KREL=$(make -s -C "$T" O="$B" kernelrelease)
rm -rf "$O/modules" && make -C "$T" O="$B" INSTALL_MOD_PATH="$O/modules" INSTALL_MOD_STRIP=1 modules_install > /dev/null
rm -f "$O/modules/lib/modules/$KREL/build"
rm -f "$O"/Image-* "$O"/config-* "$O"/modules-*.tar.gz	# only the kernel just built, the rootfs build takes it from here
cp "$B/arch/arm64/boot/Image" "$O/Image-$KREL"
cp "$B/arch/arm64/boot/dts/rockchip/rk3528-x88pro13.dtb" "$O/"
cp "$B/.config" "$O/config-$KREL"
tar -C "$O/modules" -czf "$O/modules-$KREL.tar.gz" lib
echo "built $KREL"
ls -l "$O"
