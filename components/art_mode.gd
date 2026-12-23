extends Control

## Art Mode, as in the Qt version's createCanvas/createTile/changePaint: a 22 x 20 board of empty tiles that
## the mouse paints with any of the 32 colour tiles. The palette, current colour and back button sit in the
## panel along the bottom.

const Art = preload("res://game/art.gd")
const COLUMNS = 22
const ROWS = 20
const TILE_ASPECT = 475.0 / 414.0

signal back_requested

var paint := 99
var tiles := []
var palette_buttons := []

func _ready() -> void:
	_build_palette()
	_build_canvas()
	%Canvas.gui_input.connect(_on_canvas_gui_input)
	resized.connect(_layout)
	_layout()

## A fresh canvas: every tile empty, the brush on the locked tile, as in the Qt version.
func open() -> void:
	paint = 99
	%Current.texture = Art.tile(paint)
	for t in tiles:
		t.texture = Art.tile(98)
	visible = true
	_layout()

func set_paint(n:int) -> void:
	paint = n
	%Current.texture = Art.tile(paint)

## Paint the tile under a point on the canvas (canvas-local pixels).
func paint_at(pos:Vector2) -> void:
	for t in tiles:
		var r = Rect2(t.position, t.size)
		if r.position.x <= pos.x and pos.x <= r.end.x and r.position.y <= pos.y and pos.y <= r.end.y:
			t.texture = Art.tile(paint)
			return

func _build_palette() -> void:
	for i in 32:
		var b = TextureButton.new()
		b.texture_normal = Art.tile(i + 1)
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(set_paint.bind(i + 1))
		%Controls.add_child(b)
		palette_buttons.append(b)
	%Back.move_to_front()

func _build_canvas() -> void:
	for col in COLUMNS:
		for row in ROWS:
			var t = TextureRect.new()
			t.texture = Art.tile(98)
			t.expand_mode = 1
			t.stretch_mode = 0
			t.mouse_filter = 2
			t.set_meta("cell", Vector2i(col, row))
			%Canvas.add_child(t)
			tiles.append(t)

func _layout() -> void:
	var root = size
	if root.x <= 0 or root.y <= 0:
		root = get_viewport_rect().size
	if root.x <= 0 or root.y <= 0:
		return
	# The Qt version sizes canvas tiles from the game board (90% of the screen).
	var bsx = root.x * 0.9 / 20.7
	var bsy = root.y * 0.9 / 22.7
	for t in tiles:
		var cell:Vector2i = t.get_meta("cell")
		t.position = Vector2(cell.x * bsx + (bsx / 2 if cell.y % 2 == 0 else 0.0), cell.y * bsy)
		t.size = Vector2(bsx * 1.1, bsy * 1.4)
	var cw = root.x
	var ch = root.y * 0.18
	var pw = cw * 0.05
	var ph = pw * TILE_ASPECT
	for i in palette_buttons.size():
		var b:TextureButton = palette_buttons[i]
		b.position = Vector2((0.1 + i * 0.05) * cw if i < 16 else (0.125 + (i - 16) * 0.05) * cw, (0.10 if i < 16 else 0.44) * ch)
		b.size = Vector2(pw, ph)
	%Current.position = Vector2(0.01 * cw, 0.16 * ch)
	%Current.size = Vector2(cw * 0.08, cw * 0.08 * TILE_ASPECT)
	%Back.position = Vector2(0.85 * cw, 0.25 * ch)
	%Back.size = Vector2(0.25 * cw, 0.25 * ch)

func _on_canvas_gui_input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		paint_at(event.position)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		paint_at(event.position)

func _on_back_pressed() -> void:
	back_requested.emit()
