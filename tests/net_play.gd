extends SceneTree
## One machine of a 4-player online game over ENet on loopback, the real scene at /root/Main, no lobby. ROLE=host:
## the P2P host, one player; it starts once four are in. ROLE=client: SEATS players on this machine. Every player
## takes a free tile on their turn (the host builds a line, so it scores and wins) until the clock or a full board
## ends the game. Run by tests/net_test.sh.

func _init():
	await process_frame
	var port = int(OS.get_environment("PORT"))
	var main = load("res://main.tscn").instantiate()
	main.name = "Main"
	root.add_child(main)
	await process_frame
	var net = main.get_node("%Net")
	var host = OS.get_environment("ROLE") == "host"
	main.open_seats(true)
	for i in int(OS.get_environment("SEATS")):
		main.seats()[i].join("pad%d" % i)
	main.online = true
	var peer = ENetMultiplayerPeer.new()
	var end = Time.get_ticks_msec() + 70000
	if host:
		peer.create_server(port, 3)
		root.multiplayer.multiplayer_peer = peer
		main.hosting = true
		net.reset(false)
		main._register_here()
		while net.roster.size() < 4 and Time.get_ticks_msec() < end:
			await create_timer(0.1).timeout
		print("%s  the host has four players from three machines  %s" % ["PASS" if net.roster.size() == 4 else "FAIL", net.roster.map(func(r): return r.name)])
		main.minutes = 0.25
		main._on_start_pressed()
	else:
		net.reset(false)
		peer.create_client("127.0.0.1", port)
		root.multiplayer.multiplayer_peer = peer
	var moves = 0
	while !main.get_node("%End").visible and Time.get_ticks_msec() < end:
		if net.my_turn() and net.board != null:
			var free = net.board.free_cells()
			var mine = free.filter(func(c): return c >= 50)  # the host builds a line in row 5; the others play from the end
			main._on_tile_picked(mine[0] if host and !mine.is_empty() else free[-1])
			moves += 1
			var before = net.board.moves
			while net.board.moves == before and !net.over and Time.get_ticks_msec() < end:
				await create_timer(0.02).timeout
		await create_timer(0.05).timeout
	var ended = main.get_node("%End").visible
	print("%s  the game ended here after %d moves of ours  %s" % ["PASS" if ended and moves > 0 else "FAIL", moves, main.get_node("%EndTitle").text])
	print("RESULT %s | %s" % [main.get_node("%EndTitle").text, main.get_node("%EndText").text.replace("\n", ", ")])
	await create_timer(1.0).timeout
	peer.close()
	quit()
