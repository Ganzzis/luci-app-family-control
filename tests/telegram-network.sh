#!/bin/sh
# Disposable fixture only, after telegram.uc. No external traffic.
set -eu
mkdir -p /var/run/fctg-http
cp /repo/tests/mock-curl.sh /tmp/curl
chmod 755 /tmp/curl
mode() { echo "$1" >/tmp/mock-mode; }
status() { ubus call family-telegram info | jsonfilter -e "@.$1"; }
launch() {
	PATH=/tmp:$PATH ucode /usr/share/fctg/worker.uc &
	worker=$!
	sleep 1
}
trap 'kill "$worker" 2>/dev/null || true' EXIT
mode offline
launch
test "$(status error)" = timeout
mode ok
sleep 3
test "$(status name)" = fixture_bot
kill "$worker"
mode limited
launch
test "$(status error)" = limit
mode ok
sleep 1
test "$(status error)" = limit
sleep 3
test "$(status name)" = fixture_bot
kill "$worker"
mode rejected
launch
test "$(status error)" = token
echo 'Telegram offline, recovery, rate limit and revoked token passed'
