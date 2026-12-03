extends ViewerBase
## Monster viewer (RND action plan, section 13): pick a monster, see it next to a
## player-height reference (the current Novice, 1.7 m) and a height ruler with the size
## class bands, play its animations. Owner models (data/visuals/monsters) come first; any
## other monster id / aegis name shows its placeholder.
##   godot --path game res://scenes/dev/monster_viewer.tscn
##   ... -- --shots="mob=PORING/anim=Walk/view=game/name=poring_walk,..."

const BANDS := [["Small", 0.4, 0.9, Color(0.4, 0.8, 0.5)], ["Medium", 1.0, 2.0, Color(0.95, 0.75, 0.3)], ["Large", 2.0, 5.0, Color(0.9, 0.4, 0.35)]]

var mob_root: Node3D
var model: Node3D
var anim: AnimationPlayer
var ref: CharacterVisual
var _ids: Array = []
var _anim_ob: OptionButton
var _input: LineEdit
var _current := ""


func _ready() -> void:
	setup()
	VisualDB.load_all(true)
	mob_root = Node3D.new()
	add_child(mob_root)
	ref = CharacterVisual.new()
	add_child(ref)
	ref.position = Vector3(-1.1, 0, 0)
	ref.apply({"job": "Novice", "gender": "M", "hair_style": 1, "hair_color": 0, "equipment": {}})
	_ruler()
	for mv in VisualDB.monsters.values():
		_ids.append(mv.aegis)
	for a in ["PORING", "LUNATIC", "FABRE", "WILOW", "ROCKER", "ORK_WARRIOR", "SKELETON", "MINOROUS", "BAPHOMET"]:
		if not _ids.has(a) and GameDB.monsters.has(a):
			_ids.append(a)
	add_option("Monster", _ids.map(func(a): return _label(a)), func(i): show_mob(_ids[i]))
	var row := HBoxContainer.new()
	_input = LineEdit.new()
	_input.placeholder_text = "any id or aegis name"
	_input.custom_minimum_size = Vector2(200, 0)
	row.add_child(_input)
	var go := Button.new()
	go.text = "Show"
	go.pressed.connect(func(): show_mob(_resolve(_input.text)))
	row.add_child(go)
	panel.add_child(row)
	_anim_ob = add_option("Animation", [], func(i): if anim: anim.play(_anim_ob.get_item_text(i)))
	add_option("Player reference", ["Novice (male)", "Novice (female)", "Hidden"], func(i):
		ref.visible = i < 2
		ref.apply({"job": "Novice", "gender": "M" if i == 0 else "F", "hair_style": 1, "hair_color": 0, "equipment": {}}))
	for v in [["Gameplay camera", "game"], ["Close-up", "close"]]:
		var kind: String = v[1]
		add_button(v[0], func(): view_preset(kind, maxf(_height(), 1.7)))
	show_mob(_ids[0] if _ids.size() else "PORING")
	view_preset("close", 1.7)
	var specs := shot_specs()
	if not specs.is_empty():
		_shots.call_deferred(specs)


func _label(aegis: String) -> String:
	var mv := VisualDB.monster_for(aegis)
	var name := String(GameDB.monster(aegis).get("name", aegis))
	return "%s (owner, %s)" % [name, mv.size_class] if mv else "%s (placeholder)" % name


func _resolve(text: String) -> String:
	var t := text.strip_edges()
	if t.is_valid_int():
		for a in GameDB.monsters:
			if int(GameDB.monsters[a].get("num", -1)) == int(t):
				return a
	return t.to_upper()


func show_mob(aegis: String) -> void:
	if not GameDB.monsters.has(aegis) and VisualDB.monster_for(aegis) == null:
		status.text = "unknown monster: " + aegis
		return
	_current = aegis
	if model:
		model.queue_free()
	var mv := VisualDB.monster_for(aegis)
	var data: Dictionary = GameDB.monster(aegis)
	if mv:
		model = load(mv.scene).instantiate()
	else:
		var look := MonsterLook.resolve(aegis, data)
		model = load(String(look.path)).instantiate()
		model.scale = Vector3.ONE * float(look.scale)
	model.scale *= Monster.VISUAL_SCALE
	mob_root.add_child(model)
	model.position = Vector3(0.6, 0, 0)
	Toon.apply(model)
	if mv:
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			(mi as GeometryInstance3D).set_instance_shader_parameter("normal_fix", 1.0)
	if mv and mv.palette.w > 0.0:
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			(mi as GeometryInstance3D).set_instance_shader_parameter("palette", Toon.vec4(mv.palette.x, mv.palette.y, mv.palette.z, mv.palette.w))
	anim = model.find_child("AnimationPlayer", true, false)
	_anim_ob.clear()
	if anim:
		for n in anim.get_animation_list():
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR if n in ["Idle", "Walk"] else Animation.LOOP_NONE
			_anim_ob.add_item(n)
		if anim.has_animation("Idle"):
			anim.play("Idle")
	var h := _height()
	status.text = "%s  |  %s  |  height %.2f m (player 1.70 m)  |  %s%s" % [_label(aegis), "rAthena size %s" % data.get("size", "?"),
		h, "model: " + (mv.scene if mv else "placeholder archetype"), ("  |  hit at %.2f s" % mv.attack_hit) if mv else ""]


func _height() -> float:
	var top := 0.0
	if model == null:
		return 0.0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = (mi as MeshInstance3D).get_aabb()
		var xf: Transform3D = model.global_transform.affine_inverse() * (mi as Node3D).global_transform
		top = maxf(top, (xf * (ab.position + ab.size)).y * model.scale.y)
	return top


## Height ruler behind the models: 0.5 m ticks and the Small / Medium / Large bands.
func _ruler() -> void:
	var root := Node3D.new()
	root.position = Vector3(1.9, 0, -0.6)
	add_child(root)
	for b in BANDS:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, b[2] - b[1], 0.02)
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = b[3]
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m
		mi.position = Vector3(0, (b[1] + b[2]) * 0.5, 0)
		root.add_child(mi)
		var l := Label3D.new()
		l.text = "%s %.1f-%.1f m" % [b[0], b[1], b[2]]
		l.position = Vector3(0.12, b[1] + 0.12, 0)
		l.pixel_size = 0.004
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.outline_size = 8
		root.add_child(l)
	for k in 11:
		var t := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.22 if k % 2 == 0 else 0.14, 0.012, 0.025)
		t.mesh = tm
		t.position = Vector3(0, k * 0.5, 0.01)
		root.add_child(t)


func _shots(specs: Array) -> void:
	await get_tree().create_timer(0.6).timeout
	var k := 0
	for d in specs:
		show_mob(_resolve(d.get("mob", _current)))
		if d.has("anim") and anim and anim.has_animation(d.anim):
			anim.play(d.anim)
		view_preset(d.get("view", "close"), maxf(_height(), 1.7))
		await get_tree().create_timer(float(d.get("t", "0.8"))).timeout
		await save_shot(d.get("name", "monster_%d" % k))
		k += 1
	get_tree().quit()
