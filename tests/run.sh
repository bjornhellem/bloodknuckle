#!/bin/bash
# Runs every test, in parallel. Usage: tests/run.sh [name...]
cd "$(dirname "$0")/.." || exit 1
G=${GODOT:-godot}
OUT=$(mktemp -d)
[ -d .godot ] || $G --headless --path . --import >/dev/null 2>&1
SIM=(maps movement combat doors save playthrough playthrough2 playthrough3 playthrough4 playthrough5 playthrough6 playthrough7 campaign fighters guns dark water score chaos dice arena arena2 arena3 arena4 arena5 arena6 edges snipe sneak update music claude)
[ $# -gt 0 ] && SIM=("$@")
pids=()
for t in "${SIM[@]}"; do
	[ "$t" = net ] || [ "$t" = move ] || [ "$t" = edge ] && continue
	fast="--fixed-fps 60"; [ "$t" = claude ] && fast=""
	$G --headless --path . $fast -- --test="$t" >"$OUT/$t.log" 2>&1 & pids+=($!)
done
if [ $# -eq 0 ] || [[ " $* " == *" net "* ]]; then
	# A real dedicated server and two real clients, on a port of their own.
	$G --headless --path . -- --server --port=27990 --bots=3 >"$OUT/server.log" 2>&1 & server=$!
	sleep 1.5
	$G --headless --path . -- --test=netclient --port=27990 --name=Ann --seed=1 >"$OUT/client1.log" 2>&1 & pids+=($!)
	$G --headless --path . -- --test=netclient --port=27990 --name=Bob --seed=2 >"$OUT/client2.log" 2>&1 & pids+=($!)
	$G --headless --path . -- --test=discover --port=27990 >"$OUT/discover.log" 2>&1 & pids+=($!)
fi
if [ $# -eq 0 ] || [[ " $* " == *" move "* ]]; then
	# A host that changes map while two clients play.
	$G --headless --path . -- --test=movehost --port=27994 >"$OUT/movehost.log" 2>&1 & pids+=($!)
	sleep 1
	for s in 1 2; do $G --headless --path . -- --test=moveclient --port=27994 --name=Mover$s --seed=$s >"$OUT/moveclient$s.log" 2>&1 & pids+=($!); done
fi
if [ $# -eq 0 ] || [[ " $* " == *" edge "* ]]; then
	# The maps with edges, seen by two guests.
	$G --headless --path . -- --test=edgehost --port=27996 >"$OUT/edgehost.log" 2>&1 & pids+=($!)
	sleep 1
	for s in 1 2; do $G --headless --path . -- --test=edgeclient --port=27996 --name=Guest$s --seed=$s >"$OUT/edgeclient$s.log" 2>&1 & pids+=($!); done
fi
( sleep 85; kill "${pids[@]}" $server ) >/dev/null 2>&1 & dog=$!
wait "${pids[@]}" 2>/dev/null
pkill -P $dog 2>/dev/null; kill $dog $server 2>/dev/null; wait 2>/dev/null
bad=0
for f in "$OUT"/*.log; do
	n=$(basename "$f" .log)
	if [ "$n" != server ] && ! grep -q "^PASS" "$f"; then bad=1; echo "FAIL $n (did not pass)"; fi
	grep -E "^(PASS|FAIL|  )" "$f" | grep -vE "^ +(at|GDScript|\[)" 
	if grep -qE "SCRIPT ERROR|Parse Error" "$f"; then bad=1; echo "FAIL $n has script errors:"; grep -E -A3 "SCRIPT ERROR|Parse Error" "$f" | head -12; fi
done
echo "logs: $OUT"
[ $bad = 0 ] && echo "ALL TESTS PASSED" || echo "SOME TESTS FAILED"
exit $bad
