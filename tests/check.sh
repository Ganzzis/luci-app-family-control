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

find root -type f \( -name '*.sh' -o -perm -100 \) -exec sh -c 'for file do sh -n "$file" || exit; done' _ {} +
sh -n root/etc/hotplug.d/iface/95-family-control
sh -n root/etc/hotplug.d/ntp/95-family-control
sh -n tests/luci-fixture.sh
bash -n scripts/build-sdk.sh
node --check tests/ui.cjs
node --check htdocs/luci-static/resources/view/family-control.js

python3 - <<'PY'
from pathlib import Path
import json
import re
for path in Path('root').rglob('*.json'):
    json.loads(path.read_text())
js = Path('htdocs/luci-static/resources/view/family-control.js').read_text()
acl = json.loads(Path('root/usr/share/rpcd/acl.d/luci-app-family-control.json').read_text())
acl = acl['luci-app-family-control']
assert set(acl['read']['ubus']['family-control']) == {'status', 'discover'}
assert set(acl['write']['ubus']['family-control']) == {'enroll', 'setBlocked', 'blockFor', 'unblockAll'}
po = Path('po/ru/family-control.po').read_text()
assert set(re.findall(r"_\('([^']+)'\)", js)) == set(re.findall(r'^msgid "(.+)"$', po, re.M))
PY
if command -v msgfmt >/dev/null; then
	msgfmt -o /dev/null po/ru/family-control.po
fi
printf '%s\n' 'Static checks and privileged input validation passed.'
