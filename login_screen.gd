class_name LoginScreen
extends Control
## Title / login screen: log in or create a local account.

signal logged_in

var _user: LineEdit
var _pass: LineEdit
var _confirm: LineEdit
var _confirm_row: Control
var _msg: Label
var _creating := false
var _action: Button
var _toggle: Button
var _remember: CheckBox
var _settings: SettingsWindow


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.make()
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.08, 0.16, 0.35)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# title art (tools/art/make_title_art.py; the owner can replace assets/ui/logo_rnd.png)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo_rnd.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.size = Vector2(720, 250)
	logo.position = Vector2(-360, 40)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(340, 0)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-170, -10)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	v.add_child(GameWindow.label("User name"))
	_user = LineEdit.new()
	v.add_child(_user)
	v.add_child(GameWindow.label("Password"))
	_pass = LineEdit.new()
	_pass.secret = true
	v.add_child(_pass)
	_confirm_row = VBoxContainer.new()
	_confirm_row.add_child(GameWindow.label("Confirm password"))
	_confirm = LineEdit.new()
	_confirm.secret = true
	_confirm_row.add_child(_confirm)
	_confirm_row.visible = false
	v.add_child(_confirm_row)
	_remember = CheckBox.new()
	_remember.text = "Remember me"
	v.add_child(_remember)
	_msg = GameWindow.label("", true)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(_msg)
	_action = GameWindow.button("Log in", _submit)
	_action.custom_minimum_size = Vector2(0, 36)
	v.add_child(_action)
	_toggle = GameWindow.button("Create a new account", _toggle_mode)
	_toggle.flat = true
	# Settings > Accounts "New account creation: only through Settings" hides it here
	_toggle.visible = String(Settings.get_value("account_creation")) != "settings"
	v.add_child(_toggle)
	# the updates, newest first; "new" until the latest one has been read
	var notes := GameWindow.button("Patch notes (new!)" if PatchNotesWindow.unread() else "Patch notes", func(): pass)
	notes.pressed.connect(func():
		PatchNotesWindow.open_in(self)
		notes.text = "Patch notes")
	v.add_child(notes)
	v.add_child(GameWindow.button("Settings", open_settings))
	v.add_child(GameWindow.button("Exit", func(): Settings.flush(); get_tree().quit()))
	# the first time the game starts, the language comes first (owner 2026-11-17: "prompt player to select
	# language from login screen as well"; then "shall only occur when first playing the game, and then
	# that control is located in settings in game": Settings > Interface > Language, no picker here)
	if not bool(Settings.get_value("language_picked")):
		_ask_language.call_deferred()
	for e in [_user, _pass, _confirm]:
		e.text_submitted.connect(func(_t): _submit())
	var remembered := Account.remembered_user()
	if remembered != "":
		_user.text = remembered
		_remember.button_pressed = true
		_pass.placeholder_text = "remembered — just press Log in"
		_action.grab_focus.call_deferred()
	else:
		_user.grab_focus.call_deferred()


func _set_language(code: String) -> void:
	Settings.set_value("language", code)
	Settings.set_value("language_picked", true)


## First start: a window over the title asking for the language (every name in its own language).
func _ask_language() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.08, 0.7)
	add_child(dim)
	var box := PanelContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(460, 0)
	box.position = Vector2(-230, -230)
	dim.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	box.add_child(v)
	var title := GameWindow.label("Choose your language")
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	v.add_child(title)
	var sub := GameWindow.label("Idioma · Langue · Sprache · Lingua · Язык · 언어 · 言語 · 语言", true)
	sub.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for l in I18n.LANGS:
		var b := GameWindow.button(String(l[1]), func():
			_set_language(String(l[0]))
			dim.queue_free())
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size = Vector2(212, 38)
		grid.add_child(b)


## The settings window from the title screen (accounts, save data, mods, rates... before playing).
func open_settings() -> void:
	if _settings == null:
		_settings = SettingsWindow.new()
		add_child(_settings)
		_settings.visibility_changed.connect(func():
			if not _settings.visible:
				_toggle.visible = String(Settings.get_value("account_creation")) != "settings")
	_settings.open()


func _toggle_mode() -> void:
	_creating = not _creating
	_confirm_row.visible = _creating
	_action.text = "Create account" if _creating else "Log in"
	_toggle.text = "I already have an account" if _creating else "Create a new account"
	_msg.text = ""


func _submit() -> void:
	if _creating:
		var err := Account.create_account(_user.text, _pass.text, _confirm.text)
		if err != "":
			_msg.text = err
			return
		_toggle_mode()
		_msg.text = "Account created! You can log in now."
		return
	var err := ""
	if _pass.text == "" and _remember.button_pressed and _user.text.strip_edges().to_lower() == Account.remembered_user():
		err = Account.login_remembered()
	else:
		err = Account.login(_user.text, _pass.text)
	if err != "":
		_msg.text = err
		return
	Account.remember(_remember.button_pressed)
	logged_in.emit()


## Used by automated tests.
func login_as(user: String, password: String) -> String:
	_user.text = user
	_pass.text = password
	var err := Account.login(user, password)
	if err == "":
		logged_in.emit()
	return err
