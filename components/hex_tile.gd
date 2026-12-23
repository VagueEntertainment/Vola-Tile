extends TextureRect

## One hexagon, drawn with the Qt version's art: the player's colour tile, the locked tile while burning,
## and a red tint while scorched.

signal picked(cell:int)

const Art = preload("res://game/art.gd")

var cell := 0

func load_tile(i:int, owner_of:int, burn:int, scorch:int, tile_num:int = -1, emblem_num:int = 0) -> void:
	cell = i
	var t = tile_num if tile_num > 0 else Art.seat_tile(owner_of)
	if burn > 0:
		texture = Art.tile(99)
		%Emblem.visible = false
	elif owner_of >= 0:
		texture = Art.tile(t)
		%Emblem.texture = Art.emblem(emblem_num, true)
		%Emblem.visible = %Emblem.texture != null
		%Emblem.modulate.a = 0.5 if t == 5 else 0.7
	else:
		texture = Art.tile(98)
		%Emblem.visible = false
	%Scorch.visible = burn == 0 and scorch > 0
	tooltip_text = "Burning: free in %d moves" % burn if burn > 0 else ("Scorched: score here for a bonus" if %Scorch.visible else "")

func set_cursor(on:bool) -> void:
	%Cursor.visible = on

func _on_gui_input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		picked.emit(cell)
