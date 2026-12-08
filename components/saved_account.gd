extends Button

## An account remembered on this machine: pick it to log in with its PIN (or at once, without one).

signal picked(username:String)

var username := ""

func load_account(a:Dictionary) -> void:
	username = str(a.get("username", ""))
	var shown = str(a.get("displayname", ""))
	text = (shown if shown != "" else username) + ("  (PIN)" if bool(a.get("has_pin", false)) else "")
	tooltip_text = "Log in as %s%s" % [username, " with your PIN" if bool(a.get("has_pin", false)) else ""]

func _on_pressed() -> void:
	picked.emit(username)
