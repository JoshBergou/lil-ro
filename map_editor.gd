extends Node3D
## Map customizer (in the spirit of the Ragnarok Offline app's map editor): open any map, then
## shape the ground, paint ground textures, paint walkability, place / move / remove props and
## trees, add NPCs, warps and monster spawns, set the map's name, music and weather, check
## it and save it as a mod. The save is a patch folder (patches/<mod>/data/maps/...) that the
## Patcher applies at the next start, so the original map data is never touched.
##   godot --path game res://scenes/dev/map_editor.tscn -- [--map=prt_fild08] [--mod=my_mod]
##   ... -- --shots="tool=terrain/x=170/y=360/dist=40/name=a,..."   (screenshot mode)
##
## Camera: WASD / arrows pan, wheel zoom, right-drag orbit, middle-drag pan, F focus cursor.
## Ctrl+Z undo, Ctrl+Y redo, Ctrl+S save. Brush size: [ and ]. Objects: Q/E rotate,
## +/- scale, Delete removes, drag moves.

const TOOLS := ["Map", "Terrain", "Paint", "Walk", "Objects", "Gameplay"]
const CLASSES := ["Grass", "Dirt", "Pavement", "Cobble", "Sand", "Snow", "Wood floor", "Tiles", "Rock", "Lava", "Carpet", "Water bed"]
const CLASS_COLORS := [Color8(108, 150, 72), Color8(140, 112, 78), Color8(170, 166, 158), Color8(150, 146, 140),
	Color8(214, 196, 150), Color8(236, 240, 246), Color8(150, 108, 70), Color8(186, 180, 170), Color8(128, 122, 114),
	Color8(200, 80, 40), Color8(150, 50, 60), Color8(90, 120, 130)]
const WALK := [["Walkable", 0, Color(0.3, 0.9, 0.4)], ["Blocked", 1, Color(0.95, 0.25, 0.25)], ["Water", 3, Color(0.25, 0.5, 1.0)],
	["Cliff (blocked)", 5, Color(0.8, 0.45, 0.15)]]
const BASIC_OBJECTS := ["tree", "bush", "rock"]
const OBJ_SIZE := {"tree": Vector3(8.0, 9.0, 8.0), "bush": Vector3(2.4, 1.6, 2.4), "rock": Vector3(2.2, 1.6, 2.2)}
const WEATHERS := ["(map default)", "none", "snow", "sakura", "leaves", "fireworks", "fog", "clouds"]
const MAP_TYPES := ["field", "city", "dungeon", "interior", "castle"]

var map_id := "prt_fild08"
var mod_name := ""
var wm: WorldMap
var src_info: Dictionary = {}      ## the map's own data (trees not thinned), what gets saved
var camera: Camera3D
var cam_target := Vector3.ZERO
var yaw := 30.0
var pitch := -55.0
var dist := 45.0
var tool := "Terrain"
var brush := 4.0                   ## radius in cells
var strength := 1.0
var terrain_mode := "raise"
var set_height := 0.0
var paint_class := 0
var paint_color := CLASS_COLORS[0]
var walk_value := 1
var object_kind := "tree"
var object_mode := "place"         ## place / select
var game_mode := "npc"             ## npc / warp / spawn / delete
var selected := -1                 ## src_info.objects index
var _hover := Vector3.INF
var _painting := false
var _dragging_obj := false
var _orbit := 0
var _dirty_cells := Rect2i()
var _refresh_t := 0.0
var _flatten_h := 0.0
var _undo: Array = []
var _redo: Array = []
var _needs_rebuild := false
var _ground_edited := false
var _overlay_img: Image
var _overlay_tex: ImageTexture
var _markers: Node3D
var _previews: Node3D
var _ui: CanvasLayer
var _tabs: TabContainer
var _status: Label
var _info: Label
var _fields: Dictionary = {}       ## named inputs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			map_id = a.substr(6)
		elif a.begins_with("--mod="):
			mod_name = a.substr(6)
	camera = Camera3D.new()
	camera.fov = 45.0
	camera.far = 900.0
	add_child(camera)
	_markers = Node3D.new()
	add_child(_markers)
	_previews = Node3D.new()
	add_child(_previews)
	_build_ui()
	open_map(map_id)
	var specs := ViewerBase.shot_specs()
	if not specs.is_empty():
		_shots.call_deferred(specs)


# ------------------------------------------------------------------ map open / rebuild

func open_map(id: String) -> void:
	if not WorldMap.exists(id) and not FileAccess.file_exists(WorldMap.DATA_DIR + id + ".json"):
		_say("No map called %s." % id)
		return
	map_id = id
	if mod_name == "":
		mod_name = "map_" + id
	src_info = JSON.parse_string(FileAccess.get_file_as_string(WorldMap.DATA_DIR + id + ".json"))
	_undo.clear()
	_redo.clear()
	_ground_edited = false
	_build_world({})
	var c := wm.nearest_walkable(Vector2i(wm.w / 2, wm.h / 2), 80)
	cam_target = wm.cell_center(c)
	_update_camera()
	_fill_map_fields()
	_say("Opened %s (%d × %d cells). Pick a tool on the left." % [id, wm.w, wm.h])


## (Re)builds the 3D map from the current data. `keep` carries the live arrays across.
func _build_world(keep: Dictionary) -> void:
	if wm:
		wm.queue_free()
		await get_tree().process_frame
	wm = WorldMap.new(map_id)
	wm.editor_mode = true
	wm.preset_info = src_info
	if keep.has("types"):
		wm.preset_types = keep.types
		wm.preset_heights = keep.heights
	if keep.has("ground"):
		wm.preset_ground = keep.ground
	add_child(wm)
	await wm.build()
	if wm.sun:
		wm.sun.directional_shadow_max_distance = 120.0
	_make_overlay()
	_rebuild_markers()
	_needs_rebuild = false
	for c in _previews.get_children():
		c.queue_free()
	_update_status()


func rebuild() -> void:
	var keep := {"types": wm.types.duplicate(), "heights": wm.heights.duplicate()}
	if _ground_edited:
		var g := wm.ground_img.duplicate()
		g.set_meta("side", wm.side_img.duplicate())
		keep["ground"] = g
	_say("Rebuilding...")
	await _build_world(keep)
	_say("Rebuilt.")


# ------------------------------------------------------------------ UI

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.make()
	_ui.add_child(root)
	var side := PanelContainer.new()
	side.position = Vector2(10, 10)
	side.custom_minimum_size = Vector2(330, 0)
	root.add_child(side)
	var v := VBoxContainer.new()
	side.add_child(v)
	var title := Label.new()
	title.text = "Map Customizer"
	title.add_theme_font_size_override("font_size", 18)
	v.add_child(title)
	var bar := HBoxContainer.new()
	for b in [["Undo", undo], ["Redo", redo], ["Rebuild", rebuild], ["Check", check], ["Save", save]]:
		var btn := GameWindow.button(b[0], b[1])
		btn.focus_mode = Control.FOCUS_NONE
		bar.add_child(btn)
	v.add_child(bar)
	_tabs = TabContainer.new()
	_tabs.custom_minimum_size = Vector2(320, 420)
	v.add_child(_tabs)
	for t in TOOLS:
		var page := VBoxContainer.new()
		page.name = t
		_tabs.add_child(page)
		call("_page_" + t.to_lower(), page)
	_tabs.current_tab = 1
	_tabs.tab_changed.connect(func(i):
		tool = TOOLS[i]
		_update_overlay_visibility()
		_rebuild_markers())
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info.custom_minimum_size = Vector2(320, 0)
	_info.add_theme_font_size_override("font_size", 12)
	v.add_child(_info)
	_status = Label.new()
	_status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_status.position.y -= 28
	_status.position.x = 350
	_status.add_theme_constant_override("outline_size", 5)
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	root.add_child(_status)


func _row(page: Control, label: String, ctrl: Control) -> Control:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(96, 0)
	h.add_child(l)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ctrl)
	page.add_child(h)
	return ctrl


func _option(page: Control, label: String, items: Array, on_pick: Callable, sel := 0) -> OptionButton:
	var ob := OptionButton.new()
	for it in items:
		ob.add_item(str(it))
	ob.select(sel)
	ob.focus_mode = Control.FOCUS_NONE
	ob.item_selected.connect(on_pick)
	_row(page, label, ob)
	return ob


func _slider(page: Control, label: String, lo: float, hi: float, val: float, step: float, on_change: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = val
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(on_change)
	_row(page, label, s)
	return s


func _line(page: Control, label: String, key: String, text := "", hint := "") -> LineEdit:
	var le := LineEdit.new()
	le.text = text
	le.placeholder_text = hint
	_fields[key] = le
	_row(page, label, le)
	return le


func _note(page: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.theme_type_variation = "DimLabel"
	l.custom_minimum_size = Vector2(300, 0)
	page.add_child(l)


func _page_map(p: VBoxContainer) -> void:
	_line(p, "Open map", "open", map_id, "map id, e.g. prontera")
	p.add_child(GameWindow.button("Open", func(): open_map(String(_fields.open.text).strip_edges())))
	_line(p, "Save as id", "as", "", "(same map) or a new id ≤ 11 chars")
	_line(p, "Mod name", "mod", "", "patches/<mod>/")
	_line(p, "Display name", "name", "")
	_line(p, "Music", "bgm", "", "e.g. 12.mp3")
	_fields["weather"] = _option(p, "Weather", WEATHERS, func(_i): pass)
	_fields["type"] = _option(p, "Type", MAP_TYPES, func(_i): pass)
	p.add_child(GameWindow.button("Apply properties", _apply_props))
	_note(p, "Saving writes a mod folder in patches/ (next to the game). It is applied when the game starts; switch it off in patch.json or patches/disabled.txt.")


func _page_terrain(p: VBoxContainer) -> void:
	_option(p, "Mode", ["Raise", "Lower", "Smooth", "Flatten", "Set height", "Noise"], func(i):
		terrain_mode = ["raise", "lower", "smooth", "flatten", "set", "noise"][i])
	_fields["brush_t"] = _slider(p, "Brush (cells)", 1, 30, brush, 1, func(v): brush = v)
	_slider(p, "Strength", 0.1, 4.0, strength, 0.1, func(v): strength = v)
	_slider(p, "Set height (m)", -20, 30, 0, 0.5, func(v): set_height = v)
	p.add_child(GameWindow.button("Auto cliffs: block steep ground", _auto_cliffs))
	_note(p, "Left-drag on the ground. Flatten levels to the height where the stroke started. Props and trees follow the ground after Rebuild.")


func _page_paint(p: VBoxContainer) -> void:
	var cp := ColorPickerButton.new()
	cp.color = paint_color
	cp.edit_alpha = false
	cp.color_changed.connect(func(c): paint_color = c)
	_option(p, "Surface", CLASSES, func(i):
		paint_class = i
		paint_color = CLASS_COLORS[i]
		cp.color = paint_color)
	_row(p, "Tint", cp)
	_fields["brush_p"] = _slider(p, "Brush (cells)", 1, 30, brush, 1, func(v): brush = v)
	_note(p, "Left-drag paints the ground surface (texture) and its tint. Alt+click picks the surface and tint under the cursor.")


func _page_walk(p: VBoxContainer) -> void:
	_option(p, "Paint", WALK.map(func(x): return x[0]), func(i): walk_value = int(WALK[i][1]), 1)
	_fields["brush_w"] = _slider(p, "Brush (cells)", 1, 30, brush, 1, func(v): brush = v)
	_note(p, "Green = walkable, red = blocked, blue = water. Monsters and players path on this grid; blocked cells get invisible walls.")


func _page_objects(p: VBoxContainer) -> void:
	_option(p, "Mode", ["Place", "Select / move"], func(i):
		object_mode = ["place", "select"][i]
		selected = -1
		_rebuild_markers())
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(300, 220)
	for k in BASIC_OBJECTS:
		list.add_item(k.capitalize())
	for n in WorldPropLib.names():
		list.add_item(String(n).replace("_", " "))
	list.select(0)
	list.item_selected.connect(func(i):
		var names := WorldPropLib.names()
		object_kind = BASIC_OBJECTS[i] if i < BASIC_OBJECTS.size() else "lib:" + String(names[i - BASIC_OBJECTS.size()]))
	p.add_child(list)
	_line(p, "Thin trees here", "thin", "50", "% of trees to remove in the brush")
	p.add_child(GameWindow.button("Remove trees in brush (click)", func(): object_mode = "thin"))
	_note(p, "Place: click the ground. Select: click a marker, drag to move, Q/E rotate, +/- scale, Delete removes. Rebuild shows edits to the map's own objects.")


func _page_gameplay(p: VBoxContainer) -> void:
	_option(p, "Add", ["NPC", "Warp", "Monster spawn", "Delete (click)"], func(i):
		game_mode = ["npc", "warp", "spawn", "delete"][i]
		_rebuild_markers())
	_line(p, "NPC name", "npc_name", "Villager")
	_line(p, "NPC sprite", "npc_sprite", "4_M_MERCHANT", "client name, e.g. 4_F_KAFRA1")
	_line(p, "Warp to map", "warp_to", "prontera")
	_line(p, "Arrive at x y", "warp_xy", "156 191")
	_line(p, "Warp size", "warp_size", "1")
	_line(p, "Monster", "mob", "PORING", "AegisName or id")
	_line(p, "Count", "mob_n", "10")
	_line(p, "Area (cells)", "mob_area", "12", "0 = whole map")
	_note(p, "Click the ground to add. Markers: yellow NPCs, blue warps, red spawns.")


func _fill_map_fields() -> void:
	if not _fields.has("name"):
		return
	_fields.open.text = map_id
	_fields.mod.text = mod_name
	_fields.name.text = String(src_info.get("name", map_id))
	_fields.bgm.text = String(src_info.get("bgm", ""))
	var wi := WEATHERS.find(String(src_info.get("weather", "")))
	(_fields.weather as OptionButton).select(maxi(wi, 0) if src_info.has("weather") else 0)
	(_fields.type as OptionButton).select(maxi(MAP_TYPES.find(String(src_info.get("type", "field"))), 0))


func _apply_props() -> void:
	_push_undo()
	src_info["name"] = String(_fields.name.text)
	src_info["bgm"] = String(_fields.bgm.text)
	src_info["type"] = MAP_TYPES[(_fields.type as OptionButton).selected]
	var wsel: int = (_fields.weather as OptionButton).selected
	if wsel == 0:
		src_info.erase("weather")
	else:
		src_info["weather"] = "" if wsel == 1 else WEATHERS[wsel]
	wm.set_weather(String(src_info.get("weather", wm.theme.weather)))
	_say("Properties set (name, music, weather, type). Type changes show after Rebuild.")


# ------------------------------------------------------------------ camera / input

func _update_camera() -> void:
	var rot := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0.0))
	camera.global_position = cam_target + rot * Vector3(0, 0, dist)
	camera.look_at(cam_target)


func _process(delta: float) -> void:
	if wm == null:
		return
	var move := Vector2.ZERO
	if not _typing():
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): move.y -= 1
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): move.y += 1
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): move.x -= 1
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): move.x += 1
	if move != Vector2.ZERO:
		var b := Basis(Vector3.UP, deg_to_rad(yaw))
		cam_target += b * Vector3(move.x, 0, move.y) * dist * 0.9 * delta
		cam_target.y = wm.ground_height(cam_target)
		_update_camera()
	_hover = _ground_at(get_viewport().get_mouse_position())
	var tm: ShaderMaterial = wm._terrain_ctx.get("tm")
	if tm:
		var show_brush := tool in ["Terrain", "Paint", "Walk"] or (tool == "Objects" and object_mode == "thin")
		tm.set_shader_parameter("brush_pos", _hover if _hover != Vector3.INF else Vector3(-9999, 0, 0))
		tm.set_shader_parameter("brush_radius", brush * WorldMap.CELL if show_brush else 0.0)
	if _painting and _hover != Vector3.INF:
		_stroke(delta)
	_refresh_t -= delta
	if _refresh_t <= 0.0 and _dirty_cells.size != Vector2i.ZERO:
		_refresh_t = 0.08
		_flush_dirty()
	_update_status()


func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					dist = maxf(6.0, dist * 0.88)
					_update_camera()
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					dist = minf(260.0, dist * 1.12)
					_update_camera()
			MOUSE_BUTTON_RIGHT:
				_orbit = 1 if mb.pressed else 0
			MOUSE_BUTTON_MIDDLE:
				_orbit = 2 if mb.pressed else 0
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_on_click(mb.alt_pressed)
				else:
					if _painting:
						_painting = false
						_flush_dirty()
					_dragging_obj = false
	elif e is InputEventPanGesture or e is InputEventMagnifyGesture:   # trackpad scroll / pinch
		var f: float = (1.0 + e.delta.y * 0.04) if e is InputEventPanGesture else 1.0 / maxf(e.factor, 0.01)
		dist = clampf(dist * f, 6.0, 260.0)
		_update_camera()
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		if _orbit == 1:
			yaw -= mm.relative.x * 0.35
			pitch = clampf(pitch - mm.relative.y * 0.3, -88.0, -12.0)
			_update_camera()
		elif _orbit == 2:
			var b := Basis(Vector3.UP, deg_to_rad(yaw))
			cam_target += b * Vector3(-mm.relative.x, 0, -mm.relative.y) * dist * 0.0022
			_update_camera()
		if _dragging_obj and selected >= 0 and _hover != Vector3.INF:
			var o: Array = src_info.objects[selected]
			var c := _cellf(_hover)
			o[2] = snappedf(c.x, 0.1)
			o[3] = snappedf(c.y, 0.1)
			o[4] = _hover.y / WorldMap.CELL
			_needs_rebuild = true
			_rebuild_markers()
	elif e is InputEventKey and e.pressed and not _typing():
		var k := e as InputEventKey
		if k.ctrl_pressed or k.meta_pressed:
			match k.keycode:
				KEY_Z: undo()
				KEY_Y: redo()
				KEY_S: save()
			return
		match k.keycode:
			KEY_BRACKETLEFT: _set_brush(brush - 1)
			KEY_BRACKETRIGHT: _set_brush(brush + 1)
			KEY_F:
				if _hover != Vector3.INF:
					cam_target = _hover
					_update_camera()
			KEY_Q, KEY_E:
				_edit_selected("rot", -15.0 if k.keycode == KEY_Q else 15.0)
			KEY_EQUAL, KEY_KP_ADD:
				_edit_selected("scale", 1.1)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_edit_selected("scale", 1.0 / 1.1)
			KEY_DELETE, KEY_BACKSPACE:
				_edit_selected("delete", 0.0)


func _set_brush(v: float) -> void:
	brush = clampf(v, 1, 30)
	for k in ["brush_t", "brush_p", "brush_w"]:
		if _fields.has(k):
			(_fields[k] as HSlider).set_value_no_signal(brush)


## Ground point under the mouse (march along the view ray against the height field).
func _ground_at(mp: Vector2) -> Vector3:
	var from := camera.project_ray_origin(mp)
	var dir := camera.project_ray_normal(mp)
	var t := 0.0
	var step := maxf(0.25, dist * 0.01)
	var prev := from
	for i in 1200:
		var p := from + dir * t
		if p.x >= 0 and p.z <= 0 and p.x < wm.w * WorldMap.CELL and -p.z < wm.h * WorldMap.CELL:
			if p.y <= wm.ground_height(p):
				# refine between prev and p
				var a := prev
				var b := p
				for j in 8:
					var m := (a + b) * 0.5
					if m.y <= wm.ground_height(m):
						b = m
					else:
						a = m
				return Vector3(b.x, wm.ground_height(b), b.z)
		prev = p
		t += step
	return Vector3.INF


func _cellf(p: Vector3) -> Vector2:
	return Vector2(p.x / WorldMap.CELL, -p.z / WorldMap.CELL)


# ------------------------------------------------------------------ editing

func _on_click(alt: bool) -> void:
	if _hover == Vector3.INF:
		return
	match tool:
		"Terrain", "Walk":
			_push_undo()
			_painting = true
			_flatten_h = _hover.y
		"Paint":
			if alt:
				_pick_ground()
				return
			_push_undo()
			_painting = true
			_ground_edited = true
		"Objects":
			_click_objects()
		"Gameplay":
			_click_gameplay()


func _stroke(delta: float) -> void:
	var c := _cellf(_hover)
	var r := brush
	var x0 := int(floor(c.x - r))
	var y0 := int(floor(c.y - r))
	var x1 := int(ceil(c.x + r))
	var y1 := int(ceil(c.y + r))
	match tool:
		"Terrain":
			var vw := wm.w + 1
			var hs := wm.heights
			var orig := hs.duplicate() if terrain_mode == "smooth" else PackedFloat32Array()
			for vy in range(maxi(y0, 0), mini(y1, wm.h) + 1):
				for vx in range(maxi(x0, 0), mini(x1, wm.w) + 1):
					var d := Vector2(vx, vy).distance_to(c)
					if d > r:
						continue
					var fall := 0.5 + 0.5 * cos(PI * d / r)
					var i := vy * vw + vx
					var amt := strength * delta * fall * 3.0
					match terrain_mode:
						"raise": hs[i] += amt
						"lower": hs[i] -= amt
						"flatten": hs[i] = lerpf(hs[i], _flatten_h, minf(1.0, amt))
						"set": hs[i] = lerpf(hs[i], set_height, minf(1.0, amt * 2.0))
						"noise": hs[i] += (randf() - 0.5) * amt * 1.5
						"smooth":
							var sum := 0.0
							var n := 0
							for oy in [-1, 0, 1]:
								for ox in [-1, 0, 1]:
									var xx: int = clampi(vx + ox, 0, wm.w)
									var yy: int = clampi(vy + oy, 0, wm.h)
									sum += orig[yy * vw + xx]
									n += 1
							hs[i] = lerpf(hs[i], sum / n, minf(1.0, amt))
			wm.heights = hs
			_mark(Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1))
		"Walk":
			for y in range(maxi(y0, 0), mini(y1, wm.h - 1) + 1):
				for x in range(maxi(x0, 0), mini(x1, wm.w - 1) + 1):
					if Vector2(x + 0.5, y + 0.5).distance_to(c) > r:
						continue
					_set_cell(x, y, walk_value)
			_overlay_tex.update(_overlay_img)
		"Paint":
			var gw := wm.ground_img.get_width()
			var gh := wm.ground_img.get_height()
			var col := Color(paint_color.r, paint_color.g, paint_color.b, paint_class / 255.0)
			for gy in range(maxi(y0 / 2, 0), mini(y1 / 2, gh - 1) + 1):
				for gx in range(maxi(x0 / 2, 0), mini(x1 / 2, gw - 1) + 1):
					if Vector2(gx * 2 + 1, gy * 2 + 1).distance_to(c) > r + 0.5:
						continue
					wm.ground_img.set_pixel(gx, gy, col)
			_refresh_ground_soon()


func _set_cell(x: int, y: int, v: int) -> void:
	var i := y * wm.w + x
	wm.types[i] = v
	wm.walkable[i] = 1 if WorldMap.WALKABLE.has(v) else 0
	wm.astar.set_point_solid(Vector2i(x, y), wm.walkable[i] == 0)
	_overlay_img.set_pixel(x, y, _walk_color(v))


var _ground_t := 0.0


func _refresh_ground_soon() -> void:
	if Time.get_ticks_msec() - _ground_t > 90:
		_ground_t = Time.get_ticks_msec()
		wm.refresh_ground_texture()


func _pick_ground() -> void:
	var c := _cellf(_hover)
	var px := wm.ground_img.get_pixel(clampi(int(c.x) / 2, 0, wm.ground_img.get_width() - 1), clampi(int(c.y) / 2, 0, wm.ground_img.get_height() - 1))
	paint_class = clampi(int(round(px.a * 255.0)), 0, CLASSES.size() - 1)
	paint_color = Color(px.r, px.g, px.b)
	_say("Picked %s." % CLASSES[paint_class])


func _mark(r: Rect2i) -> void:
	_dirty_cells = r if _dirty_cells.size == Vector2i.ZERO else _dirty_cells.merge(r)


func _flush_dirty() -> void:
	if _dirty_cells.size == Vector2i.ZERO:
		return
	wm.refresh_terrain(_dirty_cells)
	_dirty_cells = Rect2i()
	_needs_rebuild = true


func _auto_cliffs() -> void:
	_push_undo()
	var n := 0
	for y in wm.h:
		for x in wm.w:
			var a := wm.vertex_height(x, y)
			var s := maxf(maxf(absf(wm.vertex_height(x + 1, y) - a), absf(wm.vertex_height(x, y + 1) - a)), absf(wm.vertex_height(x + 1, y + 1) - a))
			if s > WorldMap.CELL * 1.6 and wm.walkable[y * wm.w + x] == 1:
				_set_cell(x, y, 5)
				n += 1
	_overlay_tex.update(_overlay_img)
	_say("Blocked %d steep cells." % n)


# ------------------------------------------------------------------ objects

func _click_objects() -> void:
	var c := _cellf(_hover)
	match object_mode:
		"place":
			_push_undo()
			var o := _new_object(object_kind, c, _hover.y)
			src_info.objects.append(o)
			_preview(o)
			_say("Placed %s at %d, %d." % [object_kind.trim_prefix("lib:"), int(c.x), int(c.y)])
		"select":
			selected = _nearest_object(c, 3.0)
			_dragging_obj = selected >= 0
			if selected >= 0:
				_push_undo()
			_rebuild_markers()
		"thin":
			_push_undo()
			var share := clampf(float(String(_fields.thin.text)) / 100.0, 0.0, 1.0)
			var out: Array = []
			var removed := 0
			for o in src_info.objects:
				if o[0] == "tree" and Vector2(float(o[2]), float(o[3])).distance_to(c) <= brush and randf() < share:
					removed += 1
					continue
				out.append(o)
			src_info.objects = out
			_needs_rebuild = true
			_say("Removed %d trees (Rebuild to see it)." % removed)


func _new_object(kind: String, c: Vector2, y: float) -> Array:
	var cat := kind
	var model := ""
	var size: Vector3 = OBJ_SIZE.get(kind, Vector3(2, 2, 2))
	if kind.begins_with("lib:"):
		model = kind
		var prop := kind.substr(4)
		cat = "misc"
		for key in ["lamp", "bench", "barrel", "crate", "cart", "sign", "fence", "statue", "grave", "stall", "table", "chair", "shelf", "bed", "torch", "candle", "brazier", "banner", "well", "fountain", "pillar"]:
			if prop.contains(key):
				cat = {"bench": "furniture", "table": "furniture", "chair": "furniture", "shelf": "furniture", "bed": "furniture", "stall": "furniture",
					"barrel": "crate", "cart": "crate", "torch": "lamp", "candle": "lamp", "brazier": "lamp", "banner": "lamp", "well": "fountain", "grave": "statue"}.get(key, key)
				break
		var m := WorldPropLib.mesh(prop)
		if m:
			var ab := m.get_aabb()
			size = Vector3(ab.size.x, ab.size.y, ab.size.z) / WorldMap.CELL
	var yaw := randf_range(0, 360) if cat in ["tree", "bush", "rock"] else 0.0
	# [category, sub, x, y, height, rotation, size x/y/z, -, -, name, model, mirror, "keep"]
	return [cat, "", snappedf(c.x, 0.1), snappedf(c.y, 0.1), y / WorldMap.CELL, yaw, size.x, size.y, size.z, 0.0, 0.0, "", model, 0, "keep"]


func _nearest_object(c: Vector2, maxd: float) -> int:
	var best := -1
	var bd := maxd
	for i in src_info.objects.size():
		var o: Array = src_info.objects[i]
		var d := Vector2(float(o[2]), float(o[3])).distance_to(c)
		if d < bd:
			bd = d
			best = i
	return best


func _edit_selected(what: String, v: float) -> void:
	if tool != "Objects" or selected < 0 or selected >= src_info.objects.size():
		return
	_push_undo()
	var o: Array = src_info.objects[selected]
	match what:
		"rot":
			o[5] = fmod(float(o[5]) + v + 360.0, 360.0)
		"scale":
			for k in [6, 7, 8]:
				o[k] = float(o[k]) * v
		"delete":
			src_info.objects.remove_at(selected)
			selected = -1
	_needs_rebuild = true
	_rebuild_markers()
	_say("Object %s (Rebuild shows it)." % {"rot": "turned", "scale": "resized", "delete": "removed"}[what])


## Live look of a newly placed object (the same builders the game uses).
func _preview(o: Array) -> void:
	var holder := Node3D.new()
	_previews.add_child(holder)
	var prop := WorldPropLib.pick(o)
	if prop != "" and WorldPropLib.mesh(prop):
		var mi := MeshInstance3D.new()
		mi.mesh = WorldPropLib.mesh(prop)
		mi.transform = WorldPropLib.fit(prop, o)
		holder.add_child(mi)
		return
	var b := MeshBatch.new()
	WorldProps.add(b, o, wm.theme, wm, [])
	b.commit(holder, wm._materials)


# ------------------------------------------------------------------ gameplay

func _click_gameplay() -> void:
	var c := _cellf(_hover)
	var cx := int(c.x)
	var cy := int(c.y)
	_push_undo()
	match game_mode:
		"npc":
			var n := {"x": cx, "y": cy, "dir": 4, "name": String(_fields.npc_name.text), "sprite": String(_fields.npc_sprite.text), "file": "custom"}
			src_info.npcs.append(n)
			NpcCatalog.place(wm, n)
			_say("NPC %s at %d, %d." % [n.name, cx, cy])
		"warp":
			var to := String(_fields.warp_to.text).strip_edges()
			if not WorldMap.exists(to):
				_say("There is no map called %s." % to)
				return
			var xy := String(_fields.warp_xy.text).split(" ", false)
			var sz := maxi(1, int(_fields.warp_size.text))
			var wp := {"x": cx, "y": cy, "sx": sz, "sy": sz, "to": to, "tx": int(xy[0]) if xy.size() > 0 else 0,
				"ty": int(xy[1]) if xy.size() > 1 else 0, "name": "%s_%s_%d" % [map_id, to, src_info.warps.size()]}
			src_info.warps.append(wp)
			_say("Warp to %s %d,%d placed." % [to, wp.tx, wp.ty])
		"spawn":
			var mob := String(_fields.mob.text).strip_edges().to_upper()
			if mob.is_valid_int():
				for a in GameDB.monsters:
					if int(GameDB.monsters[a].get("num", -1)) == int(mob):
						mob = a
			if GameDB.monster(mob).is_empty():
				_say("Unknown monster %s." % mob)
				return
			var area := int(_fields.mob_area.text)
			var sp := {"mob": mob, "n": maxi(1, int(_fields.mob_n.text)), "x": 0 if area <= 0 else cx, "y": 0 if area <= 0 else cy,
				"xs": area, "ys": area, "delay": 0, "boss": false}
			src_info.spawns.append(sp)
			_say("%d × %s spawn added." % [sp.n, mob])
		"delete":
			var best := ""
			var bi := -1
			var bd := 4.0
			for key in ["npcs", "warps", "spawns"]:
				var arr: Array = src_info.get(key, [])
				for i in arr.size():
					var d := Vector2(float(arr[i].x), float(arr[i].y)).distance_to(c)
					if d < bd and not (key == "spawns" and int(arr[i].x) == 0 and int(arr[i].y) == 0):
						bd = d
						best = key
						bi = i
			if bi < 0:
				_say("Nothing to delete here.")
				return
			src_info[best].remove_at(bi)
			_needs_rebuild = true
			_say("Removed one of the %s (Rebuild to refresh)." % best)
	_rebuild_markers()


func _rebuild_markers() -> void:
	for c in _markers.get_children():
		c.queue_free()
	if wm == null:
		return
	if tool == "Gameplay":
		for n in src_info.get("npcs", []):
			_marker(Vector2(n.x, n.y), "NPC " + String(n.name), Color(1.0, 0.9, 0.3))
		for wp in src_info.get("warps", []):
			_marker(Vector2(wp.x, wp.y), "→ %s %d,%d" % [wp.to, int(wp.tx), int(wp.ty)], Color(0.45, 0.75, 1.0))
		for sp in src_info.get("spawns", []):
			if int(sp.x) == 0 and int(sp.y) == 0:
				continue
			_marker(Vector2(sp.x, sp.y), "%s × %d" % [sp.mob, int(sp.n)], Color(1.0, 0.45, 0.4))
	elif tool == "Objects" and object_mode == "select":
		var cam := _cellf(cam_target)
		for i in src_info.objects.size():
			var o: Array = src_info.objects[i]
			var at := Vector2(float(o[2]), float(o[3]))
			if at.distance_to(cam) > dist * 1.6 and i != selected:
				continue
			var label := "●" if i != selected else "◆ %s" % (String(o[12]).trim_prefix("lib:") if String(o[12]).begins_with("lib:") else String(o[0]))
			_marker(at, label, Color(1, 0.85, 0.2) if i == selected else Color(0.85, 0.9, 1.0, 0.8), 18 if i != selected else 26)


func _marker(c: Vector2, text: String, col: Color, size := 26) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0012
	l.font_size = size
	l.outline_size = 6
	l.modulate = col
	l.no_depth_test = true
	var p := wm.cell_pos(c.x, c.y)
	l.position = p + Vector3(0, 1.6, 0)
	_markers.add_child(l)


# ------------------------------------------------------------------ overlay

func _walk_color(v: int) -> Color:
	for wv in WALK:
		if int(wv[1]) == v:
			return Color(wv[2].r, wv[2].g, wv[2].b, 0.0 if v == 0 else 0.75)
	return Color(0.3, 0.9, 0.4, 0.0)


func _make_overlay() -> void:
	_overlay_img = Image.create(wm.w, wm.h, false, Image.FORMAT_RGBA8)
	for y in wm.h:
		for x in wm.w:
			_overlay_img.set_pixel(x, y, _walk_color(wm.types[y * wm.w + x]))
	_overlay_tex = ImageTexture.create_from_image(_overlay_img)
	var tm: ShaderMaterial = wm._terrain_ctx.get("tm")
	if tm:
		tm.set_shader_parameter("overlay_map", _overlay_tex)
		tm.set_shader_parameter("map_cells", Vector2(wm.w, wm.h))
		tm.set_shader_parameter("cell_size", WorldMap.CELL)
	_update_overlay_visibility()


func _update_overlay_visibility() -> void:
	if wm == null:
		return
	var tm: ShaderMaterial = wm._terrain_ctx.get("tm")
	if tm:
		tm.set_shader_parameter("overlay_strength", 0.6 if tool == "Walk" else 0.0)


# ------------------------------------------------------------------ undo / redo

func _snapshot() -> Dictionary:
	return {"heights": wm.heights.duplicate(), "types": wm.types.duplicate(), "ground": wm.ground_img.get_data(),
		"info": JSON.stringify(src_info)}


func _push_undo() -> void:
	_undo.append(_snapshot())
	if _undo.size() > 40:
		_undo.pop_front()
	_redo.clear()


func _restore(s: Dictionary) -> void:
	wm.heights = s.heights
	for i in wm.types.size():
		if wm.types[i] != s.types[i]:
			_set_cell(i % wm.w, i / wm.w, s.types[i])
	_overlay_tex.update(_overlay_img)
	wm.ground_img.set_data(wm.ground_img.get_width(), wm.ground_img.get_height(), false, Image.FORMAT_RGBA8, s.ground)
	wm.refresh_ground_texture()
	var info_changed := JSON.stringify(src_info) != String(s.info)
	src_info = JSON.parse_string(String(s.info))
	wm.refresh_terrain(Rect2i(0, 0, wm.w + 1, wm.h + 1))
	if info_changed:
		_needs_rebuild = true
		for c in _previews.get_children():
			c.queue_free()
	_rebuild_markers()


func undo() -> void:
	if _undo.is_empty():
		_say("Nothing to undo.")
		return
	_redo.append(_snapshot())
	_restore(_undo.pop_back())
	_say("Undone.")


func redo() -> void:
	if _redo.is_empty():
		_say("Nothing to redo.")
		return
	_undo.append(_snapshot())
	_restore(_redo.pop_back())
	_say("Redone.")


# ------------------------------------------------------------------ check / save

func check() -> Array:
	var problems: Array = []
	for wp in src_info.get("warps", []):
		if not WorldMap.exists(String(wp.to)):
			problems.append("Warp at %d,%d leads to an unknown map (%s)." % [int(wp.x), int(wp.y), wp.to])
		if String(wp.to) == map_id:
			for other in src_info.warps:
				if other != wp and absi(int(wp.tx) - int(other.x)) <= int(other.sx) and absi(int(wp.ty) - int(other.y)) <= int(other.sy):
					problems.append("Warp at %d,%d lands inside another warp: players would bounce back." % [int(wp.x), int(wp.y)])
	for n in src_info.get("npcs", []):
		if wm.in_map(Vector2i(int(n.x), int(n.y))) and not wm.is_walkable(Vector2i(int(n.x), int(n.y))):
			problems.append("NPC %s stands on a blocked cell (%d,%d): players can't reach it." % [n.name, int(n.x), int(n.y)])
	for sp in src_info.get("spawns", []):
		if GameDB.monster(String(sp.mob)).is_empty():
			problems.append("Unknown monster in a spawn: %s." % sp.mob)
		elif int(sp.x) != 0 and not wm.is_walkable(wm.nearest_walkable(Vector2i(int(sp.x), int(sp.y)), 4)):
			problems.append("%s spawn at %d,%d has no walkable ground nearby." % [sp.mob, int(sp.x), int(sp.y)])
	var walk := 0
	for v in wm.walkable:
		walk += int(v)
	if walk == 0:
		problems.append("No walkable cell on the map.")
	var as_id := String(_fields.as.text).strip_edges() if _fields.has("as") else ""
	if as_id != "" and not RegEx.create_from_string("^[a-z0-9_-]{1,11}$").search(as_id):
		problems.append("Map ids are 1–11 characters: lowercase letters, digits, _ and -.")
	_say("Check: no problems." if problems.is_empty() else "Check: %d problem(s):\n- %s" % [problems.size(), "\n- ".join(problems)])
	return problems


func save() -> String:
	var as_id := String(_fields.as.text).strip_edges() if _fields.has("as") else ""
	var out_id := as_id if as_id != "" else map_id
	mod_name = String(_fields.mod.text).strip_edges() if _fields.has("mod") and String(_fields.mod.text).strip_edges() != "" else "map_" + out_id
	var base := ProjectSettings.globalize_path("res://").path_join("..").path_join("patches").simplify_path()
	if OS.has_feature("template"):
		base = OS.get_executable_path().get_base_dir().path_join("patches")
	var dir := base.path_join(mod_name)
	var maps := dir.path_join("data/maps")
	DirAccess.make_dir_recursive_absolute(maps)
	var info := src_info.duplicate(true)
	info["id"] = out_id
	info["w"] = wm.w
	info["h"] = wm.h
	info["has_heights"] = true
	var f := FileAccess.open(maps.path_join(out_id + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(info))
	f.close()
	_write_cells(maps.path_join(out_id + ".cells"))
	if _ground_edited:
		wm.ground_img.save_png(maps.path_join(out_id + ".groundmap.png"))
		wm.side_img.save_png(maps.path_join(out_id + ".groundside.png"))
	var entry: Dictionary = WorldMap.index().get(map_id, {}).duplicate(true)
	for k in ["w", "h", "type", "region", "name", "bgm", "indoor", "go"]:
		if info.has(k):
			entry[k] = info[k]
	entry["has_heights"] = true
	var links: Array = []
	for wp in info.get("warps", []):
		if not links.has(String(wp.to)):
			links.append(String(wp.to))
	entry["links"] = links
	var idx := FileAccess.open(maps.path_join("index.merge.json"), FileAccess.WRITE)
	idx.store_string(JSON.stringify({out_id: entry}, " "))
	idx.close()
	var pj := FileAccess.open(dir.path_join("patch.json"), FileAccess.WRITE)
	pj.store_string(JSON.stringify({"name": mod_name, "version": Time.get_datetime_string_from_system().replace("T", " "),
		"description": "Map %s made with the map customizer" % out_id, "enabled": true}, " "))
	pj.close()
	_say("Saved %s as mod \"%s\" (%s). Restart the game to play it; the patcher applies it at start." % [out_id, mod_name, dir])
	return dir


## Same layout as tools/import_maps.py write_cells: ROMC, w, h, has_heights, zlib(types), zlib(int16 h*32 in cells).
func _write_cells(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer("ROMC".to_ascii_buffer())
	f.store_16(wm.w)
	f.store_16(wm.h)
	f.store_8(1)
	var t := wm.types.compress(FileAccess.COMPRESSION_DEFLATE)
	f.store_32(t.size())
	f.store_buffer(t)
	var raw := PackedByteArray()
	raw.resize(wm.heights.size() * 2)
	for i in wm.heights.size():
		raw.encode_s16(i * 2, clampi(int(round(wm.heights[i] / WorldMap.CELL * 32.0)), -32768, 32767))
	var hz := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	f.store_32(hz.size())
	f.store_buffer(hz)
	f.close()


# ------------------------------------------------------------------ status

func _say(text: String) -> void:
	if _info:
		_info.text = text
	print("[mapedit] ", text.replace("\n", " | "))


func _update_status() -> void:
	if _status == null or wm == null:
		return
	var c := _cellf(_hover) if _hover != Vector3.INF else Vector2(-1, -1)
	_status.text = "%s  (%s)   cell %d, %d   height %.1f m   %s%s" % [src_info.get("name", map_id), map_id, int(c.x), int(c.y),
		_hover.y if _hover != Vector3.INF else 0.0, tool, "   •  Rebuild to see object / gameplay edits" if _needs_rebuild else ""]


# ------------------------------------------------------------------ screenshots (headless checks)

func _shots(specs: Array) -> void:
	await get_tree().create_timer(1.0).timeout
	for d in specs:
		if d.has("map") and String(d.map) != map_id:
			open_map(String(d.map))
			await get_tree().create_timer(1.5).timeout
		if d.has("tool"):
			_tabs.current_tab = maxi(TOOLS.find(String(d.tool).capitalize()), 0)
		if d.has("x"):
			cam_target = wm.cell_center(Vector2i(int(d.x), int(d.y)))
		dist = float(d.get("dist", dist))
		pitch = float(d.get("pitch", pitch))
		yaw = float(d.get("yaw", yaw))
		_update_camera()
		if d.has("do"):
			await _script_step(String(d.do), d)
		await get_tree().create_timer(float(d.get("t", "0.6"))).timeout
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures/viewers"))
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://captures/viewers/%s.png" % d.get("name", "mapedit")))
		print("[shot] ", d.get("name", "mapedit"))
	get_tree().quit()


## Scripted edits for headless tests: do=raise|walk|paint|tree|npc|spawn|save|undo|rebuild.
func _script_step(what: String, d: Dictionary) -> void:
	var at := wm.cell_center(Vector2i(int(d.get("x", 0)), int(d.get("y", 0))))
	_hover = at
	match what:
		"raise", "lower", "flatten":
			tool = "Terrain"
			terrain_mode = what
			_push_undo()
			_flatten_h = at.y
			for i in 30:
				_hover = at
				_stroke(0.05)
			_flush_dirty()
		"walk":
			tool = "Walk"
			walk_value = int(d.get("v", "1"))
			_push_undo()
			_stroke(0.05)
		"paint":
			tool = "Paint"
			paint_class = int(d.get("cls", "4"))
			paint_color = CLASS_COLORS[paint_class]
			_push_undo()
			_ground_edited = true
			_stroke(0.05)
			wm.refresh_ground_texture()
		"tree", "lamp_post":
			tool = "Objects"
			object_mode = "place"
			object_kind = "tree" if what == "tree" else "lib:" + what
			_click_objects()
		"npc", "spawn":
			tool = "Gameplay"
			game_mode = what
			_click_gameplay()
		"undo":
			undo()
		"rebuild":
			await rebuild()
		"save":
			check()
			save()
