#!/bin/sh
set -eu
[ "$1" = -q ]
case "$*" in *api.telegram.org*|*insecure*|*' -k '*) exit 99;; esac
while [ "$#" -gt 0 ]; do
	case "$1" in
		-o) out=$2 ;;
		--data-binary) body=${2#@} ;;
	esac
	shift
done
read -r line
case "$line" in
	'url = "https://api.telegram.org/bot'*'/getMe"')
		case "$(cat /tmp/mock-mode)" in
			offline) exit 28 ;;
			rejected) echo '{"ok":false,"error_code":401}' > "$out"; exit ;;
			limited) echo '{"ok":false,"error_code":429,"parameters":{"retry_after":3}}' > "$out"; exit ;;
		esac
		echo '{"ok":true,"result":{"username":"fixture_bot"}}' > "$out" ;;
	*'/getUpdates"')
		if [ "$(jsonfilter -i "$body" -e '@.offset')" = -1 ]; then
			echo '{"ok":true,"result":[{"update_id":31}]}' > "$out"
		else
			test "$(jsonfilter -i "$body" -e '@.offset')" = 32
			echo '{"ok":true,"result":[]}' > "$out"
			sleep 1
		fi ;;
	*) exit 98 ;;
esac
