extends SceneTree
## Vola-Tile's screens as PNGs in OUT: title, seats (one entering a PIN), a game in play, the end. Run by
## tests/screens.sh.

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
	net.host_tick(1000)
	await shot("4-end")
	print("SUMMARY  screens")
	quit()
