class_name CardArt
extends Node
## Unique art for every monster card: renders the card's monster (its archetype model and
## colors) in a small offscreen viewport, frames it in an original card border and caches
## the result in user://card_art/. Until a card is rendered the generic card icon shows.

const DIR := "user://card_art/v2/"          ## v2: models from Monster.model_path, client sprites
const SIZE := 128

var textures := {}
var _queue: Array = []
var _busy := false
var _vp: SubViewport
var _cam: Camera3D
var _holder: Node3D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_vp = SubViewport.new()
	_vp.size = Vector2i(SIZE * 2, SIZE * 2)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.cull_mask &= ~(1 << 19)      # a preview: not under the world's character light rig (char_light.gdshaderinc)
	_cam.fov = 30
	_vp.add_child(_cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.3
	_vp.add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.9, 1.0)
	env.ambient_light_energy = 0.7
	we.environment = env
	_vp.add_child(we)
	_holder = Node3D.new()
	_vp.add_child(_holder)


## Monster id a card depicts ("" when unknown).
static func monster_for(card_id: String) -> String:
	var n := String(GameDB.item(card_id).get("name", "")).trim_suffix(" Card").to_lower()
	var mid := GameDB.find_monster(n)
	if mid == "":
		mid = GameDB.find_monster(card_id.trim_suffix("_Card").to_lower())
	return mid


func texture(card_id: String) -> Texture2D:
	if textures.has(card_id):
		return textures[card_id]
	var path := DIR + card_id + ".png"
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img:
			textures[card_id] = ImageTexture.create_from_image(img)
			return textures[card_id]
	if not _queue.has(card_id) and monster_for(card_id) != "":
		_queue.append(card_id)
	return null


func _process(_d: float) -> void:
	if _busy or _queue.is_empty():
		return
	_busy = true
	_render(_queue.pop_front())


func _render(card_id: String) -> void:
	var mid := monster_for(card_id)
	var data := GameDB.monster(mid)
	for c in _holder.get_children():
		c.queue_free()
	var model: Node3D
	# as in the field: its model (the owner's, RO3's, a relative's), else its client sprite
	var path := Monster.model_path(mid)
	if path != "":
		model = load(path).instantiate()
	elif MonsterSprite.has(mid):
		model = MonsterSprite.make(mid, 0.01)
		(model as MonsterSprite).ground_shadow = false
	else:
		var look := MonsterLook.resolve(mid, data)
		model = load(String(look.path)).instantiate()
		_holder.add_child(model)
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var m: Material = mi.mesh.surface_get_material(i)
				if m and m.resource_name.begins_with("tint_"):
					var copy: StandardMaterial3D = m.duplicate()
					copy.albedo_color = look.accent if m.resource_name.begins_with("tint_accent") else look.body
					mi.set_surface_override_material(i, copy)
	if model.get_parent() == null:
		_holder.add_child(model)
	Toon.apply(model)
	model.rotation_degrees.y = 25.0
	var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	if anim and anim.has_animation("Idle"):
		anim.play("Idle")
		anim.seek(0.4, true)
	var bb := AABB()
	var first := true
	if model is MonsterSprite:          # its frame faces the card camera: framed by its standing size
		var ms := model as MonsterSprite
		bb = AABB(Vector3(-ms.width_m * 0.5, 0.0, -0.05), Vector3(ms.width_m, ms.height_m, 0.1))
		first = false
	for mi in model.find_children("*", "MeshInstance3D", true, false) if first else []:
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	var center := bb.get_center()
	var radius := maxf(bb.size.length() * 0.5, 0.2)
	_cam.global_position = center + Vector3(0, radius * 0.25, radius * 3.6)
	_cam.look_at(center, Vector3.UP)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var shot := _vp.get_texture().get_image()
	var card := _frame(shot, String(data.get("element", "Neutral")))
	card.save_png(ProjectSettings.globalize_path(DIR + card_id + ".png"))
	textures[card_id] = ImageTexture.create_from_image(card)
	_busy = false


## Original card frame: gold border, element-tinted backdrop, the monster in the window.
func _frame(shot: Image, element: String) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var w := 92
	var h := 122
	var x0 := (SIZE - w) / 2
	var y0 := (SIZE - h) / 2
	var tint: Color = MonsterLook.ELEMENT_BODY.get(element, Color(0.7, 0.7, 0.7))
	img.fill_rect(Rect2i(x0, y0, w, h), Color(0.78, 0.6, 0.25))
	img.fill_rect(Rect2i(x0 + 3, y0 + 3, w - 6, h - 6), Color(0.98, 0.92, 0.72))
	for y in range(h - 30):
		var t := float(y) / (h - 30)
		img.fill_rect(Rect2i(x0 + 7, y0 + 7 + y, w - 14, 1), tint.lightened(0.45).lerp(tint.darkened(0.2), t))
	shot.resize(w - 14, w - 14, Image.INTERPOLATE_BILINEAR)
	img.blend_rect(shot, Rect2i(0, 0, shot.get_width(), shot.get_height()), Vector2i(x0 + 7, y0 + 10))
	img.fill_rect(Rect2i(x0 + 10, y0 + h - 20, w - 20, 3), Color(0.78, 0.6, 0.25))
	img.fill_rect(Rect2i(x0 + 16, y0 + h - 13, w - 32, 2), Color(0.6, 0.48, 0.3))
	return img
