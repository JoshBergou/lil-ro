class_name Dyes
## Clothes dyes and costume colours (owner 2026-10-23: "clothes dying should leave some original color
## or alternatively colored accents, instead of just painting the whole mesh"; the Cosmos Shop's colour
## versions of a costume): the dye goes to the model's main colour only, through owner_pbr's dye_*
## uniforms. data/dye_keys.json (tools/pipeline/dye_keys.py) says what that main colour is: a hue
## for colourful models, the greys for grey / black ones. The dyes: PlayerData.CLOTH_DYES.

const DATA := "res://data/dye_keys.json"
const RO3_DATA := "res://ro3_import/gear/dye_keys.json"
static var _keys := {}


## [main hue (colourful) or main shade (grey), 1 colourful / 0 grey] of a model (its .glb path or basename).
static func key_of(model: String) -> Array:
	if _keys.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
		_keys = d.get("models", {}) if d is Dictionary else {}
		# RO3's headgear (personal, git-ignored; tools/pipeline/dye_keys.py)
		var r3 = JSON.parse_string(FileAccess.get_file_as_string(RO3_DATA)) if FileAccess.file_exists(RO3_DATA) else null
		if r3 is Dictionary:
			_keys.merge(r3.get("models", {}), false)
		if _keys.is_empty():
			_keys = {"": [0.0, 0]}
	var k = _keys.get(model.get_file().get_basename(), null)
	return k if k is Array else [0.0, 0]


## Dye `index` (0 = none) on one mesh of a model with `key`, `accent` on its accents (0 = none);
## `paint`: a black costume shown white / silver underneath (its undyed look too).
static func apply(g: GeometryInstance3D, key: Array, index: int, paint := false, accent := 0) -> void:
	var d: Array = PlayerData.CLOTH_DYES[clampi(index, 0, PlayerData.CLOTH_DYES.size() - 1)]
	var on := index > 0
	var acc: Color = d[4]
	# the accents' own dye (0 = none: the main dye's accent tint on pale trims, if any)
	var a: Array = PlayerData.CLOTH_DYES[clampi(accent, 0, PlayerData.CLOTH_DYES.size() - 1)]
	g.set_instance_shader_parameter("dye2", Toon.vec4(float(a[1]), float(a[2]), float(a[3]), 1.0 if accent > 0 else 0.0))
	g.set_instance_shader_parameter("palette", Toon.vec4(0.0, 1.0, 1.0, 0.0))
	g.set_instance_shader_parameter("dye_base", 0.0)
	g.set_instance_shader_parameter("dye_mode", 1.0 if (on or paint or accent > 0) else 0.0)
	g.set_instance_shader_parameter("dye_key", Toon.vec4(float(key[0]), float(key[1]), 0.0, 1.0 if paint else 0.0))
	g.set_instance_shader_parameter("dye", Toon.vec4(float(d[1]), float(d[2]), float(d[3]), 1.0 if on else 0.0))
	g.set_instance_shader_parameter("dye_accent", Toon.vec4(acc.r, acc.g, acc.b, 0.85 if on else 0.0))


## A dye's index by name; "Silver" (a costume's painted white / silver, undyed) is 0.
static func index_of(name: String) -> int:
	for i in PlayerData.CLOTH_DYES.size():
		if String(PlayerData.CLOTH_DYES[i][0]) == name:
			return i
	return 0


static func off(g: GeometryInstance3D) -> void:
	g.set_instance_shader_parameter("dye_mode", 0.0)


## A dye on a worn piece's model (owner 2026-11-17: "costume tailor shall allow player to dye their
## transformed costumes as well"): owner_pbr's dye, its main colour and all its others (accents). A toon-shaded model (RO3's gear)
## wears the owner material while dyed, its toon one again when the dye comes off. `index` 0: none.
static func apply_gear(g: GeometryInstance3D, key: Array, index: int) -> void:
	var mi := g as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	for i in mi.mesh.get_surface_count():
		var orig := mi.mesh.surface_get_material(i)
		var cur := mi.get_active_material(i)
		var pbr := cur is ShaderMaterial and (cur as ShaderMaterial).shader != null and (cur as ShaderMaterial).shader.resource_path.ends_with("owner_pbr.gdshader")
		if orig is StandardMaterial3D and (orig as StandardMaterial3D).normal_texture == null:
			if index > 0 and not pbr:
				mi.set_surface_override_material(i, Toon.to_pbr(orig))
			elif index <= 0 and pbr and bool(Settings.get_value("toon")):
				mi.set_surface_override_material(i, Toon.to_toon(orig))
	if index > 0:
		# the whole piece takes it (owner 2026-11-17: "costume tailor isn't effectively changing the
		# costumes colors when dyeing"): the main colour and, as its accents, every other colour too
		# (the darkest shadows and any skin kept), so a many-coloured headgear reads as dyed
		apply(g, key, index, false, index)
	else:
		off(g)


## A dye on a mount (owner 2026-11-27: "allow player to dye mounts as well"): the model's main colour takes it
## (its coat, its armour, its paintwork), the rest stays as it is (saddle, horns, tyres, chrome). `model` = the
## mount's .glb path; `index` 0 = its own colours. A mount shaded as toon wears the owner material while dyed.
static func apply_mount(root: Node, model: String, index: int) -> void:
	var key := key_of(model)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(i)
			var cur := mi.get_active_material(i)
			var pbr := cur is ShaderMaterial and (cur as ShaderMaterial).shader != null and (cur as ShaderMaterial).shader.resource_path.ends_with("owner_pbr.gdshader")
			if index > 0 and not pbr and orig is StandardMaterial3D:
				if not mi.has_meta("undyed_%d" % i):
					mi.set_meta("undyed_%d" % i, mi.get_surface_override_material(i))
				mi.set_surface_override_material(i, Toon.to_pbr(orig))
			elif index <= 0 and mi.has_meta("undyed_%d" % i):
				mi.set_surface_override_material(i, mi.get_meta("undyed_%d" % i))
				mi.remove_meta("undyed_%d" % i)
		if index > 0:
			apply(mi, key, index)
		else:
			off(mi)
			mi.set_instance_shader_parameter("dye", Toon.vec4(0.0, 1.0, 1.0, 0.0))
