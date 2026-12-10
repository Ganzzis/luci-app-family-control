#!/bin/sh
# Verify exact CI archives and prepare a bundle without publishing it.
set -eu
[ "$#" -eq 4 ]
signed=$1 candidate=$2 baseline=$3 out=$4
repo=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
key="$signed/release.pub"
test "$(usign -F -p "$key")" = ac6081f1e2a7f7ab
mkdir -p "$out"
verify() {
	dir=$1 version=$2 stem=$3
	manifest="$signed/$stem.manifest"
	usign -V -p "$key" -m "$manifest" -x "$manifest.sig"
	app="luci-app-family-control-$version.apk"
	i18n="luci-i18n-family-control-ru-$version.apk"
	{
		printf '%s\n' family-control-apk-v1 "version=$version" openwrt=25.12 \
			target=mediatek/mt7622 arch=aarch64_cortex-a53
		(cd "$dir" && sha256sum "$app" "$i18n")
	} | cmp - "$manifest"
	(cd "$dir" && sha256sum -c SHA256SUMS)
	cp "$dir/$app" "$dir/$i18n" "$manifest" "$manifest.sig" "$out/"
}
verify "$candidate" 0.2.1-r1 family-control
verify "$baseline" 0.2.0-r1 family-control-0.2.0-r1
cp "$candidate/SHA256SUMS" "$key" "$out/"
cmp "$candidate/install.sh" "$repo/install.sh"
sh "$repo/scripts/bundle-installer-key.sh" "$key" "$out"
sed "s/^embedded_release_key='[^']*'$/embedded_release_key=/" "$out/install.sh" |
	cmp - "$repo/install.sh"
{
	printf '%s\n' 'untrusted comment: Family Control release key'
	sed -n "s/^embedded_release_key='\([^']*\)'$/\1/p" "$out/install.sh"
} > "$out/embedded.pub"
test "$(usign -F -p "$out/embedded.pub")" = ac6081f1e2a7f7ab
rm "$out/embedded.pub"
(cd "$out" && sha256sum -c INSTALLER.sha256 && sh ./install.sh help)
