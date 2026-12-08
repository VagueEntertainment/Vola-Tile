extends TextureRect

## One hexagon: empty, a player's colour, burning (with the moves left) or scorched (a bonus spot).

signal picked(cell:int)

const ART = {
	-1: preload("res://assets/img/tiles/empty.png"),
	0: preload("res://assets/img/tiles/p1.png"),
	1: preload("res://assets/img/tiles/p2.png"),
	2: preload("res://assets/img/tiles/p3.png"),
	3: preload("res://assets/img/tiles/p4.png"),
}
const BURNING = preload("res://assets/img/tiles/burning.png")

var cell := 0

func load_tile(i:int, owner_of:int, burn:int, scorch:int) -> void:
	cell = i
	texture = BURNING if burn > 0 else ART.get(owner_of, ART[-1])
	%Count.visible = burn > 0
	%Count.text = str(burn)
	%Scorch.visible = burn == 0 and scorch > 0 and owner_of == -1
	tooltip_text = "Burning: free in %d moves" % burn if burn > 0 else ("Scorched: score here for a bonus" if %Scorch.visible else "")

func set_cursor(on:bool) -> void:
	%Cursor.visible = on

func _on_gui_input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		picked.emit(cell)
