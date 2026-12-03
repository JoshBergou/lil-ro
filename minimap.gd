class_name Minimap
extends PanelContainer
## Top-right minimap: a top-down render of the current map with markers, the map name
## and the player's cell coordinates (origin at the map's bottom-left, like RO).
## Ctrl+Tab cycles size / hidden.

const SIZES := [200, 280, 380, 0]

signal resized_panel

var _tex: TextureRect
var _overlay: Control
var _still: Control            ## NPCs, warps and quest marks: redrawn twice a second
var _still_t := 0.0
static var _dot: Texture2D
var _label: Label
var _season: Label             ## the season and the weather, on their own line (nothing where there are none)
var _viewport: SubViewport
var _cam: Camera3D
var _bounds := Rect2(-100, -100, 200, 200)
var _size_i := 0


func _init() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.12, 0.6)
	style.border_color = Color(0.55, 0.65, 0.82)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(4)
	add_theme_stylebox_override("panel", style)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var frame := Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_contents = true
	v.add_child(frame)
	_tex = TextureRect.new()
	_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_tex)
	# size button (owner): small / medium / large; Ctrl+Tab also hides it
	var sb := Button.new()
	sb.text = "⤢"
	sb.tooltip_text = "Minimap size"
	sb.focus_mode = Control.FOCUS_NONE
	sb.custom_minimum_size = Vector2(22, 22)
	sb.add_theme_font_size_override("font_size", 12)
	sb.mouse_filter = Control.MOUSE_FILTER_STOP
	sb.position = Vector2(2, 2)
	sb.pressed.connect(func():
		_size_i = (_size_i + 1) % (SIZES.size() - 1)       # the button cycles visible sizes only
		_apply_size())
	frame.add_child(sb)
	# what stands still (NPCs, warps, quest marks) is drawn twice a second on a layer of its own,
	# as dots of one texture (they go to the screen in one batch); what moves, every frame on the
	# layer over it. Owner 2026-11-10 ("what do we have to do for the game to run at 120"): every
	# marker was drawn anew each frame as a circle of its own: ~170 draw calls and 2 ms a frame in
	# Prontera, the difference between 95 and 120 fps there.
	_still = Control.new()
	_still.set_anchors_preset(Control.PRESET_FULL_RECT)
	_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still.draw.connect(_draw_still)
	frame.add_child(_still)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_markers)
	frame.add_child(_overlay)
	v.add_theme_constant_override("separation", 1)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 12)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# never wider than the map over it (owner 2026-11-10: "fix the mini map, it's looking odd on the
	# smaller scale option": the season added to this line made the panel wider than its map, the
	# map sat to one side and the panel ran off the screen's edge)
	_label.clip_text = true
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(_label)
	_season = Label.new()
	_season.add_theme_font_size_override("font_size", 11)
	_season.add_theme_color_override("font_color", Color(0.72, 0.88, 1.0))
	_season.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_season.clip_text = true
	_season.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_season.visible = false
	v.add_child(_season)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(512, 512)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.cull_mask = 1
	_viewport.add_child(_cam)
	add_child(_viewport)
	_apply_size()


## Alt+V map button: hide / show again at the size it had.
var _shown_size := 0


func toggle_shown() -> void:
	if visible:
		_shown_size = _size_i
		_size_i = SIZES.size() - 1
	else:
		_size_i = _shown_size
	_apply_size()


func cycle_size() -> void:
	_size_i = (_size_i + 1) % SIZES.size()
	_apply_size()


func _apply_size() -> void:
	var s: int = SIZES[_size_i]
	visible = s > 0
	var frame: Control = _tex.get_parent()
	frame.custom_minimum_size = Vector2(s, s)
	_label.custom_minimum_size.x = s
	_season.custom_minimum_size.x = s
	_label.add_theme_font_size_override("font_size", 11 if s <= 200 else 12)
	if not has_meta("layout_custom"):
		# from the top-right anchor: `position` counts from the parent's left edge, so once the HUD
		# had its size the minimap came back 218 px off the screen's left (owner 2026-10-23: "mini
		# map still not appearing when clicking twice on its icon via alt v")
		offset_left = -s - 18
		offset_top = 10
	size = Vector2.ZERO
	resized_panel.emit()


## Outer size of the minimap panel (frame + label + margins).
func panel_size() -> Vector2:
	var s: int = SIZES[_size_i]
	return Vector2(s + 8, s + 30 + (15 if _season.visible else 0))


## Render the map from above once after it loads.
func render_map(map: MapBase) -> void:
	# imported maps: the original client minimap image (whole map, north up)
	if map is WorldMap and (map as WorldMap).ro_imported:
		var mm := "res://ro_import/textures/유저인터페이스/map/%s.png" % ((map as WorldMap).layout_id if (map as WorldMap).layout_id != "" else (map as WorldMap).map_id)
		if ResourceLoader.exists(mm):
			_tex.texture = load(mm)
			_bounds = map.walk_bounds
			return
	_bounds = map.walk_bounds.grow(8)
	var extent := maxf(_bounds.size.x, _bounds.size.y)
	var center := _bounds.get_center()
	_cam.size = extent
	_cam.global_transform = Transform3D(Basis.from_euler(Vector3(-PI / 2, 0, 0)), Vector3(center.x, 150, center.y))
	_cam.far = 400
	# seen from above, the picture can reach past the sky dome: lay the map's background colour
	# under it (the world itself keeps no background where the dome covers it, see WorldMap)
	var wenv: Environment = map.get("env")
	if wenv and wenv.background_mode == Environment.BG_KEEP:
		var own: Environment = wenv.duplicate()
		own.background_mode = Environment.BG_COLOR
		_cam.environment = own
	else:
		_cam.environment = null
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_tex.texture = ImageTexture.create_from_image(_viewport.get_texture().get_image())
	_bounds = Rect2(center - Vector2(extent, extent) / 2, Vector2(extent, extent))


func _process(_d: float) -> void:
	if not visible or Game.main == null or Game.main.player == null or Game.main.map == null:
		return
	var p: Vector3 = Game.main.player.global_position
	var night := sin(Game.day_phase() * TAU) < 0.0
	var c := Vector2i.ZERO
	if Game.main.map is WorldMap:
		c = (Game.main.map as WorldMap).cell_at(p)
	var season := Seasons.label()          # "Fall, rain"; nothing where there are no seasons
	var line := "%s (%d, %d)  %s %s" % [Game.current_map_id, c.x, c.y, "☾" if night else "☀", Game.clock_text()]
	if _label.text != line:
		_label.text = line
	if _season.visible != (season != ""):
		_season.visible = season != ""
		size = Vector2.ZERO                # (the panel takes its line, or gives it back)
		resized_panel.emit()
	if _season.text != season:
		_season.text = season
	_still_t -= _d
	if _still_t <= 0.0:
		_still_t = 0.5
		_still.queue_redraw()
	modulate.a = float(Settings.get_value("minimap_opacity"))
	_overlay.queue_redraw()


func _to_px(world: Vector3) -> Vector2:
	var s := _overlay.size
	return Vector2((world.x - _bounds.position.x) / _bounds.size.x * s.x, (world.z - _bounds.position.y) / _bounds.size.y * s.y)


## A round dot as a texture (one for every marker: they batch).
static func _dot_tex() -> Texture2D:
	if _dot == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 16:
				var d := Vector2(x - 7.5, y - 7.5).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf(7.5 - d, 0.0, 1.0)))
		_dot = ImageTexture.create_from_image(img)
	return _dot


func _dot_at(on: Control, at: Vector2, radius: float, color: Color) -> void:
	on.draw_texture_rect(_dot_tex(), Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, color)


## What stands still: NPCs (with their quest marks, the client's own minimap icons) and warps.
func _draw_still() -> void:
	var map: MapBase = Game.main.map if Game.main else null
	if map == null:
		return
	var marks: Array = []
	for c in map.get_children():
		if c is Npc:
			_dot_at(_still, _to_px(c.global_position), 2.5, Color(0.75, 0.55, 1.0))
			var mark := Quests.npc_mark(String((c as Npc).params.get("npc_key", ""))) if (c as Npc).visible else ""
			if mark != "":
				marks.append([mark, _to_px(c.global_position)])
		elif c is Warp:
			_dot_at(_still, _to_px(c.global_position), 3.5, Color(1.0, 0.35, 0.35))
	for m in marks:                          # over the dots
		var tex := _quest_icon(String(m[0]))
		if tex:
			_still.draw_texture(tex, ((m[1] as Vector2) - Vector2(tex.get_width() * 0.5, tex.get_height() + 2.0)).round())
		else:
			_dot_at(_still, m[1], 4.0, Color(1.0, 0.8, 0.2))


## What moves: monsters near the player, mercenaries, the quest star, the player's arrow.
func _draw_markers() -> void:
	var map: MapBase = Game.main.map if Game.main else null
	if map == null or Game.main.player == null:
		return
	var here: Vector3 = Game.main.player.global_position
	for c in map.monsters_near(here, 25.0):
		_dot_at(_overlay, _to_px(c.global_position), 1.6, Color(1.0, 0.9, 0.5, 0.7))
	for m in Game.main.mercenaries:
		_dot_at(_overlay, _to_px(m.global_position), 2.5, Color(0.4, 1.0, 0.5))
	_draw_quest_marker(map)
	var p: Player = Game.main.player
	var at := _to_px(p.global_position)
	var yaw: float = p.visual.rotation.y
	var fwd := Vector2(sin(yaw), cos(yaw))
	var side := Vector2(-fwd.y, fwd.x)
	var arrow := PackedVector2Array([at + fwd * 7, at - fwd * 4 + side * 4, at - fwd * 4 - side * 4])
	_overlay.draw_colored_polygon(arrow, Color(0.72, 0.36, 1.0))      # the player: purple (owner 2026-10-20)
	_overlay.draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color(0.16, 0.04, 0.28), 1.0)


static var _quest_icons := {}


## The client's minimap quest marks (ro_data, magenta keyed out); null without the client data.
static func _quest_icon(mark: String) -> Texture2D:
	if not _quest_icons.has(mark):
		var tex: Texture2D = null
		var path := ProjectSettings.globalize_path("res://ro_data/texture/유저인터페이스/minimap/%s.bmp" % ("quest_0_1" if mark == "new" else "quest_0_2"))
		if FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			if img and not img.is_empty():
				img.convert(Image.FORMAT_RGBA8)
				for y in img.get_height():
					for x in img.get_width():
						var c := img.get_pixel(x, y)
						if c.r > 0.9 and c.g < 0.1 and c.b > 0.9:
							img.set_pixel(x, y, Color(0, 0, 0, 0))
				tex = ImageTexture.create_from_image(img)
		_quest_icons[mark] = tex
	return _quest_icons[mark]


## Gold star on the quest objective (or on the warp that leads toward it).
func _draw_quest_marker(map: Node) -> void:
	var tgt := Quests.objective_target()
	if tgt.is_empty() or not (map is WorldMap):
		return
	var wm := map as WorldMap
	var at := Vector3.INF
	if String(tgt.map) == wm.map_id:
		if tgt.cell != null:
			at = wm.cell_center(Vector2i(int(tgt.cell[0]), int(tgt.cell[1])))
	else:
		var hop := Quests.next_hop(wm.map_id, String(tgt.map))
		var best := INF
		for c in wm.get_children():
			if c is Warp and c.target_map == hop:
				var d: float = c.global_position.distance_to(Game.main.player.global_position)
				if d < best:
					best = d
					at = c.global_position
	if at == Vector3.INF:
		return
	var px := _to_px(at)
	var pulse := 5.0 + 1.5 * sin(Time.get_ticks_msec() / 200.0)
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		var r := pulse if i % 2 == 0 else pulse * 0.45
		pts.append(px + Vector2(cos(a), sin(a)) * r)
	_overlay.draw_colored_polygon(pts, Color(1.0, 0.85, 0.25))
	_overlay.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.3, 0.2, 0.0), 1.0)
