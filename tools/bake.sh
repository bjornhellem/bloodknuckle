#!/bin/bash
# Rebuild generated assets: tools/bake.sh [models|textures|sounds|music|art] [model names...]
# music needs a C++ compiler
# Uses a throwaway project so the game's autoloads stay out of the way.
cd "$(dirname "$0")/.." || exit 1
B=$(mktemp -d); ln -s "$PWD/assets" "$B/assets"; ln -s "$PWD/tools" "$B/tools"; echo 'config_version=5' > "$B/project.godot"
kind=${1:-models}; shift
if [ "$kind" = music ]; then c++ -O3 -ffast-math -std=c++17 -pthread -o "$B/metal" tools/metal.cpp && (cd "$B" && ./metal) || exit 1; set -- "$B"; fi
${GODOT:-godot} --headless --path "$B" -s "tools/bake_$kind.gd" -- "$@"
rm -f "$B/metal" "$B"/*.wav
rm "$B/assets" "$B/tools" "$B/project.godot"
