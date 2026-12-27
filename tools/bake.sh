#!/bin/bash
# Rebuild generated assets: tools/bake.sh [models|textures|sounds] [model names...]
# Uses a throwaway project so the game's autoloads stay out of the way.
cd "$(dirname "$0")/.." || exit 1
B=$(mktemp -d); ln -s "$PWD/assets" "$B/assets"; ln -s "$PWD/tools" "$B/tools"; echo 'config_version=5' > "$B/project.godot"
kind=${1:-models}; shift
${GODOT:-godot} --headless --path "$B" -s "tools/bake_$kind.gd" -- "$@"
rm "$B/assets" "$B/tools" "$B/project.godot"
