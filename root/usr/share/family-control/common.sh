# Shared validation for data crossing the privileged boundary.
valid_mac() {
	case "$1" in
		00:00:00:00:00:00) return 1 ;;
	esac
	printf '%s\n' "$1" |
		LC_ALL=C grep -Exq '[0-9a-f][02468ace](:[0-9a-f]{2}){5}' &&
		[ "${#1}" -eq 17 ]
}

valid_alias() {
	[ "${#1}" -le 96 ] && [ -n "$1" ] &&
		[ "$(printf '%s' "$1" | LC_ALL=C tr -d '\000-\037\177')" = "$1" ]
}

# fw4 emits quoted device names, an nft set or a wildcard placeholder.
# Accept only literal Linux interfaces. Reject wildcard zones for enforcement.
zone_devices() {
	printf '%s\n' "$1" | awk -v zone="$2" '
		$1 == "define" && $2 == zone "_devices" && $3 == "=" {
			sub(/^[^=]*=[[:space:]]*/, "")
			if ($0 ~ /^[[:space:]{}"]*$/) exit
			if ($0 !~ /^[[:space:]{}",a-zA-Z0-9_.:@-]+$/) exit 2
			gsub(/[{}",]/, " ")
			for (i = 1; i <= NF; i++) {
				if ($i !~ /^[a-zA-Z0-9_.:@-]+$/ || length($i) > 15) exit 2
				if (!seen[$i]++) print $i
			}
			exit
		}'
}

render_chain() {
	local macs="$1" wan="$2" interfaces device
	[ -n "$macs" ] || return 0
	[ -n "$wan" ] || return 1
	interfaces=
	for device in $wan; do
		interfaces="${interfaces:+$interfaces, }\"$device\""
	done
	cat <<RULES
 chain forward {
  type filter hook forward priority -1; policy accept;
  oifname { $interfaces } ether saddr { $macs } counter drop
 }
RULES
}
