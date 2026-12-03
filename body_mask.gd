class_name BodyMask
extends Node
## The player's own body as a screen mask (owner 2026-11-12: "when zoomed in on character,
## balloons like npcs or vendors shall stay behind the character, instead of popping over them").
##
## Names, stall titles, quest marks and speech are drawn in screen space, over the whole 3D
## picture, so one that belongs to somebody standing behind the character was painted across the
## character's face. They cannot be depth tested (they are not in the 3D scene), so the body is
## drawn a second time, alone, by a camera that copies the game's, into a small see-through
## picture; a balloon that is farther from the camera than the character and overlaps it on
## screen is drawn through a shader that leaves out the pixels the body covers: its exact
## outline, hair, wings, weapon and mount included.
##
## Cost: nothing while no such balloon is near the character on screen (the second camera does
## not draw); while one is, the character's meshes once more at half size, in a slab a few metres
## deep round the character (so the sun's shadow pass for that camera has next to nothing in it).
##
##   balloon.material = BodyMask.for_item(Rect2(balloon.position, balloon.size), world_pos, owner)

const LAYER_BIT := 1 << 19          ## render layer 20: the player's body, all the mask camera draws
const SIDE := 1.5                   ## m either side of the character its picture may reach (wings)
const BEHIND := 0.35                ## m farther than the character before a balloon counts as behind it
const SLAB := 4.0                   ## m before and after the character that the mask camera draws
const SHADER := "shader_type canvas_item;
uniform sampler2D body : filter_linear, repeat_disable;
void fragment() {
	COLOR.a *= 1.0 - smoothstep(0.2, 0.7, texture(body, SCREEN_UV).a);
}"

static var inst: BodyMask
static var enabled := true          ## tests: off shows the balloons as they were, over everything
var viewport: SubViewport
var camera: Camera3D
var material: ShaderMaterial
var active := false                 ## a balloon is behind the character on screen: the mask is drawn
var _wanted := false
var _frame := -1
var _rect := Rect2()                ## the character's box on screen this frame
var _depth := 0.0                   ## how far in front of the camera it stands
var _tagged_t := 0.0


func _ready() -> void:
	inst = self
	viewport = SubViewport.new()
	viewport.name = "BodyMaskView"
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.use_debanding = false
	viewport.positional_shadow_atlas_size = 0
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.size = Vector2i(320, 180)
	add_child(viewport)
	camera = Camera3D.new()
	camera.cull_mask = LAYER_BIT
	var env := Environment.new()                 # nothing of the map's sky, fog or glow: the outline alone
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	camera.environment = env
	viewport.add_child(camera)
	var sh := Shader.new()
	sh.code = SHADER
	material = ShaderMaterial.new()
	material.shader = sh
	material.set_shader_parameter("body", viewport.get_texture())
	RenderingServer.frame_pre_draw.connect(_sync)


## The material a screen-space item at `world` (drawn in `rect`) takes: the mask when it is behind
## the character and overlaps it on screen, else none. `owner`: whose item it is (the character's
## own are never hidden by it).
static func for_item(rect: Rect2, world: Vector3, owner: Node = null) -> Material:
	if inst == null or not is_instance_valid(inst) or not enabled:
		return null
	return inst._for_item(rect, world, owner)


func _for_item(rect: Rect2, world: Vector3, owner: Node) -> Material:
	var p: Node3D = Game.main.player if Game.main else null
	var cam := get_viewport().get_camera_3d()
	if p == null or cam == null or owner == p or not p.is_visible_in_tree():
		return null
	var now := Engine.get_process_frames()
	if now != _frame:                # the character's box on screen, once a frame
		_frame = now
		var top := float(p.get_meta("balloon_height", 2.05 * Game.CHAR_SCALE)) + 0.25
		var right := cam.global_transform.basis.x * SIDE
		var feet: Vector3 = p.global_position
		_depth = -(cam.global_transform.affine_inverse() * (feet + Vector3(0, top * 0.5, 0))).z
		_rect = Rect2()
		if _depth > 0.05:
			var first := true
			for pt in [feet - right, feet + right, feet + Vector3(0, top, 0) - right, feet + Vector3(0, top, 0) + right]:
				if cam.is_position_behind(pt):
					continue
				var s := cam.unproject_position(pt)
				_rect = Rect2(s, Vector2.ZERO) if first else _rect.expand(s)
				first = false
	if _depth <= 0.05 or not _rect.has_area() or not rect.intersects(_rect):
		return null
	if -(cam.global_transform.affine_inverse() * world).z < _depth + BEHIND:
		return null
	_wanted = true
	return material


## Before each frame is drawn: the mask camera where the game's is, drawing only when asked.
func _sync() -> void:
	var was := active
	active = _wanted and enabled
	_wanted = false
	if not active:
		if was:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var cam := get_viewport().get_camera_3d()
	var p: Node3D = Game.main.player if Game.main else null
	if cam == null or p == null:
		return
	var want := (Vector2(get_viewport().get_visible_rect().size) * 0.5).max(Vector2(64, 36))
	if viewport.size != Vector2i(want):
		viewport.size = Vector2i(want)
	camera.global_transform = cam.get_global_transform_interpolated() if cam.is_inside_tree() else cam.global_transform
	camera.projection = cam.projection
	camera.fov = cam.fov
	camera.size = cam.size
	camera.keep_aspect = cam.keep_aspect
	camera.h_offset = cam.h_offset
	camera.v_offset = cam.v_offset
	camera.near = maxf(0.05, _depth - SLAB)
	camera.far = _depth + SLAB
	# the body's meshes on the mask's layer (gear, hair and mounts change: looked at again now and then)
	var t := Time.get_ticks_msec() / 1000.0
	if not was or t - _tagged_t > 0.5:
		_tagged_t = t
		for holder in [p.get("visual"), p.get("_mount")]:
			if holder is Node and is_instance_valid(holder):
				for g in (holder as Node).find_children("*", "GeometryInstance3D", true, false):
					if (g as VisualInstance3D).layers & LAYER_BIT == 0:
						(g as VisualInstance3D).layers |= LAYER_BIT
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
