extends ViewerBase
## Dress-up viewer (RND action plan, section 13): pick gender, job outfit, hairstyle, dye,
## headgear (upper / mid / lower), garment and weapon; rotate, zoom and play animations.
## Uses the owner's processed VRoid parts when registered (data/visuals), placeholders
## otherwise; "Source" forces the placeholder for comparison.
##   godot --path game res://scenes/dev/dressup.tscn
##   ... -- --shots="job=Novice/gender=F/dye=3/weapon=Knife/anim=Walk/view=game/name=novice_walk,..."

var cv: CharacterVisual
var look := {"job": "Novice", "gender": "F", "hair_style": 1, "hair_color": 3, "equipment": {}}
var _jobs: Array = []
var _hair_items: Array = []
var _equip: Dictionary = {}      ## slot -> [[label, aegis]]
var _anim_ob: OptionButton
var _hair_ob: OptionButton
var _src := 0


func _ready() -> void:
	setup()
	VisualDB.load_all(true)
	cv = CharacterVisual.new()
	add_child(cv)
	for j in JobMeta.JOBS:
		_jobs.append(j)
	add_option("Gender", ["Female", "Male"], func(i): look.gender = ["F", "M"][i]; _rebuild_hair_list(); _refresh())
	add_option("Job", _jobs.map(func(j): return JobMeta.display(j)), func(i): look.job = _jobs[i]; _refresh(), _jobs.find("Novice"))
	add_option("Source", ["Owner assets (if any)", "Placeholder"], func(i): _src = i; _refresh())
	_hair_ob = add_option("Hairstyle", [], func(i): look.hair_style = _hair_items[i][1]; _refresh())
	var dyes: PackedStringArray = VisualDB.dyes.names if VisualDB.dyes else PackedStringArray(range(PlayerData.HAIR_COLORS.size()).map(str))
	add_option("Dye", Array(dyes), func(i): look.hair_color = i; cv.set_hair_dye(i); _status(), 3)
	_collect_equipment()
	for slot in ["head_top", "head_mid", "head_low", "garment", "weapon", "shield"]:
		var items: Array = _equip[slot]
		var s: String = slot
		add_option({"head_top": "Headgear top", "head_mid": "Headgear mid", "head_low": "Headgear low", "garment": "Garment",
			"weapon": "Weapon", "shield": "Shield"}[slot], items.map(func(x): return x[0]), func(i): _set_equip(s, _equip[s][i][1]))
	_anim_ob = add_option("Animation", [], func(i): cv.play(_anim_ob.get_item_text(i)))
	for v in [["Gameplay camera", "game"], ["Close-up", "close"], ["Face", "face"], ["Back", "back"]]:
		var kind: String = v[1]
		add_button(v[0], func(): view_preset(kind))
	_rebuild_hair_list()
	_refresh()
	view_preset("close")
	var specs := shot_specs()
	if not specs.is_empty():
		_shots.call_deferred(specs)


func _collect_equipment() -> void:
	for slot in ["head_top", "head_mid", "head_low", "garment", "weapon", "shield"]:
		_equip[slot] = [["(none)", ""]]
	for ev in VisualDB.equipment.values():
		for slot in ev.slots:
			if _equip.has(slot):
				_equip[slot].append(["%s (owner)" % ev.aegis, ev.aegis])
	# one placeholder per weapon type, so every grip can be checked
	var seen := {}
	for aegis in GameDB.items:
		var it: Dictionary = GameDB.items[aegis]
		var t := String(it.get("subtype", ""))
		if it.get("type", "") == "weapon" and t != "" and not seen.has(t) and GameDB.WEAPON_MODELS.has(t):
			seen[t] = true
			if not VisualDB.by_aegis.has(aegis):
				_equip["weapon"].append(["%s [%s] (placeholder)" % [it.get("name", aegis), t], aegis])


func _rebuild_hair_list() -> void:
	_hair_items.clear()
	_hair_ob.clear()
	for h in VisualDB.hair.values():
		if h.gender == look.gender:
			_hair_items.append(["%02d (owner)" % h.style, h.style])
	for i in PlayerData.HAIR_STYLES.size():
		_hair_items.append(["%s (placeholder)" % PlayerData.HAIR_STYLES[i], PlayerData.HAIR_STYLES[i]])
	for it in _hair_items:
		_hair_ob.add_item(it[0])
	look.hair_style = _hair_items[0][1]


func _set_equip(slot: String, aegis: String) -> void:
	var eq: Dictionary = look.equipment
	if aegis == "":
		eq.erase(slot)
	else:
		eq[slot] = aegis
	_refresh()


func _refresh() -> void:
	look["placeholder"] = _src == 1
	cv.apply(look)
	var cur: String = cv.anim.current_animation if cv.anim else ""
	_anim_ob.clear()
	if cv.anim:
		var names := cv.anim.get_animation_list()
		for n in names:
			_anim_ob.add_item(n)
		var i := Array(names).find(cur if cur != "" else "Idle")
		if i >= 0:
			_anim_ob.select(i)
	_status()


func _status() -> void:
	var tris := 0
	for mi in cv.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m:
			for s in m.get_surface_count():
				var a := m.surface_get_arrays(s)
				tris += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
	var src := "OWNER VRoid parts (face + hair + outfit on the shared skeleton)" if cv.modular else "PLACEHOLDER model (code-generated)"
	var hair: String = str(look.hair_style)
	status.text = "%s %s  |  %s\nhair %s, dye %s  |  %d triangles  |  sockets: %s" % [JobMeta.display(look.job), look.gender, src, hair,
		look.hair_color, tris, ", ".join(cv.sockets.keys()) if cv.modular else "bone attachments"]


func _shots(specs: Array) -> void:
	await get_tree().create_timer(0.6).timeout
	var k := 0
	for d in specs:
		if d.has("toon"):
			Settings.values["toon"] = String(d.toon) == "1"
		look.gender = d.get("gender", look.gender)
		look.job = d.get("job", look.job)
		_src = 1 if d.get("src", "owner") == "placeholder" else 0
		if d.has("hair"):
			look.hair_style = int(d.hair) if String(d.hair).is_valid_int() else d.hair
		if d.has("dye"):
			look.hair_color = int(d.dye)
		var eq := {}
		for slot in ["head_top", "head_mid", "head_low", "garment", "weapon", "shield"]:
			if d.has(slot):
				eq[slot] = d[slot]
		look.equipment = eq
		_refresh()
		cv.set_hair_dye(int(look.hair_color))
		if d.has("anim"):
			cv.play(d.anim, 0.0)
		if d.get("rest", "0") == "1" and cv.anim:
			cv.anim.stop()
			for sk in cv.find_children("*", "Skeleton3D", true, false):
				(sk as Skeleton3D).reset_bone_poses()
		if d.get("noshadow", "0") == "1":
			for l in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
				(l as DirectionalLight3D).shadow_enabled = false
		if d.get("nopost", "0") == "1":
			for c in get_children():
				if c is PostFX:
					c.queue_free()
		if d.get("nocull", "0") == "1":
			for mi in cv.find_children("*", "MeshInstance3D", true, false):
				for si in (mi as MeshInstance3D).mesh.get_surface_count():
					var m = (mi as MeshInstance3D).get_active_material(si)
					if m is StandardMaterial3D:
						m = m.duplicate()
						m.cull_mode = BaseMaterial3D.CULL_DISABLED
						(mi as MeshInstance3D).set_surface_override_material(si, m)
		if d.get("unshaded", "0") == "1":    # debug: texture only, no lighting
			for mi in cv.find_children("*", "MeshInstance3D", true, false):
				for si in (mi as MeshInstance3D).mesh.get_surface_count():
					var m = (mi as MeshInstance3D).get_active_material(si)
					if m is StandardMaterial3D:
						m = m.duplicate()
						m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
						(mi as MeshInstance3D).set_surface_override_material(si, m)
		view_preset(d.get("view", "close"))
		if d.has("yaw"):
			yaw = float(d.yaw)
			update_camera()
		await get_tree().create_timer(float(d.get("t", "0.8"))).timeout
		if d.has("seek") and cv.anim:     # freeze a given moment of the clip
			cv.anim.seek(float(d.seek), true)
			cv.anim.pause()
			await get_tree().process_frame
		await save_shot(d.get("name", "dressup_%d" % k))
		k += 1
	get_tree().quit()
