class_name ViewerBase
extends Node3D
## Shared setup for the dev viewers (dress-up, monsters): the game's lighting preset and
## manhwa post pass, a cobblestone floor, an orbit camera (right/left drag rotates, wheel
## zooms, middle drag raises / lowers the target) with "gameplay" and "close-up" presets, a
## side panel for controls, and a screenshot mode for headless checks:
##   godot --path game res://scenes/dev/<viewer>.tscn -- --shots="key=value/key=value,..." [--out=name]

var env_map: MapBase
var camera: Camera3D
var panel: VBoxContainer
var status: Label
var yaw := 25.0
var pitch := -14.0
var distance := 3.6
var target := Vector3(0, 0.95, 0)
var _drag := 0


func setup(preset := "prontera", phase := 0.32) -> void:
	env_map = MapBase.new()
	env_map.lighting = LightingPreset.for_map(preset, "town")
	add_child(env_map)
	env_map.setup_environment()
	env_map.env.glow_enabled = true
	Game.set_phase(phase)
	env_map._update_daylight()
	env_map.sun.directional_shadow_max_distance = 25.0
	add_child(PostFX.new())
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	floor.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = load("res://assets/textures/world/ground/cobble.png")
	fm.uv1_scale = Vector3(14, 14, 1)
	fm.roughness = 1.0
	fm.albedo_color = Color(0.95, 0.92, 0.88)
	floor.material_override = fm
	add_child(floor)
	camera = Camera3D.new()
	camera.fov = 35.0
	add_child(camera)
	_build_panel()
	update_camera()


func _build_panel() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var bg := PanelContainer.new()
	bg.position = Vector2(12, 12)
	bg.custom_minimum_size = Vector2(300, 0)
	ui.add_child(bg)
	panel = VBoxContainer.new()
	panel.add_theme_constant_override("separation", 4)
	bg.add_child(panel)
	status = Label.new()
	status.position = Vector2(330, 14)
	status.add_theme_font_size_override("font_size", 15)
	status.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	status.add_theme_constant_override("outline_size", 5)
	ui.add_child(status)
	var help := Label.new()
	help.text = "Drag: rotate   Wheel: zoom   Middle drag: up / down   G: gameplay camera   C: close-up"
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.position = Vector2(330, -30)
	help.add_theme_font_size_override("font_size", 13)
	ui.add_child(help)


func add_option(label: String, items: Array, on_change: Callable, selected := 0) -> OptionButton:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(96, 0)
	row.add_child(l)
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(190, 0)
	for it in items:
		ob.add_item(str(it))
	ob.select(clampi(selected, 0, maxi(items.size() - 1, 0)))
	ob.item_selected.connect(func(i): on_change.call(i))
	row.add_child(ob)
	panel.add_child(row)
	return ob


func add_button(label: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.pressed.connect(on_press)
	panel.add_child(b)
	return b


func view_preset(kind: String, height := 1.7) -> void:
	match kind:
		"game":     # RO-like 3/4 view at the default gameplay zoom
			yaw = 25.0
			pitch = -38.0
			distance = 11.0
			target = Vector3(0, height * 0.5, 0)
		"close":
			yaw = 20.0
			pitch = -6.0
			distance = height * 1.8 + 0.8
			target = Vector3(0, height * 0.55, 0)
		"face":
			yaw = 15.0
			pitch = -2.0
			distance = 0.9
			target = Vector3(0, height * 0.9, 0)
		"hand":
			yaw = 70.0
			pitch = -10.0
			distance = 1.1
			target = Vector3(-0.25, height * 0.48, 0.05)
		"back":
			yaw = 200.0
			pitch = -10.0
			distance = height * 1.8 + 0.8
			target = Vector3(0, height * 0.55, 0)
	update_camera()


func update_camera() -> void:
	var rot := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0.0))
	camera.global_position = target + rot * Vector3(0, 0, distance)
	camera.look_at(target)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_drag = 1 if mb.pressed else 0
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_drag = 2 if mb.pressed else 0
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(0.5, distance * 0.9)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(30.0, distance * 1.1)
		update_camera()
	elif e is InputEventPanGesture or e is InputEventMagnifyGesture:   # trackpad scroll / pinch
		var f: float = (1.0 + e.delta.y * 0.04) if e is InputEventPanGesture else 1.0 / maxf(e.factor, 0.01)
		distance = clampf(distance * f, 0.5, 30.0)
		update_camera()
	elif e is InputEventMouseMotion and _drag != 0:
		var mm := e as InputEventMouseMotion
		if _drag == 1:
			yaw -= mm.relative.x * 0.4
			pitch = clampf(pitch - mm.relative.y * 0.3, -80.0, 30.0)
		else:
			target.y = clampf(target.y + mm.relative.y * 0.005, 0.0, 6.0)
		update_camera()
	elif e is InputEventKey and e.pressed:
		if e.keycode == KEY_G:
			view_preset("game")
		elif e.keycode == KEY_C:
			view_preset("close")


## Parse --shots="a=1/b=2,a=3" into [{a: 1, b: 2}, {a: 3}] (empty when not capturing).
static func shot_specs() -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			var out: Array = []
			for spec in a.substr(8).split(","):
				var d := {}
				for kv in spec.split("/"):
					var p := kv.split("=")
					if p.size() == 2:
						d[p[0]] = p[1]
				out.append(d)
			return out
	return []


func save_shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures/viewers"))
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://captures/viewers/%s.png" % name))
	print("[shot] ", name)
