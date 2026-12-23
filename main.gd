extends Control

## Vola-Tile: up to four players take turns claiming hexagons. Five or more in a line score, then burn; once cooled,
## a scorched tile scores 5 more. Most points when the clock runs out wins. Play here (each player with their own
## controller and account, logging in with a PIN) or online (a P2P lobby; each machine brings its own players).

const Board = preload("res://game/board.gd")
const Pads = preload("res://game/pads.gd")
const Tile = preload("res://components/hex_tile.tscn")
const ScoreRow = preload("res://components/score_row.tscn")
const Art = preload("res://game/art.gd")
const NW_ON = preload("res://assets/img/nw-on.png")
const NW_OFF = preload("res://assets/img/nw-off.png")
const MODE_ORDER = ["local", "online"]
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
	Service.network_info.connect(func(type, info): _on_from_peer(0, type, info))
	Service.match_ready.connect(_on_match_ready)
	Service.lobby_updated.connect(_on_lobby_updated)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.peer_disconnected.connect(func(id): %Net.host_leave(id) if hosting else null)
	multiplayer.server_disconnected.connect(_on_host_gone)
	build_board()
	show_screen("Title")
	_set_online(false)
	Service.request_app_settings()
	if %Music.stream != null and %Music.stream.get("loop") != null:
		%Music.stream.set("loop", true)
	if !OS.has_feature("headless"):
		%Music.play()

func show_screen(which:String) -> void:
	for s in [%Title, %Seats, %Game, %End, %Scores, %Art]:
		s.visible = s.name == which or (which == "End" and s == %Game)
	if which != "End":
		%End.waiting = false
	if which == "Title":
		%LocalGame.grab_focus()

func seats() -> Array:
	return [%Seat1, %Seat2, %Seat3, %Seat4]

func joined() -> Array:
	return seats().filter(func(s): return s.is_joined())

func _on_quit_pressed() -> void:
	get_tree().quit()

#### Title screen

## Title "2/3/4 Players": fill that many seats with guests and start here at once, as the Qt version did.
## Joined seats keep their account and saved look; extra seats leave.
func _on_players_pressed(count:int) -> void:
	%TitleMenu.hide()
	_set_online(false)
	var all = seats()
	for i in 4:
		if i >= count and all[i].is_joined():
			all[i].leave()
	var used = all.filter(func(s): return s.is_joined()).map(func(s): return s.device)
	var pool = ["kb", "pad0", "pad1", "pad2", "pad3"]
	for i in count:
		if !all[i].is_joined():
			var dev = pool.filter(func(d): return !(d in used))[0]
			used.append(dev)
			all[i].join(dev)
	start_local()

func _on_local_seats_pressed() -> void:
	%TitleMenu.hide()
	open_seats(false)

func _on_network_pressed() -> void:
	%TitleMenu.hide()
	open_seats(true)

func _on_art_pressed() -> void:
	%TitleMenu.hide()
	%Art.open()
	show_screen("Art")

func _on_settings_pressed() -> void:
	%TitleMenu.visible = !%TitleMenu.visible

func _on_high_scores_pressed() -> void:
	%TitleMenu.hide()
	open_scores()

func _on_player_setup_pressed() -> void:
	%TitleMenu.hide()
	%PlayerSetup.open(seats()[0])

func _on_setup_requested(seat) -> void:
	%PlayerSetup.open(seat)

func _on_love_pressed() -> void:
	OS.shell_open("http://www.vagueentertainment.com/vola-tile-thankyou")

#### Shared config: the game's length

func apply_settings(s:Dictionary) -> void:
	var opt = Config.data.get("shared", {}).get("minutes", {})
	minutes = clampf(float(s.get("minutes", opt.get("default", 5) if opt is Dictionary else 5)), 1.0, 30.0)

#### Seats

## The online state, and the title's network icon: nw-on online, nw-off offline.
func _set_online(value:bool) -> void:
	online = value
	%NetworkToggle.texture_normal = NW_ON if online else NW_OFF

## The legacy "Please Wait" announce panel over an empty board, with Back to cancel.
func _show_wait() -> void:
	for t in tiles():
		t.load_tile(t.get_index(), -1, 0, 0)
	%LastMove.text = ""
	%Clock.text = ""
	%End.show_wait()
	show_screen("End")

func open_seats(is_online:bool) -> void:
	get_viewport().gui_release_focus()  # so Enter and A take a seat, not press a button
	_set_online(is_online)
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
	%Net.register_seats(roster_seats())
	%Net.host_start(minutes)

## This machine's seats to play: seat, name, tile and emblem.
func roster_seats() -> Array:
	return joined().map(func(s): return {"seat": s.index, "name": s.player_name(), "tile": s.tile, "emblem": s.emblem})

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
	_show_wait()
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
		show_screen("Seats")
		_register_here()
	else:
		_show_wait()

func _on_connected() -> void:
	if online and !hosting:
		_register_here()

func _register_here() -> void:
	%Net.register_seats(roster_seats())

func _on_host_gone() -> void:
	if !online:
		return
	if %End.waiting:
		%Net.reset(false)
		show_screen("Seats")
		%LobbyStatus.text = "The host left."
		%Join.disabled = false
		return
	if !finished and %Game.visible:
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
	hosting = false
	_set_online(false)
	%Net.reset(true)
	show_screen("Title")

#### The board

func build_board() -> void:
	for i in Board.COLUMNS * Board.ROWS:
		var t = Tile.instantiate()
		%Board.add_child(t)
		t.picked.connect(_on_tile_picked)
		t.load_tile(i, -1, 0, 0)
	%Board.resized.connect(layout_board)
	layout_board()

## Tiles fill the board as in the Qt version: tenth of the board over 10.7, even rows shifted half a tile right.
func layout_board() -> void:
	var sz = %Board.size
	if sz.x <= 0 or sz.y <= 0:
		return
	var bsx = sz.x / 10.7
	var bsy = sz.y / 10.7
	var all = tiles()
	for i in all.size():
		var p = Board.xy(i)
		all[i].position = Vector2(p.x * bsx + (bsx / 2 if p.y % 2 == 0 else 0.0), p.y * bsy)
		all[i].size = Vector2(bsx, bsy * 1.3)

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
	if (!%Game.visible or %End.visible) and !s.get("over", false):
		show_screen("Game")
		finished = false
	var b = s.get("board", {})
	if b.is_empty():
		return
	var all = tiles()
	for i in all.size():
		var o = int(b.owner[i])
		var r = roster[o] if o >= 0 and o < roster.size() else {}
		all[i].load_tile(i, o, int(b.burn[i]), int(b.scorch[i]), int(r.get("tile", -1)), int(r.get("emblem", 0)))
	var secs = int(s.get("seconds", 0))
	%Clock.text = "%d:%02d" % [secs / 60, secs % 60]
	var last = s.get("last", {})
	if !last.is_empty():
		var who = str(roster[int(last.player)].name)
		%LastMove.text = "" if int(last.points) == 0 else "%s scores %d%s!" % [who, int(last.points), " (bonus %d)" % int(last.bonus) if int(last.bonus) > 0 else ""]
		_moved_achievements(last, roster)
	if s.get("over", false):
		game_over(roster, b)
		return
	var cur = roster[int(b.turn)] if int(b.turn) < roster.size() else {}
	if !cur.is_empty():
		var combos = b.get("combo", [])
		var combo_now = int(combos[int(b.turn)]) if int(b.turn) < combos.size() else 0
		%Hud.load_player(str(cur.get("name", "")), int(b.scores[int(b.turn)]), combo_now,
			int(cur.get("tile", Art.seat_tile(int(cur.get("seat", 0))))), int(cur.get("emblem", 0)))
	_update_spinner(roster, b)
	set_cursor(cursor)

## The big turning tile shows the leader's colour; locked until the first move, as in the Qt version.
func _update_spinner(roster:Array, b:Dictionary) -> void:
	var scores = b.get("scores", [])
	if int(b.get("moves", 0)) <= 0 or roster.is_empty() or scores.is_empty():
		%Spinner.texture = Art.tile(99)
		return
	var top = -1
	var lead = 0
	for i in roster.size():
		if int(scores[i]) > top:
			top = int(scores[i])
			lead = i
	%Spinner.texture = Art.tile(int(roster[lead].get("tile", Art.seat_tile(lead))))

func _on_tile_picked(cell:int) -> void:
	if !%Net.my_turn():
		return
	var b = state.get("board", {})
	if b.is_empty() or int(b.owner[cell]) >= 0 or int(b.burn[cell]) > 0:
		return
	_play_place()
	%Net.play(cell)

## The placement sound, as in the Qt version: set to 0.2, played, then set to 0.1.
func _play_place() -> void:
	%Place.stop()
	%Place.volume_db = linear_to_db(0.2)
	%Place.play()
	%Place.volume_db = linear_to_db(0.1)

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
	%End.show_end(roster, winners)
	var lines = []
	for i in roster.size():
		lines.append("%s: %d" % [roster[i].name, int(scores[i])])
	%EndText.text = "\n".join(lines)
	var mine = %Net.me()
	for i in roster.size():
		if int(roster[i].peer) != mine:
			continue
		var seat = seats()[int(roster[i].seat)]
		seat.submit_score("online" if online else "local", int(scores[i]))
		if roster.size() == 4:
			seat.unlock("full_table")
		if i in winners and winners.size() == 1:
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
			if online and data is Dictionary and str(data.get("kind", "")).begins_with("lobby"):
				%LobbyStatus.text = str(data.get("error", ""))
				%Join.disabled = false
				if %End.waiting:
					show_screen("Seats")

#### Controllers and the keyboard

func _unhandled_input(event:InputEvent) -> void:
	var r = Pads.read(event)
	if r.is_empty():
		return
	var dev = r[0]
	var action = r[1]
	if %End.waiting:
		if action == "back":
			to_menu()
			get_viewport().set_input_as_handled()
		return
	if %Seats.visible:
		if action in ["accept", "back"] and !(get_viewport().gui_get_focus_owner() is LineEdit):
			seat_input(dev, action)
			get_viewport().set_input_as_handled()
		return
	if %Art.visible:
		if action == "back":
			to_menu()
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
