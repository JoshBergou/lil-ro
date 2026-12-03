class_name Speech
extends Control
## Speech balloons in screen space (owner 2026-10-20): skill names a unit calls out and chat /
## world messages over players and bots, as small white text in a rounded, see-through black
## balloon that follows the speaker and fades out. One balloon per speaker (a new line replaces
## the old one). Under the windows, like the title balloons.
##   Speech.say(unit, "Sonic Blow!", 1.6, true)     # a skill name: smaller, shorter
##   Speech.say(unit, "Hello there")                 # chat

const RANGE := 42.0
static var _inst: Speech
var _live := {}       ## speaker instance id -> {"node", "panel", "label", "until", "height"}


func _ready() -> void:
	_inst = self
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func say(speaker: Node3D, text: String, seconds := 5.0, skill := false, height := -1.0) -> void:
	if _inst == null or not is_instance_valid(_inst) or speaker == null:
		return
	if not skill and not bool(Settings.get_value("show_bubbles")):
		return
	_inst._show(speaker, text, seconds, skill, height)


## The text a speaker's balloon shows now ("" = none).
static func showing(speaker: Node3D) -> String:
	if _inst == null or not is_instance_valid(_inst) or speaker == null:
		return ""
	var e: Dictionary = _inst._live.get(speaker.get_instance_id(), {})
	return String((e.label as Label).text) if not e.is_empty() and is_instance_valid(e.label) else ""


func _show(speaker: Node3D, text: String, seconds: float, skill: bool, height: float) -> void:
	var id := speaker.get_instance_id()
	var e: Dictionary = _live.get(id, {})
	if e.is_empty() or not is_instance_valid(e.panel):
		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.0, 0.0, 0.0, 0.55)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 2
		sb.content_margin_bottom = 3
		panel.add_theme_stylebox_override("panel", sb)
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", Color(1, 1, 1))
		panel.add_child(l)
		add_child(panel)
		e = {"node": speaker, "panel": panel, "label": l}
		_live[id] = e
	var label: Label = e.label
	label.add_theme_font_size_override("font_size", 11 if skill else 12)
	label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7) if skill else Color(1, 1, 1))
	# a wide, one-line balloon (owner 2026-10-20: chat reads horizontally); only long lines wrap
	var wrap := not skill and text.length() > 60
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.custom_minimum_size = Vector2(420, 0) if wrap else Vector2(0, 0)
	label.text = text if text.length() < 120 else text.substr(0, 117) + "..."
	(e.panel as Control).modulate.a = 1.0
	(e.panel as Control).reset_size()
	e["until"] = Time.get_ticks_msec() / 1000.0 + seconds
	var h := height if height > 0.0 else float(speaker.get_meta("balloon_height", 2.1 * Game.CHAR_SCALE))
	e["height"] = h + (0.0 if skill else 0.15 * Game.CHAR_SCALE)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var now := Time.get_ticks_msec() / 1000.0
	for id in _live.keys():
		var e: Dictionary = _live[id]
		var panel: Control = e.panel
		if not is_instance_valid(e.node) or not is_instance_valid(panel) or now > float(e.until):
			if is_instance_valid(panel):
				panel.queue_free()
			_live.erase(id)
			continue
		var n: Node3D = e.node
		var top: Vector3 = n.global_position + Vector3(0, float(e.height), 0)
		if cam == null or cam.is_position_behind(top) or top.distance_to(cam.global_position) > RANGE * 1.5 or not n.is_visible_in_tree():
			panel.visible = false
			continue
		panel.visible = true
		panel.modulate.a = clampf((float(e.until) - now) / 0.4, 0.0, 1.0)
		var sp := cam.unproject_position(top)
		panel.position = (sp - Vector2(panel.size.x * 0.5, panel.size.y)).round()
		# (somebody behind the character speaks from behind it: BodyMask; its text goes with it)
		panel.material = BodyMask.for_item(Rect2(panel.position, panel.size), top, n)
		if is_instance_valid(e.label):
			(e.label as CanvasItem).use_parent_material = true
