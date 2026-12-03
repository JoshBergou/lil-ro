class_name CharSelect
extends Control
## Character select as in the original client (owner 2026-10-20; 10 since 2026-11-28): the slots, each showing its
## character standing in it (a small live 3D view) with name, class and levels, or a "+" to make
## a new one; the selected slot's details on the right. Character creation keeps the large preview
## and the classic pre-renewal stat "hexagon" (STR/INT, AGI/LUK and VIT/DEX pairs sum to 10).

signal character_chosen(slot: int)
signal logout_requested

const PAIRS := [["str", "int"], ["agi", "luk"], ["vit", "dex"]]
const Ro3Art := preload("res://scripts/ui/ro3_art.gd")

var _slots: Array[Button] = []
var _cards: Array = []          ## per slot {"vp", "visual", "plus", "name", "line", "icon"}
var _preview_box: Control
var _chars: Array = []
var _selected := 0
var _info: Label
var _preview: CharacterVisual
var _pivot: Node3D
var _start: Button
var _delete: Button
var _create_panel: PanelContainer
var _select_panel: Control
var _new := {}
var _name_edit: LineEdit
var _new_info: Label
var _stat_labels := {}
var _confirm_delete := false
var _rename: Button
var _move_l: Button
var _move_r: Button
var _rename_panel: PanelContainer
var _rename_edit: LineEdit
var _rename_err: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.make()
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.08, 0.16, 0.3)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_preview_box = _build_preview()
	add_child(_preview_box)
	_preview_box.visible = false       # only while making a new character
	_select_panel = _build_select()
	add_child(_select_panel)
	_create_panel = _build_create()
	add_child(_create_panel)
	_create_panel.visible = false
	_rename_panel = _build_rename()
	add_child(_rename_panel)
	_rename_panel.visible = false
	_ring_box = CenterContainer.new()
	_ring_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_col := VBoxContainer.new()
	ring_col.add_theme_constant_override("separation", 8)
	ring_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring_box.add_child(ring_col)
	var ring := LoadingRing.new()
	ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ring_col.add_child(ring)
	var ring_text := GameWindow.label(tr("Loading characters..."))
	ring_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ring_col.add_child(ring_text)
	add_child(_ring_box)
	_ring_box.visible = false
	refresh()


## Slots whose character is still loading: [slot, look, the scenes it needs]. The screen shows at
## once; each slot's outfit, hair and costumes load on worker threads together, and a character
## is put on its stage the frame its files are in (owner 2026-10-23: "fix the login / character
## selection, it's lagged and taking too long": built one after another, 3.8 s before it showed).
var _loading: Array = []
## While they load, a ring turns in the middle of the screen and the slots' pictures stay hidden; all the
## characters are shown together when the last one stands (owner 2026-11-29: "display a loading ring when loading
## an account's character selection screen instead of showing them appearing frame by frame"). A few frames are
## waited after the last one is put on its stage: its hair is still being shaped on a worker thread.
var _ring_box: CenterContainer
var _reveal_in := -1                   ## frames until the pictures are shown (-1: nothing is waiting)
const REVEAL_SETTLE := 14


class LoadingRing extends Control:
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(76, 76)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.42
		draw_arc(c, r, 0.0, TAU, 56, Color(0.62, 0.45, 0.95, 0.16), 5.0, true)
		# the turning part: a purple gradient, faint deep violet at its tail to bright lilac at its head
		# (owner 2026-11-29: "the ring shall have a purple gradient to it")
		var a0 := _t * 5.2
		var steps := 36
		var sweep := TAU * 0.72
		for i in steps:
			var u := float(i) / float(steps - 1)
			var col := Color(0.36, 0.16, 0.78).lerp(Color(0.86, 0.68, 1.0), u)
			col.a = u * u
			draw_arc(c, r, a0 + sweep * float(i) / steps, a0 + sweep * float(i + 1) / steps + 0.02, 4, col, 5.0, true)


func refresh() -> void:
	_chars = Account.characters()
	_loading.clear()
	for i in _cards.size():
		var c = _chars[i]
		var card: Dictionary = _cards[i]
		var filled := c != null
		(card.plus as Control).visible = not filled
		(card.view as Control).visible = false        # (shown with the others, when all have loaded)
		card.name.text = String(c.name) if filled else ""
		card.line.text = "%s · Lv %d / %d" % [JobMeta.display(c.job), int(c.base_level), int(c.job_level)] if filled else "New character"
		card.icon.texture = Ro3Art.job(String(c.job), true) if filled else null
		card.icon.visible = card.icon.texture != null
		if filled and Account.delete_wait(i) >= 0:       # a deletion countdown (Settings > Accounts)
			card.line.text = "Deleting in %s" % _hms(Account.delete_wait(i)) if Account.delete_wait(i) > 0 else "Ready to delete"
		if filled:
			# (the look the game last showed, saved with the character: hair, face, both cloth dyes, every item's dye,
			# a Doram's form; owner 2026-12-02: "make the character selection screen always display updated clothing
			# colors and hairstyles etc". An older save: built from its record, accents and dyes included)
			var lk: Dictionary = (c.look as Dictionary).duplicate(true) if c.get("look", {}) is Dictionary and not (c.look as Dictionary).is_empty() else \
				{"job": c.job, "gender": c.gender, "hair_style": c.hair_style, "hair_color": c.hair_color, "face": int(c.get("face", 0)),
				"cloth_color": int(c.get("cloth_color", 0)), "cloth_accent": int(c.get("cloth_accent", 0)), "equipment": c.equipment_ids,
				"dyes": c.get("dyes", {})}
			var paths: Array = (card.visual as CharacterVisual).paths_for(lk)
			ModularCharacter.prefetch(paths)
			_loading.append([i, lk, paths])
	_reveal_in = REVEAL_SETTLE if not _loading.is_empty() else -1
	if _ring_box:
		_ring_box.visible = not _loading.is_empty()
		# (the slots themselves wait too: owner 2026-11-29, "the slots shall also appear after the loading ring
		# finishes". Only while another panel is not up: making or renaming a character)
		if not _loading.is_empty() and _select_panel.visible:
			_select_panel.modulate.a = 0.0
	set_process(not _loading.is_empty())
	_select(_selected)


func _process(_delta: float) -> void:
	# one character a frame, the first whose files are loaded
	for k in _loading.size():
		var e: Array = _loading[k]
		if ModularCharacter.prefetched(e[2]):
			(_cards[int(e[0])].visual as CharacterVisual).apply(e[1])
			_loading.remove_at(k)
			break
	if _loading.is_empty():
		_reveal_in -= 1
		if _reveal_in > 0:
			return
		for i in _cards.size():
			(_cards[i].view as Control).visible = _chars[i] != null
		if _ring_box:
			_ring_box.visible = false
		_select_panel.modulate.a = 1.0
		_reveal_in = -1
		set_process(false)


func _select(i: int) -> void:
	_selected = i
	_confirm_delete = false
	_delete.text = "Delete"
	for k in _slots.size():
		_slots[k].button_pressed = k == i
	var c = _chars[i]
	_start.text = "Start" if c != null else "Create character"
	_delete.disabled = c == null
	_rename.disabled = c == null
	_move_l.disabled = c == null or i <= 0
	_move_r.disabled = c == null or i >= Account.MAX_CHARS - 1
	if c != null and Account.delete_wait(i) > 0:
		_delete.text = "Cancel deletion (%s left)" % _hms(Account.delete_wait(i))
	elif c != null and Account.delete_wait(i) == 0:
		_delete.text = "Delete %s now" % c.name
	if c == null:
		_info.text = "Slot %d is empty.\nPress + (or Create character) to make a new one here.\n" % (i + 1)
		return
	_prefetch_map(String(c.map))
	var s: Dictionary = c.stats
	_info.text = "%s  ·  %s  ·  Base Lv %d  /  Job Lv %d  ·  HP %d  SP %d\nSTR %d   AGI %d   VIT %d   INT %d   DEX %d   LUK %d\n%s  ·  %s zeny" % [
		c.name, JobMeta.display(c.job), int(c.base_level), int(c.job_level), int(c.get("hp", 0)), int(c.get("sp", 0)),
		int(s.get("str", 1)), int(s.get("agi", 1)), int(s.get("vit", 1)), int(s.get("int", 1)), int(s.get("dex", 1)), int(s.get("luk", 1)),
		WorldMap.display_name(String(c.map)).split(",")[0], Hud.commas(int(c.zeny))]


## The selected character's map loads on a worker thread while the player looks, so Start is quick.
static var _map_ahead := ""


static func _prefetch_map(map_id: String) -> void:
	var info: Dictionary = WorldMap.index().get(map_id, {})
	var layout := String(info.get("layout", map_id))
	var path := "res://ro_import/maps/%s/%s.tscn" % [layout, layout]
	if path == _map_ahead or not ResourceLoader.exists(path):
		return
	if ResourceLoader.load_threaded_request(path, "PackedScene", true) == OK:
		_map_ahead = path


# ------------------------------------------------------------------ layout

func _build_preview() -> Control:
	# 3D preview: framed for the full ~1.75 m character with headroom, lit like the game
	# (warm key, cool fill, filmic grade) and anti-aliased (small viewport, so 4x MSAA is cheap)
	# (owner 2026-11-28: "make the character way larger when creating a new character at menu": the preview was a
	# 580 x 640 box in the middle, the character 70% of it. It is now the whole screen left of the creation panel,
	# top to bottom, and the character stands nine tenths of its height, whatever the window's size)
	var container := SubViewportContainer.new()
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.offset_right = -440.0
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(580, 640)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(vp)
	var L := LightingPreset.for_map("prontera", "town")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = L.ambient_color
	e.ambient_light_energy = L.ambient_energy
	e.tonemap_mode = L.tonemap
	e.tonemap_exposure = L.exposure
	e.tonemap_white = L.white
	e.adjustment_enabled = true
	e.adjustment_saturation = L.saturation
	e.adjustment_contrast = L.contrast
	env.environment = e
	vp.add_child(env)
	RenderingServer.global_shader_parameter_set("world_shade_tint", L.shade_tint)
	RenderingServer.global_shader_parameter_set("world_shade_floor", L.shade_floor)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, 28, 0)
	light.light_color = L.sun_color
	light.light_energy = L.sun_energy
	light.shadow_enabled = true
	light.shadow_opacity = L.shadow_opacity
	light.shadow_blur = 1.5
	light.directional_shadow_max_distance = 8.0
	vp.add_child(light)
	var rim := DirectionalLight3D.new()   # soft cool back light for the silhouette
	rim.rotation_degrees = Vector3(-15, 200, 0)
	rim.light_color = Color(0.7, 0.78, 1.0)
	rim.light_energy = 0.35
	vp.add_child(rim)
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	_preview = CharacterVisual.new()
	_preview.always_armed = true      # gear previews show the weapon
	_pivot.add_child(_preview)
	var cam := Camera3D.new()
	cam.cull_mask &= ~(1 << 19)      # a preview: not under the world's character light rig (char_light.gdshaderinc)
	cam.fov = 30.0
	# (2.3 m of height in view, aimed low: the tallest hair, and the whole plate under the feet with room below it;
	# owner: "the base under character shall appear completely")
	cam.position = Vector3(0, 0.86, 4.3)
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.78, 0))
	var plate := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.46
	cyl.height = 0.04
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.78, 0.74, 0.68)
	pm.roughness = 1.0
	cyl.material = pm
	plate.mesh = cyl
	plate.position.y = -0.02
	vp.add_child(plate)
	return container


func _build_select() -> Control:
	# the slots centred on screen, the selected character's details in a balloon below
	var root := CenterContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(col)
	var title := GameWindow.label(tr("Select a character — %s") % Account.username)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	# two rows of five, as large as the screen lets them be (owner 2026-11-28: "make the character selection
	# slots look way bigger"): see card_size
	_card = card_size(get_viewport_rect().size)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", GAP)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rows)
	var line_box: HBoxContainer
	for i in Account.MAX_CHARS:
		if i % PER_ROW == 0:
			line_box = HBoxContainer.new()
			line_box.alignment = BoxContainer.ALIGNMENT_CENTER
			line_box.add_theme_constant_override("separation", GAP)
			line_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rows.add_child(line_box)
		line_box.add_child(_slot_card(i))
	get_viewport().size_changed.connect(func(): fit_cards(get_viewport_rect().size))
	var hint := GameWindow.label("Drag a character onto another slot to move it.")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.75, 0.8, 0.92, 0.85))
	col.add_child(hint)
	var info := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.1, 0.82)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.95, 0.78, 0.35, 0.6)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	info.add_theme_stylebox_override("panel", sb)
	col.add_child(info)
	info.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# the selected character's lines centred, its buttons in one row under them (owner 2026-11-28: "centralize
	# the writings under it")
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	info.add_child(box)
	_info = GameWindow.label("")
	_info.custom_minimum_size = Vector2(760, 0)
	_info.autowrap_mode = TextServer.AUTOWRAP_OFF
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_info)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_start = GameWindow.button("Start", _start_pressed)
	_start.custom_minimum_size = Vector2(170, 34)
	row.add_child(_start)
	# its name and its place (owner 2026-11-27: "allow users to change character names and positions on
	# character selection screen"): Rename opens a small box; the arrows trade places with the slot before /
	# after, and a character can be dragged onto any slot
	_rename = GameWindow.button("Rename", _open_rename)
	_move_l = GameWindow.button("◀ Move", _move.bind(-1))
	_move_r = GameWindow.button("Move ▶", _move.bind(1))
	_delete = GameWindow.button("Delete", _delete_pressed)
	var logout := GameWindow.button("Log out", func(): logout_requested.emit())
	for b in [_rename, _move_l, _move_r, _delete, logout]:
		(b as Button).custom_minimum_size = Vector2(104, 34)
		row.add_child(b)
	return root


## One slot: its character standing in a small live view (or a "+"), name and class below.
const PER_ROW := 5                      ## slots in a row (10 slots: two rows of five)
const GAP := 10
const CARD_MIN := Vector2(214, 250)
const CARD_MAX := Vector2(460, 560)
const CARD_REST := 250.0                ## the title, the hint, the balloon and the gaps round two rows of slots
var _card := CARD_MIN                   ## a slot's size on this screen


## A slot's size for a screen of `scr` (canvas pixels): two rows that fill the height left over by the
## title, the hint and the balloon; taller than wide (a standing character), five across.
static func card_size(scr: Vector2) -> Vector2:
	var h := clampf(floorf((scr.y - CARD_REST) / 2.0), CARD_MIN.y, CARD_MAX.y)
	var w := clampf(floorf(minf((scr.x - 80.0 - GAP * (PER_ROW - 1)) / PER_ROW, h * 0.86)), CARD_MIN.x, CARD_MAX.x)
	return Vector2(w, h)


## The slots resized for a screen of `scr` (the window changed, the interface scale; the tests).
func fit_cards(scr: Vector2) -> void:
	_card = card_size(scr)
	for i in _slots.size():
		var card: Dictionary = _cards[i]
		_slots[i].custom_minimum_size = _card
		(card.view as Control).custom_minimum_size = Vector2(_card.x, _card.y - _text_h())
		(card.plus as Control).custom_minimum_size = (card.view as Control).custom_minimum_size
		(card.name as Label).add_theme_font_size_override("font_size", _name_font())
		(card.line as Label).add_theme_font_size_override("font_size", _name_font() - 4)
		(card.icon as Control).custom_minimum_size = Vector2.ONE * (_name_font() + 3)


func _name_font() -> int:
	return clampi(int(round(_card.x / 17.0)), 14, 22)


func _text_h() -> float:
	return _name_font() * 3.0 + 6.0           # the name and the class line under the character


func _slot_card(i: int) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.custom_minimum_size = _card
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.08, 0.14, 0.72) if st != "hover" else Color(0.1, 0.13, 0.22, 0.8)
		sb.set_corner_radius_all(8)
		sb.set_border_width_all(2 if st.begins_with("pressed") or st == "hover_pressed" else 1)
		sb.border_color = Color(0.95, 0.78, 0.35) if st == "pressed" or st == "hover_pressed" else Color(0.35, 0.42, 0.6, 0.8)
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(func():
		if _chars[i] == null and _selected == i:
			_open_create()
		_select(i))
	b.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.double_click: _start_pressed())
	b.set_drag_forwarding(_drag_slot.bind(i), _can_drop_slot.bind(i), _drop_slot.bind(i))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	# the character's own little stage
	var view := SubViewportContainer.new()
	view.stretch = true
	view.custom_minimum_size = Vector2(_card.x, _card.y - _text_h())
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.add_child(vp)
	var vis := _stage(vp, 34.0, 3.5)       # (closer than the old square slots' 4.2 m: the character fills the tall slot)
	v.add_child(view)
	var plus := Label.new()
	plus.text = "+"
	plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plus.custom_minimum_size = view.custom_minimum_size
	plus.add_theme_font_size_override("font_size", 72)
	plus.add_theme_color_override("font_color", Color(0.85, 0.88, 1.0, 0.75))
	plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plus.visible = false
	v.add_child(plus)
	var name := Label.new()
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.add_theme_font_size_override("font_size", _name_font())
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name)
	var line := Label.new()
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_theme_font_size_override("font_size", _name_font() - 4)
	line.add_theme_color_override("font_color", Color(0.75, 0.8, 0.92))
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line_row := HBoxContainer.new()           # the class icon (RO3's), then job and levels
	line_row.alignment = BoxContainer.ALIGNMENT_CENTER
	line_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2.ONE * (_name_font() + 3)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line_row.add_child(icon)
	line_row.add_child(line)
	v.add_child(line_row)
	_slots.append(b)
	_cards.append({"view": view, "vp": vp, "visual": vis, "plus": plus, "name": name, "line": line, "icon": icon})
	return b


## A lit little stage in `vp` (the game's town lighting, a key and a cool rim light) with a
## character on it, framed full height. Returns the character.
func _stage(vp: SubViewport, fov: float, dist := 4.2) -> CharacterVisual:
	var L := LightingPreset.for_map("prontera", "town")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = L.ambient_color
	e.ambient_light_energy = L.ambient_energy
	e.tonemap_mode = L.tonemap
	e.tonemap_exposure = L.exposure
	e.tonemap_white = L.white
	env.environment = e
	vp.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, 28, 0)
	light.light_color = L.sun_color
	light.light_energy = L.sun_energy
	vp.add_child(light)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 200, 0)
	rim.light_color = Color(0.7, 0.78, 1.0)
	rim.light_energy = 0.35
	vp.add_child(rim)
	var vis := CharacterVisual.new()
	vis.always_armed = true
	vp.add_child(vis)
	vis.rotation.y = deg_to_rad(-18.0)
	var cam := Camera3D.new()
	cam.cull_mask &= ~(1 << 19)      # a preview: not under the world's character light rig (char_light.gdshaderinc)
	cam.fov = fov
	cam.position = Vector3(0, 1.05, dist)
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.88, 0))
	return vis


func _start_pressed() -> void:
	if _chars[_selected] == null:
		_open_create()
	else:
		character_chosen.emit(_selected)


# ------------------------------------------------------------------ name and place

## The selected character trades places with the slot `d` before / after it.
func _move(d: int) -> void:
	move_to(_selected, _selected + d)


## The character of slot `from` goes to slot `to` (the one there takes its place); the selection follows it.
func move_to(from: int, to: int) -> String:
	if from < 0 or from >= _chars.size() or _chars[from] == null or to < 0 or to >= Account.MAX_CHARS:
		return "There is no character in that slot."
	var err := Account.move_character(from, to)
	if err == "":
		_selected = to
	refresh()
	if err != "":
		_info.text = I18n.text(err)
	return err


func _drag_slot(_at: Vector2, i: int) -> Variant:
	if _chars[i] == null:
		return null
	_select(i)
	var tag := GameWindow.label(String(_chars[i].name))
	tag.add_theme_font_size_override("font_size", 16)
	_slots[i].set_drag_preview(tag)
	return {"char_slot": i}


func _can_drop_slot(_at: Vector2, data: Variant, i: int) -> bool:
	return data is Dictionary and (data as Dictionary).has("char_slot") and int(data.char_slot) != i


func _drop_slot(_at: Vector2, data: Variant, i: int) -> void:
	move_to(int(data.char_slot), i)


func _build_rename() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(360, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.1, 0.96)
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.95, 0.78, 0.35, 0.8)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	v.add_child(GameWindow.label("New name"))
	_rename_edit = LineEdit.new()
	_rename_edit.max_length = 23
	_rename_edit.text_submitted.connect(func(_t): _apply_rename())
	v.add_child(_rename_edit)
	_rename_err = GameWindow.label("")
	_rename_err.add_theme_color_override("font_color", Color(1.0, 0.6, 0.55))
	_rename_err.add_theme_font_size_override("font_size", 12)
	_rename_err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_rename_err)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	row.add_child(GameWindow.button("Rename", _apply_rename))
	row.add_child(GameWindow.button("Cancel", func(): _rename_panel.visible = false))
	v.add_child(row)
	return panel


func _open_rename() -> void:
	if _chars[_selected] == null:
		return
	_rename_edit.text = String(_chars[_selected].name)
	_rename_err.text = ""
	_rename_panel.visible = true
	_rename_edit.grab_focus()
	_rename_edit.select_all()


func _apply_rename() -> void:
	var err := rename_to(_selected, _rename_edit.text)
	if err != "":
		_rename_err.text = I18n.text(err)
		return
	_rename_panel.visible = false


## The character of `slot` takes `new_name`; "" when done, else why not.
func rename_to(slot: int, new_name: String) -> String:
	var err := Account.rename_character(slot, new_name)
	if err == "":
		refresh()
	return err


func _unhandled_key_input(event: InputEvent) -> void:
	if _rename_panel and _rename_panel.visible and event.is_action_pressed("ui_cancel"):
		_rename_panel.visible = false
		get_viewport().set_input_as_handled()


func _delete_pressed() -> void:
	var wait := Account.delete_wait(_selected)
	if wait > 0:                         # the countdown is running: Delete cancels it
		Account.cancel_delete(_selected)
		refresh()
		return
	if not _confirm_delete:
		_confirm_delete = true
		_delete.text = ("Click again to start a 24-hour countdown for %s" if Account.delete_delayed() and wait < 0
			else "Click again to delete %s forever") % _chars[_selected].name
		return
	if Account.delete_delayed() and wait < 0:
		Account.request_delete(_selected)
	else:
		Account.delete_character(_selected)
	refresh()


static func _hms(s: int) -> String:
	return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60]


# ------------------------------------------------------------------ creation

func _build_create() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.position = Vector2(-420, 90)
	panel.custom_minimum_size = Vector2(380, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	v.add_child(GameWindow.label("New character"))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Name"
	_name_edit.max_length = 23
	v.add_child(_name_edit)
	for row in [["Race", "race"], ["Gender", "gender"], ["Face", "face"], ["Hair style", "hair_style"], ["Hair color", "hair_color"]]:
		var h := HBoxContainer.new()
		var l := GameWindow.label(row[0])
		l.custom_minimum_size = Vector2(110, 0)
		h.add_child(l)
		h.add_child(GameWindow.button("◀", func(): _cycle(row[1], -1)))
		h.add_child(GameWindow.button("▶", func(): _cycle(row[1], 1)))
		v.add_child(h)
	v.add_child(GameWindow.label("Stats (each pair always adds up to 10)", true))
	for pair in PAIRS:
		for s in pair:
			var h := HBoxContainer.new()
			var l := GameWindow.label(s.to_upper())
			l.custom_minimum_size = Vector2(60, 0)
			h.add_child(l)
			h.add_child(GameWindow.button("−", func(): _shift(s, -1)))
			var val := GameWindow.label("5")
			val.custom_minimum_size = Vector2(30, 0)
			_stat_labels[s] = val
			h.add_child(val)
			h.add_child(GameWindow.button("+", func(): _shift(s, 1)))
			v.add_child(h)
	_new_info = GameWindow.label("", true)
	_new_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(_new_info)
	var buttons := HBoxContainer.new()
	buttons.add_child(GameWindow.button("Create", _create))
	buttons.add_child(GameWindow.button("Cancel", func():
		_create_panel.visible = false
		_preview_box.visible = false
		_select_panel.visible = true
		refresh()))
	v.add_child(buttons)
	return panel


## The new character turned with the mouse (owner 2026-11-28: "let player rotate character with their mouse at
## character creation menu"): hold the left button on the character's side of the screen and drag sideways.
var _turning := false

func _input(event: InputEvent) -> void:
	if _preview_box == null or not _preview_box.visible or _pivot == null:
		_turning = false
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		_turning = mb.pressed and _preview_box.get_global_rect().has_point(mb.position) \
			and not (_create_panel != null and _create_panel.get_global_rect().has_point(mb.position))
	elif event is InputEventMouseMotion and _turning:
		_pivot.rotation.y = wrapf(_pivot.rotation.y + (event as InputEventMouseMotion).relative.x * 0.012, -PI, PI)


func _open_create() -> void:
	if _pivot:
		_pivot.rotation.y = 0.0
	_turning = false
	_new = {"race": "Human", "gender": "M", "hair_style": str(VisualDB.DEFAULT_HAIR.M) if PlayerData.hair_styles_for("M").has(str(VisualDB.DEFAULT_HAIR.M)) else PlayerData.hair_styles_for("M")[0], "hair_color": 0, "face": 0,
		"stats": {"str": 5, "agi": 5, "vit": 5, "int": 5, "dex": 5, "luk": 5}}
	_name_edit.text = ""
	_select_panel.visible = false
	_create_panel.visible = true
	_preview_box.visible = true
	_preview.visible = true
	_update_new()
	_name_edit.grab_focus()


func _cycle(key: String, d: int) -> void:
	match key:
		"race":                      # Human, or Doram (owner 2026-11-09): a Summoner from the start
			_new.race = "Doram" if String(_new.get("race", "Human")) == "Human" else "Human"
			_new.hair_color = 3 if _new.race == "Doram" else 0      # (hair colours and furs are different lists; Ginger: the fur as modelled)
			_new["cloth_color"] = 0
		"gender":
			_new.gender = "F" if _new.gender == "M" else "M"
			var styles := PlayerData.hair_styles_for(_new.gender)
			if not styles.has(_new.hair_style):        # (the gender's default style first: VisualDB.DEFAULT_HAIR)
				var dh := str(VisualDB.DEFAULT_HAIR.get(_new.gender, ""))
				_new.hair_style = dh if styles.has(dh) else styles[0]
			_new["face"] = 0            # (each gender has its own faces)
		"face":                      # owner 2026-11-28: the face is chosen here too (a Doram has its own)
			if String(_new.get("race", "Human")) != "Doram":
				_new["face"] = wrapi(int(_new.get("face", 0)) + d, 0, maxi(SharedHead.face_count(_new.gender), 1))
		"hair_style":
			if String(_new.get("race", "Human")) == "Doram":          # a Doram: its scarf
				_new["cloth_color"] = wrapi(int(_new.get("cloth_color", 0)) + d, 0, CharacterVisual.BEAST_SCARVES.size())
			else:
				var styles := PlayerData.hair_styles_for(_new.gender)
				var i := styles.find(_new.hair_style)
				_new.hair_style = styles[wrapi(i + d, 0, styles.size())]
		"hair_color":
			if String(_new.get("race", "Human")) == "Doram":          # a Doram: its fur
				_new.hair_color = wrapi(int(_new.hair_color) + d, 0, CharacterVisual.BEAST_FURS.size())
			else:
				_new.hair_color = wrapi(int(_new.hair_color) + d, 0, PlayerData.HAIR_COLORS.size())
	_update_new()


func _shift(stat: String, d: int) -> void:
	var other := ""
	for pair in PAIRS:
		if pair.has(stat):
			other = pair[1] if pair[0] == stat else pair[0]
	var v := int(_new.stats[stat]) + d
	if v < 1 or v > 9:
		return
	_new.stats[stat] = v
	_new.stats[other] = 10 - v
	_update_new()


func _update_new() -> void:
	for s in _stat_labels:
		_stat_labels[s].text = str(_new.stats[s])
	if String(_new.get("race", "Human")) == "Doram":
		_preview.apply({"job": "Summoner", "gender": _new.gender, "form": "Summoner", "equipment": {},
			"hair_color": int(_new.hair_color), "cloth_color": int(_new.get("cloth_color", 0))})
		_new_info.text = "Doram · %s · %s  (Hair style: scarf, Hair color: fur)" % ["Male" if _new.gender == "M" else "Female", CharacterVisual.beast_label(int(_new.hair_color), int(_new.get("cloth_color", 0)))]
		return
	else:
		_preview.apply({"job": "Novice", "gender": _new.gender, "hair_style": _new.hair_style, "hair_color": _new.hair_color, "face": int(_new.get("face", 0)),
			"equipment": {"weapon": "Knife", "armor": "Cotton_Shirt"}})
	var dye_name := VisualDB.dyes.names[int(_new.hair_color)] if VisualDB.dyes and int(_new.hair_color) < VisualDB.dyes.names.size() else str(int(_new.hair_color) + 1)
	_new_info.text = "%s · %s · %s · %s · %s" % [String(_new.get("race", "Human")), "Male" if _new.gender == "M" else "Female", SharedHead.face_name(String(_new.gender), int(_new.get("face", 0))), PlayerData.hair_label(String(_new.hair_style)), dye_name]


func _create() -> void:
	var info: Dictionary = _new.duplicate(true)
	info["name"] = _name_edit.text.strip_edges()
	var err := Account.create_character(_selected, info)
	if err != "":
		_new_info.text = err
		return
	_create_panel.visible = false
	_preview_box.visible = false
	_select_panel.visible = true
	refresh()
	character_chosen.emit(_selected)


## Used by automated tests.
func create_for_test(slot: int, info: Dictionary) -> String:
	_selected = slot
	return Account.create_character(slot, info)
