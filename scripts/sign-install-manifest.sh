#!/bin/sh
# Run with a release key under the maintainer's control.
set -eu
[ "$#" -eq 6 ] || {
	echo 'Usage: sign-install-manifest.sh APK_DIR VERSION TARGET ARCH STEM USIGN_SECRET_KEY' >&2
	exit 2
}
dir=$1 version=$2 target=$3 arch=$4 stem=$5 key=$6
printf '%s\n' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+-r[0-9]+$'
case "$stem" in family-control|"family-control-$version") ;; *) exit 2 ;; esac
for field in "$version" "$target" "$arch"; do
	case "$field" in ''|*[!0-9A-Za-z._/-]*) exit 2 ;; esac
done
case "$key" in /*) ;; *) key="$PWD/$key" ;; esac
umask 077
cd "$dir"
out=$(mktemp "./$stem.XXXXXX")
trap 'rm -f "$out" "$out.sig"' EXIT
{
	printf '%s\n' family-control-apk-v1 "version=$version" openwrt=25.12 "target=$target" "arch=$arch"
	sha256sum "luci-app-family-control-$version.apk" "luci-i18n-family-control-ru-$version.apk"
} > "$out"
usign -S -s "$key" -m "$out" -x "$out.sig"
mv "$out" "$stem.manifest"
mv "$out.sig" "$stem.manifest.sig"
chmod 644 "$stem.manifest" "$stem.manifest.sig"
