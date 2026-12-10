#!/bin/sh
# Verify a signed bootstrap record without executing anything from the bundle.
set -eu

if [ "$#" -ne 2 ]; then
	printf '%s\n' 'Usage: verify-release-trust.sh BUNDLE_DIR TRUSTED_RELEASE_PUB' >&2
	exit 2
fi

bundle=$1
trusted_key=$2
usign -V -p "$trusted_key" -m "$bundle/BOOTSTRAP.sha256" -x "$bundle/BOOTSTRAP.sha256.sig"
cmp "$trusted_key" "$bundle/release.pub"

# Generate a fixed list locally instead of reading paths from the signed record.
(
	cd "$bundle"
	sha256sum install.sh release.pub LICENSE | cmp - BOOTSTRAP.sha256
)
public_key=$(sed -n '2p' "$trusted_key")
embedded_key=$(sed -n "s/^embedded_release_key='\([^']*\)'$/\1/p" "$bundle/install.sh")
test -n "$public_key" && test "$embedded_key" = "$public_key"
printf '%s\n' 'Bootstrap, embedded public key and license verified.'
