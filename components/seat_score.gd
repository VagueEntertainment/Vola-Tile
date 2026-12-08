extends PanelContainer

## A player's name and points beside the board; lit on their turn.

const ART = [preload("res://assets/img/tiles/p1.png"), preload("res://assets/img/tiles/p2.png"),
	preload("res://assets/img/tiles/p3.png"), preload("res://assets/img/tiles/p4.png")]

func load_score(index:int, who:String, points:int, turn:bool) -> void:
	%Colour.texture = ART[index % 4]
	%Who.text = ("▶ " if turn else "") + who
	%Points.text = str(points)
	self_modulate = Color(1.6, 1.6, 1.6) if turn else Color(1, 1, 1)
