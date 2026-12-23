extends TextureRect

## Turns a picture around its centre, slowly and forever, as the Qt version's spinners did.

@export var period := 100.0  # seconds for one full turn

func _ready() -> void:
	resized.connect(_set_pivot)
	_set_pivot()

func _set_pivot() -> void:
	pivot_offset = size / 2.0

func _process(delta:float) -> void:
	rotation = fposmod(rotation + TAU / period * delta, TAU)
