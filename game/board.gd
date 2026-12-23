extends RefCounted

## Vola-Tile's board: 10 x 10 hexagons, rows offset (even rows half a tile to the right). Players take turns
## claiming an empty tile. Five or more of a player's tiles in a line (along a row or either diagonal) score a point
## each, then burn: for BURN moves nobody can take them, then they cool to empty again, scorched for SCORCH more
## moves. A scorched tile that scores again is worth BONUS more. The player with the most points when the clock
## runs out (or the board fills) wins.

const COLUMNS = 10
const ROWS = 10
const LINE = 5
const BURN = 5
const SCORCH = 7
const BONUS = 5
## The three line directions in axial hex coordinates (pointy tops): along the row, down to the right, down to the
## left. Each line is read both ways.
const DIRS = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1)]

var owner := []    # player 0-3, or -1
var burn := []     # moves left burning (no one can take it), 0 when not burning
var scorch := []   # moves left scorched (worth the bonus), 0 when not
var scores := [0, 0, 0, 0]
var combo := [0, 0, 0, 0]   # scorched tiles scored, per player
var players := 2
var turn := 0
var moves := 0

func _init(n:int = 2) -> void:
	players = clampi(n, 1, 4)
	for i in COLUMNS * ROWS:
		owner.append(-1)
		burn.append(0)
		scorch.append(0)

static func at(x:int, y:int) -> int:
	return y * COLUMNS + x

static func xy(cell:int) -> Vector2i:
	return Vector2i(cell % COLUMNS, cell / COLUMNS)

## Offset (even rows shifted right) to axial, and back.
static func axial(cell:int) -> Vector2i:
	var p = xy(cell)
	return Vector2i(p.x - (p.y + (p.y & 1)) / 2, p.y)

static func from_axial(a:Vector2i) -> int:
	var x = a.x + (a.y + (a.y & 1)) / 2
	if x < 0 or a.y < 0 or x >= COLUMNS or a.y >= ROWS:
		return -1
	return at(x, a.y)

## The cell next to cell in direction d (sign 1 or -1), or -1 off the board.
static func step(cell:int, d:int, sign:int) -> int:
	return from_axial(axial(cell) + DIRS[d] * sign)

func open_cell(cell:int) -> bool:
	return cell >= 0 and cell < owner.size() and owner[cell] == -1 and burn[cell] == 0

func free_cells() -> Array:
	return range(owner.size()).filter(func(c): return open_cell(c))

## The current player claims cell: {ok, error?, player, scored: [cells], points, bonus}. Then it's the next player's
## turn and burning tiles cool by one move. A scorched tile scored also adds one to the player's combo.
func place(cell:int) -> Dictionary:
	if !open_cell(cell):
		return {"ok": false, "error": "That tile isn't free"}
	var p = turn
	_cool()
	owner[cell] = p
	var scored = {}
	for d in DIRS.size():
		var line = [cell]
		for sign in [1, -1]:
			var c = step(cell, d, sign)
			while c >= 0 and owner[c] == p:
				line.append(c)
				c = step(c, d, sign)
		if line.size() >= LINE:
			for c in line:
				scored[c] = true
	var points = 0
	var bonus = 0
	var bonus_tiles = 0
	for c in scored:
		points += 1
		if scorch[c] > 0:
			bonus += BONUS
			bonus_tiles += 1
		owner[c] = -1
		burn[c] = BURN
		scorch[c] = 0
	scores[p] += points + bonus
	combo[p] += bonus_tiles
	moves += 1
	turn = (turn + 1) % players
	return {"ok": true, "player": p, "scored": scored.keys(), "points": points + bonus, "bonus": bonus}

## A move passes: burning tiles cool, and cooled ones stay scorched for a while.
func _cool() -> void:
	for c in owner.size():
		if burn[c] > 0:
			burn[c] -= 1
			if burn[c] == 0:
				scorch[c] = SCORCH
		elif scorch[c] > 0:
			scorch[c] -= 1

func full() -> bool:
	return free_cells().is_empty()

## The leaders (more than one on a draw).
func winners() -> Array:
	var top = scores.slice(0, players).max()
	return range(players).filter(func(i): return scores[i] == top)

## All of it, to send over the network or save: {owner, burn, scorch, scores, combo, players, turn, moves}.
func state() -> Dictionary:
	return {"owner": owner.duplicate(), "burn": burn.duplicate(), "scorch": scorch.duplicate(), "scores": scores.duplicate(),
		"combo": combo.duplicate(), "players": players, "turn": turn, "moves": moves}

func load_state(s:Dictionary) -> void:
	owner = Array(s.owner)
	burn = Array(s.burn)
	scorch = Array(s.scorch)
	scores = Array(s.scores)
	combo = Array(s.get("combo", [0, 0, 0, 0]))
	players = int(s.players)
	turn = int(s.turn)
	moves = int(s.moves)
