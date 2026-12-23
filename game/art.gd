extends RefCounted

## Legacy art lookup: tile numbers (1-32, 98 empty, 99 locked) and emblem numbers (1-18, 99 gear) to textures.
## The files are the same art the Qt version used (legacy-qt/img/Tiles and legacy-qt/img/Emblems).

const TILE_NAMES = {
	98: "defaulttile",
	99: "locktile",
}
const GREENTILE = "greentile"
const EMBLEMS = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r"]
const GEAR = "gear_emblem-small-66"
const GEAR_BLACK = "gear_emblem-small-black-66"
## The colour tile each seat starts with, as in the Qt version's local game.
const PLAYER_TILES = [17, 22, 18, 19]

static func seat_tile(seat_num:int) -> int:
	return PLAYER_TILES[posmod(seat_num, PLAYER_TILES.size())]

static var _cache := {}

static func _load(path:String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var tex:Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[path] = tex
	return tex

## The colour tile for a legacy type number (1-32), 98 for empty, 99 for burning/locked.
## Other numbers fall back to greentile, as in the Qt version.
static func tile(num:int) -> Texture2D:
	if num >= 1 and num <= 32:
		return _load("res://assets/img/tiles/%d.png" % num)
	var name = TILE_NAMES.get(num, GREENTILE)
	return _load("res://assets/img/tiles/%s.png" % name)

## The emblem for a number (1-18, a to r). 99 is the gear. black picks the dark gear, as on a tile.
## Returns null when there is no art (legacy has no f.png for 6).
static func emblem(num:int, black := false) -> Texture2D:
	if num >= 1 and num <= EMBLEMS.size():
		return _load("res://assets/img/emblems/%s.png" % EMBLEMS[num - 1])
	if num == 99:
		return _load("res://assets/img/emblems/%s.png" % (GEAR_BLACK if black else GEAR))
	return null
