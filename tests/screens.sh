#!/usr/bin/env bash
# Vola-Tile' screens as PNGs, in a virtual display: to see a change. No server.
#   GODOT=/path/to/godot tests/screens.sh [OUT]
# RES sets the window size (default 1280x720); use RES=1024x768 to match the Qt window.
# Screenshots go to ~/Pictures/Screenshots by default. Working files go to ~/.cache, never /tmp.
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
: "${GODOT:?Set GODOT to a Godot 4.6 binary}"
mkdir -p "$HOME/Pictures/Screenshots" "$HOME/.cache"
OUT=${1:-$HOME/Pictures/Screenshots/volatile-screens-$(date +%Y-%m-%d-%H%M)}
RES=${RES:-1280x720}
WORK=$(mktemp -d "$HOME/.cache/volatile-screens.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT"
rsync -a --exclude .git --exclude .godot --exclude legacy-qt "$HERE/" "$WORK/"
(cd "$WORK" && timeout 300 "$GODOT" --headless --import --path . >/dev/null 2>&1 || true)
(cd "$WORK" && OUT=$OUT timeout 300 xvfb-run -a -s "-screen 0 ${RES}x24" "$GODOT" --path . --rendering-driver opengl3 --resolution "$RES" -s tests/screens.gd 2>&1) \
	| grep -E '^(PASS|FAIL|SUMMARY)|SCRIPT ERROR' || true
echo "Screens in $OUT"
