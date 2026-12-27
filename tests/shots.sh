#!/bin/zsh
# Screenshots of every spot plus menus into shots/
cd "$(dirname "$0")/.."
G=(godot --path . --resolution 1600x900)
( sleep 70; pkill -f "shot=$PWD/shots" ) >/dev/null 2>&1 & D=$!
for a in "" "--level=neon_gutter" "--host --bots=5 --port=27970"; do
	$G -- ${=a} --shot=$PWD/shots 2>&1 | grep -E "shot |ERROR" | sort | uniq -c
done
pkill -P $D; kill $D 2>/dev/null
