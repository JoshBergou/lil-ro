class_name GameWindow
extends PanelContainer
## Draggable window with a title bar and close button. Add content to `body`.

signal closed

var body: VBoxContainer
var _title: Label
var _dragging := false
var _bar_style: StyleBoxFlat
var _close: Button


func _init(title: String, min_size := Vector2(320, 200), closable := true) -> void:
	custom_minimum_size = min_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var bar := PanelContainer.new()
	var bar_style := StyleBoxFlat.new()
	_bar_style = bar_style
	Settings.changed.connect(_on_settings_changed)
	bar_style.set_corner_radius_all(maxi(3, UITheme.RADIUS - 3))
	bar_style.content_margin_left = 10
	bar_style.content_margin_right = 4
	bar_style.content_margin_top = 3
	bar_style.content_margin_bottom = 4
	bar_style.anti_aliasing = true
	_style_bar()
	bar.add_theme_stylebox_override("panel", bar_style)
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.gui_input.connect(_on_bar_input)
	root.add_child(bar)

	var row := HBoxContainer.new()
	bar.add_child(row)
	_title = Label.new()
	_title.text = title
	_title.add_theme_color_override("font_color", UITheme.TITLE_TEXT)
	_title.add_theme_font_size_override("font_size", 14)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_title)
	if closable:
		_close = Button.new()
		_close.text = "×"
		_close.flat = true
		_close.focus_mode = Control.FOCUS_NONE
		_close.add_theme_font_size_override("font_size", 18)
		_close.add_theme_color_override("font_color", Color(UITheme.TITLE_TEXT, 0.7))
		_close.add_theme_color_override("font_hover_color", UITheme.GOLD)
		_close.add_theme_color_override("font_pressed_color", UITheme.GOLD)
		_close.pressed.connect(close)
		row.add_child(_close)

	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	visible = false


func _on_settings_changed(k: String) -> void:
	if k.begins_with("ui_"):
		_style_bar()
		_title.add_theme_color_override("font_color", UITheme.TITLE_TEXT)
		if _close:
			_close.add_theme_color_override("font_color", Color(UITheme.TITLE_TEXT, 0.7))
			_close.add_theme_color_override("font_hover_color", UITheme.GOLD)


## The title strip: the skin's title colour over a fine gold rule (Celestial: a darker band).
func _style_bar() -> void:
	_bar_style.bg_color = UITheme.TITLE_BG
	_bar_style.border_color = Color(UITheme.GOLD, 0.55) if UITheme.DARK else Color(UITheme.TITLE_BG.darkened(0.2), 0.8)
	_bar_style.border_width_bottom = 1


func set_title(text: String) -> void:
	_title.text = text


func open() -> void:
	visible = true
	move_to_front()
	var key := _pos_key()
	var saved: Dictionary = Settings.get_value("window_pos")
	if bool(Settings.get_value("remember_windows")) and saved.has(key):
		position = Vector2(float(saved[key][0]), float(saved[key][1])).clamp(Vector2.ZERO, get_viewport_rect().size - Vector2(80, 40))
	_fit_on_screen.call_deferred()


## The whole window on screen when it fits (a window that grew, or a smaller screen than the one its
## place was remembered on, no longer hangs off the bottom).
func _fit_on_screen() -> void:
	var vp := get_viewport_rect().size
	position = position.clamp(Vector2.ZERO, (vp - size).max(Vector2.ZERO))


func _pos_key() -> String:
	return get_script().resource_path.get_file().get_basename()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func _on_bar_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if _dragging and not event.pressed and bool(Settings.get_value("remember_windows")):
			var saved: Dictionary = (Settings.get_value("window_pos") as Dictionary).duplicate()
			saved[_pos_key()] = [position.x, position.y]
			Settings.set_value("window_pos", saved)
		_dragging = event.pressed
		move_to_front()
	elif event is InputEventMouseMotion and _dragging:
		position += event.relative
		var vp := get_viewport_rect().size
		position = position.clamp(Vector2.ZERO, vp - size)


static func label(text: String, dim := false) -> Label:
	var l := Label.new()
	l.text = text
	if dim:
		l.theme_type_variation = "DimLabel"
	return l


static func button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(callback)
	return b
