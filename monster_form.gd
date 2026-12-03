class_name MonsterForm
extends Node3D
## The player turned into a monster for a while (owner 2026-11-17: "make items like the one attached
## actually transform player into the effect monster and activate bonuses": rAthena's active_transform,
## Smokey's Transformation Leaf and the others, tools/pipeline/transform_items.py). The monster's own model
## (as in the field: the owner's / RO3's / a relative's, else its client sprite) stands in for the
## character: it turns with them, walks when they move and strikes when they attack. The bonuses are the
## item's autobonus, running alongside (PlayerData.add_temp_gear). Player.transform_into / end_transform.

var mob := ""
var player: Node3D

## Monsters some gear turns its wearer into that this game has no model for: another monster's look
## stands in (owner 2026-11-17: "create sprite transformations for these based on Alice, White Eddga and
## any robot in game for YSF01"), its colours shifted where asked [hue, saturation x, value x].
const STAND_INS := {
	"CELINE_KIMI": {"name": "Celine Kimi", "look": "ALICE"},
	"KING_TIGER": {"name": "King Tiger", "look": "EDDGA", "palette": [0.0, 0.08, 1.45]},     # a white Eddga
	"YSF01": {"name": "YSF01", "look": "VENATU"},
}


static func exists(id: String) -> bool:
	return STAND_INS.has(id) or GameDB.monsters.has(id)


static func display_name(id: String) -> String:
	return I18n.text(String(STAND_INS[id].name)) if STAND_INS.has(id) else String(GameDB.monster(id).get("name", id))
var _model: Node3D
var _anim: AnimationPlayer
var _striking := 0.0


func _ready() -> void:
	var look := String(STAND_INS[mob].look) if STAND_INS.has(mob) else mob
	var vis := VisualDB.monster_for(look)
	var path := Monster.model_path(look)
	if path == "" and MonsterSprite.has(look):
		_model = MonsterSprite.make(look, Monster.sprite_px_m())
	else:
		_model = load(path if path != "" else String(MonsterLook.resolve(look, GameDB.monster(look)).path)).instantiate()
		_model.scale = Vector3.ONE * Monster.VISUAL_SCALE * Game.CHAR_SCALE * (vis.scale_mult if vis else 1.0)
		var ratio := Monster.rel_height(look)
		var s := Monster.ro_scale(_model, ratio) if ratio > 0.0 else 0.0
		if s > 0.0:
			_model.scale = Vector3.ONE * s
	add_child(_model)
	Toon.apply(_model)
	var pal: Array = STAND_INS.get(mob, {}).get("palette", [])
	if not pal.is_empty():
		for mi in _model.find_children("*", "MeshInstance3D", true, false):
			(mi as GeometryInstance3D).set_instance_shader_parameter("palette", Toon.vec4(float(pal[0]), float(pal[1]), float(pal[2]), 1.0))
	elif vis and vis.palette.w > 0.0:
		for mi in _model.find_children("*", "MeshInstance3D", true, false):
			(mi as GeometryInstance3D).set_instance_shader_parameter("palette", Toon.vec4(vis.palette.x, vis.palette.y, vis.palette.z, vis.palette.w))
	_anim = _model.find_child("AnimationPlayer", true, false)
	for n in ["Idle", "Walk", "Run"]:
		if _anim and _anim.has_animation(n):
			_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	if _anim and _anim.has_animation("Idle"):
		_anim.play("Idle")


## A strike: the monster's attack plays once.
func strike() -> void:
	if _anim and _anim.has_animation("Attack"):
		_anim.play("Attack", 0.05)
		_striking = _anim.get_animation("Attack").length


func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var vis_node: Node3D = player.get("visual")
	if vis_node:
		_model.rotation.y = vis_node.rotation.y
	_striking = maxf(0.0, _striking - delta)
	if _anim and _striking <= 0.0:
		var v: Vector3 = player.get("velocity") if player.get("velocity") != null else Vector3.ZERO
		var moving := Vector2(v.x, v.z).length() > 0.2
		var want := "Idle"
		if moving:
			want = "Run" if _anim.has_animation("Run") and Vector2(v.x, v.z).length() > 6.0 * Game.CHAR_SCALE else "Walk"
		if _anim.has_animation(want) and _anim.current_animation != want:
			_anim.play(want, 0.2)
