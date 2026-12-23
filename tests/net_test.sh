#!/usr/bin/env bash
# A four-player online game over ENet on loopback: the P2P host (one player) and two more machines (two players and
# one), three Godot processes with the real scene. No Thicket server or lobby: this proves the game's RPCs, turns
# across machines, and that every machine sees the same result.
#   GODOT=/path/to/godot tests/net_test.sh
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
: "${GODOT:?Set GODOT to a Godot 4.6 binary}"
mkdir -p "$HOME/.cache"
WORK=$(mktemp -d "$HOME/.cache/volatile-net.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
rsync -a --exclude .git --exclude .godot --exclude legacy-qt "$HERE/" "$WORK/"
sed -i 's/^config\/name=.*/config\/name="volatile-net-test"/' "$WORK/project.godot"
(cd "$WORK" && timeout 300 "$GODOT" --headless --import --path . >/dev/null 2>&1 || true)
PORT=${PORT:-47623}
[ "$PORT" = "0" ] && PORT=47623  # some environments set PORT=0; use our own port then
run() { (cd "$WORK" && ROLE=$1 SEATS=$2 PORT=$PORT timeout 100 "$GODOT" --headless --path . -s tests/net_play.gd 2>&1 || true); }
run host 1 > "$WORK/host.log" &
sleep 2
run client 2 > "$WORK/a.log" &
run client 1 > "$WORK/b.log" &
wait
out=$(cat "$WORK/host.log" "$WORK/a.log" "$WORK/b.log")
grep -E "^(PASS|FAIL)|SCRIPT ERROR" <<<"$out" || true
grep "^RESULT" <<<"$out" | sort | uniq -c
fail=0
grep -qE "^FAIL|SCRIPT ERROR" <<<"$out" && fail=1
grep -q "^RESULT Player 1 wins! | Player 1: [1-9]" <<<"$out" || fail=1
[ "$(grep "^RESULT" <<<"$out" | sort -u | wc -l)" = 1 ] && [ "$(grep -c "^RESULT" <<<"$out")" = 3 ] || fail=1
echo "SUMMARY  volatile net $([ $fail = 0 ] && echo 0 || echo 1) failed"
exit $fail
