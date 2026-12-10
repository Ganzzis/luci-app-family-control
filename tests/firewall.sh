#!/bin/sh
# Run as root inside a dedicated network namespace.
set -eu
cd "$(dirname "$0")/.."
. ./root/usr/share/family-control/common.sh

root_namespace="$(readlink /proc/self/ns/net)"
pids=
rules=$(mktemp)
trap 'for pid in $pids; do kill "$pid" 2>/dev/null || true; done; rm -f "$rules"' EXIT

new_peer() {
	unshare --net sleep 120 &
	peer_pid=$!
	pids="$pids $peer_pid"
	for attempt in 1 2 3 4 5 6 7 8 9 10; do
		peer_namespace="$(readlink "/proc/$peer_pid/ns/net")"
		[ "$peer_namespace" = "$root_namespace" ] || break
		sleep .1
	done
	[ -n "$peer_namespace" ] && [ "$peer_namespace" != "$root_namespace" ]
	ip link add "$1" type veth peer name eth0 netns "$peer_pid"
	ip link set "$1" up
	nsenter -t "$peer_pid" -n ip link set eth0 up
}

ip link set lo up
new_peer client
client_pid=$peer_pid
new_peer peer
other_pid=$peer_pid
new_peer uplink
uplink_pid=$peer_pid

nsenter -t "$client_pid" -n ip link set eth0 address 02:00:00:00:00:01
ip addr add 192.0.2.1/24 dev client
ip addr add 198.51.100.1/24 dev peer
ip addr add 203.0.113.1/24 dev uplink
ip addr add 2001:db8:1::1/64 dev client nodad
ip addr add 2001:db8:2::1/64 dev peer nodad
ip addr add 2001:db8:3::1/64 dev uplink nodad

configure() {
	nsenter -t "$1" -n ip addr add "$2.2/24" dev eth0
	nsenter -t "$1" -n ip route add default via "$2.1"
	nsenter -t "$1" -n ip addr add "2001:db8:$3::2/64" dev eth0 nodad
	nsenter -t "$1" -n ip -6 route add default via "2001:db8:$3::1"
}
configure "$client_pid" 192.0.2 1
configure "$other_pid" 198.51.100 2
configure "$uplink_pid" 203.0.113 3
[ "$(sysctl -n net.ipv4.ip_forward)" = 1 ] || sysctl -qw net.ipv4.ip_forward=1
[ "$(sysctl -n net.ipv6.conf.all.forwarding)" = 1 ] || sysctl -qw net.ipv6.conf.all.forwarding=1
sleep 2
nft -f - <<'RULES'
table inet fw4 {
 chain forward {
  type filter hook forward priority 0; policy accept;
  ct state established,related accept
 }
}
RULES

probe() { nsenter -t "$1" -n ping "-$2" -c 1 -W 2 "$3" >/dev/null; }
probe "$client_pid" 4 203.0.113.2
probe "$client_pid" 6 2001:db8:3::2
{
	printf '%s\n' 'add table inet family_control' 'delete table inet family_control' 'table inet family_control {'
	render_rules 02:00:00:00:00:01 uplink '' client \
		'192.0.2.0/24,198.51.100.0/24,203.0.113.1' '2001:db8:1::/64,2001:db8:2::/64,2001:db8:3::1'
	printf '}\n'
} > "$rules"
nft -c -f "$rules"
nft -f "$rules"
nft -f "$rules"
if probe "$client_pid" 4 203.0.113.2 || probe "$client_pid" 6 2001:db8:3::2; then
	echo 'Blocked client reached uplink' >&2
	exit 1
fi
probe "$other_pid" 4 203.0.113.2
probe "$other_pid" 6 2001:db8:3::2
probe "$client_pid" 4 192.0.2.1
probe "$client_pid" 6 2001:db8:1::1
probe "$client_pid" 4 203.0.113.1
probe "$client_pid" 6 2001:db8:3::1
probe "$client_pid" 4 198.51.100.2
probe "$client_pid" 6 2001:db8:2::2
nft flush table inet fw4
if probe "$client_pid" 4 203.0.113.2; then
	echo 'Block was lost on fw4 table flush' >&2
	exit 1
fi
nft delete table inet family_control
nft list table inet fw4 >/dev/null
probe "$client_pid" 4 203.0.113.2
probe "$client_pid" 6 2001:db8:3::2
{
	printf '%s\n' 'table inet family_control {'
	render_rules '' uplink '02:00:00:00:00:01 timeout 8s' client \
		'192.0.2.0/24,198.51.100.0/24,203.0.113.1' '2001:db8:1::/64,2001:db8:2::/64,2001:db8:3::1'
	printf '}\n'
} > "$rules"
nft -c -f "$rules"
nft -f "$rules"
if probe "$client_pid" 4 203.0.113.2 || probe "$client_pid" 6 2001:db8:3::2; then
	echo 'Temporarily blocked client reached uplink' >&2
	exit 1
fi
probe "$other_pid" 4 203.0.113.2
probe "$other_pid" 6 2001:db8:3::2
sleep 5
probe "$client_pid" 4 203.0.113.2
probe "$client_pid" 6 2001:db8:3::2
