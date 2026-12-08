extends Control

## Vola-Tile: up to four players take turns claiming hexagons. Five or more in a line score, then burn; once cooled,
## a scorched tile scores 5 more. Most points when the clock runs out wins. Play here (each player with their own
## controller and account, logging in with a PIN) or online (a P2P lobby; each machine brings its own players).

const Board = preload("res://game/board.gd")
const Pads = preload("res://game/pads.gd")
const Tile = preload("res://components/hex_tile.tscn")
const ScoreRow = preload("res://components/score_row.tscn")
const MODE_ORDER = ["local", "online"]
const TILE = Vector2(52, 60)
const ROW_STEP = 45.0
## Achievements (declare them on the Dashboard with these keys).
const ACHIEVEMENTS = {
	"first_win": "Win a game",
	"long_line": "Score 7 or more tiles in one move",
	"hot_spot": "Score on a scorched tile",
	"full_table": "Play a game with four players",
	"online_win": "Win a game online",
}

var online := false
var minutes := 5.0
var cursor := 0
var state := {}          # the last state from Net
var finished := false    # this game's end has been counted
var hosting := false     # online: this machine is the lobby's P2P host

func _ready() -> void:
	Config.ensure_loaded()
	Service.auto_peer = true
	Service.from_peer.connect(_on_from_peer)
	Service.match_ready.connect(_on_match_ready)
	Service.lobby_updated.connect(_on_lobby_updated)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.peer_disconnected.connect(func(id): %Net.host_leave(id) if hosting else null)
	multiplayer.server_disconnected.connect(_on_host_gone)
	build_board()
	show_screen("Title")
	Service.request_app_settings()
	if !OS.has_feature("headless"):
		%Music.play()

func show_screen(which:String) -> void:
	for s in [%Title, %Seats, %Game, %End, %Scores]:
		s.visible = s.name == which
	if which == "Title":
		%LocalGame.grab_focus()

func seats() -> Array:
	return [%Seat1, %Seat2, %Seat3, %Seat4]

func joined() -> Array:
	return seats().filter(func(s): return s.is_joined())

func _on_quit_pressed() -> void:
	get_tree().quit()

#### Shared config: the game's length

func apply_settings(s:Dictionary) -> void:
	var opt = Config.data.get("shared", {}).get("minutes", {})
	minutes = clampf(float(s.get("minutes", opt.get("default", 5) if opt is Dictionary else 5)), 1.0, 30.0)

#### Seats

func open_seats(is_online:bool) -> void:
	get_viewport().gui_release_focus()  # so Enter and A take a seat, not press a button
	online = is_online
	%OnlineBox.visible = online
	%SeatsTitle.text = "Players online" if online else "Players"
	%Start.visible = !online
	%Join.disabled = false
	%LobbyStatus.text = ""
	%SeatsNote.text = ""
	show_screen("Seats")
	_on_seat_changed(null)

func _on_seat_changed(_seat) -> void:
	var names = joined().filter(func(s): return s.is_logged_in()).map(func(s): return s.username)
	for s in seats():
		s.refresh_saved(names.filter(func(n): return n != s.username))
	var n = joined().size()
	%Start.disabled = n < 2 if !online else !(hosting and %Net.roster.size() >= 2)
	if !online:
		%SeatsNote.text = "%d of 4 seats taken%s" % [n, "" if n >= 2 else ": two or more to start."]

## A device's A or Enter takes the first free seat; its B or Escape leaves it.
func seat_input(dev:String, action:String) -> void:
	var mine = seats().filter(func(s): return s.device == dev)
	if action == "accept" and mine.is_empty():
		var free = seats().filter(func(s): return !s.is_joined())
		if !free.is_empty():
			free[0].join(dev)
	elif action == "back" and !mine.is_empty():
		mine[0].leave()

#### Playing here

func _on_start_pressed() -> void:
	if online:
		var err = %Net.host_start(minutes)
		if err != "":
			%SeatsNote.text = err
		return
	if joined().size() < 2:
		return
	start_local()

func start_local() -> void:
	finished = false
	%Net.reset(true)
	%Net.register_seats(joined().map(func(s): return {"seat": s.index, "name": s.player_name()}))
	%Net.host_start(minutes)

func _on_again_pressed() -> void:
	if online:
		if hosting:
			finished = false
			%Net.host_start(minutes)
		return
	start_local()

#### Online: a P2P lobby; the host keeps the game

func _on_join_pressed() -> void:
	var here = joined()
	if here.is_empty():
		%LobbyStatus.text = "Take a seat first."
		return
	if here.any(func(s): return !s.is_logged_in()):
		%LobbyStatus.text = "Online, every player here logs in."
		return
	var name = %LobbyName.text.strip_edges()
	name = name if name != "" else "vola-tile"
	%LobbyStatus.text = "Joining %s…" % name
	%Join.disabled = true
	for s in here:
		s.lobby_join(name, {"mode": "p2p", "max": 4, "min": 2})

func _on_lobby_updated(lobby) -> void:
	if !(lobby is Dictionary) or !%Seats.visible or !online:
		return
	%LobbyStatus.text = "In lobby %s: %d players. The game connects once everyone is ready." % [str(lobby.get("name", "")), lobby.get("members", []).size()]
	for s in joined():
		s.lobby_ready()

func _on_match_ready(info) -> void:
	if !(info is Dictionary) or !online:
		return
	finished = false
	hosting = str(info.get("role", "")) == "host"
	%Net.reset(false)
	%Start.visible = hosting
	%LobbyStatus.text = "Connected. " + ("You host: press Start when everyone is in." if hosting else "The host starts the game.")
	if hosting:
		_register_here()

func _on_connected() -> void:
	if online and !hosting:
		_register_here()

func _register_here() -> void:
	%Net.register_seats(joined().map(func(s): return {"seat": s.index, "name": s.player_name()}))

func _on_host_gone() -> void:
	if online and !finished and %Game.visible:
		%LastMove.text = "The host left."
		%Net.over = true
		show_state(state.merged({"over": true}, true))

func to_menu() -> void:
	if online:
		for s in joined():
			s.lobby_leave()
		if multiplayer.multiplayer_peer:
			multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	hosting = false
	%Net.reset(true)
	show_screen("Title")

#### The board

func build_board() -> void:
	for i in Board.COLUMNS * Board.ROWS:
		var p = Board.xy(i)
		var t = Tile.instantiate()
		%Board.add_child(t)
		t.position = Vector2(p.x * TILE.x + (TILE.x / 2 if p.y % 2 == 0 else 0.0), p.y * ROW_STEP)
		t.size = TILE
		t.picked.connect(_on_tile_picked)
		t.load_tile(i, -1, 0, 0)

func tiles() -> Array:
	return %Board.get_children()

func show_state(s:Dictionary) -> void:
	state = s
	var roster = s.get("roster", [])
	if !online and %Seats.visible and !s.get("started", false):
		return
	if online and %Seats.visible and !s.get("started", false):
		%LobbyStatus.text = "In the game: %s." % ", ".join(roster.map(func(r): return str(r.name)))
		_on_seat_changed(null)
		return
	if !s.get("started", false):
		return
	if !%Game.visible and !s.get("over", false):
		show_screen("Game")
		finished = false
	var b = s.get("board", {})
	if b.is_empty():
		return
	var all = tiles()
	for i in all.size():
		all[i].load_tile(i, int(b.owner[i]), int(b.burn[i]), int(b.scorch[i]))
	var rows = [%Score1, %Score2, %Score3, %Score4]
	for i in 4:
		rows[i].visible = i < roster.size()
		if i < roster.size():
			rows[i].load_score(i, str(roster[i].name), int(b.scores[i]), i == int(b.turn) and !s.over)
	var secs = int(s.get("seconds", 0))
	%Clock.text = "%d:%02d" % [secs / 60, secs % 60]
	var last = s.get("last", {})
	if !last.is_empty():
		%Place.play()
		var who = str(roster[int(last.player)].name)
		%LastMove.text = "" if int(last.points) == 0 else "%s scores %d%s!" % [who, int(last.points), " (bonus %d)" % int(last.bonus) if int(last.bonus) > 0 else ""]
		_moved_achievements(last, roster)
	if s.get("over", false):
		game_over(roster, b)
		return
	var cur = roster[int(b.turn)] if int(b.turn) < roster.size() else {}
	%Turn.text = ("%s's turn" % str(cur.get("name", ""))) + ("" if %Net.my_turn() else " (on another machine)")
	set_cursor(cursor)

func _on_tile_picked(cell:int) -> void:
	if %Net.my_turn():
		%Net.play(cell)

## The local seat whose turn it is, or null.
func seat_now():
	if !%Net.my_turn():
		return null
	var i = int(%Net.current().get("seat", -1))
	return seats()[i] if i >= 0 and i < 4 else null

func set_cursor(i:int) -> void:
	var all = tiles()
	all[cursor].set_cursor(false)
	cursor = i
	all[cursor].set_cursor(%Net.my_turn())

#### The end

func game_over(roster:Array, b:Dictionary) -> void:
	if finished:
		return
	finished = true
	var scores = b.scores
	var top = -1
	for i in roster.size():
		top = maxi(top, int(scores[i]))
	var winners = range(roster.size()).filter(func(i): return int(scores[i]) == top)
	var names = winners.map(func(i): return str(roster[i].name))
	%EndTitle.text = ("%s wins!" % names[0]) if names.size() == 1 else "A draw!"
	var lines = []
	for i in roster.size():
		lines.append("%s: %d" % [roster[i].name, int(scores[i])])
	%EndText.text = "\n".join(lines)
	%Again.visible = !online or hosting
	var mine = %Net.me()
	for i in roster.size():
		if int(roster[i].peer) != mine:
			continue
		var seat = seats()[int(roster[i].seat)]
		seat.submit_score("online" if online else "local", int(scores[i]))
		if roster.size() == 4:
			seat.unlock("full_table")
		if i in winners and names.size() == 1:
			seat.unlock("first_win")
			if online:
				seat.unlock("online_win")
	show_screen("End")

func _moved_achievements(last:Dictionary, roster:Array) -> void:
	var r = roster[int(last.player)]
	if int(r.peer) != %Net.me():
		return
	var seat = seats()[int(r.seat)]
	if last.get("scored", []).size() >= 7:
		seat.unlock("long_line")
	if int(last.get("bonus", 0)) > 0:
		seat.unlock("hot_spot")

#### High scores

func open_scores() -> void:
	show_screen("Scores")
	_on_score_mode_item_selected(%ScoreMode.selected)

func _on_score_mode_item_selected(i:int) -> void:
	%ScoresNote.text = "Loading…"
	Service.request_scores(MODE_ORDER[maxi(i, 0)], 10)

func show_scores(list:Array) -> void:
	for c in %ScoreList.get_children():
		%ScoreList.remove_child(c)
		c.queue_free()
	for i in list.size():
		var r = ScoreRow.instantiate()
		%ScoreList.add_child(r)
		r.load_row(str(i + 1), str(list[i].get("player", "")), str(list[i].get("created_on", "")).left(10), str(list[i].get("score", 0)))
	%ScoresNote.text = "" if !list.is_empty() else "No scores yet."

func _on_from_peer(_id, type, data) -> void:
	match type:
		"scores":
			if %Scores.visible and data is Dictionary:
				show_scores(data.get("scores", []))
		"app_settings":
			if data is Dictionary:
				apply_settings(data.get("settings", {}))
		"error":
			if %Seats.visible and online and data is Dictionary and str(data.get("kind", "")).begins_with("lobby"):
				%LobbyStatus.text = str(data.get("error", ""))
				%Join.disabled = false

#### Controllers and the keyboard

func _unhandled_input(event:InputEvent) -> void:
	var r = Pads.read(event)
	if r.is_empty():
		return
	var dev = r[0]
	var action = r[1]
	if %Seats.visible:
		if action in ["accept", "back"] and !(get_viewport().gui_get_focus_owner() is LineEdit):
			seat_input(dev, action)
			get_viewport().set_input_as_handled()
		return
	if !%Game.visible:
		return
	var seat = seat_now()
	if seat == null or (seat.device != dev and seat.device != "mouse"):
		return  # not this device's turn
	var p = Board.xy(cursor)
	match action:
		"left": p.x = posmod(p.x - 1, Board.COLUMNS)
		"right": p.x = posmod(p.x + 1, Board.COLUMNS)
		"up": p.y = posmod(p.y - 1, Board.ROWS)
		"down": p.y = posmod(p.y + 1, Board.ROWS)
		"accept":
			_on_tile_picked(cursor)
			get_viewport().set_input_as_handled()
			return
		_:
			return
	set_cursor(Board.at(p.x, p.y))
	get_viewport().set_input_as_handled()
