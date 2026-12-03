class_name MapCustomizer
extends Control
## In-game Map Customizer (F9 / @mapedit) for the imported RO maps: select any prop instance
## (click near it), move it (drag), raise / lower (R / F), rotate (Q / E), scale (+ / -), delete
## (Del), duplicate (Ctrl+D), undo (Ctrl+Z), add a model from this map's library, save (Ctrl+S).
## Edits live in data/map_edits/<map>.json, saved as a patch mod in <game>/patches/
## (patches/0500_map_customizer/), which the patcher applies at every boot.

const PATCH := "0500_map_customizer"
var _sel_props: RoProps = null
var _sel_idx := -1
var _box: MeshInstance3D
var _panel: PanelContainer
var _info: Label
var _lib: OptionButton
var _dragging := false
var _undo: Array = []         ## [RoProps, idx, Transform3D or null (added)]
var _dirty := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = PanelContainer.new()
	_panel.position = Vector2(16, 230)
	_panel.custom_minimum_size = Vector2(300, 0)
	add_child(_panel)
	var v := VBoxContainer.new()
	_panel.add_child(v)
	var t := Label.new()
	t.text = "Map Customizer — " + Game.current_map_id
	t.add_theme_font_size_override("font_size", 16)
	v.add_child(t)
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(_info)
	var h := HBoxContainer.new()
	_lib = OptionButton.new()
	_lib.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_lib)
	var add := Button.new()
	add.text = "Add"
	add.pressed.connect(_add_from_library)
	h.add_child(add)
	v.add_child(h)
	var row := HBoxContainer.new()
	for b in [["Save", _save], ["Close", close]]:
		var bt := Button.new()
		bt.text = b[0]
		bt.pressed.connect(b[1])
		row.add_child(bt)
	v.add_child(row)
	var help := Label.new()
	help.text = "Click: select · drag: move · R/F: up/down · Q/E: rotate · +/-: scale\\nDel: delete · Ctrl+D: duplicate · Ctrl+Z: undo · Ctrl+S: save · F9: close"
	help.add_theme_font_size_override("font_size", 11)
	v.add_child(help)
	for p in _props():
		_lib.add_item((p as RoProps).source.get_file().get_basename())
		_lib.set_item_metadata(_lib.item_count - 1, p)
	_box = MeshInstance3D.new()
	var bm := BoxMesh.new()
	_box.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.8, 0.2, 0.25)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	_box.material_override = m
	_box.visible = false
	Game.main.map.add_child(_box)
	_refresh()


func close() -> void:
	if _dirty:
		_save()
	if is_instance_valid(_box):
		_box.queue_free()
	get_parent().queue_free()


func _props() -> Array:
	return Game.main.map.find_children("*", "MultiMeshInstance3D", true, false).filter(func(n): return n is RoProps)


func _ground_point() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	var mp := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mp)
	var dir := cam.project_ray_normal(mp)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 400.0, 1)
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		return hit.position
	return from + dir * (-from.y / minf(dir.y, -0.01))


func _pick() -> void:
	var p := _ground_point()
	var best := 3.5
	_sel_props = null
	_sel_idx = -1
	for rp in _props():
		for e in (rp as RoProps).shown:
			var t: Transform3D = (rp as RoProps).global_transform * (e[1] as Transform3D)
			var d := Vector2(t.origin.x - p.x, t.origin.z - p.z).length()
			if d < best:
				best = d
				_sel_props = rp
				_sel_idx = int(e[0])
	_refresh()


func _current() -> Transform3D:
	for e in _sel_props.shown:
		if int(e[0]) == _sel_idx:
			return e[1]
	return Transform3D()


func _apply(t: Transform3D, record := true) -> void:
	if _sel_props == null:
		return
	if record:
		_undo.append([_sel_props, _sel_idx, _current()])
	_sel_props.set_instance(_sel_idx, t)
	_dirty = true
	_refresh()


func _refresh() -> void:
	if _sel_props == null or _sel_idx < 0:
		_info.text = "Nothing selected. Click near a building, tree or prop."
		_box.visible = false
		return
	var t := _current()
	_info.text = "%s  #%d\\nposition %s\\nscale %.2f" % [_sel_props.source.get_file().get_basename(), _sel_idx,
		str(t.origin.snapped(Vector3.ONE * 0.01)), t.basis.get_scale().y]
	var ab := _sel_props.prop_mesh.get_aabb()
	_box.visible = true
	_box.global_transform = _sel_props.global_transform * t * Transform3D(Basis.from_scale(ab.size.max(Vector3.ONE * 0.2)), ab.get_center())


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_pick()
			_dragging = _sel_props != null
			if _dragging:
				_undo.append([_sel_props, _sel_idx, _current()])
		else:
			_dragging = false
		accept_event()
	elif e is InputEventMouseMotion and _dragging and _sel_props:
		var p: Vector3 = _sel_props.global_transform.affine_inverse() * _ground_point()
		var t := _current()
		t.origin = Vector3(p.x, t.origin.y, p.z)
		_apply(t, false)
		accept_event()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		mouse_filter = Control.MOUSE_FILTER_PASS     # camera rotation still works


func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed:
		return
	var k: int = e.keycode
	if k == KEY_F9:
		close()
	elif k == KEY_S and e.ctrl_pressed:
		_save()
	elif k == KEY_Z and e.ctrl_pressed:
		_undo_last()
	elif _sel_props != null:
		var t := _current()
		match k:
			KEY_Q: t.basis = Basis(Vector3.UP, deg_to_rad(15)) * t.basis
			KEY_E: t.basis = Basis(Vector3.UP, deg_to_rad(-15)) * t.basis
			KEY_R: t.origin.y += 0.1
			KEY_F: t.origin.y -= 0.1
			KEY_EQUAL, KEY_KP_ADD: t.basis = t.basis.scaled(Vector3.ONE * 1.05)
			KEY_MINUS, KEY_KP_SUBTRACT: t.basis = t.basis.scaled(Vector3.ONE / 1.05)
			KEY_DELETE, KEY_BACKSPACE:
				_undo.append([_sel_props, _sel_idx, _current()])
				_sel_props.delete_instance(_sel_idx)
				_sel_idx = -1
				_dirty = true
				_refresh()
				get_viewport().set_input_as_handled()
				return
			KEY_D:
				if e.ctrl_pressed:
					var nt := t.translated(Vector3(1.5, 0, 1.5))
					_sel_idx = _sel_props.add_instance(nt)
					_undo.append([_sel_props, _sel_idx, null])
					_dirty = true
					_refresh()
				get_viewport().set_input_as_handled()
				return
			_:
				return
		_apply(t)
	get_viewport().set_input_as_handled()


func _undo_last() -> void:
	if _undo.is_empty():
		return
	var u: Array = _undo.pop_back()
	var rp: RoProps = u[0]
	if u[2] == null:
		rp.delete_instance(int(u[1]))
	else:
		var e := rp.edits()
		e.del.erase(int(u[1]))
		rp.set_instance(int(u[1]), u[2])
	_sel_props = rp
	_sel_idx = int(u[1])
	_refresh()


func _add_from_library() -> void:
	if _lib.selected < 0:
		return
	var rp: RoProps = _lib.get_item_metadata(_lib.selected)
	var p: Vector3 = rp.global_transform.affine_inverse() * Game.main.player.global_position
	var base: Transform3D = rp.shown[0][1] if not rp.shown.is_empty() else Transform3D()
	_sel_props = rp
	_sel_idx = rp.add_instance(Transform3D(base.basis, p + Vector3(2, 0, 0)))
	_undo.append([rp, _sel_idx, null])
	_dirty = true
	_refresh()


func _save() -> void:
	var map := Game.current_map_id
	var data := RoProps.map_edits(map)
	var root := ProjectSettings.globalize_path("res://").path_join("../patches").simplify_path()
	if OS.has_feature("template"):
		root = OS.get_executable_path().get_base_dir().path_join("patches")
	var dir := root.path_join(PATCH).path_join("data/map_edits")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join(map + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(data, " "))
	f.close()
	var meta := root.path_join(PATCH).path_join("patch.json")
	if not FileAccess.file_exists(meta):
		var m := FileAccess.open(meta, FileAccess.WRITE)
		m.store_string(JSON.stringify({"name": "Map Customizer", "version": 1, "description": "Map edits made in game (F9)."}, " "))
		m.close()
	_dirty = false
	Game.message("Map edits saved (%s). They load at every boot through the patcher." % map, Game.COLOR_GOOD)
