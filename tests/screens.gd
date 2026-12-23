extends SceneTree
## Vola-Tile's screens as PNGs in OUT: title, seats (one entering a PIN), player setup, a game in play, a
## scorched-tile score with the HUD combo, the end. Run by tests/screens.sh.

func shot(name:String) -> void:
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join(name + ".png"))
	print("PASS  " + name)

func _init():
	await process_frame
	var Board = load("res://game/board.gd")
	var m = load("res://main.tscn").instantiate()
	root.add_child(m)
	await shot("1-title")
	m.open_seats(false)
	m.seats()[0].join("kb")
	m.seats()[1].join("pad0")
	m.seats()[2].join("pad1")
	m.seats()[1].get_node("%Form").hide()
	m.seats()[1].get_node("%PinPad").open("PIN for bo")
	m.seats()[1].get_node("%PinPad").press("1")
	m.seats()[1].get_node("%PinPad").press("2")
	await shot("2-seats")
	m._on_setup_requested(m.seats()[1])
	await shot("2b-setup")
	m.get_node("%PlayerSetup").close()
	m.seats()[1].get_node("%PinPad").hide()
	m._on_start_pressed()
	var net = m.get_node("%Net")
	var rng = RandomNumberGenerator.new()
	rng.seed = 4
	for c in [Board.at(1, 3), Board.at(2, 3), Board.at(3, 3), Board.at(4, 3)]:
		m._on_tile_picked(c)
		for k in 2:
			var f = net.board.free_cells()
			m._on_tile_picked(f[rng.randi_range(0, f.size() - 1)])
	m._on_tile_picked(Board.at(5, 3))
	for k in 3:
		var f = net.board.free_cells()
		m._on_tile_picked(f[rng.randi_range(0, f.size() - 1)])
	m.set_cursor(Board.at(6, 6))
	await shot("3-game")
	# Cool the line, then put four in a row beside a scorched spot. Player 1 scores on it for the combo.
	for i in Board.BURN:
		net.board._cool()
	var row_cells = []
	for y in Board.ROWS:
		for x0 in 5:
			var cells = []
			for x in 5:
				var c = Board.at(x0 + x, y)
				if net.board.owner[c] == -1 and net.board.burn[c] == 0 and net.board.scorch[c] == 0:
					cells.append(c)
			if cells.size() == 5:
				row_cells = cells
				break
		if !row_cells.is_empty():
			break
	if row_cells.is_empty():
		print("FAIL  no room for the combo line")
	else:
		for i in 4:
			net.board.owner[row_cells[i]] = 0
		net.board.scorch[row_cells[4]] = 3
		net.board.turn = 0
		net._send()
		m._on_tile_picked(row_cells[4])
		for k in 2:
			var f = net.board.free_cells()
			m._on_tile_picked(f[rng.randi_range(0, f.size() - 1)])
		m.set_cursor(Board.at(6, 6))
		var hud = m.get_node("%Hud")
		var combo = hud.get_node("%ComboValue").text
		print("%s  HUD combo on the screen  %s, %s score %s" % ["PASS" if combo == "1" and hud.get_node("%PlayerName").text == "Player 1" else "FAIL", combo, hud.get_node("%PlayerName").text, hud.get_node("%ScoreValue").text])
		await shot("4-game-combo")
	net.host_tick(1000)
	await shot("5-end")
	# Art Mode: back to the title, open the paint canvas and paint a patch of tiles.
	m.to_menu()
	m._on_art_pressed()
	var art = m.get_node("%Art")
	for c in range(3, 9):
		for r in range(2, 8):
			art.set_paint((c + r) % 8 + 1)
			var t = art.tiles[c * 20 + r]
			art.paint_at(t.position + t.size / 2)
	await shot("6-art")
	m.to_menu()
	# Online wait: the legacy announce panel says "Please Wait" until the host starts.
	m.open_seats(true)
	m._on_match_ready({"role": "client"})
	await shot("7-wait")
	m.to_menu()
	print("SUMMARY  screens")
	quit()
