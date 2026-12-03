class_name ChatBox
extends PanelContainer
## Bottom-left chat: message log + input line. Enter starts typing; Enter again sends and gives
## the keyboard back to the game (hotkeys, WASD). Lines starting with "@" are GM commands
## (see Commands), "/" are the classic client commands (see SlashCommands). Esc stops typing.

var log: RichTextLabel
var input: LineEdit
var _history: Array = []
var _hist_i := 0


func _init() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	position = Vector2(10, -232)
	custom_minimum_size = Vector2(470, 214)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.12, 0.55)
	style.set_corner_radius_all(6)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	add_theme_stylebox_override("panel", style)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	log = RichTextLabel.new()
	log.bbcode_enabled = true
	log.scroll_following = true
	log.custom_minimum_size = Vector2(454, 166)
	log.add_theme_color_override("default_color", Color(0.92, 0.94, 1.0))
	log.add_theme_font_size_override("normal_font_size", 14)
	log.mouse_filter = Control.MOUSE_FILTER_PASS
	log.selection_enabled = true
	v.add_child(log)
	input = LineEdit.new()
	input.placeholder_text = "Press Enter to chat  ·  /h client commands" + ("  ·  @help GM commands" if Commands.dev_build() else "")
	input.max_length = 200
	input.add_theme_font_size_override("font_size", 14)
	var in_style := StyleBoxFlat.new()
	in_style.bg_color = Color(1, 1, 1, 0.12)
	in_style.set_corner_radius_all(4)
	in_style.content_margin_left = 6
	input.add_theme_stylebox_override("normal", in_style)
	input.add_theme_stylebox_override("focus", in_style)
	input.add_theme_color_override("font_color", Color.WHITE)
	input.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.45))
	input.text_submitted.connect(_submit)
	input.gui_input.connect(_input_keys)
	v.add_child(input)


func _ready() -> void:
	Game.message_posted.connect(add_line)
	Settings.changed.connect(func(_k): _apply_settings())
	_apply_settings()


func _apply_settings() -> void:
	var st: StyleBoxFlat = get_theme_stylebox("panel")
	st.bg_color.a = float(Settings.get_value("chat_opacity"))
	log.add_theme_font_size_override("normal_font_size", int(Settings.get_value("chat_font")))


func add_line(text: String, color := Color(0.92, 0.94, 1.0)) -> void:
	log.append_text("[color=#%s]%s[/color]\n" % [color.to_html(false), text.replace("[", "[lb]")])


func is_typing() -> bool:
	return input.has_focus()


func focus() -> void:
	input.grab_focus()


func _submit(text: String) -> void:
	text = text.strip_edges()
	input.clear()
	input.release_focus()     # Enter toggles: one press to type, the next sends and leaves chat
	if text == "":
		return
	_history.append(text)
	_hist_i = _history.size()
	if text.begins_with("/"):
		add_line("> " + text, Color(0.75, 0.75, 0.8))
		SlashCommands.run(text)
	elif text.begins_with("@"):
		add_line("> " + text, Color(0.75, 0.75, 0.8))
		Commands.run(text)
	elif text.begins_with("%") and Net.party_friend_count() > 0:      # party chat (online): only the party hears
		add_line("[Party] %s : %s" % [PlayerData.char_name, text.substr(1).strip_edges()], Color(0.6, 1.0, 0.7))
		Net.send_chat(text.substr(1).strip_edges(), "party")
	else:
		add_line("%s : %s" % [PlayerData.char_name, text], Color.WHITE)
		if Game.main and Game.main.player:
			Game.main.player.say(text)


func _input_keys(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed:
		return
	if e.keycode == KEY_ESCAPE:
		input.release_focus()
		accept_event()
	elif e.keycode == KEY_UP and _history.size() > 0:
		_hist_i = maxi(0, _hist_i - 1)
		input.text = _history[_hist_i]
		input.caret_column = input.text.length()
		accept_event()
	elif e.keycode == KEY_DOWN and _history.size() > 0:
		_hist_i = mini(_history.size(), _hist_i + 1)
		input.text = "" if _hist_i >= _history.size() else _history[_hist_i]
		accept_event()
