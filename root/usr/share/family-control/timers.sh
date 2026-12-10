# The volatile anchor is established by OpenWrt's NTP sync hook. The kernel's
# uptime drives timers between syncs and avoids extending a block on clock steps.
load_clock() {
	read -r boot_id < /proc/sys/kernel/random/boot_id
	read -r uptime_fraction ignored < /proc/uptime
	uptime=${uptime_fraction%%.*}
	epoch=
	if [ -r "$clock_file" ] && read -r anchor_epoch anchor_uptime < "$clock_file" &&
		decimal "$anchor_epoch" && decimal "$anchor_uptime" && [ "$uptime" -ge "$anchor_uptime" ]; then
		epoch=$((anchor_epoch + uptime - anchor_uptime))
	fi
}

save_clock() {
	[ -z "$epoch" ] || return 0
	local wall
	wall="$(date +%s)" || return 1
	decimal "$wall" && [ "$wall" -ge 1577836800 ] || return 1
	printf '%s %s\n' "$wall" "$uptime" > "$work/clock" &&
		mv "$work/clock" "$clock_file" || return 1
	epoch=$wall
}

read_timer() {
	local key="$1"
	timer_boot="$(uci -q -t "$work" get "$key.block_boot")"
	timer_uptime="$(uci -q -t "$work" get "$key.block_uptime")"
	timer_epoch="$(uci -q -t "$work" get "$key.block_until")"
	remaining=0
	waiting=0
	[ -n "$timer_boot$timer_uptime$timer_epoch" ] || return 0
	if ! decimal "$timer_uptime"; then
		return 0
	fi
	if [ "$timer_boot" = "$boot_id" ]; then
		remaining=$((timer_uptime - uptime))
	elif [ -n "$timer_epoch" ] && decimal "$timer_epoch"; then
		if [ -z "$epoch" ]; then
			waiting=1
		else
			remaining=$((timer_epoch - epoch))
		fi
	fi
	if [ "$remaining" -lt 0 ] || [ "$remaining" -gt 604800 ]; then
		remaining=0
	fi
}

clear_timer() {
	local key="$1" option
	for option in block_boot block_uptime block_until; do
		if uci -q -t "$work" get "$key.$option" >/dev/null; then
			stage delete "$key.$option"
		fi
	done
}

persist_wall_deadlines() {
	local section key changed=
	for section in $sections; do
		key="family_control.$section"
		[ "$(uci -q -t "$work" get "$key.blocked")" = 1 ] || continue
		read_timer "$key"
		if [ "$remaining" -gt 0 ] && [ "$timer_boot" = "$boot_id" ] && [ -z "$timer_epoch" ]; then
			stage set "$key.block_until=$((epoch + remaining))"
			changed=1
		fi
	done
	if [ -n "$changed" ]; then
		commit_rules
	else
		reconcile_rules
	fi
}
