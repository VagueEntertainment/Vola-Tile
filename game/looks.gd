extends RefCounted

## Saves each player's chosen tile and emblem between sessions, as the Qt version's profile did.
## A logged-in player is keyed by username (same look local and online); a guest is keyed by seat.

const PATH = "user://vola_looks.cfg"

static func _key(username:String, seat_index:int) -> String:
	return ("user:" + username) if username != "" else ("guest:%d" % seat_index)

## [tile, emblem] for this player, or [default_tile, 0] when none is saved.
static func load_look(username:String, seat_index:int, default_tile:int) -> Array:
	var cfg = ConfigFile.new()
	if cfg.load(PATH) != OK:
		return [default_tile, 0]
	var sec = _key(username, seat_index)
	if !cfg.has_section(sec):
		return [default_tile, 0]
	var tile = clampi(int(cfg.get_value(sec, "tile", default_tile)), 1, 24)
	var emblem = clampi(int(cfg.get_value(sec, "emblem", 0)), 0, 18)
	return [tile, emblem]

static func save_look(username:String, seat_index:int, tile:int, emblem:int) -> void:
	var cfg = ConfigFile.new()
	cfg.load(PATH)
	var sec = _key(username, seat_index)
	cfg.set_value(sec, "tile", tile)
	cfg.set_value(sec, "emblem", emblem)
	cfg.save(PATH)
