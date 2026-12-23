extends PanelContainer

## One of four seats (local play, and this machine's players online). A player joins with their own controller (or
## the keyboard), then plays as a guest, logs in with their username and password, or picks their account from
## the ones remembered here and types its PIN. After a password login they can lock the account with a PIN, so next
## time a PIN on the pad is all it takes. Player 1 is the SDK's Service; the others are added players
## (Service.add_player()), each with its own login and PIN over the same connection.

signal changed(seat:Node)

const Pads = preload("res://game/pads.gd")
const SavedAccount = preload("res://components/saved_account.tscn")
const Art = preload("res://game/art.gd")
const Looks = preload("res://game/looks.gd")

signal setup_requested(seat:Node)

@export var index := 0
var device := ""      # "kb", "pad0".., "mouse", or "" when free
var tile := 17        # colour tile 1-24, as in Player Setup
var emblem := 0       # emblem 0-18 (0 none)
var sdk = null        # this seat's ThicketPlayer (seats 2-4), once it needs one
var username := ""    # once logged in
var pending := ""     # what the service is answering: "login", "create", "pin", "set_pin"
var pin_for := ""     # the remembered account the PIN pad is for, or "" when setting a PIN
var taken := []       # accounts in other seats, not offered here

func _ready() -> void:
	%Title.text = "Player %d" % (index + 1)
	tile = Art.seat_tile(index)
	_show_art()
	if index == 0 and !Engine.is_editor_hint():
		Service.auth.connect(_on_auth)

func _show_art() -> void:
	%Colour.texture_normal = Art.tile(tile)

## The player's saved look (by username when logged in, else by seat), or the seat default.
func load_look() -> void:
	var l = Looks.load_look(username, index, Art.seat_tile(index))
	tile = l[0]
	emblem = l[1]
	_show_art()

## From Player Setup: a new colour tile and emblem, saved for next time.
func set_art(tile_num:int, emblem_num:int) -> void:
	if tile == tile_num and emblem == emblem_num:
		return
	tile = tile_num
	emblem = emblem_num
	Looks.save_look(username, index, tile, emblem)
	_show_art()
	changed.emit(self)

func _on_colour_pressed() -> void:
	setup_requested.emit(self)

func is_joined() -> bool:
	return device != ""

func join(dev:String) -> void:
	device = dev
	%Device.text = Pads.device_name(dev) if dev != "mouse" else "Mouse"
	%Who.show()
	%Leave.show()
	%Note.text = ""
	load_look()
	_show_login()
	changed.emit(self)

func leave() -> void:
	if username != "" and _sdk() != null:
		_sdk().account_logout()
	if sdk != null:
		Service.remove_player(sdk)
	sdk = null
	username = ""
	device = ""
	pending = ""
	%Device.text = "Press A or Enter to join"
	for n in [%Who, %Saved, %Form, %SetPin, %PinPad, %Leave]:
		n.hide()
	%Note.text = ""
	load_look()
	changed.emit(self)

func player_name() -> String:
	return username if username != "" else "Player %d" % (index + 1)

func is_logged_in() -> bool:
	return username != ""

## Seat 1's SDK player is Service; the others are added players (null if the connection takes no more).
func _sdk():
	if index == 0:
		return Service
	if sdk == null:
		sdk = Service.add_player()
		if sdk != null:
			sdk.auth.connect(_on_auth)
	return sdk

## The guest's choices: a remembered account (with its PIN), or username and password.
func _show_login() -> void:
	%Who.text = "Playing as a guest"
	%Form.show()
	%SetPin.hide()
	%PinPad.hide()
	refresh_saved()

## Offers the accounts remembered on this machine that no other seat is using.
func refresh_saved(others:Array = taken) -> void:
	taken = others
	for c in %Saved.get_children():
		%Saved.remove_child(c)
		c.queue_free()
	if !is_joined() or is_logged_in():
		%Saved.hide()
		return
	var list = Service.saved_accounts().filter(func(a): return !(str(a.get("username", "")) in taken))
	for a in list:
		var b = SavedAccount.instantiate()
		%Saved.add_child(b)
		b.load_account(a)
		b.picked.connect(_on_saved_picked)
	%Saved.visible = !list.is_empty()

func _on_saved_picked(who:String) -> void:
	var s = _sdk()
	if s == null:
		%Note.text = "This connection takes no more accounts; play as a guest."
		return
	if Service.has_pin(who):
		pin_for = who
		%Form.hide()
		%Saved.hide()
		%PinPad.open("PIN for %s" % who)
	else:
		pending = "login"
		%Note.text = "Logging in…"
		s.use_saved(who)

func _on_pin_entered(pin:String) -> void:
	var s = _sdk()
	if s == null:
		return
	if pin_for != "":
		pending = "pin"
		%Note.text = "Checking…"
		s.login_with_pin(pin, pin_for)
	else:
		pending = "set_pin"
		%Note.text = "Locking…"
		s.set_pin(pin)

func _on_pin_cancelled() -> void:
	pin_for = ""
	if is_logged_in():
		%SetPin.visible = !Service.has_pin(username)
	else:
		_show_login()

func _on_set_pin_pressed() -> void:
	pin_for = ""
	%SetPin.hide()
	%PinPad.open("A new PIN, 4 to 8 digits")

func _on_log_in_pressed() -> void:
	var s = _sdk()
	if s == null:
		%Note.text = "This connection takes no more accounts; play as a guest."
		return
	if %Username.text.strip_edges() == "" or %Password.text == "":
		%Note.text = "Your username and password."
		return
	pending = "login"
	%Note.text = "Logging in…"
	s.account_login(%Username.text.strip_edges(), %Password.text, true)  # remembered, so a PIN can lock it

func _on_sign_up_pressed() -> void:
	var s = _sdk()
	if s == null:
		%Note.text = "This connection takes no more accounts; play as a guest."
		return
	if %Username.text.strip_edges() == "" or %Password.text.length() < 8:
		%Note.text = "A username, and a password of 8 or more characters."
		return
	pending = "create"
	%Note.text = "Making your account…"
	if index == 0:
		Service.account_create(%Username.text.strip_edges(), %Password.text, "guest")
	else:
		s.act("account_create", [%Username.text.strip_edges(), %Password.text, "guest"])

func _on_auth(type, data) -> void:
	if pending == "" and type != "logout":
		return
	match type:
		"login":
			pending = ""
			pin_for = ""
			username = str(sdk_data().get("username", %Username.text.strip_edges()))
			%Password.text = ""
			%Form.hide()
			%Saved.hide()
			%PinPad.hide()
			%Who.text = "Logged in as %s" % username
			%SetPin.visible = !Service.has_pin(username)
			%Note.text = ""
			load_look()
			changed.emit(self)
		"created":
			%Note.text = "Account made. Keep this recovery code safe: %s" % str(data.get("recovery_code", ""))
			pending = "login"
			_sdk().account_login(%Username.text.strip_edges(), %Password.text, true)
		"pin_set":
			pending = ""
			%PinPad.hide()
			%Note.text = "Locked. Next time, pick your name and type the PIN."
		"pin_failed":
			pending = ""
			%Note.text = "Wrong PIN: %d tries left." % int(data.get("tries_left", 0))
			%PinPad.open("PIN for %s" % pin_for)
		"pin_wiped":
			pending = ""
			pin_for = ""
			%Note.text = "Too many wrong PINs: log in with your password."
			_show_login()
		"auth_error", "resume_failed":
			pending = ""
			%Note.text = str(data)
			if pin_for != "" and !is_logged_in():
				_show_login()
		"logout":
			if username != "":
				username = ""
				load_look()
				if is_joined():
					_show_login()
				changed.emit(self)

func sdk_data() -> Dictionary:
	return Service.network_data if index == 0 else (sdk.network_data if sdk != null else {})

## Records score in mode for this player, if logged in (a guest's score isn't kept).
func submit_score(mode:String, score:int) -> void:
	if !is_logged_in():
		return
	if index == 0:
		Service.submit_score(mode, username, score)
	else:
		sdk.submit_score(mode, username, score)

func unlock(key:String) -> void:
	if !is_logged_in():
		return
	if index == 0:
		Service.unlock_achievement(key)
	else:
		sdk.act("unlock_achievement", [key])

## Joins lobby for this seat's player (online, logged-in players only).
func lobby_join(lobby:String, opts:Dictionary) -> void:
	if index == 0:
		Service.lobby_join(lobby, opts)
	elif sdk != null:
		sdk.lobby_join(lobby, opts)

func lobby_ready() -> void:
	if index == 0:
		Service.lobby_ready(true)
	elif sdk != null:
		sdk.lobby_ready(true)

func lobby_leave() -> void:
	if index == 0:
		Service.lobby_leave()
	elif sdk != null:
		sdk.lobby_leave()
