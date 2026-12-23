extends Control

## The in-game player panel: the current player's tile and emblem, name, score and combo, top-left of the board.

const Art = preload("res://game/art.gd")

func _ready() -> void:
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var h = size.y
	%Tile.position = Vector2(10, 0)
	%Tile.size = Vector2(h * 414.0 / 475.0, h)
	%Emblem.position = Vector2(%Tile.position.x + %Tile.size.x / 9.0, 0)
	%Emblem.size = Vector2(h, h)
	var x = %Tile.position.x + %Tile.size.x + 16.0
	%PlayerName.position = Vector2(x, 10)
	%PlayerName.add_theme_font_size_override("font_size", int(h * 0.60))
	var y = 10.0 + h * 0.60 + 10.0
	for l in [%ScoreLabel, %ScoreValue, %ComboLabel, %ComboValue]:
		l.add_theme_font_size_override("font_size", maxi(int(h * 0.25), 8))
	%ScoreLabel.position = Vector2(x, y)
	%ScoreValue.position = Vector2(x + %ScoreLabel.size.x + 4, y)
	%ComboLabel.position = Vector2(%ScoreValue.position.x + %ScoreValue.size.x + 10, y)
	%ComboValue.position = Vector2(%ComboLabel.position.x + %ComboLabel.size.x + 4, y)

func load_player(who:String, points:int, combo:int, tile_num:int, emblem_num:int) -> void:
	%Tile.texture = Art.tile(tile_num)
	%Emblem.texture = Art.emblem(emblem_num)
	%Emblem.visible = %Emblem.texture != null
	%PlayerName.text = who
	%ScoreValue.text = str(points)
	%ComboValue.text = str(combo)
