#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
. ./root/usr/share/family-control/common.sh

for mac in 02:00:00:00:00:01 ac:de:48:00:11:22; do
	valid_mac "$mac"
done
for mac in '' 00:00:00:00:00:00 01:00:00:00:00:01 ff:ff:ff:ff:ff:ff \
	'02:00:00:00:00:01;id' '02:00:00:00:00:01 ' '02:00:00:00:00:0A' \
	"$(printf '02:00:00:00:00:01\nextra')"; do
	if valid_mac "$mac"; then
		echo "Invalid MAC accepted" >&2
		exit 1
	fi
done
valid_alias 'Тестовое устройство'
valid_alias "A 'quoted' device; \$(text)"
! valid_alias ''
! valid_alias "$(printf 'bad\nname')"
! valid_alias "$(printf '%097d' 0)"
valid_icon phone
valid_seconds 1
valid_seconds 604800
for invalid in 0 00 01 -1 604801 '900; false'; do
	if valid_seconds "$invalid"; then
		echo 'Invalid duration accepted' >&2
		exit 1
	fi
done
if valid_icon '../phone'; then
	echo 'Invalid device icon accepted' >&2
	exit 1
fi
sample='define lan_devices = "br-lan"
define wan_devices = { "eth1", "pppoe-wan", "eth1" }'
test "$(zone_devices "$sample" wan)" = "$(printf 'eth1\npppoe-wan')"
test "$(zone_devices "$sample" lan)" = br-lan
test -z "$(zone_devices "$sample" guest)"
! zone_devices 'define wan_devices = "eth*"' wan
! zone_devices 'define wan_devices = "eth1"; flush ruleset' wan

routes4='192.0.2.0/24 dev br-lan proto kernel scope link src 192.0.2.1
198.51.100.0/24 dev eth1 proto kernel scope link src 198.51.100.1
203.0.113.0/25 dev br-lan.10 proto kernel scope link src 203.0.113.1
0.0.0.0/0 dev br-lan proto kernel'
routes6='2001:db8:1::/64 dev br-lan proto kernel metric 256
2001:db8:2::/64 dev eth1 proto kernel metric 256
2001:db8:3::/64 dev br-lan.10 proto kernel metric 256
::/0 dev br-lan proto kernel metric 256'
test "$(connected_prefixes "$routes4" eth1 4)" = 192.0.2.0/24,203.0.113.0/25
test "$(connected_prefixes "$routes6" eth1 6)" = 2001:db8:1::/64,2001:db8:3::/64

addr4='3: eth1    inet 198.51.100.1/24 brd 198.51.100.255 scope global eth1'
addr6='3: eth1    inet6 2001:db8:2::1/64 scope global'
test "$(connected_prefixes "$routes4" eth1 4 "$addr4")" = 192.0.2.0/24,198.51.100.1,203.0.113.0/25
test "$(connected_prefixes "$routes6" eth1 6 "$addr6")" = 2001:db8:1::/64,2001:db8:2::1,2001:db8:3::/64

find root -type f \( -name '*.sh' -o -perm -100 \) -exec sh -c 'for file do sh -n "$file" || exit; done' _ {} +
sh -n root/etc/hotplug.d/iface/95-family-control
sh -n root/etc/hotplug.d/ntp/95-family-control
sh -n tests/luci-fixture.sh
sh -n install.sh
sh -n tests/installer.sh
sh -n scripts/sign-install-manifest.sh
sh -n scripts/bundle-installer-key.sh
sh -n scripts/verify-release-trust.sh
sh -n tests/bootstrap-trust.sh
sh -n tests/proxy.sh
node --check tests/prototype.cjs
bash -n scripts/build-sdk.sh
node --check tests/ui.cjs
node --check htdocs/luci-static/resources/view/family-control.js

python3 - <<'PY'
from pathlib import Path
import json
import re
for path in Path('root').rglob('*.json'):
    json.loads(path.read_text())
compile(Path('tests/proxy_fixture.py').read_text(), 'tests/proxy_fixture.py', 'exec')
js = Path('htdocs/luci-static/resources/view/family-control.js').read_text()
acl = json.loads(Path('root/usr/share/rpcd/acl.d/luci-app-family-control.json').read_text())
acl = acl['luci-app-family-control']
assert set(acl['read']['ubus']['family-control']) == {'status', 'discover'}
assert set(acl['write']['ubus']['family-control']) == {'enroll', 'setBlocked', 'blockFor', 'removeDevice', 'unblockAll'}
po = Path('po/ru/family-control.po').read_text()
assert set(re.findall(r"_\('([^']+)'\)", js)) == set(re.findall(r'^msgid "(.+)"$', po, re.M))
PY
if command -v msgfmt >/dev/null; then
	msgfmt -o /dev/null po/ru/family-control.po
fi
printf '%s\n' 'Static checks and privileged input validation passed.'
