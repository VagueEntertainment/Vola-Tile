extends SceneTree
## Writes res://thicket_config.dat: Vola-Tile's Thicket identity, its shared option (the game's length) and store
## text. Run from the project folder:
##   godot --headless --path . -s tools/make_config.gd

func _init():
	await process_frame
	var Config = root.get_node("Config")
	Config.open_config()
	var p = Config.data.project
	p.name = "Vola-Tile"
	p.company = "vagueentertainment"
	p.tld = "com"
	p.rdns = "com.vagueentertainment.volatile"
	p.version = "2.0.0"
	p.genre = ["Strategy", "Party"]
	p.type = 0  # game
	Config.data.input = {"perfered": "gamepad", "available": ["mouse", "keyboard", "gamepad"]}
	Config.data.shared = {"minutes": {"description": "How long a game lasts, in minutes", "default": 5}}
	Config.data.store.display_name = "Vola-Tile"
	Config.data.store.about = "A tile game for two to four players, at one screen or online. Claim hexagons; five or more in a line score, then burn away. Score again where they burned for a bonus. Most points when the clock runs out wins."
	Config.write_config()
	print("wrote thicket_config.dat")
	quit()
