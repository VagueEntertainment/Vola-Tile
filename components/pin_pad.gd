extends VBoxContainer

## A PIN pad a controller can work (each key is a button) as well as a mouse or a keyboard's digits. Shows dots, not
## digits: the screen is shared.

signal entered(pin:String)
signal cancelled

const MIN = 4
const MAX = 8

var pin := ""

func open(prompt:String) -> void:
	pin = ""
	%Prompt.text = prompt
	_show()
	show()
	$Keys/K1.grab_focus.call_deferred()

func press(digit:String) -> void:
	if pin.length() < MAX:
		pin += digit
	_show()

func back() -> void:
	pin = pin.left(-1)
	_show()

func _show() -> void:
	var dots = []
	for i in maxi(pin.length(), MIN):
		dots.append("●" if i < pin.length() else "_")
	%Shown.text = " ".join(dots)
	%Ok.disabled = pin.length() < MIN

func _on_ok_pressed() -> void:
	if pin.length() >= MIN:
		var p = pin
		pin = ""
		_show()
		entered.emit(p)

func _on_cancel_pressed() -> void:
	pin = ""
	hide()
	cancelled.emit()

func _unhandled_key_input(event:InputEvent) -> void:
	if !visible or !(event is InputEventKey) or !event.pressed:
		return
	var k = event.keycode
	if k >= KEY_0 and k <= KEY_9:
		press(str(k - KEY_0))
	elif k >= KEY_KP_0 and k <= KEY_KP_9:
		press(str(k - KEY_KP_0))
	elif k == KEY_BACKSPACE:
		back()
	else:
		return
	get_viewport().set_input_as_handled()
