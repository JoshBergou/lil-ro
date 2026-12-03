extends Node3D
## Dev tool: shows every exported model side by side and plays their animations.
## Controls: 1-9 pick an animation, Space = next, drag with the mouse to orbit, wheel to zoom.
## Run with `-- --capture` to save screenshots of a few poses to res://captures and quit.

const MODELS := [
	{"path": "res://assets/characters/shared/humanoid_novice.glb", "x": -0.55},
	{"path": "res://assets/monsters/placeholder/jellybud.glb", "x": 0.55},
]
const ANIMS := ["Idle", "Walk", "Run", "Attack", "Cast", "Hit", "Die", "Sit", "Pickup"]
const LOOPING := ["Idle", "Walk", "Run", "Cast", "Sit"]

var _players: Array[AnimationPlayer] = []
var _anim_index := 0
var _yaw := 20.0
var _pitch := -12.0
var _distance := 3.6
var _camera: Camera3D
var _label: Label


func _ready() -> void:
	_build_environment()
	for entry in MODELS:
		var model: Node3D = load(entry.path).instantiate()
		model.position.x = entry.x
		add_child(model)
		var player: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
		if player == null:
			push_error("No AnimationPlayer in %s" % entry.path)
			continue
		for anim_name in player.get_animation_list():
			player.get_animation(anim_name).loop_mode = (
				Animation.LOOP_LINEAR if anim_name in LOOPING else Animation.LOOP_NONE)
		print("%s: %s" % [entry.path.get_file(), player.get_animation_list()])
		_players.append(player)
	_play(0)
	if "--capture" in OS.get_cmdline_user_args():
		_capture.call_deferred()


func _build_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.45, 0.65, 0.95)
	sky_mat.sky_horizon_color = Color(0.8, 0.88, 0.95)
	sky_mat.ground_horizon_color = Color(0.6, 0.7, 0.55)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.2
	add_child(sun)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.42, 0.62, 0.32)
	plane.material = ground_mat
	ground.mesh = plane
	add_child(ground)

	_camera = Camera3D.new()
	_camera.fov = 40
	add_child(_camera)
	_update_camera()

	var ui := CanvasLayer.new()
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 22)
	ui.add_child(_label)
	add_child(ui)


func _play(index: int) -> void:
	_anim_index = wrapi(index, 0, ANIMS.size())
	var anim_name: String = ANIMS[_anim_index]
	for player in _players:
		player.play(anim_name if player.has_animation(anim_name) else "Idle")
	_label.text = "Animation: %s   (1-9 pick, Space next, drag to orbit)" % anim_name


func _update_camera() -> void:
	var target := Vector3(0, 0.55, 0)
	var basis := Basis.from_euler(Vector3(deg_to_rad(_pitch), deg_to_rad(_yaw), 0))
	_camera.position = target + basis * Vector3(0, 0, _distance)
	_camera.look_at(target)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_play(_anim_index + 1)
		elif event.keycode >= KEY_1 and event.keycode <= KEY_9:
			_play(event.keycode - KEY_1)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw -= event.relative.x * 0.4
		_pitch = clampf(_pitch - event.relative.y * 0.3, -80, 10)
		_update_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(1.2, _distance - 0.2)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(10.0, _distance + 0.2)
		_update_camera()


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures"))
	var shots := [["Idle", 0.0], ["Walk", 0.2], ["Attack", 0.27], ["Attack", 0.43], ["Hit", 0.1], ["Die", 1.3]]
	for shot in shots:
		_play(ANIMS.find(shot[0]))
		for player in _players:
			player.seek(minf(shot[1], player.current_animation_length), true)
			player.pause()
		for i in 3:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var path := "res://captures/%s_%.2f.png" % [shot[0], shot[1]]
		img.save_png(ProjectSettings.globalize_path(path))
		print("captured ", path)
	get_tree().quit()
