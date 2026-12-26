#!/usr/bin/env bash
# Manually recompute the qnap-bootloader release bundle hash after a
# renovate version bump: bash pkgs/qnap-bootloader/update-hash.sh
# Requires nix in PATH. Portable sed only (no GNU/BSD -P or -i differences).
set -euo pipefail

file=pkgs/qnap-bootloader/package.nix
version=$(sed -n 's/^ *version = "\([^"]*\)";.*/\1/p' "$file")
[ -n "$version" ] || {
	echo "no version found in $file" >&2
	exit 1
}
url="https://github.com/dbast/qnap-ts-433-bootloader-builder/releases/download/${version}/qnap-ts233-ts433-bootloader-${version}.zip"
hash=$(nix --extra-experimental-features nix-command store prefetch-file --unpack --hash-type sha256 --json "$url" |
	sed -n 's/.*"hash":"\([^"]*\)".*/\1/p')
[ -n "$hash" ] || {
	echo "failed to prefetch $url" >&2
	exit 1
}
if grep -qF "hash = \"$hash\";" "$file"; then
	exit 0
fi
sed -i.bak "s|hash = \"sha256-[^\"]*\";|hash = \"$hash\";|" "$file"
rm "$file.bak"
echo "updated bundle hash for qnap-bootloader $version"
