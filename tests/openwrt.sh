#!/bin/sh
# Run as root on a disposable OpenWrt 25.12 system with the package files.
set -eu
export PATH=/sbin:/usr/sbin:/bin:/usr/bin
mkdir -p /var/run/ubus /var/lock
if [ "$#" -gt 0 ]; then
	apk add --allow-untrusted "$@"
fi
ubusd &
bus=$!
trap 'kill "$bus" "${daemon:-$bus}" 2>/dev/null || true' EXIT
for attempt in 1 2 3 4 5; do
	[ -S /var/run/ubus/ubus.sock ] && break
	sleep 1
done
start_rpcd() {
	rpcd &
	daemon=$!
	for attempt in 1 2 3 4 5; do
		ubus -v list family-control 2>/dev/null | grep -q setBlocked && return
		sleep 1
	done
	return 1
}
start_rpcd
# The isolated fixture has simple, explicit device-based firewall zones.
ip link add fcwan type veth peer name fcupstream
ip link add fclan type veth peer name fcclient
ip link set fcwan up
ip link set fclan up
cat > /etc/config/firewall <<'FIREWALL'
config defaults
	option input ACCEPT
	option output ACCEPT
	option forward ACCEPT
config zone
	option name lan
	list device fclan
	option input ACCEPT
	option output ACCEPT
	option forward ACCEPT
config zone
	option name wan
	list device fcwan
	option input REJECT
	option output ACCEPT
	option forward REJECT
FIREWALL
load_fixture_firewall() {
	if [ "${FAMILY_CONTROL_TEST_LIMITED_KERNEL:-0}" = 1 ]; then
		# Container kernels may lack the reject expression used by fw4.
		fw4 print > /tmp/fixture-fw4.nft
		sed '/reject with.*!fw4: Reject/d' /tmp/fixture-fw4.nft | nft -f -
	else
		fw4 check
		fw4 "$1"
	fi
}
load_fixture_firewall start

rpc() { ubus call family-control "$@"; }
ok() { jsonfilter -e '@.ok' | grep -qx true; }
error() { jsonfilter -e '@.error' | grep -qx "$1"; }
device_blocked() { rpc status | jsonfilter -e '@.devices[0].blocked' | grep -qx "$1"; }

rpc status | ok
printf '0 02:00:00:00:00:01 192.0.2.2 fixture *\n' > /tmp/dhcp.leases
ip neigh replace 192.0.2.2 lladdr 02:00:00:00:00:01 dev fclan nud reachable
ip -6 neigh replace 2001:db8:1::2 lladdr 02:00:00:00:00:01 dev fclan nud permanent
rpc discover | jsonfilter -e '@.observations[*].address' | grep -qx '2001:db8:1::2'
rpc discover | jsonfilter -e '@.observations[*].lastSeenAgo' | grep -Eq '^[0-9]+$'
rpc discover | jsonfilter -e '@.observations[*].hostname' | grep -qx fixture
rpc enroll '{"mac":"invalid","alias":"fixture"}' | error input
rpc setBlocked '{"mac":"02:00:00:00:00:01","blocked":true}' | error unknown
rpc enroll '{"mac":"02:00:00:00:00:01","alias":"Fixture <name>"}' | ok
device_blocked false
rpc setBlocked '{"mac":"02:00:00:00:00:01","blocked":true}' | ok
device_blocked true
rpc status | jsonfilter -e '@.health' | grep -qx ''
nft list table inet family_control | grep -q 'ether saddr 02:00:00:00:00:01'
load_fixture_firewall reload
nft list table inet family_control >/dev/null
family-control retire
! nft list table inet family_control 2>/dev/null
family-control activate
nft list table inet family_control >/dev/null
uci set firewall.@defaults[0].flow_offloading=1
rpc status | jsonfilter -e '@.health' | grep -qx offload
rpc unblockAll | ok
device_blocked false
! nft list table inet family_control 2>/dev/null
rpc setBlocked '{"mac":"02:00:00:00:00:01","blocked":true}' | error offload
device_blocked false
nft list table inet fw4 >/dev/null
uci revert firewall
rpc setBlocked '{"mac":"02:00:00:00:00:01","blocked":true}' | ok
if [ -n "${FAMILY_CONTROL_UPGRADE_DIR:-}" ]; then
	apk list --installed luci-app-family-control | grep -q '^luci-app-family-control-0.2.0-r1 '
	apk add --allow-untrusted "$FAMILY_CONTROL_UPGRADE_DIR"/*.apk
	apk list --installed luci-app-family-control | grep -q '^luci-app-family-control-0.3.0-r1 '
	cmp /repo/LICENSE /usr/share/licenses/luci-app-family-control/LICENSE
	cmp /repo/LICENSE /usr/share/licenses/luci-i18n-family-control-ru/LICENSE
	kill "$daemon"
	wait "$daemon" || true
	start_rpcd
	cmp /repo/LICENSE /usr/share/licenses/family-control-telegram/LICENSE
	grep -q "^fctg:" /etc/passwd
	# No procd in this container. Exercise the installed broker, worker and CLI.
	cp /etc/init.d/family-telegram /tmp/init-tg
	printf "#!/bin/sh\nexit 0\n" >/etc/init.d/family-telegram
	ucode /repo/tests/telegram.uc real
	sh /repo/tests/telegram-network.sh
	cp /tmp/init-tg /etc/init.d/family-telegram
	apk del family-control-telegram
	test ! -f /etc/family-telegram/key
	test -x /usr/sbin/family-control
fi
device_blocked true
nft list table inet family_control >/dev/null
rpc status | jsonfilter -e '@.devices[0].alias' | grep -qx 'Fixture <name>'
rpc status | jsonfilter -e '@.devices[0].icon' | grep -qx device
forever_key=family_control.d_020000000001
rpc enroll '{"mac":"02:00:00:00:00:01","alias":"Renamed device","icon":"phone"}' | ok
rpc status | jsonfilter -e '@.devices[0].icon' | grep -qx phone
rpc enroll '{"mac":"02:00:00:00:00:01","alias":"ignored","icon":"../phone"}' | error input
rpc status | jsonfilter -e '@.devices[0].alias' | grep -qx 'Renamed device'
for bad in 0 -1 604801 2147483647 '"1800"' true null; do
	rpc blockFor "{\"mac\":\"02:00:00:00:00:01\",\"seconds\":$bad}" | error input
done
device_blocked true

# Timers created prior to NTP sync work within the current boot.
rpc blockFor '{"mac":"02:00:00:00:00:01","seconds":3}' | ok
device_blocked true
nft get element inet family_control timed_devices '{ 02:00:00:00:00:01 }' >/dev/null
sleep 4
# The kernel removes the timed element without an RPC call.
if nft get element inet family_control timed_devices '{ 02:00:00:00:00:01 }' >/dev/null 2>&1; then
	echo 'Timed element persisted beyond its deadline' >&2
	exit 1
fi
device_blocked false
rpc status | jsonfilter -e '@.health' | grep -qx ''

rpc blockFor '{"mac":"02:00:00:00:00:01","seconds":120}' | ok
ACTION=stratum stratum=16 sh /etc/hotplug.d/ntp/95-family-control
test ! -e /var/run/family-control.clock
ACTION=stratum stratum=3 sh /etc/hotplug.d/ntp/95-family-control
expiry="$(uci get "$forever_key.block_until")"
# Simulate a reboot with persistent UCI but a different kernel boot ID.
family-control retire
uci set "$forever_key.block_boot=00000000-0000-0000-0000-000000000001"
uci commit family_control
rm -f /var/run/family-control.clock
family-control activate
device_blocked false
rpc status | jsonfilter -e '@.devices[0].waitingForClock' | grep -qx true
ACTION=periodic stratum=3 sh /etc/hotplug.d/ntp/95-family-control
device_blocked true
test "$(uci get "$forever_key.block_until")" = "$expiry"
rpc status | jsonfilter -e '@.devices[0].remaining' | awk '$1 > 0 && $1 <= 120 { found=1 } END { exit !found }'

# If the saved deadline passed while off, synchronization never reapplies it.
family-control retire
uci set "$forever_key.block_until=$(($(date +%s) - 5))"
uci commit family_control
rm -f /var/run/family-control.clock
family-control activate
ACTION=stratum stratum=3 sh /etc/hotplug.d/ntp/95-family-control
device_blocked false
rpc blockFor '{"mac":"02:00:00:00:00:01","seconds":120}' | ok
rpc unblockAll | ok
device_blocked false
test -z "$(uci -q get "$forever_key.block_until")"
rpc blockFor '{"mac":"02:00:00:00:00:01","seconds":120}' | ok
test "$(rpc status | jsonfilter -e '@.version')" = 0.3.0-r1
rpc removeDevice '{"mac":"invalid"}' | error input
rpc removeDevice '{"mac":"02:00:00:00:00:10"}' | error unknown
rpc enroll '{"mac":"02:00:00:00:00:02","alias":"Peer"}' | ok
rpc setBlocked '{"mac":"02:00:00:00:00:02","blocked":true}' | ok
uci set firewall.@defaults[0].flow_offloading=1
rpc removeDevice '{"mac":"02:00:00:00:00:01"}' | error offload
uci -q get "$forever_key" | grep -qx device
uci revert firewall
rpc removeDevice '{"mac":"02:00:00:00:00:01"}' | ok
test -z "$(uci -q get "$forever_key")"
rpc status | jsonfilter -e '@.devices[0].mac' | grep -qx '02:00:00:00:00:02'
nft list table inet family_control | grep -q '02:00:00:00:00:02'
if nft list table inet family_control | grep -q '02:00:00:00:00:01'; then
	echo 'Removed client still appears in the active table' >&2
	exit 1
fi
rpc removeDevice '{"mac":"02:00:00:00:00:02"}' | ok
if nft list table inet family_control >/dev/null 2>&1; then
	echo 'Table remains after removal of all blocked devices' >&2
	exit 1
fi
rpc enroll '{"mac":"02:00:00:00:00:01","alias":"Fixture <name>"}' | ok
rpc blockFor '{"mac":"02:00:00:00:00:01","seconds":120}' | ok
if [ "$#" -gt 0 ]; then
	apk del luci-i18n-family-control-ru luci-app-family-control
	if nft list table inet family_control >/dev/null 2>&1; then
		echo 'Family Control table survived package removal' >&2
		exit 1
	fi
	nft list table inet fw4 >/dev/null
fi
printf '%s\n' 'OpenWrt RPC, timers, upgrade, persistence and emergency recovery passed.'
