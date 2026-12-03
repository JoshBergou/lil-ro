class_name NpcBust
extends Node
## A live head-and-shoulders view of the NPC being talked to, for the dialog box (owner
## 2026-11-12: "I also want all npcs to have cut in arts"). An NPC with no painted cut-in shows its
## own model here, so the face beside the words is always the one standing in front of the player,
## whatever model it wears today or later. A small extra viewport on the game's own world: its
## camera sees render layer 19 only, and the NPC's meshes are on that layer while the talk lasts.
## Costs nothing while no such dialog is open.

const LAYER_BIT := 1 << 18
const STUDIO_BIT := 1 << 17        ## nothing is drawn there: it tells the character shaders "a portrait"
const STUDIO_AMBIENT := Color(0.94, 0.94, 0.97)
const STUDIO_AMBIENT_E := 0.5
const SIZE := Vector2i(360, 420)
const FOV := 20.0
const TURN := 20.0            ## degrees off the NPC's front: a three-quarter view
const ABOVE := 0.12           ## air over the crown, in heads (the head joint to the crown)
const BELOW := 0.28           ## how far under the head joint the picture ends, in body heights (feet to that joint)
const ROOM := 1.22            ## the picture's width over the head's (hair, hat and ears in it)
const HEAD_BONES := ["Bip001 Head", "Head", "head", "mixamorig:Head", "mixamorig_Head"]
## The portrait's canvas shader (live busts and painted cut-ins alike): a live bust fades out at its
## bottom; `shine` 0..1 sweeps a band of light across it once as the talk opens and `lift` brightens it
## (owner 2026-11-14: "I want npc cut in's to shine a little when engaging interaction, they're too
## dark now").
const FADE := "shader_type canvas_item;\nuniform float show = 1.0;\nuniform float fade_bottom = 1.0;\nuniform float shine = 1.0;\nuniform float lift = 0.0;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV);\n\tc.a *= mix(1.0, smoothstep(1.0, 0.8, UV.y), fade_bottom) * show;\n\tc.rgb *= 1.0 + lift;\n\tfloat x = UV.x * 0.75 + UV.y * 0.25;\n\tfloat band = (1.0 - smoothstep(0.0, 0.11, abs(x - (shine * 1.5 - 0.25)))) * (1.0 - step(0.999, shine));\n\tc.rgb += vec3(1.0, 0.97, 0.9) * band * 0.55 * c.a;\n\tCOLOR = c;\n}\n"

static var inst: NpcBust
## the portrait is up (faded in after its first measuring): DialogBox's shine sweeps across it then
signal faded_in
static var _fade: ShaderMaterial
static var debug_dir := ""        ## tests: the measuring pictures are saved here

var viewport: SubViewport
var camera: Camera3D
var _npc: Npc
var _tagged: Array = []
## The head as measured on the first picture of this NPC (kept on it, meta "bust_fit"): {"up": the
## crown above the head joint, "wide": the head's width, "side": its middle off the joint, across
## the picture}. Empty while that first, wide picture is being taken.
var _fit := {}
var _run := 0


func _ready() -> void:
	inst = self
	viewport = SubViewport.new()
	viewport.name = "NpcBustView"
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.positional_shadow_atlas_size = 0
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.size = SIZE
	add_child(viewport)
	camera = Camera3D.new()
	# and layer 18, the character light rig's studio (char_light.gdshaderinc; owner 2026-11-15: "I want
	# them to look clear like the player's character"): lit as on a bright day, whatever the map, hour
	# or weather. Never layer 20 (the world's rig): the player's body is drawn there for BodyMask, and
	# it stood in every portrait between this camera and the NPC (owner 2026-11-15: "many cut ins are
	# not working in general")
	camera.cull_mask = LAYER_BIT | STUDIO_BIT
	camera.fov = FOV
	viewport.add_child(camera)
	set_process(false)


## An NPC that has a body to show: not a board or a crystal, not hidden.
static func can_show(npc: Npc) -> bool:
	if npc == null or npc.hide_model or npc.get_meta("still", false) or npc._model == null:
		return false
	# (a rigid model may ask to be filmed too: its head from its mesh's top, Halloween Town's cast, owner 2026-12-01)
	return npc.get_meta("bust_rigid", false) or not npc._model.find_children("*", "Skeleton3D", true, false).is_empty()


## The bottom of the bust fades out instead of ending in a cut.
static func fade_material() -> ShaderMaterial:
	if _fade == null:
		var sh := Shader.new()
		sh.code = FADE
		_fade = ShaderMaterial.new()
		_fade.shader = sh
		_fade.set_shader_parameter("lift", 0.12)
	return _fade


## Starts filming `npc`; the picture (null when it has no body to show).
func show_npc(npc: Npc) -> Texture2D:
	release()
	if not can_show(npc):
		return null
	_npc = npc
	for g in npc._model.find_children("*", "GeometryInstance3D", true, false):
		var v := g as VisualInstance3D
		if v.layers & LAYER_BIT == 0:
			v.layers |= LAYER_BIT
			_tagged.append(v)
	# the map's own colour grade, without its sky, fog or glow, and the studio's light instead of its
	# own (a storm, the night or a dungeon don't reach the portrait)
	var world := get_viewport().find_world_3d()
	var env: Environment = world.environment.duplicate() if world and world.environment else Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = STUDIO_AMBIENT
	env.ambient_light_energy = STUDIO_AMBIENT_E
	env.ambient_light_sky_contribution = 0.0
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.glow_enabled = false
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.sdfgi_enabled = false
	env.ssr_enabled = false
	camera.environment = env
	_fit = npc.get_meta("bust_fit", {})
	_run += 1
	fade_material().set_shader_parameter("show", 0.0 if _fit.is_empty() else 1.0)
	_aim()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	set_process(true)
	if _fit.is_empty():
		_measure(npc, _run)
	return viewport.get_texture()


## The first time an NPC is filmed: wide, flat pictures of it, read back to find where its head
## really ends (hair, hats and ears are not in any bone). Two pictures in a row must agree (a
## view's first frames can come late or half-made); then the portrait fades in, framed on it.
func _measure(npc: Npc, run: int) -> void:
	var last := {}
	var fit := {}
	for tries in 16:
		await RenderingServer.frame_post_draw
		if run != _run or not is_instance_valid(npc) or _npc != npc:
			return
		if tries < 1:
			continue
		var img := viewport.get_texture().get_image()
		var got := _read_head(img, npc)
		var px := camera.size / maxf(img.get_height(), 1.0)
		if not got.is_empty() and not last.is_empty() and absf(got.up - last.up) < px * 3.0 \
				and absf(got.wide - last.wide) < px * 4.0 and absf(got.side - last.side) < px * 3.0:
			fit = got
			if debug_dir != "":
				img.save_png("%s/probe_%s.png" % [debug_dir, Cutins.slug(npc.display_name)])
			break
		last = got
	if fit.is_empty():                           # never a steady picture: the bones' guess, this time only
		var full := maxf(npc._head_top(), 0.3)
		fit = {"up": full * 0.2, "wide": full * 0.3, "side": 0.0}
	else:
		npc.set_meta("bust_fit", fit)
	_fit = fit
	_aim()
	await RenderingServer.frame_post_draw
	if run != _run:
		return
	var tw := create_tween()
	tw.tween_method(func(v: float): fade_material().set_shader_parameter("show", v), 0.0, 1.0, 0.18)
	tw.tween_callback(func(): faded_in.emit())


## Still measuring a first-time NPC: the portrait isn't up yet.
func measuring() -> bool:
	return float(fade_material().get_shader_parameter("show")) < 0.99


## The head in a measuring picture: from the neck's row upwards, the run of body that stays joined
## to it (a spear held beside the head, a banner behind it are other runs and are left out).
## {"up", "wide", "side"} in metres; {} when the neck is not in the picture.
func _read_head(img: Image, npc: Npc) -> Dictionary:
	if img == null or img.is_empty():
		return {}
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var px := img.get_data()
	var per := camera.size / h                  # metres to a pixel
	var start := int(h * 0.5 + (camera.global_position.y - _joint(npc).y) / per)
	if start < 4 or start >= h:
		return {}
	var lo := w / 2
	var hi := w / 2
	if px[(start * w + lo) * 4 + 3] < 128:      # the neck's own column is bare: the nearest body in its row
		var best := int(w * 0.12)
		var found := false
		for x in w:
			if px[(start * w + x) * 4 + 3] >= 128 and absi(x - w / 2) < best:
				best = absi(x - w / 2)
				lo = x
				hi = x
				found = true
		if not found:
			return {}
	var top_row := -1
	var left := w
	var right := -1
	for y in range(start, -1, -1):
		var a := -1
		var b := -1
		var x := 0
		var row := y * w
		while x < w:                                # this row's runs that touch the one below
			if px[(row + x) * 4 + 3] >= 128:
				var x0 := x
				while x < w and px[(row + x) * 4 + 3] >= 128:
					x += 1
				if x0 <= hi + 1 and x - 1 >= lo - 1:
					a = x0 if a < 0 else mini(a, x0)
					b = maxi(b, x - 1)
			else:
				x += 1
		if a < 0:
			break
		lo = a
		hi = b
		top_row = y
		if y < start - 3:                           # (the collar's own row is not the head's width)
			left = mini(left, a)
			right = maxi(right, b)
	if top_row < 0 or right <= left or top_row == 0:     # (row 0: the head runs out of the picture)
		return {}
	return {"up": (start - top_row) * per, "wide": (right - left + 1) * per, "side": ((left + right) * 0.5 - w * 0.5) * per}


func release() -> void:
	for v in _tagged:
		if is_instance_valid(v):
			(v as VisualInstance3D).layers &= ~LAYER_BIT
	_tagged.clear()
	_npc = null
	if viewport:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	set_process(false)


func filming() -> Npc:
	return _npc if is_instance_valid(_npc) else null


func _process(_delta: float) -> void:
	if not is_instance_valid(_npc) or not is_instance_valid(_npc._model):
		release()
		return
	_aim()


## Where the head joins the neck, in the world; null without a head bone.
static func _head_joint(model: Node3D) -> Variant:
	for sk in model.find_children("*", "Skeleton3D", true, false):
		var skel := sk as Skeleton3D
		for bn in HEAD_BONES:
			var i := skel.find_bone(bn)
			if i >= 0:
				return (skel.global_transform * skel.get_bone_global_pose(i)).origin
		for i in skel.get_bone_count():
			if skel.get_bone_name(i).to_lower().ends_with("head"):
				return (skel.global_transform * skel.get_bone_global_pose(i)).origin
	return null


## The neck: over the spot the NPC stands on, at its head joint's height (a guess from the body's
## height for a skeleton that names no head). Only the height is taken from the bone: a dressed
## body's skeleton does not always stand where its meshes are drawn.
static func _joint(npc: Npc) -> Vector3:
	var m := npc._model.global_position
	var j = _head_joint(npc._model)
	return Vector3(m.x, (j as Vector3).y if j != null else npc.global_position.y + maxf(npc._head_top(), 0.3) * 0.84, m.z)


## The camera in front of the face, a little to one side. Unmeasured: a flat, wide view from under
## the chest to a body's height over the head. Measured: head, shoulders and chest in the picture.
func _aim() -> void:
	var m := _npc._model
	var feet := _npc.global_position.y
	var joint := _joint(_npc)
	var body := maxf(joint.y - feet, 0.2)
	var front := m.global_transform.basis.z
	front.y = 0.0
	front = front.normalized() if front.length() > 0.01 else Vector3.BACK
	var from := front.rotated(Vector3.UP, deg_to_rad(TURN))
	var across := Vector3.UP.cross(from).normalized()      # to the picture's right
	if _fit.is_empty():
		var span := body * 1.6
		var at := Vector3(joint.x, joint.y + body * 0.45, joint.z)
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = span
		camera.near = 0.05
		camera.far = 20.0
		camera.look_at_from_position(at + from * 8.0, at, Vector3.UP)
		return
	var up: float = _fit.up
	var top := joint.y + up * (1.0 + ABOVE)
	var bottom := joint.y - body * BELOW
	var frame := maxf(top - bottom, float(_fit.wide) * ROOM * SIZE.y / SIZE.x)
	var centre := Vector3(joint.x, top - frame * 0.5, joint.z) + across * float(_fit.side)
	var dist := frame * 0.5 / tan(deg_to_rad(FOV * 0.5))
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = FOV
	camera.near = 0.05
	camera.far = dist + 8.0
	camera.look_at_from_position(centre + from * dist, centre, Vector3.UP)
