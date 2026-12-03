extends PanelContainer
## An instance's line across the top of the screen (owner 2026-11-10: "instance kills shall have
## kill counters on the top of the screen like my mods on original RO". Their HUD line there:
## "[Royal Nightmare] Time 12:34 | Horde 1 | Wolf 12/150 Shade 30/150 Hound 3/150"): the run's
## name, the time left, the stage, and each kind of monster's kills against its goal, live.
## Fed by whoever runs an instance: Instances.hud(), HalloweenTown.hud(), each
## {"title", "time" (s), "info", "counts": [[name, kills, goal]...]}; {} when none runs. Without "time" there is
## no clock in the line (the Path to a town's road hunt, TownPaths.hud()).
## No class_name on purpose (Main preloads it): nothing to import.

const MAX_KINDS := 6
var _label := RichTextLabel.new()
var _t := 0.0
var _shown := ""


func _init() -> void:
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	position.y = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.09, 0.78)
	sb.border_color = Color(1.0, 0.82, 0.4, 0.55)
	sb.border_width_bottom = 1
	sb.corner_radius_bottom_left = 9
	sb.corner_radius_bottom_right = 9
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 4.0
	add_theme_stylebox_override("panel", sb)
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.scroll_active = false
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("normal_font_size", 15)
	_label.add_theme_font_size_override("bold_font_size", 15)
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_label)
	visible = false


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.2
	var h := source()
	visible = not h.is_empty()
	if not visible:
		_shown = ""
		return
	var text := line(h, true)
	if text != _shown:
		_shown = text
		_label.text = text
	# centred under the top edge, as wide as its words (the label's width settles a frame after
	# its text: laid out every tick, not only on a change)
	var need := get_combined_minimum_size()
	offset_left = -need.x * 0.5
	offset_right = need.x * 0.5
	offset_top = 0.0
	offset_bottom = need.y


## Whoever runs an instance now.
static func source() -> Dictionary:
	var h: Dictionary = Instances.hud()
	if h.is_empty():
		h = HalloweenTown.hud()
	if h.is_empty():
		h = TownPaths.hud()
	return h


## The line: "[Orc's Memory] Time 58:21 | Stage 1/8: Orc Village | Orc Warrior 12/30 · High Orc 2/6".
## `rich`: with colours (the name gold, a finished kind green, the last minute red).
static func line(h: Dictionary, rich := false) -> String:
	var t := maxi(int(float(h.get("time", 0.0))), 0)
	var time := "%d:%02d:%02d" % [t / 3600, (t / 60) % 60, t % 60] if t >= 3600 else "%d:%02d" % [t / 60, t % 60]
	var parts: Array = []
	var counts: Array = h.get("counts", [])
	var rest := [0, 0]
	for i in counts.size():
		var c: Array = counts[i]
		if i >= MAX_KINDS - 1 and counts.size() > MAX_KINDS:          # many kinds: the last ones as one
			rest[0] += int(c[1])
			rest[1] += int(c[2])
			continue
		parts.append(_count(String(c[0]), int(c[1]), int(c[2]), rich))
	if rest[1] > 0:
		parts.append(_count("Others", rest[0], rest[1], rich))
	var title := String(h.get("title", ""))
	var info := String(h.get("info", ""))
	var clock := h.has("time")
	if not rich:
		return "[%s]%s%s%s" % [title, (" Time " + time) if clock else "", "" if info == "" else " | " + info, "" if parts.is_empty() else " | " + " · ".join(PackedStringArray(parts))]
	var out := "[b][color=#ffd070][lb]%s[rb][/color][/b]" % title
	if clock:
		out += "  [color=%s]Time %s[/color]" % ["#ff6a5a" if t < 60 else "#e8ecf5", time]
	if info != "":
		out += "  [color=#7f8aa6]|[/color]  [color=#bcd4ff]%s[/color]" % info
	if not parts.is_empty():
		out += "  [color=#7f8aa6]|[/color]  " + "  [color=#7f8aa6]·[/color]  ".join(PackedStringArray(parts))
	return out


static func _count(name: String, kills: int, goal: int, rich: bool) -> String:
	kills = clampi(kills, 0, goal)
	if not rich:
		return "%s %d/%d" % [name, kills, goal]
	var done := kills >= goal
	return "[color=%s]%s[/color] [b][color=%s]%d/%d[/color][/b]" % ["#8fe3a0" if done else "#d7dcea", name, "#8fe3a0" if done else "#ffffff", kills, goal]
