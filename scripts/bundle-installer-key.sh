#!/bin/sh
# Produce a release bootstrap from reviewed source and the durable public key.
set -eu
[ "$#" -eq 2 ] || { echo 'Usage: bundle-installer-key.sh PUBLIC_KEY RELEASE_DIR' >&2; exit 2; }
src=$(dirname "$0")/../install.sh
usign -F -p "$1" >/dev/null
key=$(sed -n '2p' "$1")
printf '%s\n' "$key" | grep -Eq '^[A-Za-z0-9+/=]+$'
[ "${#key}" -eq 56 ]
mkdir -p "$2"
out=$(mktemp "$2/.install.XXXXXX")
trap 'rm -f "$out"' EXIT
sed "s|^embedded_release_key=$|embedded_release_key='$key'|" "$src" > "$out"
grep -q "^embedded_release_key='" "$out"
sh -n "$out"
chmod 755 "$out"
mv "$out" "$2/install.sh"
(cd "$2" && sha256sum install.sh > INSTALLER.sha256)
