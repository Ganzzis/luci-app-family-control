#!/bin/sh
# Start LuCI in a disposable OpenWrt rootfs. All device data are synthetic.
set -eu
export PATH=/sbin:/usr/sbin:/bin:/usr/bin
mkdir -p /var/run/ubus /var/lock
ubusd &
sleep 1
apk add --allow-untrusted luci-i18n-base-ru "$@"

sed -i "s#^root:[^:]*:#root:${FC_TEST_HASH:?Set the fixture password hash}:#" /etc/shadow
uci set luci.main.lang=en
uci commit luci
cat > /etc/config/firewall <<'FIREWALL'
config defaults
	option forward ACCEPT
config zone
	option name lan
	list device fclan
	option forward ACCEPT
config zone
	option name wan
	list device eth0
	option forward ACCEPT
FIREWALL
cat > /tmp/dhcp.leases <<'LEASES'
0 02:00:00:00:00:11 192.0.2.11 laptop *
0 02:00:00:00:00:12 192.0.2.12 phone *
0 02:00:00:00:00:13 192.0.2.13 tablet *
0 02:00:00:00:00:14 192.0.2.14 tv *
0 02:00:00:00:00:15 192.0.2.15 HomePod *
0 02:00:00:00:00:16 192.0.2.16 Nintendo-Switch *
LEASES
ip link add fclan type veth peer name fcclient
ip link set fclan up
ip -6 neigh replace 2001:db8:1::12 lladdr 02:00:00:00:00:12 dev fclan nud reachable
nft add table inet fw4
family-control enroll 02:00:00:00:00:11 'Домашний ноутбук' laptop >/dev/null
family-control enroll 02:00:00:00:00:12 'Телефон' phone >/dev/null
family-control enroll 02:00:00:00:00:13 'Планшет' tablet >/dev/null
family-control enroll 02:00:00:00:00:14 'Телевизор' tv >/dev/null
family-control set-blocked 02:00:00:00:00:13 1 >/dev/null
family-control block-for 02:00:00:00:00:12 1664 >/dev/null
rpcd &
ucode /repo/tests/luci-system.uc &
exec uhttpd -f -p 0.0.0.0:80 -h /www -x /cgi-bin -u /ubus
