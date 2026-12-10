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

valid_icon() {
	case "$1" in
		device|phone|tablet|laptop|desktop|tv|console) return 0 ;;
		*) return 1 ;;
	esac
}

valid_seconds() {
	case "$1" in ''|0*|*[!0-9]*) return 1 ;; esac
	[ "${#1}" -le 6 ] && [ "$1" -le 604800 ]
}

decimal() {
	case "$1" in ''|0[0-9]*|*[!0-9]*) return 1 ;; esac
	[ "${#1}" -le 10 ]
}

render_chain() {
	local macs="$1" wan="$2" timed="${3:-}" interfaces device
	[ -n "$macs$timed" ] || return 0
	[ -n "$wan" ] || return 1
	interfaces=
	for device in $wan; do
		interfaces="${interfaces:+$interfaces, }\"$device\""
	done
	if [ -n "$timed" ]; then
		printf '%s\n' ' set timed_devices {' '  type ether_addr;' '  flags timeout;'
		printf '  elements = { %s };\n }\n' "$timed"
	fi
	printf '%s\n' ' chain forward {' '  type filter hook forward priority -1; policy accept;'
	if [ -n "$macs" ]; then
		printf '  oifname { %s } ether saddr { %s } counter drop\n' "$interfaces" "$macs"
	fi
	if [ -n "$timed" ]; then
		printf '  oifname { %s } ether saddr @timed_devices counter drop\n' "$interfaces"
	fi
	printf '%s\n' ' }'
}

# Kernel-connected routes plus exact router addresses preserve local services
# before DNAT. Connected WAN prefixes are excluded, even if privately numbered.
connected_prefixes() {
	{
		printf '%s\n' "$1" | awk -v wan="$2" -v family="$3" '
			BEGIN {
				count = split(wan, devices, /[[:space:]]+/)
				for (i = 1; i <= count; i++) excluded[devices[i]] = 1
			}
			{
				dev = ""
				for (i = 2; i < NF; i++) {
					if ($i == "dev") {
						dev = $(i + 1)
						break
					}
				}
				if (dev == "" || dev == "lo" || dev in excluded) next
				n = split($1, parts, "/")
				if (n > 2 || (n == 2 && parts[2] !~ /^[1-9][0-9]*$/)) next
				if (family == 4 && parts[1] ~ /^[0-9.]+$/ && (n == 1 || parts[2] <= 32))
					print $1
				if (family == 6 && parts[1] ~ /^[[:xdigit:]:.]+$/ && parts[1] ~ /:/ &&
					(n == 1 || parts[2] <= 128))
					print $1
			}'
		printf '%s\n' "${4:-}" | awk -v family="$3" '
			$3 == "inet" && family == 4 {
				split($4, parts, "/")
				if (parts[1] ~ /^[0-9.]+$/) print parts[1]
			}
			$3 == "inet6" && family == 6 {
				split($4, parts, "/")
				if (parts[1] ~ /^[[:xdigit:]:.]+$/ && parts[1] ~ /:/) print parts[1]
			}'
	} | sort -u | awk '{ printf "%s%s", sep, $0; sep = "," }'
}

render_rules() {
	local macs="$1" wan="$2" timed="$3" lan="$4" local4="$5" local6="$6"
	local ingress= device
	render_chain "$macs" "$wan" "$timed" || return 1
	[ -n "$macs$timed" ] || return 0
	[ -n "$lan" ] || return 1
	for device in $lan; do
		ingress="${ingress:+$ingress, }\"$device\""
	done
	if [ -n "$local4" ]; then
		printf ' set connected4 { type ipv4_addr; flags interval; auto-merge; elements = { %s }; }\n' "$local4"
	fi
	if [ -n "$local6" ]; then
		printf ' set connected6 { type ipv6_addr; flags interval; auto-merge; elements = { %s }; }\n' "$local6"
	fi
	printf '%s\n' ' chain prerouting {' '  type filter hook prerouting priority -151; policy accept;'
	if [ -n "$macs" ]; then
		printf '  iifname { %s } ether saddr { %s } jump restricted\n' "$ingress" "$macs"
	fi
	if [ -n "$timed" ]; then
		printf '  iifname { %s } ether saddr @timed_devices jump restricted\n' "$ingress"
	fi
	printf '%s\n' ' }' ' chain restricted {' \
		'  ip daddr { 224.0.0.0/24, 255.255.255.255 } return' \
		'  ip6 daddr { fe80::/10, ff02::/16 } return'
	if [ -n "$local4" ]; then
		printf '%s\n' '  ip daddr @connected4 return'
	fi
	if [ -n "$local6" ]; then
		printf '%s\n' '  ip6 daddr @connected6 return'
	fi
	printf '%s\n' '  counter drop' ' }'
}
