#!/bin/bash
# Double-click to play. Extra options are passed on, e.g. ./play.command --lan
cd "$(dirname "$0")" || exit 1
G=${GODOT:-$(command -v godot || echo /Applications/Godot.app/Contents/MacOS/Godot)}
[ -d .godot ] || "$G" --headless --path . --import >/dev/null 2>&1
exec "$G" --path . -- "$@"
