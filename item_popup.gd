class_name ItemPopup
extends VBoxContainer
## Top-center "item obtained" notices with the item's icon (floor pickups, NPCs, autoloot).

func _init() -> void:
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	# (grows evenly to both sides from the middle: anchored by its left edge, a notice wider than 320 px, the New City
	# Discovered balloon, grew to the right only; owner 2026-12-01: "it's a little to the right at the moment")
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_left = -160.0
	offset_right = 160.0
	offset_top = 70.0
	custom_minimum_size = Vector2(320, 0)
	alignment = BoxContainer.ALIGNMENT_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)


func _ready() -> void:
	PlayerData.item_obtained.connect(show_item)


func show_item(id: String, amount: int) -> void:
	Sound.play("pickup")
	if not bool(Settings.get_value("show_item_popups")):
		Game.message("You got %s ×%d." % [GameDB.item_name(id), amount], Game.COLOR_GOOD)
		return
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.1, 0.18, 0.82)
	style.border_color = Color(0.95, 0.85, 0.5, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)
	var icon := TextureRect.new()
	icon.texture = GameDB.icon(id)
	icon.custom_minimum_size = Vector2(36, 36)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var l := Label.new()
	l.text = "%s  %d ea. obtained" % [GameDB.item_name(id), amount]
	l.add_theme_color_override("font_color", Color(1.0, 0.95, 0.75))
	l.add_theme_font_size_override("font_size", 15)
	row.add_child(l)
	add_child(panel)
	move_child(panel, 0)
	while get_child_count() > 4:
		var old := get_child(get_child_count() - 1)
		remove_child(old)
		old.queue_free()
	var tw := panel.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.6)
	tw.tween_callback(panel.queue_free)
	Game.message("You got %s ×%d." % [GameDB.item_name(id), amount], Game.COLOR_GOOD)


## A new place found (owner 2026-11-17: "make the New City Discovered a balloon like the item pull from
## a box, but larger and well pronounced, to be more impactful when player discovers a new area"):
## the pull's gold-edged panel, twice the size, the place's name large, popping in with a fanfare.
func show_discovery(place: String, line: String, heading := "") -> void:
	Sound.play("levelup", 0.0)
	var gold := Color(1.0, 0.86, 0.45)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.14, 0.9)
	style.border_color = gold
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	style.shadow_color = Color(1.0, 0.8, 0.3, 0.35)
	style.shadow_size = 14
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (owner 2026-12-02: "both the balloons and City name shall be placed dead center when discovering a new location"):
	# everything in it centred: the map icon on top, then the heading, the name, the line
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)
	var icon := TextureRect.new()
	icon.texture = AnnounceBalloons.icon_texture("map", gold)
	icon.custom_minimum_size = Vector2(56, 56)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	var head := Label.new()
	head.text = heading if heading != "" else tr("New City Discovered")
	head.add_theme_color_override("font_color", Color(0.85, 0.88, 1.0))
	head.add_theme_font_size_override("font_size", 15)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	var title := Label.new()
	title.text = place
	title.add_theme_color_override("font_color", gold)
	title.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.0))
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := Label.new()
	sub.text = line
	sub.add_theme_color_override("font_color", Color(0.9, 0.92, 0.98, 0.9))
	sub.add_theme_font_size_override("font_size", 13)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	# (where it was, near the top above the character, centred across: owner 2026-12-02, "no, it shall be above the
	# character, dead center but in the height it was before")
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(panel)
	move_child(panel, 0)
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.6, 0.6)
	panel.resized.connect(func(): panel.pivot_offset = panel.size * 0.5)
	var tw := panel.create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, 0.25)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(4.5)
	tw.chain().tween_property(panel, "modulate:a", 0.0, 0.8)
	tw.chain().tween_callback(panel.queue_free)
