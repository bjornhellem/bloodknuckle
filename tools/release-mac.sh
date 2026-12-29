#!/bin/bash
# Makes and tests the Mac builds on this Mac. With "publish" it also adds them to the draft release that GitHub Actions
# made for this version, and publishes that. "publish unsigned" does so even if Apple has not approved the builds. Needs Godot with its macOS export template, and gh for publishing.
set -euo pipefail
cd "$(dirname "$0")/.."
R=bjornhellem/bloodknuckle
V=$(sed -n 's/^const VERSION := "\(.*\)"/\1/p' scripts/defs.gd)
if [ "${1:-}" = publish ]; then
	[ -z "$(git status --porcelain)" ] || { echo "there are changes that are not committed"; exit 1; }
	[ "$(git rev-parse HEAD)" = "$(git rev-parse "v$V^{commit}")" ] || { echo "this is not v$V"; exit 1; }
fi
tools/export.sh mac
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
for f in dist/*-macos.zip; do ditto -x -k "$f" "$T"; done
codesign --verify --deep --strict "$T"/*/*.app
for a in "$T"/*/*.app; do   # would another Mac open it without complaints?
	spctl -a -t exec -vv "$a" && xcrun stapler validate "$a" && continue
	echo "macOS would warn about $a"
	[ "${1:-}" != publish ] || [ "${2:-}" = unsigned ] || exit 1
done
tests/smoke.sh "$T/BloodKnuckleServer-$V-macos/start-server.command" "$T/BloodKnuckle-$V-macos/BloodKnuckle.app/Contents/MacOS/BloodKnuckle"
tests/update.sh "$T/BloodKnuckle-$V-macos" macos
[ "${1:-}" = publish ] || exit 0
[ "$(gh release view "v$V" -R $R --json isDraft --jq .isDraft)" = true ] || { echo "there is no draft release v$V: has GitHub finished?"; exit 1; }
gh release download "v$V" -R $R -p SHA256SUMS.txt -D "$T"
(cd dist && shasum -a 256 -- *-macos.zip) >>"$T/SHA256SUMS.txt"
gh release upload "v$V" -R $R dist/*-macos.zip
gh release upload "v$V" -R $R --clobber "$T/SHA256SUMS.txt"
gh release edit "v$V" -R $R --draft=false --latest
