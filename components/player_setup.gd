extends Control

## Player Setup, as in the Qt version: pick a colour tile (1-24) and an emblem (0-18) with the arrow buttons.
## Opened for one seat from the seats screen (press a seat's tile) or from the title menu.

const Art = preload("res://game/art.gd")

var seat = null
var tile := 17
var emblem := 0

func open(target) -> void:
	seat = target
	tile = seat.tile
	emblem = seat.emblem
	%SeatLabel.text = "Player %d" % (seat.index + 1)
	visible = true
	_refresh()

func close() -> void:
	visible = false

func _refresh() -> void:
	%TilePreview.texture = Art.tile(tile)
	%EmblemPreview.texture = Art.emblem(99 if emblem == 0 else emblem)
	seat.set_art(tile, emblem)

func _on_tile_minus_pressed() -> void:
	tile = 24 if tile <= 1 else tile - 1
	_refresh()

func _on_tile_plus_pressed() -> void:
	tile = 1 if tile >= 24 else tile + 1
	_refresh()

func _on_emblem_minus_pressed() -> void:
	emblem = 18 if emblem <= 0 else emblem - 1
	_refresh()

func _on_emblem_plus_pressed() -> void:
	emblem = 0 if emblem >= 18 else emblem + 1
	_refresh()
