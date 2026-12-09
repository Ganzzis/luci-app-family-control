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
rpcd &
daemon=$!
for attempt in 1 2 3 4 5; do
	ubus -v list family-control | grep -q setBlocked && break
	sleep 1
done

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
if [ "$#" -gt 0 ]; then
	uci revert firewall
	rpc setBlocked '{"mac":"02:00:00:00:00:01","blocked":true}' | ok
	if [ -n "${FAMILY_CONTROL_UPGRADE_APK:-}" ]; then
		apk add --allow-untrusted "$FAMILY_CONTROL_UPGRADE_APK"
		apk list --installed luci-app-family-control | grep -q '^luci-app-family-control-0.1.0-r2 '
		device_blocked true
		nft list table inet family_control >/dev/null
	fi
	apk del luci-i18n-family-control-ru luci-app-family-control
	! nft list table inet family_control 2>/dev/null
	nft list table inet fw4 >/dev/null
fi
printf '%s\n' 'OpenWrt firewall4, RPC, persistence and emergency recovery passed.'
