#!/bin/bash
# Applies the Armbian rockchip64-7.3 patch series (alphabetical, like Armbian)
# and the joilg X88 Pro userpatches to a clean Linux 7.3.6 git tree.
# Every patch that applies becomes one commit; a patch that does not apply
# completely is rolled back, so no half-applied patch stays in the tree.
# Usage: apply-armbian-patches.sh <linux-tree> <armbian-patch-dir> <joilg-userpatch-dir>
set -u
T=$1 A=$2 J=$3
cd "$T" || exit 1
[ -z "$(git status --porcelain)" ] || { echo "tree not clean" >&2; exit 1; }
export GIT_AUTHOR_NAME=x88-build GIT_AUTHOR_EMAIL=x88-build@localhost
export GIT_COMMITTER_NAME=x88-build GIT_COMMITTER_EMAIL=x88-build@localhost
ok=0 fail=0
: > /var/tmp/x88-patch-fail.log
apply() {	# $1 = patch file, $2 = source label
	if patch -p1 --forward --no-backup-if-mismatch -s -F3 -r - < "$1" > /var/tmp/x88-patch-last.log 2>&1; then
		git add -A && git commit -qm "$2: $(basename "$1")"
		ok=$((ok + 1))
	else
		git checkout -q . && git clean -fdq
		fail=$((fail + 1)); echo "FAIL $2 $(basename "$1")" | tee -a /var/tmp/x88-patch-fail.log
	fi
}
SKIP=$(dirname "$0")/../kernel/skip-patches.txt
for p in $(cd "$A" && ls *.patch | LC_ALL=C sort); do
	grep -qxF "$p" "$SKIP" && { echo "skip $p"; continue; }
	apply "$A/$p" armbian
done
echo "armbian ok=$ok fail=$fail"
ok=0 fail=0
for p in $(cd "$J" && ls *.patch | LC_ALL=C sort); do apply "$J/$p" joilg; done
echo "joilg ok=$ok fail=$fail"
cp "$J"/dt/*.dts* arch/arm64/boot/dts/rockchip/
git add -A && git commit -qm "joilg: X88 Pro board DTS"
echo "dts copied: $(ls "$J"/dt | tr '\n' ' ')"
