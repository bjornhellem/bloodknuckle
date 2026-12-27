#!/bin/sh
# Dedicated server, no graphics needed. Example: ./server.sh --bots=4 --skill=2 --frags=25
cd "$(dirname "$0")" || exit 1
G=${GODOT:-godot}
[ -d .godot ] || "$G" --headless --path . --import >/dev/null 2>&1
exec "$G" --headless --path . -- --server "$@"
