#!/bin/sh
# Run inside the disposable OpenWrt x86_64 image with candidate and baseline APKs mounted.
set -eu
export PATH=/sbin:/usr/sbin:/bin:/usr/bin
mkdir -p /var/run/ubus /var/lock /tmp/bin
ubusd &
bus=$!
trap 'kill "$bus" 2>/dev/null || true' EXIT
sleep 1
target=$(sed -n "s/^DISTRIB_TARGET='\([^']*\)'$/\1/p" /etc/openwrt_release)
arch=$(apk --print-arch)
mkdir -p /tmp/releases/latest/download /tmp/releases/download/v0.3.0 /tmp/releases/download/v0.2.0
usign -G -p /tmp/test.pub -s /tmp/test.key
cp /baseline/*.apk /tmp/releases/download/v0.2.0/
cp /candidate/luci-*.apk /tmp/releases/download/v0.3.0/
for row in 'v0.2.0 0.2.0-r1' 'v0.3.0 0.3.0-r1'; do
	set -- $row
	sh /repo/scripts/sign-install-manifest.sh "/tmp/releases/download/$1" "$2" "$target" "$arch" family-control /tmp/test.key
done
cp /baseline/*.apk /tmp/releases/download/v0.3.0/
sh /repo/scripts/sign-install-manifest.sh /tmp/releases/download/v0.3.0 0.2.0-r1 "$target" "$arch" family-control-0.2.0-r1 /tmp/test.key
cp /tmp/releases/download/v0.3.0/* /tmp/releases/latest/download/
real_apk=$(command -v apk)
printf '%s\n' '#!/bin/sh' 'case "${1:-}" in' \
	'--print-arch) if [ -n "${BAD_ARCH:-}" ]; then printf "%s\n" mips; exit 0; fi ;;' \
	'add) if [ -n "${FAIL_DEPS:-}" ]; then exit 1; fi ;;' 'esac' \
	"exec $real_apk \"\$@\"" > /tmp/bin/apk
cat > /tmp/bin/df <<'SH'
#!/bin/sh
if [ -n "${LOW_SPACE:-}" ]; then
	printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\nfixture 10 10 0 100%% /\n'
else
	exec /bin/busybox df "$@"
fi
SH
chmod +x /tmp/bin/apk /tmp/bin/df
cat > /tmp/bin/wget <<'SH'
#!/bin/sh
set -eu
case "${6:-}" in
	https://github.com/Ganzzis/luci-app-family-control/releases/*)
		[ "$1:$2:$3:$4" = '-q:-T:40:-O' ]
		[ -z "${FAIL_GITHUB:-}" ] || exit 1
		if [ -n "${INTERRUPT_APK:-}" ] && [ "${6##*.}" = apk ]; then
			printf 'partial' > "$5"
			exit 1
		fi
		cp "/tmp/releases/${6#*/releases/}" "$5" ;;
	*) exec /usr/bin/wget "$@" ;;
esac
SH
chmod +x /tmp/bin/wget
export PATH="/tmp/bin:$PATH"
install() { sh /repo/install.sh "$@" --key /tmp/test.pub; }
reject() { if "$@"; then echo 'Unexpected success' >&2; exit 1; fi; }
apklist() { apk list --installed "$1" | grep -q "^$1-$2 "; }
apklist_missing() { if apk info -e "$1"; then exit 1; fi; }
manifest=/tmp/releases/latest/download/family-control.manifest
cp "$manifest" /tmp/original-manifest
printf '\n' >> "$manifest"
reject install install
mv /tmp/original-manifest "$manifest"
asset=/tmp/releases/latest/download/luci-app-family-control-0.3.0-r1.apk
mv "$asset" "$asset.save"
reject install install
printf 'broken' > "$asset"
reject install install
mv "$asset.save" "$asset"
mkdir /etc/family-control-installer/lock
reject install install
rmdir /etc/family-control-installer/lock
BAD_ARCH=1 reject install install
LOW_SPACE=1 reject install install
FAIL_GITHUB=1 reject install install
INTERRUPT_APK=1 reject install install
FAIL_DEPS=1 reject install install
cp /etc/openwrt_release /tmp/release-original
sed "s/^DISTRIB_RELEASE=.*/DISTRIB_RELEASE='24.10.0'/" /tmp/release-original >/etc/openwrt_release
reject install install
cp /tmp/release-original /etc/openwrt_release
apklist_missing luci-app-family-control
sh /repo/scripts/bundle-installer-key.sh /tmp/test.pub /tmp/bootstrap
(cd /tmp/bootstrap && sha256sum -c INSTALLER.sha256)
sh /tmp/bootstrap/install.sh install --version 0.2.0-r1
apklist luci-app-family-control 0.2.0-r1
family-control enroll 02:00:00:00:00:31 'Installer fixture'
rm -rf /etc/family-control-installer/0.2.0-r1
install update
apklist luci-app-family-control 0.3.0-r1
apklist luci-i18n-family-control-ru 0.3.0-r1
install install
test "$(uci get family_control.d_020000000031.alias)" = 'Installer fixture'
install rollback
apklist luci-app-family-control 0.2.0-r1
test "$(uci get family_control.d_020000000031.alias)" = 'Installer fixture'
install uninstall
apklist_missing luci-app-family-control
apklist_missing luci-i18n-family-control-ru
for p in luci-base firewall4 flock ip-tiny jshn; do apk info -e "$p" >/dev/null; done
printf '%s\n' 'Installer signature, download failure, lock, install, upgrade, repeat, rollback and uninstall passed.'
