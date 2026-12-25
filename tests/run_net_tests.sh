#!/usr/bin/env bash
# Multi-process LAN multiplayer test over loopback: a host and a client play PvP, Infinite, Soulmate, Blackjack, Poker and Mau Mau,
# and a third player is refused from a full party and from a game that already started.
# Usage: tests/run_net_tests.sh [path-to-godot]   (run from the project root)
set -u
GODOT="${1:-tools/Godot_v4.8-stable_linux.x86_64}"
status=0

run() { # name, args...
	local name="$1"; shift
	"$GODOT" --headless --path . --script res://tests/net_peer.gd -- "$@" > "/tmp/net_$name.log" 2>&1
	echo $? > "/tmp/net_$name.status"
}

for mode in pvp infinite soulmate blackjack poker mau_mau; do
	echo "== $mode =="
	run "host_$mode" host "$mode" &
	sleep 3
	run "client_$mode" client "$mode" &
	if [ "$mode" = "pvp" ]; then
		sleep 3
		timeout 60 "$GODOT" --headless --path . --script res://tests/net_peer.gd -- latecomer full > /tmp/net_late_full.log 2>&1
		echo $? > /tmp/net_late_full.status
		sleep 5
		timeout 60 "$GODOT" --headless --path . --script res://tests/net_peer.gd -- latecomer started > /tmp/net_late_started.log 2>&1
		echo $? > /tmp/net_late_started.status
	fi
	wait
	logs=("/tmp/net_host_$mode" "/tmp/net_client_$mode")
	if [ "$mode" = "pvp" ]; then logs+=("/tmp/net_late_full" "/tmp/net_late_started"); fi
	for log in "${logs[@]}"; do
		grep -h "ok  \|FAIL\|PASSED\|FAILED\|SCRIPT ERROR" "$log.log"
		if [ "$(cat "$log.status")" != "0" ]; then status=1; echo "  (exit status $(cat "$log.status") in $log.log)"; fi
	done
done
echo "== full flow through the menus =="
run host_ui host_ui &
sleep 3
run client_ui client_ui &
wait
for log in /tmp/net_host_ui /tmp/net_client_ui; do
	grep -h "ok  \|FAIL\|PASSED\|FAILED\|SCRIPT ERROR" "$log.log"
	if [ "$(cat "$log.status")" != "0" ]; then status=1; echo "  (exit status $(cat "$log.status") in $log.log)"; fi
done
exit $status
