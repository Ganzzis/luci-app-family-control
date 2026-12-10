#!/bin/sh
# Use disposable fixture keys and files to exercise the verifier with OpenWrt usign.
set -eu
repo=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
cd "$temp"
mkdir bundle
usign -G -p trusted.pub -s fixture.sec
usign -G -p wrong.pub -s wrong.sec
cp trusted.pub bundle/release.pub
cp "$repo/LICENSE" bundle/LICENSE
sh "$repo/scripts/bundle-installer-key.sh" trusted.pub bundle
record() {
	(cd bundle && sha256sum install.sh release.pub LICENSE > BOOTSTRAP.sha256)
	usign -S -s fixture.sec -m bundle/BOOTSTRAP.sha256 -x bundle/BOOTSTRAP.sha256.sig
}
verify() {
	sh "$repo/scripts/verify-release-trust.sh" bundle "${1:-trusted.pub}"
}
reject() {
	if verify "$@"; then
		printf '%s\n' 'Unexpected bootstrap verification success' >&2
		exit 1
	fi
}
record
verify
reject wrong.pub
cp bundle/install.sh installer.orig
printf '\n' >> bundle/install.sh
reject
mv installer.orig bundle/install.sh
printf '\n' >> bundle/BOOTSTRAP.sha256
reject
record
printf '\n' >> bundle/LICENSE
reject
cp "$repo/LICENSE" bundle/LICENSE
cp wrong.pub bundle/release.pub
record
reject
cp trusted.pub bundle/release.pub
sh "$repo/scripts/bundle-installer-key.sh" wrong.pub bundle
record
reject
printf '%s\n' 'Bootstrap trust and rejection checks passed.'
