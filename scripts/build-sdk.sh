#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
sdk=$(cd -- "${1:?Pass the path to a fresh OpenWrt 25.12.6 mt7622 SDK}" && pwd)
artifacts=$(mkdir -p -- "${2:?Pass an artifact directory}" && cd -- "$2" && pwd)
umask 022
cd -- "$sdk"

# Keep the release's exact feed commits, using their GitHub mirrors.
sed -e 's@https://git.openwrt.org/openwrt/openwrt.git@https://github.com/openwrt/openwrt.git@' \
	-e 's@https://git.openwrt.org/project/luci.git@https://github.com/openwrt/luci.git@' \
	-e 's@https://git.openwrt.org/feed/@https://github.com/openwrt/@' feeds.conf.default > feeds.conf
./scripts/feeds update base packages luci
./scripts/feeds install -p base firewall4 flock ip-tiny jshn curl ca-bundle ucode
./scripts/feeds install -p luci luci-base
ln -sfn -- "$repo" package/luci-app-family-control
cat > .config <<'CONFIG'
# CONFIG_ALL is not set
# CONFIG_ALL_NONSHARED is not set
# CONFIG_ALL_KMODS is not set
CONFIG_PACKAGE_luci-app-family-control=m
CONFIG_PACKAGE_family-control-telegram=m
CONFIG_LUCI_LANG_ru=y
CONFIG
make defconfig
# Only these LuCI host tools are needed to compile this architecture-independent
# package. The APK keeps its runtime dependencies for the target package manager.
make -j"${JOBS:-2}" NO_DEPS=1 package/feeds/luci/luci-base/host/compile
make -j"${JOBS:-2}" NO_DEPS=1 package/luci-app-family-control/compile
for package in luci-app-family-control luci-i18n-family-control-ru family-control-telegram; do
	mapfile -t matches < <(find bin -type f -name "$package-*.apk")
	if [[ ${#matches[@]} -ne 1 ]]; then
		printf 'Expected one APK for %s, found %s\n' "$package" "${#matches[@]}" >&2
		exit 1
	fi
	cp -- "${matches[0]}" "$artifacts/"
done
(cd -- "$artifacts" && sha256sum ./*.apk > SHA256SUMS)
