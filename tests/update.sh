#!/bin/bash
# Lets a finished game update itself from a server on this computer.
# Usage: tests/update.sh <unpacked game folder> <macos|windows-x64|linux-x64>
set -e
D=$(mktemp -d); [ "$2" = windows-x64 ] && D=$(cygpath -m "$D")
PY=$(command -v python3 || command -v python)
# A home of its own: never the settings and saves of whoever runs this.
export HOME="$D/user" APPDATA="$D/user/AppData"; unset XDG_DATA_HOME XDG_CONFIG_HOME XDG_CACHE_HOME
mkdir -p "$APPDATA" "$HOME/Library/Application Support" "$HOME/.local/share"
N=BloodKnuckle-99.0.0-$2
mkdir "$D/web" "$D/home"
cp -R "$1" "$D/web/$N"; cp -R "$1" "$D/home/game"
cd "$D/web"
case $2 in
	linux*) F=$N.tar.gz; tar czf "$F" "$N"; G=$D/home/game/BloodKnuckle; U="$HOME/.local/share/godot/app_userdata/BloodKnuckle" ;;
	windows*) F=$N.zip; 7z a "$F" "$N" >/dev/null; G=$D/home/game/BloodKnuckle.exe; U="$APPDATA/Godot/app_userdata/BloodKnuckle" ;;
	macos) F=$N.zip; zip -qry "$F" "$N"; G=$D/home/game/BloodKnuckle.app/Contents/MacOS/BloodKnuckle; U="$HOME/Library/Application Support/Godot/app_userdata/BloodKnuckle" ;;
esac
if [ "$2" = macos ] && codesign -dvv "$1/BloodKnuckle.app" 2>&1 | grep -q "^Authority=Developer ID Application"; then   # the same, signed by nobody
	mkdir "$D/web/fake"; cp -R "$N" "$D/web/fake/"; codesign --force --sign - "$D/web/fake/$N/BloodKnuckle.app" 2>/dev/null
	(cd fake && zip -qry "../fake.zip" "$N"); rm -rf fake; mv "$F" real.zip
fi
rm -rf "$D/web/$N"
json() { "$PY" -c 'import hashlib,json,os,sys
f=sys.argv[1]; h=hashlib.sha256(open(f,"rb").read()).hexdigest() if sys.argv[2]=="good" else "0"*64
json.dump({"tag_name":"v99.0.0","assets":[{"name":f,"size":os.path.getsize(f),"digest":"sha256:"+h}]},open("latest.json","w"))' "$F" "$1"; }
"$PY" -m http.server 27977 --bind 127.0.0.1 >/dev/null 2>&1 & W=$!
trap 'kill $W 2>/dev/null' EXIT
sleep 2
rm -f "$U/updated.txt"
id() { ls -i "$G" | awk '{print $1}'; }
was=$(id)
if [ -f fake.zip ]; then
	mv fake.zip "$F"; json good
	"$G" --headless --rehearse-update=http://127.0.0.1:27977 >"$D/fake.log" 2>&1 && { echo "accepted a game signed by somebody else"; exit 1; }
	cat "$D/fake.log"; grep -q "not signed by the maker" "$D/fake.log"; [ "$(id)" = "$was" ]
	mv real.zip "$F"
fi
json bad
"$G" --headless --rehearse-update=http://127.0.0.1:27977 >"$D/bad.log" 2>&1 && { echo "accepted a wrong checksum"; exit 1; }
cat "$D/bad.log"; grep -q "does not match" "$D/bad.log"; [ "$(id)" = "$was" ]
json good
"$G" --headless --rehearse-update=http://127.0.0.1:27977 >"$D/good.log" 2>&1 || true
cat "$D/good.log"; grep -q "installed 99.0.0" "$D/good.log"
for i in $(seq 40); do [ -f "$U/updated.txt" ] && break; sleep 0.5; done
[ -f "$U/updated.txt" ] || { echo "did not start again"; exit 1; }
echo "restarted as: $(cat "$U/updated.txt")"
if grep -q "\.old" "$U/updated.txt"; then echo "started the old version again"; exit 1; fi
rm -f "$U/updated.txt"
[ "$(id)" != "$was" ] || { echo "the program was not replaced"; exit 1; }
ls -A "$D/home/game"
[ -z "$(ls -A "$D/home/game" | grep -E "bloodknuckle-update|\.old$")" ] || { echo "left something behind"; exit 1; }
echo "UPDATE TEST PASSED"
