extends SceneTree
## Vola-Tile's headless tests: the board's rules, the host's turn checks, seats with PIN logins, and a game played
## through the real scene. No server. Run by tests/run.sh.
var fails = 0
func ok(what, cond, detail = ""):
	print("%s  %s  %s" % ["PASS" if cond else "FAIL", what, str(detail)])
	if !cond: fails += 1

func key(code:int, pressed := true) -> InputEventKey:
	var e = InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = pressed
	return e

func pad(device:int, button:int) -> InputEventJoypadButton:
	var e = InputEventJoypadButton.new()
	e.device = device
	e.button_index = button
	e.pressed = true
	return e

## Plays cells for player 0 while player 1 plays filler cells, until player 0 has played them all.
func line_for_0(b, cells:Array, filler:Array) -> Dictionary:
	var last = {}
	var f = 0
	for c in cells:
		while b.turn != 0:
			while !b.open_cell(filler[f]):
				f += 1
			b.place(filler[f])
		last = b.place(c)
	return last

func _init():
	await process_frame
	var Board = load("res://game/board.gd")
	ok("axial round trip", range(100).all(func(c): return Board.from_axial(Board.axial(c)) == c))
	ok("even rows sit right: down-right of (3,0) is (4,1); of (3,1) is (3,2)", Board.step(Board.at(3, 0), 1, 1) == Board.at(4, 1) and Board.step(Board.at(3, 1), 1, 1) == Board.at(3, 2))
	ok("off the board is -1", Board.step(Board.at(9, 4), 0, 1) == -1 and Board.step(Board.at(0, 0), 1, -1) == -1)

	var b = Board.new(2)
	var row = [Board.at(0, 5), Board.at(1, 5), Board.at(2, 5), Board.at(3, 5)]
	var filler = range(0, 30)
	line_for_0(b, row, filler)
	ok("four in a row: nothing yet", b.scores[0] == 0 and b.owner[Board.at(3, 5)] == 0)
	var r = line_for_0(b, [Board.at(4, 5)], filler)
	ok("five in a row scores 5", r.points == 5 and b.scores[0] == 5 and r.scored.size() == 5, r)
	ok("the line burns: nobody can take it", b.burn[Board.at(2, 5)] == Board.BURN and !b.open_cell(Board.at(2, 5)) and !b.place(Board.at(2, 5)).ok)
	for i in Board.BURN:
		b.place(b.free_cells()[0])
	ok("after %d moves it cools, scorched" % Board.BURN, b.burn[Board.at(2, 5)] == 0 and b.scorch[Board.at(2, 5)] > 0 and b.open_cell(Board.at(2, 5)))
	var b2 = Board.new(2)
	var diag = [Board.at(2, 0)]
	for i in 4:
		diag.append(Board.step(diag[-1], 1, 1))
	var r2 = line_for_0(b2, diag, range(60, 100))
	ok("a diagonal line scores too", r2.points == 5, diag)
	var b3 = Board.new(2)
	line_for_0(b3, row, range(40, 100))
	b3.scorch[Board.at(4, 5)] = 3
	var r3 = line_for_0(b3, [Board.at(4, 5)], range(40, 100))
	ok("scoring on a scorched tile adds the bonus", r3.bonus == Board.BONUS and r3.points == 5 + Board.BONUS, r3)
	var b4 = Board.new(3)
	ok("turns go round three players", b4.place(0).player == 0 and b4.place(1).player == 1 and b4.place(2).player == 2 and b4.turn == 0)
	var b5 = Board.new(2)
	b5.load_state(b4.state())
	ok("state round trip", b5.state() == b4.state())

	# The host: seats from two machines, whose turn it is, the clock.
	var Net = load("res://game/net.gd")
	var n = Net.new()
	root.add_child(n)
	var sent = []
	n.send_state = func(s): sent.append(s)
	n.reset(false)
	n.local = false
	n.host_register(1, [{"seat": 0, "name": "ana"}])
	n.host_register(55, [{"seat": 0, "name": "bo"}, {"seat": 1, "name": "cy"}])
	ok("three players from two machines, in order", n.roster.map(func(x): return x.name) == ["ana", "bo", "cy"])
	n.host_start(5)
	n.host_move(55, 10)
	ok("a move out of turn is ignored", n.board.owner[10] == -1)
	n.host_move(1, 10)
	n.host_move(55, 11)
	ok("each machine plays its own players' turns", n.board.owner[10] == 0 and n.board.owner[11] == 1 and n.current().name == "cy")
	n.host_register(77, [{"seat": 0, "name": "late"}])
	ok("no joining once started", n.roster.size() == 3)
	n.host_tick(301)
	ok("the clock ends it", n.over and sent[-1].over and sent[-1].seconds == 0)
	n.host_move(55, 12)
	ok("no moves after the end", n.board.owner[12] == -1)
	n.reset(false)
	n.local = false
	n.host_register(1, [{"seat": 0, "name": "ana"}])
	n.host_register(55, [{"seat": 0, "name": "bo"}])
	n.host_start(5)
	n.host_leave(55)
	ok("a machine leaving mid-game ends it", n.over)
	n.queue_free()

	# The real scene: seats, the PIN pad, a local game.
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	ok("starts on the title, 100 tiles built", main.get_node("%Title").visible and main.tiles().size() == 100)
	main.open_seats(false)
	main._unhandled_input(key(KEY_ENTER))
	main._unhandled_input(pad(0, JOY_BUTTON_A))
	main._unhandled_input(pad(1, JOY_BUTTON_A))
	ok("three devices take three seats", main.joined().size() == 3 and main.get_node("%Seat2").device == "pad0" and main.get_node("%Seat3").device == "pad1")
	main._unhandled_input(pad(1, JOY_BUTTON_B))
	ok("B leaves the seat", main.joined().size() == 2 and !main.get_node("%Start").disabled)

	var seat = main.get_node("%Seat2")
	var pp = seat.get_node("%PinPad")
	pp.open("PIN")
	ok("the PIN pad shows blanks and OK is off", pp.get_node("%Shown").text == "_ _ _ _" and pp.get_node("%Ok").disabled)
	var got = []
	pp.entered.connect(func(p): got.append(p))
	for d in ["4", "2", "7"]:
		pp.press(d)
	pp.back()
	for d in ["7", "1"]:
		pp.press(d)
	ok("digits show as dots, never the digits", pp.get_node("%Shown").text == "● ● ● ●" and !pp.get_node("%Shown").text.contains("4"))
	pp._on_ok_pressed()
	ok("OK gives the PIN", got == ["4271"])
	seat.pin_for = "bo"
	seat.pending = "pin"
	seat._on_auth("pin_failed", {"tries_left": 2})
	ok("a wrong PIN says how many tries are left and asks again", seat.get_node("%Note").text.contains("2 tries") and pp.visible)
	seat.pending = "pin"
	seat._on_auth("pin_wiped", {"username": "bo"})
	ok("too many: back to the password", seat.get_node("%Form").visible and !pp.visible and seat.get_node("%Note").text.contains("password"))
	pp.hide()

	main._on_start_pressed()
	await process_frame
	var net = main.get_node("%Net")
	ok("Start: the game, two players, 5 minutes", main.get_node("%Game").visible and net.roster.size() == 2 and main.get_node("%Clock").text == "5:00"
		and main.get_node("%Score1").visible and !main.get_node("%Score3").visible)
	main._unhandled_input(pad(0, JOY_BUTTON_DPAD_RIGHT))
	ok("not player 2's turn: their controller does nothing", main.cursor == 0)
	main._unhandled_input(key(KEY_RIGHT))
	main._unhandled_input(key(KEY_ENTER))
	ok("player 1 moves with the keyboard and claims a tile", net.board.owner[1] == 0 and net.board.turn == 1)
	main._unhandled_input(key(KEY_LEFT))
	ok("now the keyboard does nothing", main.cursor == 1)
	main._on_tile_picked(50)
	ok("a click plays for whoever's turn it is", net.board.owner[50] == 1)
	for c in [Board.at(0, 7), Board.at(1, 7), Board.at(2, 7), Board.at(3, 7)]:
		main._on_tile_picked(c)
		main._on_tile_picked(net.board.free_cells()[-1])
	main._on_tile_picked(Board.at(4, 7))
	ok("a line scores on the board", int(net.board.scores[0]) == 5 and main.get_node("%LastMove").text == "Player 1 scores 5!", main.get_node("%LastMove").text)
	ok("burning tiles show their count", main.tiles()[Board.at(2, 7)].get_node("%Count").visible)
	net.host_tick(400)
	await process_frame
	ok("time's up: the end screen names the winner", main.get_node("%End").visible and main.get_node("%EndTitle").text == "Player 1 wins!", main.get_node("%EndTitle").text)
	main._on_again_pressed()
	ok("Play again: a fresh board", main.get_node("%Game").visible and int(net.board.scores[0]) == 0)
	main.apply_settings({"minutes": 2})
	main.start_local()
	ok("the location's game length", main.get_node("%Clock").text == "2:00")
	main.to_menu()
	main.open_seats(true)
	main._on_join_pressed()
	ok("online, every player here logs in", main.get_node("%LobbyStatus").text.contains("logs in"))
	main.open_scores()
	main.show_scores([{"player": "ana", "score": 40, "created_on": "2026-12-07"}])
	ok("high scores", main.get_node("%ScoreList").get_child_count() == 1)
	print("SUMMARY  volatile %d failed" % fails)
	quit()
