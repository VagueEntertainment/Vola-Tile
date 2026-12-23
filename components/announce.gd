extends Control

## The announce panel over the board, as in the Qt version's announce.qml: the winner's tile and emblem,
## "Name wins!", the players' tile, emblem and name, and a back button. It also shows the legacy
## "Please Wait" panel (tile 1 with the gear, no players) while joining or waiting online.

const Art = preload("res://game/art.gd")

var waiting := false

func _ready() -> void:
	resized.connect(_layout)

func _notification(what:int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible:
		_layout()

## The legacy wait panel: tile 1 with the gear emblem, "Please Wait", and no player rows.
func show_wait() -> void:
	waiting = true
	%EndText.text = ""
	_set_top(1, 99)
	%EndTitle.text = "Please Wait"
	_clear_rows()
	call_deferred("_layout")

func _set_top(tile_num:int, emblem_num:int) -> void:
	%WinnerTile.texture = Art.tile(tile_num)
	%WinnerEmblem.texture = Art.emblem(emblem_num, true)
	%WinnerEmblem.visible = %WinnerEmblem.texture != null
	%WinnerEmblem.modulate.a = 0.9

func _clear_rows() -> void:
	for c in %Players.get_children():
		%Players.remove_child(c)
		c.queue_free()

func show_end(roster:Array, winners:Array) -> void:
	waiting = false
	var msg = ("%s wins!" % str(roster[winners[0]].name)) if winners.size() == 1 else "A draw!"
	%EndTitle.text = msg
	var win = roster[winners[0]] if !winners.is_empty() else {}
	_set_top(int(win.get("tile", 17)), int(win.get("emblem", 0)))
	_clear_rows()
	for r in roster:
		var row = Control.new()
		%Players.add_child(row)
		var tile = TextureRect.new()
		tile.texture = Art.tile(int(r.get("tile", 17)))
		tile.expand_mode = 1
		tile.stretch_mode = 5
		tile.mouse_filter = 2
		row.add_child(tile)
		var em = TextureRect.new()
		em.texture = Art.emblem(int(r.get("emblem", 0)), true)
		em.visible = em.texture != null
		em.expand_mode = 1
		em.stretch_mode = 5
		em.mouse_filter = 2
		row.add_child(em)
		var label = Label.new()
		label.text = str(r.name)
		label.add_theme_color_override("font_color", Color.WHITE)
		row.add_child(label)
	call_deferred("_layout")

func _layout() -> void:
	if !is_node_ready():
		return
	var panel = %Panel
	var pw = panel.size.x
	var ph = panel.size.y
	if pw <= 0 or ph <= 0:
		return
	var th = ph
	var tw = th * 414.0 / 475.0
	%WinnerTile.position = Vector2(10, 0)
	%WinnerTile.size = Vector2(tw, th)
	%WinnerEmblem.position = Vector2(10 + tw / 9.0, 0)
	%WinnerEmblem.size = Vector2(th, th)
	%EndTitle.position = Vector2(10 + tw + 10, ph * 0.07)
	var msg = %EndTitle.text
	%EndTitle.add_theme_font_size_override("font_size", maxi(int(pw / maxf(msg.length() / 1.3, 1.0)), 16))
	%EndTitle.size = Vector2(pw - %EndTitle.position.x - 10, 0)
	# The player list under the message, as in announce.qml.
	var rows = %Players.get_children()
	var rw = pw * 0.04
	var rh = rw * 475.0 / 414.0
	var x = 10 + tw + 10
	var y = %EndTitle.position.y + %EndTitle.get_theme_font_size("font_size") + 30
	%Players.position = Vector2.ZERO
	%Players.size = panel.size
	for i in rows.size():
		var row = rows[i]
		var tile:TextureRect = row.get_child(0)
		var em:TextureRect = row.get_child(1)
		var label:Label = row.get_child(2)
		row.position = Vector2(x, y + i * (rh + 10))
		row.size = Vector2(pw - x, rh)
		tile.position = Vector2.ZERO
		tile.size = Vector2(rw, rh)
		em.position = Vector2.ZERO
		em.size = Vector2(rw, rh)
		label.position = Vector2(rw + 10, rh / 3.5)
		label.add_theme_font_size_override("font_size", maxi(int(rw / 2.0), 8))
