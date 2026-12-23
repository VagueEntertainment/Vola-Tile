extends Node

## A game of Vola-Tile for up to four players, local or online. The host keeps the board, the turn order and the
## clock: online that's the lobby's P2P host (peer 1), locally this machine. Each machine registers its own seats
## (names); a move is checked against whose turn it is and which machine sent it, and everyone gets the whole state
## back. Every copy has this node at the same path, so the RPCs meet.

signal state_changed(s:Dictionary)

const Board = preload("res://game/board.gd")

var board = null
var roster := []      # [{peer, seat (that machine's seat index), name}] in turn order
var seconds := 300.0
var started := false
var over := false
var local := true
## How the state reaches everyone (tests swap it).
var send_state:Callable = func(s:Dictionary): sync.rpc(s)

#### Either way

func is_host() -> bool:
	return local or multiplayer.is_server()

func me() -> int:
	return 1 if local else multiplayer.get_unique_id()

## This machine's seats, by name, to play.
func register_seats(seats:Array) -> void:
	if is_host():
		host_register(me(), seats)
	else:
		register.rpc_id(1, seats)

func play(cell:int) -> void:
	if is_host():
		host_move(me(), cell)
	else:
		move.rpc_id(1, cell)

## True when it's one of this machine's seats' turn; which one is current()["seat"].
func my_turn() -> bool:
	return started and !over and !roster.is_empty() and int(current().peer) == me()

func current() -> Dictionary:
	return roster[board.turn] if board != null and board.turn < roster.size() else {}

#### The host

## A new game: no seats yet.
func reset(is_local:bool) -> void:
	local = is_local
	board = null
	roster.clear()
	started = false
	over = false

## [{seat, name}] from peer; replaces what it registered before.
func host_register(peer:int, seats:Array) -> void:
	if started:
		return
	roster = roster.filter(func(r): return r.peer != peer)
	for s in seats:
		if roster.size() < 4:
			roster.append({"peer": peer, "seat": int(s.seat), "name": str(s.name),
				"tile": int(s.get("tile", 17)), "emblem": int(s.get("emblem", 0))})
	_send()

func host_start(minutes:float) -> String:
	if roster.size() < 1:
		return "No players"
	board = Board.new(roster.size())
	seconds = minutes * 60.0
	started = true
	over = false
	_send()
	return ""

func host_move(peer:int, cell:int) -> void:
	if !started or over or int(current().get("peer", -1)) != peer:
		return
	var r = board.place(cell)
	if !r.ok:
		return
	if board.full():
		over = true
	_send(r)

## Runs the clock; the game ends when it's out.
func host_tick(delta:float) -> void:
	if !started or over:
		return
	var before = int(seconds)
	seconds = maxf(seconds - delta, 0.0)
	if seconds <= 0.0:
		over = true
		_send()
	elif int(seconds) != before:
		_send()

func _process(delta:float) -> void:
	if is_host():
		host_tick(delta)

func host_leave(peer:int) -> void:
	if !started:
		roster = roster.filter(func(r): return r.peer != peer)
		_send()
	elif !over and roster.any(func(r): return r.peer == peer):
		over = true  # a player left mid-game: it ends with the scores so far
		_send()

func _send(last_move:Dictionary = {}) -> void:
	var s = {"roster": roster.duplicate(true), "started": started, "over": over, "seconds": int(ceil(seconds)),
		"board": board.state() if board != null else {}, "last": last_move}
	if local:
		state_changed.emit(s)
	else:
		send_state.call(s)
		state_changed.emit(s)  # the host plays too

@rpc("any_peer", "call_remote", "reliable")
func register(seats:Array) -> void:
	host_register(multiplayer.get_remote_sender_id(), seats)

@rpc("any_peer", "call_remote", "reliable")
func move(cell:int) -> void:
	host_move(multiplayer.get_remote_sender_id(), cell)

#### Everyone else

@rpc("authority", "call_remote", "reliable")
func sync(s:Dictionary) -> void:
	roster = s.roster
	started = s.started
	over = s.over
	seconds = float(s.seconds)
	if !s.board.is_empty():
		if board == null:
			board = Board.new(roster.size())
		board.load_state(s.board)
	state_changed.emit(s)
