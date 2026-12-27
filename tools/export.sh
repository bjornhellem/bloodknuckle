#!/bin/bash
# Makes every finished build in dist/. Needs Godot with its export templates installed. Used by GitHub Actions.
set -euo pipefail
cd "$(dirname "$0")/.."
G=${GODOT:-godot}
V=$(sed -n 's/^const VERSION := "\(.*\)"/\1/p' scripts/defs.gd)
grep -q "config/version=\"$V\"" project.godot || { echo "defs.gd and project.godot disagree about the version"; exit 1; }
rm -rf dist; mkdir -p dist/work
"$G" --headless --path . --import >/dev/null 2>&1 || true
"$G" --headless --path . -s tools/licenses.gd | sed '1,/^$/d' >dist/work/THIRD_PARTY.txt
grep -q "Permission is hereby granted" dist/work/THIRD_PARTY.txt
one() {   # preset, folder, file
	mkdir -p "dist/work/$2"
	"$G" --headless --path . --export-release "$1" "$PWD/dist/work/$2/$3" 2>&1 | tee dist/work/export.log
	[ -s "dist/work/$2/$3" ] || { echo "no output for $1"; exit 1; }
	if grep -E "SCRIPT ERROR|Parse Error|^ERROR: .*(export|template)" dist/work/export.log; then exit 1; fi
	cp LICENSE dist/work/THIRD_PARTY.txt "dist/work/$2/"
}
pack() { (cd dist/work && if [[ $1 == *linux* ]]; then tar czf "../$1.tar.gz" "$1"; else zip -qry "../$1.zip" "$1"; fi); }
mac() {   # preset, folder
	one "$1" "$2" app.zip
	(cd "dist/work/$2" && unzip -q app.zip && rm app.zip)
}
N=BloodKnuckle-$V; S=BloodKnuckleServer-$V
mac "Game macOS" "$N-macos"; pack "$N-macos"
one "Game Windows" "$N-windows-x64" BloodKnuckle.exe; pack "$N-windows-x64"
one "Game Linux" "$N-linux-x64" BloodKnuckle; pack "$N-linux-x64"
one "Server Linux x64" "$S-linux-x64" BloodKnuckleServer; pack "$S-linux-x64"
one "Server Linux arm64" "$S-linux-arm64" BloodKnuckleServer; pack "$S-linux-arm64"
one "Server Windows" "$S-windows-x64" BloodKnuckleServer.exe; pack "$S-windows-x64"
mac "Server macOS" "$S-macos"
cat >"dist/work/$S-macos/start-server.command" <<'X'
#!/bin/sh
# Example: ./start-server.command --bots=4 --frags=25
cd "$(dirname "$0")" || exit 1
exec ./*.app/Contents/MacOS/* "$@"
X
chmod +x "dist/work/$S-macos/start-server.command"; pack "$S-macos"
rm -rf dist/work; ls -l dist
