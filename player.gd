class_name Player
extends CharacterBody3D
## Movement: WASD (camera-relative) or click/hold on ground tiles (path-finding, RO style).
## Mouse: right-drag rotates the camera, double right-click resets it, wheel zooms,
## left-click attacks monsters, talks to NPCs, picks up items or walks to a tile.
## Hotkeys: 1-9 and Shift+1-9 bars (skills or items), Q / E quick consumable-or-gear slots.

const GRAVITY := 20.0
const TURN_SPEED := 12.0
const TALK_RANGE := 2.4
const PICKUP_RANGE := 1.2
const CELL := 1.0
const CLICK_MASK := 1 | 4 | 8 | 16
const CAMERA_MASK := 64          ## houses and walls only (RoProps camera blockers); see _place_camera
const DEFAULT_PITCH := -30.0
const RESET_PITCH := -3.0      ## double right-click: level view from the head, looking ahead
const RESET_ZOOM := 5.5
const DEFAULT_ZOOM := 7.0
const MIN_ZOOM := 2.2
const MAX_ZOOM := 22.0
## The original client's camera (roBrowser Renderer.js / Camera.js), in our metres (1 cell = 0.7 m):
## 15 deg vertical field of view, looking down 60 deg, yaw 0 (north up), distance (50 + zoom) / 2 cells
## with zoom 50 by default and 2..150 (26..100 cells). Double right-click returns to exactly this.
const RO_FOV := 35.0          ## owner reference screenshot (2026-10-16)
const RO_PITCH := -50.0
const RO_ZOOM := 23.0
const RO_MIN_ZOOM := 3.5          ## owner: get really close
const RO_MAX_ZOOM := 50.0
const CLOSEUP := 5.0             ## a camera nearer than this is a close-up: far blur, HP / SP bars over the head
var ro_view := false

signal cast_progress(skill_name: String, ratio: float)  ## ratio < 0 hides the cast bar

var visual: CharacterVisual
var target: Node3D = null
var dead := false
var sitting := false
const BABY_SCALE := 0.78       ## baby classes: a smaller body (RO's baby sprites)
var hidden_mode := false
var cloak_lv := 0       ## Cloaking level while cloaked (0 = Hiding): Cloaking walks faster per level

var _cam_pivot: Node3D
var _spring: SpringArm3D
var camera: Camera3D
var _cam_dist := DEFAULT_ZOOM
var _yaw := 0.0
var _pitch := DEFAULT_PITCH
var _zoom := DEFAULT_ZOOM
var _rotating := false
var _rmb_down := false            ## right button held (a drag turns the camera)
var _rmb_screen := Vector2i.ZERO  ## where the pointer was, in window pixels
var _cam_tween: Tween

var _hover: Dictionary = {}
var _pending_click := false
var _lmb_held := false
var _hold_t := 0.0
var _ground_goal := Vector3.INF
var _path := PackedVector3Array()
var _path_i := 0
var _path_goal := Vector3.INF
var _path_t := 0.0
var _cell_cursor: Node3D
var _dest_marker: MeshInstance3D

var _attack_cd := 0.0
var _skill_delay := 0.0
var _skill_delay_total := 0.0        ## the after-cast delay as it began (the skill bar's sweep)
## Skills' own cooldowns (rAthena skill_db Cooldown: Endure 10 s, Venom Splasher, Soul Burn, Blood Howling...):
## id -> [seconds left, seconds in all]. They were in the data and never applied (2026-11-29, with the skill bar's
## cooldown display, owner: "show a visual cooldown on skills when applicable, like showing the timer on the
## skill bar").
var skill_cd := {}
var item_cd := {}                    ## an item's own use delay: id -> [seconds left, seconds in all] (GameDB.ITEM_DELAY)
var _action_lock := 0.0
var _absorb := {}          ## Safety Wall / Pneuma / Cicada Skin Shed / Mirror Image: hits left
var coins := 0             ## Gunslinger coins (Flip the Coin; Fling throws them)
var spheres := 0           ## Monk spirit spheres
var last_skill := ""       ## for Encore
var last_song := ""        ## the last song or dance (Encore repeats it)
var song := {}             ## the performance under way: {"id", "lv", "until", "at" (an ensemble's fixed spot)}
var _hp_regen_t := 0.0
var _sp_regen_t := 0.0
var _skill_regen_t := 0.0
var _interacting := false
var _pending_skill := ""
var _casting := ""
var _cast_t := 0.0
var _cast_total := 0.0
var _cast_target: Node3D = null
var _ground_point := Vector3.INF
var _kyrie_hits := 0
var _kyrie_hp := 0
var _save_t := 0.0
var _rmb_last := -10.0
var _rmb_moved := 0.0
var _targeting := ""               ## skill waiting for a click on a target / the ground
var _ground_ring: MeshInstance3D
var _air_jumps := 0
## Auto-run: hold Run (Shift) for AUTORUN_HOLD seconds.
const AUTORUN_HOLD := 3.0
var autorun := false
var _autorun_dir := Vector3.ZERO     ## world direction for the mouse version (zero = camera forward)
var _autorun_hold := 0.0
var _autorun_armed := false
var _autorun_clicked := false
var _lmb_down_ms := 0                   ## when the left button went down (a short click vs a hold)
const CLICK_MS := 250                    ## shorter than this is a click, not a hold
var _autorun_fight := false            ## auto-running and fighting a target          ## auto-run is heading for a clicked spot          ## the keys that started it were released
var _double_jump_cd := 0.0
var mounted := false
var _mount: Node3D
var _exhaust: Array = []              ## a mount's exhaust smoke emitters (mounts.json "exhaust")
var _mount_anim: AnimationPlayer
const JUMP_VELOCITY := 6.2
const SADDLE_HEIGHT := 0.22
const DOUBLE_JUMP_COOLDOWN := [99.0, 4.0, 2.0, 0.0]


func _init() -> void:
	collision_layer = 2
	collision_mask = 1 | 8 | 32
	floor_snap_length = 0.4
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = Game.WALK_RADIUS      # fits a one-cell passage (RO moves on the cell grid)
	capsule.height = 1.7 * Game.CHAR_SCALE
	shape.shape = capsule
	shape.position.y = 0.775 * Game.CHAR_SCALE
	add_child(shape)


func _ready() -> void:
	# the mount and its summon glow are ready before the first summon (it froze the screen ~1 s:
	# a synchronous model load plus the effect's first shader compile)
	ResourceLoader.load_threaded_request(AssetPaths.mount(MOUNT))
	_warm_mount_fx.call_deferred()
	_prepare_my_mounts.call_deferred()
	visual = CharacterVisual.new()
	add_child(visual)
	ContactShadow.attach(self, 0.4 * Game.CHAR_SCALE, visual)
	refresh_look()
	_build_camera()
	_build_markers()
	PlayerData.inventory_changed.connect(refresh_look)
	PlayerData.job_changed.connect(func(_j): refresh_look())
	PlayerData.changed.connect(func(): if form() != _form: refresh_look())


## Autotests (and later class tuning) can show a fixed model whatever the job: "Novice" = the
## owner's stable base model.
static var look_job_override := ""   ## static: survives re-entering the world


var pointer_at := Vector2.INF   ## tests: where the pointer is taken to be (a background window's mouse can't be moved)
var _tag: NameTag             ## RO: your name / party / guild below you while the mouse is over you


## The guild name under the player's own name (RO shows it under the character).
func refresh_guild_tag() -> void:
	if _tag == null:
		_tag = NameTag.new()
		add_child(_tag)
	_tag.set_info(PlayerData.char_name, Party.party_name if Party.active() else "", Guild.guild_name if Guild.active() else "",
		Guild.master_title if Guild.active() else "", Guild.emblem_texture())


## Own chat room balloon clicked: show the room.
func balloon_pressed() -> void:
	Game.main.ui.chat_room.open_room(self)


var _cart_node: Node3D
var _cart_look := 0                    ## which of the five carts is out (0: none)
var _falcon_node: Node3D
var _companion_anims: Array = []       ## [AnimationPlayer, still clip, moving clip] per animated companion
var _falcon_y := 0.0

## Rented companions (Rental Master). RO3's models stand in (owner 2026-11-13: "swap them"): the cart
## in RO's five looks by base level (1-40, 41-65, 66-80, 81-90, 91+), its wheels turning while you move,
## and the falcon flying over your shoulder. They're Gravity's art in the git-ignored
## ro3_import/companions (~/Projects/ro3-models/tools/pendants.py), never shipped. The owner's own
## assets/props/companions/<cart1..cart5|falcon>.glb win: placed as exported, origin at the player's
## feet, +Z the way the player faces. With neither, simple primitives (ASSET_REQUESTS.md).
const COMPANION_OWN := "res://assets/props/companions/%s.glb"
const COMPANION_RO3 := "res://ro3_import/companions/%s.glb"
## (owner 2026-11-29, with a picture of the merchants' carts: "reduce the carts sizes, look disproportional to the
## character's body": at 0.8 a cart was as long as its merchant is tall. The falcon has its own factor.)
const RO3_COMPANION_K := 0.56          ## RO3 units -> the character's, for the carts
const RO3_FALCON_K := 0.38             ## RO3's falcon spans 2.8: a hawk's size beside our characters
const RO3_CART_REACH := [1.20, 1.52, 1.27, 1.20, 0.91]   ## how far each RO3 cart's handles reach forward


## RO's cart look for a base level.
static func cart_look(level: int) -> int:
	return 1 if level <= 40 else (2 if level <= 65 else (3 if level <= 80 else (4 if level <= 90 else 5)))


## A cart standing behind someone who is not the player: a town's selling merchant (owner 2026-11-29: "selling
## merchant bots in town shall use carts and have random cart skins"). The same five carts, placed as the
## player's own; `look` 1..5. null when no cart model is there (no primitives for a crowd).
static func cart_prop(look: int) -> Node3D:
	look = clampi(look, 1, 5)
	var model := "cart%d" % look
	for path in [COMPANION_OWN % model, COMPANION_RO3 % model]:
		var inst: Node3D = null
		if ResourceLoader.exists(path):
			inst = (load(path) as PackedScene).instantiate() as Node3D
		elif FileAccess.file_exists(path):
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			if doc.append_from_file(ProjectSettings.globalize_path(path), st) == OK:
				inst = doc.generate_scene(st) as Node3D
		if inst == null:
			continue
		var n := Node3D.new()
		n.name = "Cart"
		n.set_meta("cart_look", look)
		n.add_child(inst)
		Toon.apply(inst)
		var players := inst.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty() and (players[0] as AnimationPlayer).has_animation("Idle"):
			(players[0] as AnimationPlayer).play("Idle")
		for gi in inst.find_children("*", "GeometryInstance3D", true, false):
			(gi as GeometryInstance3D).visibility_range_end = 75.0
		if path.begins_with("res://ro3_import/"):
			n.scale = Vector3.ONE * RO3_COMPANION_K
			n.position = Vector3(0, 0, -float(RO3_CART_REACH[look - 1]) * RO3_COMPANION_K - 0.12)
		return n
	return null


func refresh_companions() -> void:
	var want := (CartPicker.chosen() if CartPicker.allowed(CartPicker.chosen()) else cart_look(PlayerData.base_level)) if PlayerData.cart else 0
	if _cart_node and want != _cart_look:
		_drop_companion(_cart_node)
		_cart_node = null
	if want > 0 and _cart_node == null:
		_cart_node = _companion("cart%d" % want)
		if _cart_node == null:
			_cart_node = _placeholder_cart()
		elif _cart_node.has_meta("ro3"):
			_cart_node.scale = Vector3.ONE * RO3_COMPANION_K
			_cart_node.position = Vector3(0, 0, -float(RO3_CART_REACH[want - 1]) * RO3_COMPANION_K - 0.12)
		visual.add_child(_cart_node)
	_cart_look = want if _cart_node else 0
	if PlayerData.falcon and _falcon_node == null:
		_falcon_node = _companion("falcon", "Idle")
		if _falcon_node == null:
			_falcon_node = _placeholder_falcon()
		elif _falcon_node.has_meta("ro3"):
			_falcon_node.scale = Vector3.ONE * RO3_FALCON_K
			_falcon_node.position = Vector3(-0.38, 1.92, -0.12)    # hovering just above the right shoulder
		_falcon_y = _falcon_node.position.y
		visual.add_child(_falcon_node)
		# it flies on its own in the world (owner 2026-11-15: "make it stay a little freer around
		# player, instead of staying in place at all times"): _falcon_fly places it every frame
		_falcon_perch = _falcon_node.position
		_falcon_k = _falcon_node.scale.x
		_falcon_node.top_level = true
		_falcon_pos = visual.global_transform * _falcon_perch
		_falcon_vel = Vector3.ZERO
		_falcon_mode = "perch"
		_falcon_t = randf_range(3.0, 6.0)
		_falcon_ap = null
		for a in _companion_anims:
			if is_instance_valid(a[0]) and _falcon_node.is_ancestor_of(a[0]):
				_falcon_ap = a[0]
	elif not PlayerData.falcon and _falcon_node:
		_drop_companion(_falcon_node)
		_falcon_node = null


## A companion model (the owner's, else RO3's) with its clips looping; null when there's none. RO3's
## carry the "ro3" meta (their own units and pivot). A fresh RO3 export loads before Godot imports it.
func _companion(model: String, moving_clip := "Walk") -> Node3D:
	var inst: Node3D = null
	var ro3 := false
	for path in [COMPANION_OWN % model, COMPANION_RO3 % model]:
		if ResourceLoader.exists(path):
			inst = (load(path) as PackedScene).instantiate() as Node3D
		elif FileAccess.file_exists(path):
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			if doc.append_from_file(ProjectSettings.globalize_path(path), st) == OK:
				inst = doc.generate_scene(st) as Node3D
		if inst:
			ro3 = path.begins_with("res://ro3_import/")
			break
	if inst == null:
		return null
	var n := Node3D.new()
	n.name = model
	if ro3:
		n.set_meta("ro3", true)
	n.add_child(inst)
	Toon.apply(inst)
	var players := inst.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var ap := players[0] as AnimationPlayer
		for clip in ap.get_animation_list():
			ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		if ap.has_animation("Idle"):
			ap.play("Idle")
		_companion_anims.append([ap, "Idle", moving_clip if ap.has_animation(moving_clip) else "Idle"])
	return n


func _drop_companion(n: Node3D) -> void:
	_companion_anims = _companion_anims.filter(func(a): return is_instance_valid(a[0]) and not n.is_ancestor_of(a[0]))
	n.queue_free()


## Every frame: the cart's wheels roll while the player moves; the falcon bobs as it flies; a level-up
## into the next bracket brings out the next cart.
func _tick_companions() -> void:
	if _cart_node == null and _falcon_node == null:
		return
	if _cart_look > 0 and cart_look(PlayerData.base_level) != _cart_look:
		refresh_companions()
	var moving := Vector2(velocity.x, velocity.z).length() > 0.3 and not dead
	for a in _companion_anims:
		var ap := a[0] as AnimationPlayer
		if not is_instance_valid(ap) or (ap == _falcon_ap and _falcon_mode == "strike"):
			continue
		var clip := String(a[2] if moving else a[1])
		if ap.current_animation != clip and ap.has_animation(clip):
			ap.play(clip, 0.2)
	if _falcon_node:
		_falcon_fly(get_process_delta_time())


## The falcon (owner 2026-11-15): it sits above the shoulder a while, then flies rounds about its
## hunter, lagging as the hunter runs, and comes back; Blitz Beat (cast or its own) sends it onto
## the prey and back. World space: the node is top level.
var _falcon_perch := Vector3.ZERO      ## its seat above the shoulder (the visual's space)
var _falcon_k := 1.0                   ## its own scale under the visual's
var _falcon_pos := Vector3.ZERO
var _falcon_vel := Vector3.ZERO
var _falcon_mode := "perch"            ## perch / roam / strike / back
var _falcon_t := 0.0                   ## seconds left in this mode (or at this waypoint)
var _falcon_goal := Vector3.ZERO       ## roam: the waypoint's offset from the hunter (world axes)
var _falcon_rounds := 0
var _falcon_prey: Node3D
var _falcon_ap: AnimationPlayer


func _falcon_fly(delta: float) -> void:
	if delta <= 0.0 or not is_instance_valid(_falcon_node):
		return
	var ks := float(Game.CHAR_SCALE)
	var home := visual.global_transform * (_falcon_perch + Vector3(0, sin(Time.get_ticks_msec() * 0.0025) * 0.05, 0))
	if _falcon_pos.distance_to(home) > 14.0 * ks:            # (a warp: it is already there)
		_falcon_pos = home
		_falcon_vel = Vector3.ZERO
		_falcon_mode = "perch"
	_falcon_t -= delta
	var goal := home
	var top := 7.0 * ks
	match _falcon_mode:
		"perch":
			if _falcon_t <= 0.0 and not dead and not mounted:
				_falcon_mode = "roam"
				_falcon_rounds = randi_range(2, 4)
				_falcon_t = 0.0
		"roam":
			if _falcon_t <= 0.0:
				if _falcon_rounds <= 0:
					_falcon_mode = "back"
				else:
					_falcon_rounds -= 1
					var a := randf() * TAU
					_falcon_goal = Vector3(cos(a), 0.0, sin(a)) * randf_range(1.1, 2.3) + Vector3(0, randf_range(1.9, 2.9), 0)
					_falcon_t = randf_range(1.4, 2.6)
			goal = global_position + _falcon_goal * ks
			top = 4.5 * ks
		"strike":
			if is_instance_valid(_falcon_prey) and _falcon_t > 0.0:
				goal = (_falcon_prey as Node3D).global_position + Vector3(0, 0.9 * ks, 0)
				if _falcon_prey.has_method("aim_point"):
					goal = _falcon_prey.aim_point() + Vector3(0, 0.25 * ks, 0)
				top = 16.0 * ks
			else:
				_falcon_mode = "back"
		"back":
			if _falcon_pos.distance_to(home) < 0.08 * ks:
				_falcon_mode = "perch"
				_falcon_t = randf_range(4.0, 9.0)
	var to := goal - _falcon_pos
	var want := to * 3.2
	if want.length() > top:
		want = want.normalized() * top
	_falcon_vel = _falcon_vel.lerp(want, 1.0 - exp(-delta * 6.0))
	_falcon_pos += _falcon_vel * delta
	if _falcon_mode == "perch":
		_falcon_pos = _falcon_pos.lerp(home, 1.0 - exp(-delta * 8.0))     # (it settles exactly on its seat)
	var sc := visual.global_basis.get_scale().x * _falcon_k
	var face := visual.global_basis.z
	var flat := Vector3(_falcon_vel.x, 0.0, _falcon_vel.z)
	if flat.length() > 0.4 * ks and _falcon_mode != "perch":
		face = flat.normalized()
	elif _falcon_mode == "strike" and is_instance_valid(_falcon_prey):
		face = Vector3(to.x, 0.0, to.z).normalized() if Vector3(to.x, 0.0, to.z).length() > 0.01 else face
	_falcon_node.global_transform = Transform3D(Basis.looking_at(face, Vector3.UP, true).scaled(Vector3.ONE * sc), _falcon_pos)


## Blitz Beat's swoop: the falcon dives onto the prey, strikes and comes back.
func falcon_strike(prey: Node3D) -> void:
	if not is_instance_valid(_falcon_node) or not is_instance_valid(prey):
		return
	_falcon_prey = prey
	_falcon_mode = "strike"
	_falcon_t = 0.9
	if _falcon_ap and _falcon_ap.has_animation("Attack"):
		_falcon_ap.play("Attack", 0.1)


## The falcon strikes on its own (rAthena skill_additional_effect): a landed shot from a bow, (LUK x
## 10 / 3 + 1) in 1000, Blitz Beat at the level the job level allows ((Job Lv + 9) / 10), no SP and
## no cast; its damage is shared among the monsters it hits (pre-renewal auto Blitz).
var auto_blitzes := 0                  ## how many times the falcon has struck on its own (tests)


func auto_blitz(mon: Node3D, lv: int) -> void:
	auto_blitzes += 1
	falcon_strike(mon)
	set_meta("auto_blitz", true)
	SkillEngine.execute(self, "HT_BLITZBEAT", lv, mon)
	remove_meta("auto_blitz")


func _placeholder_cart() -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(0, 0, -0.85)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.38, 0.22)
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.35, 0.7)
	box.mesh = bm
	box.material_override = wood
	box.position.y = 0.4
	n.add_child(box)
	for sx in [-0.34, 0.34]:
		var w := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.2
		cm.bottom_radius = 0.2
		cm.height = 0.06
		w.mesh = cm
		w.material_override = wood
		w.rotation_degrees.z = 90.0
		w.position = Vector3(sx, 0.2, 0)
		n.add_child(w)
	return n


func _placeholder_falcon() -> Node3D:
	var n := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.09
	s.height = 0.16
	n.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.45, 0.32, 0.2)
	n.material_override = m
	n.position = Vector3(-0.18, 1.48, 0.0)
	return n


## The Druid's shapeshifts (owner 2026-10-24: "Add the transformations models for werewolf and
## wereraptor"): while one lasts the player is that beast, without gear, hair or costumes.
const FORMS := {"SC_WEREWOLF": "Werewolf", "SC_WERERAPTOR": "Wereraptor"}
var _form := ""


func form() -> String:
	for sc in FORMS:
		if Buffs.has(PlayerData.buffs, sc):
			return FORMS[sc]
	return ""


func refresh_look() -> void:
	visual.scale = Vector3.ONE * Game.CHAR_SCALE * (BABY_SCALE if JobMeta.small_body(PlayerData.job) else 1.0)
	_form = form()
	Net.profile_changed.call_deferred()     # friends online see the new look
	if _form != "" and (VisualDB.outfit(_form, "M") != null or JobMeta.info(_form).has("ro3_body")):
		visual.apply(net_look())
		_fit_stature()
		refresh_companions()
		refresh_guild_tag()
		return
	visual.apply(net_look())
	_fit_stature()
	refresh_companions()
	refresh_guild_tag()
	# Alt+Q shows the same look live (stylist, dyes, costumes)
	if Game.main and Game.main.ui and Game.main.ui.equipment.visible:
		Game.main.ui.equipment._refresh()


## A beast body (the Doram's cat) stands lower than a human: what it says floats over its own ears.
func _fit_stature() -> void:
	if visual.beast_top > 0.0:
		set_meta("balloon_height", (visual.beast_top + 0.3) * visual.scale.y)
	elif has_meta("balloon_height"):
		remove_meta("balloon_height")


## The look as CharacterVisual.apply takes it: a form's body, else job, hair, dyes and gear ids (what
## friends online get to show this character).
func net_look() -> Dictionary:
	if _form != "" and (VisualDB.outfit(_form, "M") != null or JobMeta.info(_form).has("ro3_body")):
		# (a Doram's fur and scarf ride on its hair and cloth colours; its cat wears the costumes it
		# has on, owner 2026-11-11, while a Druid's beast forms wear nothing)
		var worn := {}
		if JobMeta.info(_form).has("ro3_body"):
			var ids := PlayerData.equipment_ids()
			for slot in ids:
				if String(slot).begins_with("costume_"):
					worn[slot] = ids[slot]
		return {"job": _form, "gender": PlayerData.gender if not worn.is_empty() else "M", "form": _form, "equipment": worn,
			"hair_color": PlayerData.hair_color, "cloth_color": PlayerData.cloth_color, "dyes": PlayerData.equipment_dyes()}
	return {"job": look_job_override if look_job_override != "" else PlayerData.job, "gender": PlayerData.gender, "hair_style": PlayerData.hair_style,
		"hair_color": PlayerData.hair_color, "face": PlayerData.face, "cloth_color": PlayerData.cloth_color, "cloth_accent": PlayerData.cloth_accent,
		"equipment": PlayerData.equipment_ids(), "dyes": PlayerData.equipment_dyes()}


## Current walking speed including mount and dash (mercenaries match it).
func current_speed() -> float:
	return float(PlayerData.st.get("move_speed", 4.6)) * speed_mult(Input.is_action_pressed("dash"))


func is_alive() -> bool:
	return not dead


func is_hidden() -> bool:
	return hidden_mode or playing_dead


# ------------------------------------------------------------------ unit API (SkillEngine / monsters)

## Where every number over the character appears (damage, heals, Miss): one spot over the head.
func number_anchor() -> Vector3:
	return global_position + Vector3(0, 1.9 * visual.scale.y / Game.CHAR_SCALE * visual.stature(), 0)      # (babies, Dorams: lower)


## Double Attack's level for this blow (5% a level): the Thief's own skill with a dagger (RO), and the one gear
## grants (the Snake Head Hat, Nagan, the Chick Hat, the Black Dragon Hat, the Sidewinder Card, the Thief
## Manual) with any weapon, bows included (owner 2026-11-17: "snake head hat is not applying double attack
## to bow attacks, it shall apply to all").
func double_attack_level() -> int:
	var lv := int(PlayerData.granted_skills.get("TF_DOUBLE", 0))
	if String(PlayerData.st.get("weapon_type", "")) == "Dagger":
		lv = maxi(lv, PlayerData.skill_level("TF_DOUBLE"))
	return lv


func fighter() -> Dictionary:
	var f := Combat.unit_fighter(PlayerData.st, PlayerData.base_level, PlayerData.bonus2)
	f["flags"] = PlayerData.gear_flags
	if Buffs.has(PlayerData.buffs, "SC_WEAPONPERFECTION") and not PlayerData.gear_flags.has("NoSizeFix"):
		# Weapon Perfection: no size penalty at all (rAthena battle.cpp: BDMG_NOSIZE)
		var fl: Dictionary = PlayerData.gear_flags.duplicate()
		fl["NoSizeFix"] = 1
		f["flags"] = fl
	# the Sage's fields underfoot: attacks of the field's element hit 10 / 14 / 17 / 19 / 20% harder
	for fe in [["SC_VOLCANO", "Fire"], ["SC_DELUGE", "Water"], ["SC_VIOLENTGALE", "Wind"]]:
		var fld := SkillEngine.field_at(global_position, String(fe[0]))
		if fld != null:
			f["ele_dmg"] = {String(fe[1]): [10, 14, 17, 19, 20][clampi(int(fld.get_meta("lv", 1)) - 1, 0, 4)]}
			# ...and its own gift on armour of that element: ATK +10 a level, flee +3 a level
			if String(f.get("def_element", "Neutral")) == String(fe[1]) or String(PlayerData.gear_flags.get("DefEle", "")) == String(fe[1]):
				if String(fe[0]) == "SC_VOLCANO":
					f["batk"] = int(f.get("batk", 0)) + 10 * int(fld.get_meta("lv", 1))
				elif String(fe[0]) == "SC_VIOLENTGALE":
					f["flee"] = int(f.get("flee", 0)) + 3 * int(fld.get_meta("lv", 1))
	if "spheres" in self and int(get("spheres")) > 0:       # each spirit sphere: +3 ATK that DEF does not touch
		f["mastery"] = int(f.get("mastery", 0)) + 3 * int(get("spheres"))
	if PlayerData.gear_flags.has("DefEle"):       # Angeling / Ghostring... armour cards
		f["def_element"] = String(PlayerData.gear_flags.DefEle)
	if Buffs.has(PlayerData.buffs, "SC_BENEDICTIO"):     # Holy armour (Benedictio, the Holy Element Scroll): it did nothing before 2026-11-29
		f["def_element"] = "Holy"
	if Buffs.has(PlayerData.buffs, "SC_ELEMENTALCHANGE"):     # Psychic Armor: the armour's element for a while
		var v: Array = PlayerData.buffs.SC_ELEMENTALCHANGE.get("vals", [])
		if v.size() >= 2 and v[1] is String:
			f["def_element"] = String(v[1])
	return f


func heal_unit(amount: int) -> void:
	Sound.play("heal", 0.0)
	PlayerData.heal(amount)
	Fx.damage_number(self, number_anchor(), "+%d" % amount, Color(0.5, 1.0, 0.5))


func add_buff(sc: String, value: int, seconds: float, sound := true, vals: Array = []) -> void:
	Buffs.apply(PlayerData.buffs, sc, value, seconds, vals)
	if sound:
		Sound.play_buff(sc)
	if sc == "SC_TUNAPARTY":            # the Doram's fishy shield: damage worth a share of max HP
		_tuna_hp = PlayerData.max_hp() * value * 5 / 100
	if sc == "SC_GROOMING":             # Grooming / Purring shake ailments off
		for bad in ["SC_STUN", "SC_FREEZE", "SC_STONE", "SC_SLEEP", "SC_SILENCE", "SC_BLIND", "SC_CONFUSION", "SC_POISON", "SC_BLEEDING", "SC_CURSE"]:
			PlayerData.buffs.erase(bad)
	if sc == "SC_BLESSING" and (PlayerData.buffs.has("SC_CURSE") or PlayerData.buffs.has("SC_STONE")):
		# Blessing on the cursed or the petrified lifts that instead, and gives nothing else that time
		PlayerData.buffs.erase("SC_CURSE")
		PlayerData.buffs.erase("SC_STONE")
		PlayerData.buffs.erase("SC_BLESSING")
		PlayerData.recalc()
		return
	if sc == "SC_KYRIE":
		_kyrie_hits = 5 + value / 2
		_kyrie_hp = int(PlayerData.max_hp() * (0.1 + 0.02 * value))
	# hit-absorbing walls and shadows: how many hits each takes
	match sc:
		"SC_SAFETYWALL": _absorb[sc] = value + 1
		"SC_PNEUMA": _absorb[sc] = 9999
		"SC_UTSUSEMI": _absorb[sc] = (value + 1) / 2
		"SC_BUNSINJYUTSU": _absorb[sc] = (value + 1) / 2      # (rAthena: (level + 1) / 2 blows)
		"SC_KAITE": _absorb[sc] = 1 + value / 5
		"SC_SACRIFICE": _absorb[sc] = 5
	PlayerData.recalc()
	PlayerData.changed.emit()
	Game.message("%s is now active." % Buffs.display_name(sc), Color(1.0, 0.95, 0.65))


func party_members() -> Array:
	return Game.main.party_members()


var support_target: Node3D = null       ## tests: who support skills go to (else the friend under the pointer)


## Who a heal or an ally buff goes to: a friend online (or a party bot) under the pointer, else you.
func heal_target() -> Node3D:
	var c = support_target if support_target != null and is_instance_valid(support_target) else _hover.get("collider")
	if c is PopBot and is_instance_valid(c) and (c as PopBot).is_alive() and (c as Node3D).global_position.distance_to(global_position) < 14.0 \
			and (c is RemotePlayer or (c as PopBot).in_party):
		return c
	return self


func buff_target() -> Node3D:
	var t := heal_target()
	return t if t is RemotePlayer and (t as RemotePlayer).peer_id != 0 else self


## Raised by a friend's Resurrection where you fell (online).
func revive_here(share := 0.5) -> void:
	if not dead:
		return
	if PlayerData.gear_flags.has("RestartFullRecover"):       # the Osiris Card: raised with all HP and SP
		PlayerData.heal(PlayerData.max_hp(), PlayerData.max_sp())
	else:
		PlayerData.heal(maxi(1, int(PlayerData.max_hp() * share)), 0)
	if Game.main and Game.main.ui and Game.main.ui._death.visible:      # (raised: no "return to save point" choice)
		Game.main.ui._death.close()
	dead = false
	playing_dead = false
	_action_lock = 0.0
	reset_orders()
	visual.play("Idle")
	Game.message("You were brought back to life.", Game.COLOR_GOOD)


## A flag of the map you're on (its data's "noteleport", "nopenalty"... like rAthena's mapflags).
static func map_flag(key: String) -> bool:
	var info = Game.main.map.get("info") if Game.main and is_instance_valid(Game.main.map) else null
	# (owner 2026-11-17: "warp portals shall work, deliberate use of teleporting skills or items
	# shouldn't. make it a rule for the regular endless tower as well": rAthena's noteleport on
	# 1@tower-6@tower and their cosmic echoes)
	if key == "noteleport" and Game.current_map_id.contains("@tower"):
		return true
	return info is Dictionary and bool((info as Dictionary).get(key, false))


func teleport_random() -> void:
	if map_flag("noteleport"):          # the map's noteleport flag (Teleport lv 1 too)
		Game.message("You can't teleport here.", Game.COLOR_WARN)
		return
	global_position = Game.main.map.random_point()
	_cancel_orders()
	snap_camera()
	Game.main.bring_mercenaries()


var playing_dead := false


## Play Dead: lie still so monsters lose interest. Use it again (or press a move key) to get up.
func toggle_play_dead() -> void:
	playing_dead = not playing_dead
	_cancel_orders()
	if playing_dead:
		visual.replay("Die", 2.0)
		Game.message("You play dead... monsters lose interest.", Game.COLOR_INFO)
	else:
		visual.play("Idle", 0.3)
		Game.message("You get back up.")


## Skills used from hiding that end it (rAthena: Shadow Leap, Shadow Slash).
const HIDE_ENDERS := ["NJ_SHADOWJUMP", "NJ_KIRIKAGE"]
var _hide_gen := 0


## Hidden for a while (Haze Slasher, rAthena: 30 s a level); it ends sooner as hiding always does.
func hide_for(seconds: float) -> void:
	if not hidden_mode:
		toggle_hide()
	_hide_gen += 1                     # a second Haze Slasher restarts the time
	var gen := _hide_gen
	await get_tree().create_timer(seconds).timeout
	if gen == _hide_gen and hidden_mode:
		toggle_hide()


func toggle_hide() -> void:
	hidden_mode = not hidden_mode
	_hide_gen += 1
	visual.visible = true
	_set_transparency(0.75 if hidden_mode else 0.0)
	Game.message("You are now hidden." if hidden_mode else "You leave hiding.", Game.COLOR_INFO)


func _set_transparency(v: float) -> void:
	for gi in visual.find_children("*", "GeometryInstance3D", true, false):
		gi.transparency = v


# ------------------------------------------------------------------ camera

func _build_camera() -> void:
	_cam_pivot = Node3D.new()
	_cam_pivot.top_level = true
	_cam_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam_pivot)
	_spring = SpringArm3D.new()
	_spring.collision_mask = CAMERA_MASK
	_spring.margin = 0.3
	var probe := SphereShape3D.new()
	probe.radius = 0.3
	_spring.shape = probe
	_spring.add_excluded_object(get_rid())
	_cam_pivot.add_child(_spring)
	camera = Camera3D.new()
	camera.fov = 55
	camera.near = 0.15
	camera.far = 600
	camera.top_level = true
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam_pivot.add_child(camera)
	snap_camera()


func snap_camera() -> void:
	reset_physics_interpolation()
	_cam_pivot.global_position = global_position + Vector3(0, 1.55 * Game.CHAR_SCALE * (visual.stature() if visual else 1.0), 0)
	_cam_dist = _zoom
	_apply_camera()
	_place_camera()


func camera_yaw() -> float:
	return _yaw


## Drop every movement/attack order and transient input state (map changes, respawn).
func reset_orders() -> void:
	_cancel_orders()
	_cancel_targeting()
	_lmb_held = false
	_pending_click = false
	_hold_t = 0.0
	_hover = {}
	_path_goal = Vector3.INF


var _self_fade := 0.0


## Indoors the original rooms use height steps as walls: look down from above like the
## original client and don't let the camera collide with the room grid.
func set_indoor_camera(indoor: bool) -> void:
	_spring.collision_mask = 0 if indoor else CAMERA_MASK
	if indoor and _pitch > -42.0:
		_pitch = -52.0
		_zoom = maxf(_zoom, 10.0)
		_apply_camera()


func set_camera_yaw(deg: float) -> void:
	_yaw = deg
	_apply_camera()


func reset_camera() -> void:
	var behind := rad_to_deg(visual.rotation.y) - 180.0
	var from := Vector3(_yaw, _pitch, _zoom)
	var to := Vector3(from.x + wrapf(0.0 - from.x, -180.0, 180.0), RO_PITCH, RO_ZOOM)
	ro_view = true
	camera.fov = RO_FOV
	camera.far = 400.0
	_rescale_billboards()
	if _cam_tween:
		_cam_tween.kill()
	_cam_tween = create_tween()
	_cam_tween.tween_method(func(v: Vector3):
		_yaw = v.x
		_pitch = v.y
		_zoom = v.z
		_apply_camera(), from, to, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Fixed-size billboards (names, HP bars, damage numbers) keep a constant size per distance, not
## per field of view: under the narrow RO lens they'd grow ~4x. Scale them by the lens instead.
const REF_HALF_FOV := 27.5
var _lens_hooked := false


func _lens_factor() -> float:
	return tan(deg_to_rad(camera.fov * 0.5)) / tan(deg_to_rad(REF_HALF_FOV))


func _lens_fix(n: Node) -> void:
	if (n is Label3D or n is Sprite3D) and n.fixed_size:
		if not n.has_meta("base_px"):
			n.set_meta("base_px", n.pixel_size)
		n.pixel_size = float(n.get_meta("base_px")) * _lens_factor()


func _rescale_billboards() -> void:
	if not _lens_hooked:
		_lens_hooked = true
		get_tree().node_added.connect(func(n): if n is Label3D or n is Sprite3D: _lens_fix.call_deferred(n))
	for n in get_tree().root.find_children("*", "Label3D", true, false) + get_tree().root.find_children("*", "Sprite3D", true, false):
		_lens_fix(n)


func _zmin() -> float:
	return RO_MIN_ZOOM if ro_view else MIN_ZOOM


func _zmax() -> float:
	return RO_MAX_ZOOM if ro_view else MAX_ZOOM


func _apply_camera() -> void:
	_cam_pivot.rotation_degrees = Vector3(_pitch, _yaw, 0)
	_spring.spring_length = _zoom


var _col_pitch := 0.0      ## extra (negative) pitch from camera collision
var _col_yaw := 0.0        ## extra yaw: the camera swings sideways around walls


## Camera collision (owner): swing the camera sideways around the player, to the nearer side that
## gives a clear view (8 deg steps, up to 120); only when no side is clear does it tilt up.
## Returns (extra yaw, extra pitch) in degrees.
func _clear_tilt() -> Vector2:
	if _spring.collision_mask == 0:
		return Vector2.ZERO
	var space := get_world_3d().direct_space_state
	var from := _cam_pivot.global_position
	var clear := func(yaw_off: float, pitch_off: float) -> bool:
		var b := Basis.from_euler(Vector3(deg_to_rad(_pitch + pitch_off), deg_to_rad(_yaw + yaw_off), 0.0))
		var q := PhysicsRayQueryParameters3D.create(from, from + b.z * _zoom, CAMERA_MASK, [get_rid()])
		return space.intersect_ray(q).is_empty()
	if clear.call(0.0, 0.0):
		return Vector2.ZERO
	# keep turning the way we already turned (no flip-flopping between sides)
	var first := -1.0 if _col_yaw < 0.0 else 1.0
	for step in range(8, 121, 8):
		for s in [first, -first]:
			if clear.call(s * step, 0.0):
				return Vector2(s * step, 0.0)
	var up := -6.0
	while _pitch + up > -88.0:
		if clear.call(0.0, up):
			return Vector2(0.0, up)
		up -= 6.0
	return Vector2(0.0, -88.0 - _pitch)


func _place_camera() -> void:
	var cam_basis := Basis.from_euler(Vector3(deg_to_rad(_pitch + _col_pitch), deg_to_rad(_yaw + _col_yaw), 0.0))
	var back := cam_basis.z
	# RO framing: the character sits a little above the screen centre (the view reaches further
	# ahead than behind); the camera slides toward the viewer on the ground plane
	var flat := Vector3(back.x, 0.0, back.z)
	var shift := flat.normalized() * _cam_dist * tan(deg_to_rad(camera.fov * 0.5)) * 0.18 if flat.length() > 0.05 else Vector3.ZERO
	var cp := _cam_pivot.global_position + back * _cam_dist + shift
	var wm := Game.main.map as WorldMap if Game.main else null
	if wm:       # never under the terrain (hills don't zoom the camera in any more)
		cp.y = maxf(cp.y, wm.cell_center(wm.cell_at(cp)).y + 0.6)
	camera.global_transform = Transform3D(cam_basis, cp)


## Close up the camera looks at the face, wherever the head is (standing, seated, crouched);
## zoomed out it frames the usual spot above the character (owner 2026-10-21).
var _head_h := 1.55 * Game.CHAR_SCALE
var _head_bone := -1
var _head_skel: Skeleton3D = null


func _camera_height(delta: float) -> float:
	# (a Doram's cat stands lower: the camera frames its own head, not a human's)
	var fixed := (1.55 * (visual.stature() if visual else 1.0) + (_saddle + 0.25 if mounted else 0.0)) * Game.CHAR_SCALE
	var sk := visual.skeleton if visual else null
	if mounted or sk == null or not is_instance_valid(sk):
		return fixed
	if sk != _head_skel:
		_head_skel = sk
		_head_bone = sk.find_bone("Head")
	if _head_bone < 0:
		return fixed
	var face := (sk.global_transform * sk.get_bone_global_pose(_head_bone)).origin.y - global_position.y + 0.1 * Game.CHAR_SCALE
	_head_h = lerpf(_head_h, face, minf(1.0, delta * 5.0))        # eased: no bobbing with every step
	var near := clampf((14.0 - _cam_dist) / 10.0, 0.0, 1.0)         # 4 m: all head, 14 m+: the usual spot
	return lerpf(fixed, _head_h, near)


## A slight depth of field in close-ups (owner 2026-10-24): from 5 m in, what lies beyond the
## character softens a little, a touch more as the camera closes to 2.5 m; off further out.
var _dof: CameraAttributesPractical = null
var _dof_face := 0.0         ## eased 0..1: the camera in front of the character (sees its face)


## The camera sees the character's face: in front of it (its facing against the way to the camera).
func camera_faces_player() -> bool:
	var fwd := Basis(Vector3.UP, visual.rotation.y) * Vector3(0, 0, 1) if visual else Vector3.FORWARD
	var to_cam := camera.global_position - global_position
	to_cam.y = 0.0
	return to_cam.length() > 0.01 and fwd.dot(to_cam.normalized()) > 0.1


func _closeup_dof(delta := 0.016) -> void:
	# owner 2026-10-24: "some depth of field shall be present on 2nd and 3rd closest-to-player
	# cameras": full on the closest zoom step, a little less on the next two, gone by the fourth
	var step := maxf(0.01, 0.7 * float(Settings.get_value("zoom_speed")) * (5.0 if ro_view else 1.0))
	var r := maxf(0.0, (_cam_dist - _zmin()) / step)
	var k := 1.0 - 0.2 * r if r <= 2.0 else maxf(0.0, 0.6 * (3.0 - r))
	# owner 2026-10-26: "only when camera's directed to player's face. should not occur when
	# player is going forward and camera is on his back"; a setting, off by default
	if not bool(Settings.get_value("depth_of_field")):
		k = 0.0
	else:
		_dof_face = lerpf(_dof_face, 1.0 if camera_faces_player() else 0.0, minf(1.0, delta * 4.0))
		k *= _dof_face
	if k < 0.02:                # (the 4th step lands a hair short of 3 steps in floats)
		if _dof and _dof.dof_blur_far_enabled:
			_dof.dof_blur_far_enabled = false
		return
	if _dof == null:
		_dof = CameraAttributesPractical.new()
		_dof.dof_blur_near_enabled = false
		camera.attributes = _dof
	_dof.dof_blur_far_enabled = true
	_dof.dof_blur_far_distance = _cam_dist + 1.2
	_dof.dof_blur_far_transition = 5.0
	_dof.dof_blur_amount = 0.05 * k


## The camera shaken a while (owner 2026-12-02: "make the screen shake a bit when earthquake is used on screen"): a jitter
## of the view (Camera3D h/v offsets, which BodyMask copies) that fades out over `secs`.
var _shake_t := 0.0
var _shake_len := 0.0
var _shake_amp := 0.0


func shake(amp := 0.15, secs := 0.9) -> void:
	_shake_amp = maxf(amp, _shake_amp if _shake_t > 0.0 else 0.0)
	_shake_len = maxf(secs, 0.05)
	_shake_t = _shake_len


func _shake_tick(delta: float) -> void:
	if _shake_t <= 0.0 or camera == null:
		return
	_shake_t -= delta
	var k := clampf(_shake_t / _shake_len, 0.0, 1.0)
	if _shake_t <= 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	camera.h_offset = randf_range(-1.0, 1.0) * _shake_amp * k
	camera.v_offset = randf_range(-1.0, 1.0) * _shake_amp * k * 0.8


func _process(delta: float) -> void:
	_shake_tick(delta)
	var follow := get_global_transform_interpolated().origin + Vector3(0, _camera_height(delta), 0)
	_cam_pivot.global_position = _cam_pivot.global_position.lerp(follow, minf(1.0, delta * 14.0))
	# owner (2026-10-17): no camera collision, the player has full control; the scroll zoom eases
	# toward its target instead of jumping
	_cam_dist = lerpf(_cam_dist, _zoom, minf(1.0, delta * 9.0))
	_place_camera()
	_closeup_dof(delta)
	# Fade our own model when the camera gets very close (tight corridors).
	var fade := clampf((1.6 - _cam_dist) / 0.8, 0.0, 0.85)
	if absf(fade - _self_fade) > 0.02:
		_self_fade = fade
		_set_transparency(maxf(fade, 0.75 if hidden_mode else 0.0))
	_update_hover()
	if _dest_marker.visible:
		var pulse := 1.0 + 0.18 * sin(Time.get_ticks_msec() / 160.0)
		_dest_marker.scale = Vector3(pulse, 0.25, pulse)
		_dest_marker.rotation.y += delta * 1.5
	# a turn whose release went missing (let go outside the window...) ends with the button
	if _rotating and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_rmb_down = false
		_stop_rotate()
	# Holding the left button keeps walking toward the cursor (like the original client).
	if _lmb_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_lmb_held = false
	if _lmb_held and not _rotating and not dead and _targeting == "":
		_hold_t -= delta
		if _hold_t <= 0.0 and not _blocked() and not (target is Monster or target is Npc):
			_hold_t = 0.1
			var p := _held_walk_point()
			if p != Vector3.INF:
				_walk_to_ground(p)


# ------------------------------------------------------------------ input

## A right-drag turns the camera ahead of the windows (owner 2026-10-23: "right click mouse rotation
## is glitched, getting stuck on assets"): once the drag has begun, its motion and its release never
## reach the GUI, so an NPC's name balloon or a stall's title passing under the held pointer can't
## swallow them (that froze the turn, and a release swallowed there left it turning for good).
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed and _rmb_down:
		_rmb_down = false
		if _rotating:
			_stop_rotate()
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventMouseMotion) or not _rmb_down:
		return
	if not _rotating:
		_rmb_moved += event.relative.length()
		if _rmb_moved > 4.0:
			_start_rotate()
		return
	var sens := float(Settings.get_value("mouse_sensitivity"))
	_rmb_moved += event.relative.length()
	_yaw -= event.relative.x * 0.3 * sens
	var dy: float = event.relative.y * (-1.0 if Settings.get_value("invert_y") else 1.0)
	_pitch = clampf(_pitch - dy * 0.22 * sens, -80.0, 12.0)
	_apply_camera()
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	var over_ui := get_viewport().gui_get_hovered_control() != null
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				if event.pressed:
					if _targeting != "":
						_cancel_targeting()
						return
					# right-click a player (fake player): the RO player menu
					var hc = _hover.get("collider")
					if hc is StaticBody3D and hc.has_meta("pet") and not over_ui:     # RO: right-click your pet
						Game.main.ui.pet_window.open()
						get_viewport().set_input_as_handled()
						return
					if hc is DropItem and not over_ui:
						Game.main.ui.item_info.show_item((hc as DropItem).item_id, (hc as DropItem).refine, (hc as DropItem).as_entry())
						get_viewport().set_input_as_handled()
						return
					if hc is PopBot and not over_ui:
						Game.main.ui.show_player_menu(hc, get_viewport().get_mouse_position())
						get_viewport().set_input_as_handled()
						return
					# Our own double-click test (the OS one is unreliable while the mouse is captured).
					var now := Time.get_ticks_msec() / 1000.0
					if now - _rmb_last < 0.4 and _rmb_moved < 12.0:
						_rmb_last = -10.0
						reset_camera()
					else:
						_rmb_last = now
					_rmb_moved = 0.0
					# a plain right-click never grabs the mouse: the camera only starts turning (and
					# the pointer is held) once the button is dragged
					_rmb_down = true
					_rmb_screen = DisplayServer.mouse_get_position() - DisplayServer.window_get_position()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if over_ui:
					return  # scrolling a window never zooms the camera
				var step := 0.7 * float(Settings.get_value("zoom_speed")) * (5.0 if ro_view else 1.0)
				_zoom = clampf(_zoom + (-step if event.button_index == MOUSE_BUTTON_WHEEL_UP else step), _zmin(), _zmax())
				_apply_camera()
			MOUSE_BUTTON_LEFT:
				_lmb_held = event.pressed
				if event.pressed:
					_pending_click = true
					_hold_t = 0.25
					_lmb_down_ms = Time.get_ticks_msec()
				elif autorun and not over_ui and Time.get_ticks_msec() - _lmb_down_ms < CLICK_MS and _targeting == "" \
						and not (target is Monster or target is Npc):
					# owner 2026-11-30: "holding the left mouse button shall keep running active, but clicking on a
					# singular tile one single time cancels running": a held button steers the run (above), one
					# short click on the ground ends it and the character walks to that tile
					stop_autorun()
		return
	# macOS trackpad: two-finger scroll arrives as a pan gesture, pinch as a magnify gesture
	if event is InputEventPanGesture or event is InputEventMagnifyGesture:
		if over_ui:
			return
		var amt: float = event.delta.y * 0.35 if event is InputEventPanGesture else (1.0 - event.factor) * 6.0
		_zoom = clampf(_zoom + amt * float(Settings.get_value("zoom_speed")) * (5.0 if ro_view else 1.0), _zmin(), _zmax())
		_apply_camera()
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo or event.alt_pressed or event.meta_pressed:
		return
	if event.is_action_pressed("cancel") and _targeting != "":
		_cancel_targeting()
		get_viewport().set_input_as_handled()
		return
	var slot := Game.hotbar_slot(event)
	if slot.x >= 0:
		if not dead and not _blocked():
			activate_slot(slot.x, slot.y)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quick_q", false, true) or event.is_action_pressed("quick_e", false, true):
		if not dead and not _blocked():
			var id: String = PlayerData.quick_slots.get("q" if event.is_action_pressed("quick_q", false, true) else "e", "")
			if id != "":
				use_hotkey_item(id)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("jump") and not dead and not _blocked():   # not exact: works while running
		_jump()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("sit", false, true) and not dead and not _blocked():
		_toggle_sit()


func _start_rotate() -> void:
	if _rotating:
		return
	_rotating = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_cell_cursor.visible = false
	Cursors.set_state("rotate")


func _stop_rotate() -> void:
	if not _rotating:
		return
	_rotating = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# back exactly where the drag began, in window pixels (viewport coordinates differ under UI
	# scaling, which used to drop the pointer somewhere else)
	DisplayServer.warp_mouse(_rmb_screen)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_rmb_down = false
		_stop_rotate()
		_lmb_held = false


## Windows that freeze the character (dialogs, shops, death...). Chat does NOT block.
func _blocked() -> bool:
	return Game.main.ui == null or Game.main.ui.is_blocking()


## Keyboard movement is off while typing or while a modifier combo (Alt/Cmd) is held.
func _keyboard_free() -> bool:
	return not (Game.main.ui.is_typing() or Input.is_key_pressed(KEY_ALT) or Input.is_key_pressed(KEY_META))


# ------------------------------------------------------------------ main loop

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * (DJ_GRAVITY if _flipping else 1.0) * delta
	elif velocity.y <= 0.0:
		velocity.y = -0.5
		_air_jumps = 0
		_flipping = false
		_air_vel = Vector3.ZERO
	_double_jump_cd -= delta
	_land_check()
	_tick_companions()
	if dead:
		velocity.x = 0
		velocity.z = 0
		move_and_slide()
		return

	_attack_cd -= delta
	_skill_delay -= delta
	if not skill_cd.is_empty():
		for cid in skill_cd.keys():
			skill_cd[cid][0] = float(skill_cd[cid][0]) - delta
			if float(skill_cd[cid][0]) <= 0.0:
				skill_cd.erase(cid)
	if not item_cd.is_empty():
		for iid in item_cd.keys():
			item_cd[iid][0] = float(item_cd[iid][0]) - delta
			if float(item_cd[iid][0]) <= 0.0:
				item_cd.erase(iid)
	_action_lock -= delta
	var fighting := _action_lock > 0.0 or _casting != "" or _strike_series > 0
	if _ride_arms and (_attack_cd > 0.0 or fighting):
		_ride_arms.free_for(0.2)          # fighting from the saddle: the arms swing (RideArms)
	if _ride_legs and is_instance_valid(_ride_legs):
		_ride_legs.hold = fighting        # ...and the hips stay in the saddle (RideLegs)
	if _skate and is_instance_valid(_skate):
		_skate.hold = fighting            # (on a skateboard the body squares up to hit)
		_skate.crouch = 1.0 if Vector2(velocity.x, velocity.z).length() > 0.3 else 0.0
	_path_t -= delta
	_save_t += delta
	if _save_t > 30.0:
		_save_t = 0.0
		Game.main.save_character()
	_regen(delta)
	_card_ticks(delta)
	if not PlayerData.temp_gear.is_empty():
		PlayerData.expire_temp_gear()        # Autobonus effects running out
	if Buffs.expire(PlayerData.buffs).size() > 0:
		PlayerData.recalc()
		PlayerData.changed.emit()
	_thaw_watch()
	_item_tick_t += delta
	if _item_tick_t >= 1.0:
		_item_tick_t = 0.0
		if not PlayerData.scroll_mercs.is_empty():
			Mercenary.expire_scrolls()              # mercenary scrolls run out
		_boss_mirror()
	if incapacitated():              # stunned / frozen / asleep / stone: nothing until it wears off
		_pending_click = false
		velocity.x = 0
		velocity.z = 0
		move_and_slide()
		_update_bars()               # (the bars over the head still follow every blow and tick)
		return
	if _pending_click:
		_pending_click = false
		if not _blocked():
			_handle_click()

	var input := Vector2.ZERO
	# while a skill waits for its target the character stands still (original client): pick a
	# target, or cancel with right-click / Esc
	if not _blocked() and _keyboard_free():     # owner: walking while casting / picking a target
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if playing_dead:
		if input.length() > 0.05:
			toggle_play_dead()
		else:
			velocity.x = 0
			velocity.z = 0
			move_and_slide()
			return
	input = _autorun_input(input, delta)
	var keyboard := input.length() > 0.05
	var move_dir := Vector3.ZERO
	if _casting != "":
		_tick_cast(delta)
	# casting roots the caster, as in RO (owner 2026-10-23: "player can't walk while casting skills,
	# unless specified"): only Free Cast walks while casting, slower (casting_speed_mult)
	var cast_walk := _casting != "" and PlayerData.skill_level("SA_FREECAST") > 0
	if keyboard and cast_walk:
		move_dir = (Basis(Vector3.UP, deg_to_rad(_yaw)) * Vector3(input.x, 0, input.y)).normalized()
		sitting = false
	elif cast_walk and _ground_goal != Vector3.INF:
		move_dir = _follow_path(_ground_goal)
		if move_dir == Vector3.ZERO:
			_ground_goal = Vector3.INF
			_dest_marker.visible = false
	elif _casting != "":
		pass
	elif keyboard:
		move_dir = (Basis(Vector3.UP, deg_to_rad(_yaw)) * Vector3(input.x, 0, input.y)).normalized()
		_cancel_orders()
		sitting = false
	elif _blocked():
		pass
	elif is_instance_valid(target):
		move_dir = _pursue_target()
	elif target != null:
		target = null
		_pending_skill = ""
	elif _ground_goal != Vector3.INF:
		move_dir = _follow_path(_ground_goal)
		if move_dir == Vector3.ZERO:
			_ground_goal = Vector3.INF
			_dest_marker.visible = false

	if keyboard and _action_lock > 0.0:
		_action_lock = 0.0
	if _action_lock > 0.0:
		move_dir = Vector3.ZERO
	# auto-run + a click: run to the clicked spot, and stopping there ends the auto-run
	if autorun and target is Monster and (target as Monster).is_alive():
		_autorun_fight = true                # fighting doesn't end the auto-run
		_autorun_clicked = false
	elif autorun and _autorun_fight:
		_autorun_fight = false               # target down: keep running the way we face
		_autorun_dir = Basis(Vector3.UP, visual.rotation.y) * Vector3(0, 0, 1)
	elif autorun and _ground_goal != Vector3.INF:
		# a click steers the run: head for the spot, then keep running that way
		var to := _ground_goal - global_position
		to.y = 0.0
		if to.length() > 0.3:
			_autorun_dir = to.normalized()
		_autorun_clicked = true
	elif autorun and _autorun_clicked and move_dir == Vector3.ZERO:
		_autorun_clicked = false
		if _autorun_dir == Vector3.ZERO:
			_autorun_dir = Basis(Vector3.UP, visual.rotation.y) * Vector3(0, 0, 1)
		move_dir = _autorun_dir
		_face(move_dir, delta)
	elif autorun and _autorun_dir != Vector3.ZERO and _casting == "" and not _blocked():
		move_dir = _autorun_dir
		_face(move_dir, delta)
	if _casting != "" and not cast_walk:
		move_dir = Vector3.ZERO              # auto-run waits for the cast too
	if move_dir != Vector3.ZERO and PlayerData.overweight():
		# owner 2026-11-15: "player shall not be able to move or attack or use skills when overweight
		# (over the individual maximum weight per character)"
		move_dir = Vector3.ZERO
		_ground_goal = Vector3.INF
		_dest_marker.visible = false
		_overweight_note()
	var dashing := (Input.is_action_pressed("dash") or autorun) and move_dir != Vector3.ZERO and not hidden_mode
	# Hiding crawls at half speed; Cloaking speeds up with its level, normal speed at Lv 10
	var hide_mult := (0.5 + 0.05 * cloak_lv) if hidden_mode else 1.0
	# Free Cast walks at rAthena's (175 - 5 x level)% step time while casting
	var cast_mult := 100.0 / (175.0 - 5.0 * PlayerData.skill_level("SA_FREECAST")) if cast_walk else 1.0
	var speed: float = PlayerData.st.get("move_speed", 4.6) * hide_mult * speed_mult(dashing) * cast_mult
	velocity.x = move_dir.x * speed
	velocity.z = move_dir.z * speed
	_air_momentum()
	_last_move = move_dir if move_dir != Vector3.ZERO or _air_vel == Vector3.ZERO else _air_vel.normalized()
	move_and_slide()

	if move_dir != Vector3.ZERO:
		_face(move_dir, delta)
		if keyboard and Settings.get_value("camera_follow") and not _rotating:
			var behind := rad_to_deg(visual.rotation.y) - 180.0
			_yaw = lerpf(_yaw, _yaw + wrapf(behind - _yaw, -180.0, 180.0), minf(1.0, delta * 2.0))
			_apply_camera()
	_update_animation(move_dir != Vector3.ZERO, speed, dashing)
	_update_bars()


## Auto-run (owner rule): hold Shift 3 s, whatever else is pressed, and the character keeps running
## the way it faces (the keys' or the mouse's direction when it started). W A S D and left
## clicks steer it (a clicked spot: run there, then keep going that way); press Shift again, Esc,
## sitting or dying stops it.
func _autorun_input(input: Vector2, delta: float) -> Vector2:
	var tab := Input.is_action_pressed("dash")
	if not autorun:
		if tab and not _blocked():
			_autorun_hold += delta
			if _autorun_hold >= AUTORUN_HOLD:
				autorun = true
				_autorun_armed = false
				_autorun_dir = Vector3.ZERO
				if input.length() >= 0.05:      # W A S D + Shift: keep running the way the keys point
					_autorun_dir = (Basis(Vector3.UP, deg_to_rad(_yaw)) * Vector3(input.x, 0, input.y)).normalized()
				elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _hover.has("position"):
					var d: Vector3 = _hover.position - global_position
					d.y = 0
					_autorun_dir = d.normalized() if d.length() > 0.2 else Vector3.ZERO
				if _autorun_dir == Vector3.ZERO:
					_autorun_dir = Basis(Vector3.UP, visual.rotation.y) * Vector3(0, 0, 1)
				Game.message("Auto-run on (Shift again or Esc to stop).")
		elif not tab:
			_autorun_hold = 0.0
		return input
	if not _autorun_armed:
		if not tab:
			_autorun_armed = true          # the Tab that started it was released
	elif tab or Input.is_action_pressed("cancel") or dead or sitting:
		stop_autorun()
		_autorun_hold = -1.0               # this Tab press doesn't start the next one
		return input
	if input.length() > 0.05:
		# steering with the keys; when they're released the run keeps that heading
		_autorun_dir = (Basis(Vector3.UP, deg_to_rad(_yaw)) * Vector3(input.x, 0, input.y)).normalized()
		_autorun_clicked = false
		return input.normalized()
	# no fake W key: the run is steered by _autorun_dir in _physics_process, so left clicks (ground
	# or monster) keep working and steer the run
	return Vector2.ZERO


func stop_autorun() -> void:
	if autorun:
		autorun = false
		_autorun_hold = 0.0
		Game.message("Auto-run off.")
	if Buffs.has(PlayerData.buffs, "SC_RUN"):
		_end_run()


## Running (Taekwon): a sprint straight ahead until something stops it or the skill is used again.
## Ended within a second of starting, bare-handed, from level 7: Spurt (STR +10 for 150 s), as in RO.
var _run_started := 0.0


func toggle_run(lv: int) -> void:
	if Buffs.has(PlayerData.buffs, "SC_RUN"):
		_end_run()
		return
	add_buff("SC_RUN", lv, 3600.0)
	_run_started = Time.get_ticks_msec() / 1000.0
	autorun = true
	_autorun_armed = false
	_autorun_dir = Basis(Vector3.UP, visual.rotation.y) * Vector3(0, 0, 1)


func _end_run() -> void:
	var lv := Buffs.value(PlayerData.buffs, "SC_RUN")
	PlayerData.buffs.erase("SC_RUN")
	autorun = false
	if lv >= 7 and Time.get_ticks_msec() / 1000.0 - _run_started <= 1.0 and String(PlayerData.st.weapon_type) == "Fist":
		add_buff("SC_SPURT", lv, 150.0)
	PlayerData.recalc()


func _cancel_orders() -> void:
	target = null
	_pending_skill = ""
	_ground_goal = Vector3.INF
	_path = PackedVector3Array()
	_dest_marker.visible = false


func _face(dir: Vector3, delta: float) -> void:
	visual.rotation.y = lerp_angle(visual.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * TURN_SPEED))


func _face_now(point: Vector3) -> void:
	var d := point - global_position
	if Vector2(d.x, d.z).length() > 0.01:
		visual.rotation.y = atan2(d.x, d.z)


var _bars: OverheadBars

const JUMP_CLIP_START := 0.3   ## share of the Mixamo jump clip skipped (crouch before take-off)
## Double Jump = the front flip at the end of the owner's Mixamo double jump (frames 17-49 of 51):
## the clip starts at the flip, and the jump floats long enough for the whole flip to play.
const FLIP_START := 0.32
const DJ_VELOCITY := 1.1       ## x JUMP_VELOCITY
const DJ_GRAVITY := 0.7        ## gravity scale while flipping (~1.1 s in the air)
var _flipping := false
const FLIP_END := 0.94         ## the flip is over (frame ~48 of 51); the rest is the landing
const FALL_POSE := 0.6         ## the jump clip's falling frame (16 of 27): legs reaching down
var _fall_hold := false


func _hold_fall_pose() -> void:
	if visual.anim == null or not visual.anim.has_animation(visual._available("Jump")):
		return
	# a crossfade into the jump's falling frame (CharacterVisual.hold_pose): the flip used to hand
	# over to it with no fade at all, and the hands leapt (owner 2026-11-10)
	if not _fall_hold or not String(visual.anim.current_animation).begins_with("held/"):
		visual.hold_pose("Jump", FALL_POSE)
		_fall_hold = true
const RUN_MULT := 2.0     ## running (Tab) = 2x walking speed
const MOUNT_MULT := 2.5   ## riding = 2.5x (running while riding doesn't add more)


func speed_mult(running: bool) -> float:
	return MOUNT_MULT if mounted else (RUN_MULT if running else 1.0)



## The top of the body's meshes (their rest-pose boxes) over the feet: the Novice's head top, the
## Werewolf's ears; the usual head height when there is no body yet.
func _visual_top() -> float:
	var top := 0.0
	if visual and is_instance_valid(visual) and visual.beast_top > 0.0:
		return visual.beast_top * visual.scale.y        # a beast body: its drawn height (its mesh boxes are the rest pose's)
	if visual and is_instance_valid(visual):
		for mi in visual._outfit_meshes:
			if is_instance_valid(mi) and mi is MeshInstance3D:
				var box: AABB = (mi as Node3D).global_transform * (mi as MeshInstance3D).get_aabb()
				top = maxf(top, box.end.y - global_position.y)
	return top if top > 0.5 else 1.75 * Game.CHAR_SCALE


## Mini HP / SP bars (created on first use; under the feet, over the head up close, above the
## saddle when riding); your name tag (mouse-over) goes under them.
func _update_bars() -> void:
	if _bars == null:
		_bars = OverheadBars.new()
		add_child(_bars)
	if _tag and _bars.label != _tag:
		_bars.label = _tag
	# owner 2026-10-26: "HP/SP bars shall sit way higher when on max zoom in, since werewolf is
	# taller": the model's own top (a form's, a mount's rider's)
	_bars.head_y = _visual_top() + ((_saddle + 0.25) * Game.CHAR_SCALE if mounted else 0.0)
	var pd := PlayerData
	_bars.set_values(float(pd.hp) / maxf(1.0, pd.max_hp()), float(pd.sp) / maxf(1.0, pd.max_sp()))


func _update_animation(moving: bool, speed: float, dashing := false) -> void:
	if mounted:
		# (a swing, a cast or a skill's strikes from the saddle play out: the riding pose came back
		# every frame and cut them off, so a mounted Knight never moved his arms to attack)
		if not (_action_lock > 0.0 or _casting != "" or _strike_series > 0):
			if _skate:
				visual.play("Idle")          # standing on the deck (SkateStance bends and turns the body)
			else:
				visual.play("Ride_Run" if moving and visual.anim.has_animation("Ride_Run") and _wheels.is_empty() else "Ride")
		for sm in _exhaust:              # (more of it while riding)
			if is_instance_valid(sm):
				(sm as GPUParticles3D).amount_ratio = 1.0 if moving else 0.45
		if moving and not _wheels.is_empty():
			# each wheel turns about its axle (its origin, set on the tread's circle by mount_wheel_fix.py)
			# and the way that rolls it forward (owner 2026-11-16: "fix the tires of the motorbike when
			# moving"; the front one ran backwards)
			var roll := speed * get_physics_process_delta_time()
			for w in _wheels:
				if is_instance_valid(w[0]):
					w[4] = wrapf(float(w[4]) + float(w[5]) * roll / float(w[1]), -PI, PI)
					var c: Vector3 = w[3]
					(w[0] as Node3D).transform = (w[2] as Transform3D) * Transform3D(Basis(), c) \
						* Transform3D(Basis(Vector3.RIGHT, float(w[4])), Vector3.ZERO) * Transform3D(Basis(), -c)
		if _steer and is_instance_valid(_steer):
			# the bars and the front wheel turn into the turn (owner 2026-11-15: "make the motorbike
			# handles and front wheel steer when turning and moving around, like a real life bike"):
			# as far as the bike's facing is swinging round, to a lock of `max`; straight again as the
			# turn ends, slowly back to straight once it stops
			var sdt := get_physics_process_delta_time()
			var rate := wrapf(visual.rotation.y - _steer_yaw, -PI, PI) / maxf(sdt, 0.0001)
			_steer_yaw = visual.rotation.y
			var want := clampf(rate * STEER_GAIN, -_steer_max, _steer_max) if moving else 0.0
			_steer_a = lerpf(_steer_a, want, 1.0 - exp(-sdt * (8.0 if moving else 1.5)))
			_steer.basis = Basis(_steer_axis, _steer_a) * _steer_rest
		if _stand and is_instance_valid(_stand):
			# the side stand (art/pipeline/mount_parts.py): folded up while it rolls, down when it stops
			_stand_w = move_toward(_stand_w, 1.0 if moving else 0.0, get_physics_process_delta_time() * 3.5)
			_stand.basis = Basis(Quaternion.IDENTITY.slerp(_stand_q, smoothstep(0.0, 1.0, _stand_w))) * _stand_rest
		if _mount_anim:
			# (a mount with a run of its own runs: a rider goes at 2.5x a walk)
			var runs := _mount_anim.has_animation("Run")
			var want := ("Run" if runs else "Walk") if moving else "Idle"
			if _mount_anim.current_animation != want:
				_mount_anim.play(want, 0.2)
			_mount_anim.speed_scale = (speed / (4.6 * MOUNT_MULT) if runs else (speed / 4.6) * 0.75) if moving else 1.0
		if _mount:
			_mount.rotation.y = visual.rotation.y
			if not _mount_still:
				_idle_sway(moving)
			if not _wheels.is_empty():
				_mount_incline()
			if _skate:
				_ollie_step()
			_place_rider()
		return
	if not is_on_floor():
		var cur := String(visual.anim.current_animation) if visual.anim else ""
		if cur.ends_with("Double_Jump") and visual.anim.is_playing() \
				and visual.anim.current_animation_position < visual.anim.current_animation_length * FLIP_END:
			return      # let the flip finish (it used to be overridden every frame)
		if cur.ends_with("Double_Jump") or (cur.ends_with("Jump") and not cur.ends_with("Double_Jump")
				and visual.anim.current_animation_position >= visual.anim.current_animation_length * FALL_POSE):
			# a long fall after the flip / the jump: hold the jump's falling pose, feet reaching down
			_hold_fall_pose()
			return
		if not cur.ends_with("Jump"):
			# airborne: start the jump clip past its crouch / take-off frames
			visual.play("Jump", 0.08)
			if visual.anim and visual.anim.has_animation("Jump"):
				visual.anim.seek(visual.anim.get_animation("Jump").length * JUMP_CLIP_START, true)
		return
	if _fall_hold:
		_fall_hold = false
		if visual.anim:
			visual.anim.speed_scale = 1.0
	if _action_lock > 0.0 or _casting != "" or playing_dead or _strike_series > 0:
		return
	if moving:
		var clip := "Run" if dashing else "Walk"
		var rate := visual.locomotion_rate(clip, speed)    # feet match the ground (no skating)
		if rate < 0.0:
			rate = speed / 6.0 if dashing else 1.45 * speed / 4.6
		visual.play(clip, 0.2, rate)
	elif sitting:
		visual.play("Sit")
	else:
		visual.play("Idle")


## A jump keeps the run it started with (owner 2026-10-23: "if player stops pressing WASD or left
## mouse click, the jump finishes it's course before landing ... player can change directions mid
## jump, but can not stop forward movement"): no keys or click in the air, the take-off's way and
## speed go on; keys or a click steer it, never slower than that, until the landing.
var _air_vel := Vector3.ZERO


func _take_off_momentum() -> void:
	var v := Vector3(velocity.x, 0.0, velocity.z)
	if v.length() > _air_vel.length():
		_air_vel = v


func _air_momentum() -> void:
	if is_on_floor() or _air_vel == Vector3.ZERO:
		return
	var v := Vector3(velocity.x, 0.0, velocity.z)
	if v.length() < 0.05:
		v = _air_vel
	elif v.length() < _air_vel.length():
		v = v.normalized() * _air_vel.length()
	_air_vel = v
	velocity.x = v.x
	velocity.z = v.z
	visual.rotation.y = lerp_angle(visual.rotation.y, atan2(v.x, v.z), minf(1.0, get_physics_process_delta_time() * TURN_SPEED))


func _jump() -> void:
	if sitting:
		sitting = false
	if is_on_floor():
		velocity.y = JUMP_VELOCITY
		_air_jumps = 0
		_air_vel = Vector3.ZERO
		_take_off_momentum()
		# a mount with a jump of its own (the skateboard's pop) is heard in the jump sound's place
		var ms: MountSound = _mount.get_node_or_null("MountSound") if mounted and is_instance_valid(_mount) else null
		if ms == null or not ms.jump():
			Sound.play("jump")
		if _skate and is_instance_valid(_skate):
			_ollie_t = 0.0
		_try_jump_over(JUMP_VELOCITY * JUMP_VELOCITY / (2.0 * GRAVITY))
		return
	var lv := PlayerData.skill_level("NV_DOUBLEJUMP")
	if lv <= 0 and _air_jumps == 0:
		Game.message("Learn Double Jump (Novice skill, Alt+S) to jump again in the air.", Game.COLOR_WARN)
		_air_jumps = 1
		return
	if lv <= 0 or _air_jumps >= 1:
		return
	if _double_jump_cd > 0.0:
		Game.message("Double Jump is cooling down (%.1fs)." % _double_jump_cd, Game.COLOR_WARN)
		return
	velocity.y = JUMP_VELOCITY * DJ_VELOCITY
	_air_jumps += 1
	_flipping = true
	_take_off_momentum()
	# on the skateboard the board flips, not the rider (owner 2026-11-30: "make player do a kickflip when double
	# jumping with the skateboard")
	var kick := mounted and _skate != null and is_instance_valid(_skate)
	if kick:
		_kick_t = 0.0
	var dj_v := JUMP_VELOCITY * DJ_VELOCITY
	_try_jump_over(JUMP_VELOCITY * JUMP_VELOCITY / (2.0 * GRAVITY) + dj_v * dj_v / (2.0 * GRAVITY * DJ_GRAVITY))
	Sound.play("jump", 0.0, 2.0)
	_double_jump_cd = DOUBLE_JUMP_COOLDOWN[clampi(lv, 0, 3)]
	if kick:
		visual.replay("Jump", 1.0)
	else:
		visual.replay("Double_Jump", 1.0)
		var dj := String(visual.anim.current_animation) if visual.anim else ""
		if dj.ends_with("Double_Jump"):
			visual.anim.seek(visual.anim.get_animation(dj).length * FLIP_START, true)   # straight into the flip
		else:
			visual.replay("Jump", 1.0)
	Fx.sparkle(Game.main.map, global_position, Color(0.85, 0.95, 1.0), 0.6)


## Jumping over obstacles / off ledges: when walkable ground lies 2-5 cells ahead (past a fence,
## a cliff edge, a gap) and the jump reaches its height, the blocked-cell walls let the player
## through for this jump; buildings and wide blocked areas stay solid. Landing always ends on a
## walkable cell (nudged to the nearest one).
var _jump_through := false
var _jump_land := Vector3.INF    ## the walkable cell the leap aims for
var _last_move := Vector3.ZERO
var _settle := Vector3.INF


func _try_jump_over(reach_up: float) -> void:
	var wm := Game.main.map as WorldMap
	if wm == null:
		return
	var dir: Vector3 = _last_move if _last_move.length() > 0.1 else Basis(Vector3.UP, visual.rotation.y) * Vector3(0, 0, 1)
	dir.y = 0.0
	dir = dir.normalized()
	var blocked := false
	# a ledge / cliff down is a longer leap (the fall carries you): up to 12 cells when the
	# ground beyond lies lower; level or higher ground only 5 cells away
	for k in range(1, 13):
		var p := global_position + dir * (k * WorldMap.CELL)
		var c := wm.cell_at(p)
		if not wm.is_walkable(c):
			blocked = true
			if k >= 5 and wm.cell_center(c).y > global_position.y - 1.0:
				return                       # a wide band at our height: a wall, not a ledge
			continue
		if blocked and k >= 2:
			var dh := wm.cell_center(c).y - global_position.y
			if dh <= reach_up and (k <= 5 or dh < -1.0) and not _structure_between(wm.cell_center(c)):
				_jump_through = true
				_jump_land = wm.cell_center(c)
				collision_mask &= ~32        # through the invisible walls of blocked cells
				collision_mask |= RoProps.CAMERA_LAYER   # ...but never through a house / wall
			return
		if blocked:
			return
	return


## A house, wall or other structure (RoProps blockers) between here and a landing spot: no
## jumping through it (owner 2026-10-17), at foot, body and head height.
func _structure_between(land: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	for hgt in [0.4, 1.4, 2.6]:
		var a := global_position + Vector3(0, hgt, 0)
		var b := Vector3(land.x, maxf(land.y, global_position.y) + hgt, land.z)
		var q := PhysicsRayQueryParameters3D.create(a, b, RoProps.CAMERA_LAYER, [get_rid()])
		q.hit_back_faces = true
		if not space.intersect_ray(q).is_empty():
			return true
	return false


func _land_check() -> void:
	var wm := Game.main.map as WorldMap
	if _jump_through and is_on_floor() and velocity.y <= 0.0:
		if wm and not wm.is_walkable(wm.cell_at(global_position)) and _jump_land != Vector3.INF \
				and _jump_land.y < global_position.y - 0.3:
			# touched the cliff face on the way down: keep going down to the ground the leap aimed for
			var to_l := _jump_land - global_position
			to_l.y = 0.0
			global_position += to_l.normalized() * minf(to_l.length(), 7.0 * get_physics_process_delta_time())
			return
		_jump_through = false
		_jump_land = Vector3.INF
		collision_mask |= 32
		collision_mask &= ~RoProps.CAMERA_LAYER
		if wm and not wm.is_walkable(wm.cell_at(global_position)):
			_settle = wm.cell_center(wm.nearest_walkable(wm.cell_at(global_position), 6))
	if _settle != Vector3.INF:
		var to := _settle - global_position
		to.y = 0.0
		if to.length() < 0.08:
			_settle = Vector3.INF
		else:
			global_position += to.normalized() * minf(to.length(), 6.0 * get_physics_process_delta_time())


# ------------------------------------------------------------------ mount

const MOUNT := "mount_dino"      ## owner's Mushroomcap Dino (the Ram before it)
var _mount_specs = {}
static var _mount_scenes := {}     ## mount path -> PackedScene, held so re-summons are instant


## Shows the summon glow once out of sight, so its shaders are compiled before the real summon.
## (owner 2026-11-30: "the game is freezing for a second when activating mounts": a first summon loaded the model
## from disk, 100-250 ms, and the Dragon's first frame took 0.7 s more for its materials) Every mount this character
## can call is loaded in the background a few seconds after arriving, one after another, and drawn once out of sight
## in the same world (its materials made ready then), so the summon only places it.
var _mount_prep := {}


func _prepare_my_mounts() -> void:
	await get_tree().create_timer(3.0).timeout
	var list: Array = [PlayerData.mount_model if PlayerData.mount_model != "" else MOUNT]
	for m in PlayerData.my_mounts():
		if not list.has(m):
			list.append(m)
	for m in list:
		if not is_inside_tree():
			return
		await prepare_mount(String(m))


func prepare_mount(model: String) -> void:
	if not AssetPaths.has_mount(model):
		return
	var mp := AssetPaths.mount(model)
	if _mount_prep.has(mp):
		return
	_mount_prep[mp] = true
	if not _mount_scenes.has(mp):
		if ResourceLoader.load_threaded_get_status(mp) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(mp, "", true)
		while ResourceLoader.load_threaded_get_status(mp) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			if not is_inside_tree():
				return
		var packed := ResourceLoader.load_threaded_get(mp) as PackedScene
		if packed == null:
			return
		_mount_scenes[mp] = packed
	if Game.main == null or Game.main.map == null or not is_inside_tree():
		return
	# drawn by a small camera of its own, deep under the map in this world (its lights and settings: the same
	# shader variants as when ridden); nobody sees it, and it goes after a few frames
	var vp := SubViewport.new()
	vp.size = Vector2i(96, 96)
	vp.world_3d = get_viewport().world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var holder := Node3D.new()
	var inst := (_mount_scenes[mp] as PackedScene).instantiate() as Node3D
	holder.add_child(inst)
	Game.main.map.add_child(holder)
	holder.global_position = global_position + Vector3(0, -400, 0)
	Dyes.apply_mount(inst, mp, PlayerData.mount_dye(model))
	RideArms.mount_points(inst)          # (the surface the hands are placed on, read now rather than on the summon)
	var cam := Camera3D.new()
	vp.add_child(cam)
	add_child(vp)
	cam.global_position = holder.global_position + Vector3(0, 1.6, 4.0)
	cam.look_at(holder.global_position + Vector3(0, 0.8, 0))
	var anim := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim and anim.has_animation("Idle"):
		anim.play("Idle")
	for i in 3:
		await RenderingServer.frame_post_draw
	holder.queue_free()
	vp.queue_free()


func _warm_mount_fx() -> void:
	await get_tree().create_timer(1.0).timeout
	if Game.main and Game.main.map and is_inside_tree():
		SkillFx.heal_glow(Game.main.map, global_position + Vector3(0, -3.0, 0), Color(1.0, 0.85, 0.45), Color(1.0, 0.92, 0.65))
var _saddle := SADDLE_HEIGHT
var _seat_back := 0.0
var _ride_legs: RideLegs
var _ride_arms: RideArms
var _skate: SkateStance             ## standing side-on on a board (data/mounts.json "stance": "skate")
var _wheels: Array = []             ## [[wheel node, radius m]] of a wheeled mount
var _stance: MountStance            ## a Bip001 mount (RO3's Peco Peco): its standing stance kept as it runs
var _mount_sk: Skeleton3D           ## the mount's skeleton and its "Body" bone (-1: none): _place_rider
var _mount_body := -1
var _mount_still := false           ## a machine: no breathing sway, no walk bob (data/mounts.json "still")
var _stand: Node3D                    ## a wheeled mount's side stand (node `stand`), folded by _stand_w
var _stand_rest := Basis.IDENTITY
var _stand_q := Quaternion.IDENTITY   ## the turn that folds it (data/mounts.json "stand": {"down", "up"})
var _stand_w := 0.0
var _steer: Node3D                    ## a wheeled mount's fork, bars and front wheel (node `steer`, art/pipeline/mount_steer.py)
var _steer_rest := Basis.IDENTITY
var _steer_axis := Vector3.UP         ## the steering axis in the mount's frame (data/mounts.json "steer")
var _steer_a := 0.0                   ## how far the bars are turned (rad, + = left)
var _steer_yaw := 0.0
var _steer_max := 0.55
const STEER_GAIN := 0.12              ## rad of lock per rad/s the bike's facing swings
const RIDE_HIPS := 0.91        ## hips height of the Ride pose (m, unscaled)


func _place_rider() -> void:
	var bob := 0.0
	if _stance and is_instance_valid(_stance) and _mount:
		bob = -_stance.dip                            # the rider rides the run's own bob of the saddle (m)
	elif _mount_body >= 0 and is_instance_valid(_mount_sk):
		# a mount whose clips move its whole body (the horse's gallop, rig_mount_quad.py --gallop): the
		# rider rises and falls with its back
		bob = (_mount_sk.global_basis * (_mount_sk.get_bone_pose_position(_mount_body) - _mount_sk.get_bone_rest(_mount_body).origin)).y
	if absf(_incline) > 0.0005:
		# on a slope the saddle tilts with the machine about its wheels' line: the rider sits where it
		# went and leans with it
		var seat := Basis(Vector3.UP, visual.rotation.y) * Basis(Vector3.RIGHT, -_incline) * Vector3(0, _saddle * Game.CHAR_SCALE + bob, -_seat_back)
		visual.position = Vector3(seat.x, seat.y + _sway_y, seat.z)
		visual.rotation.x = -_incline
		return
	visual.rotation.x = 0.0
	var off := Basis(Vector3.UP, visual.rotation.y) * Vector3(0, 0, -_seat_back)
	visual.position = Vector3(off.x, _saddle * Game.CHAR_SCALE + _sway_y + bob, off.z)


## A wheeled mount follows the ground's slope (owner 2026-11-17: "motorbike shall incline when going up
## or down steep places"): the ground under its front and back wheels gives its pitch, eased in.
const INCLINE_HALF := 0.75          ## half the wheelbase, m (x CHAR_SCALE)
const INCLINE_MAX := 0.61           ## rad (35 degrees)
var _incline := 0.0


func _mount_incline() -> void:
	var wm := Game.main.map as WorldMap if Game.main else null
	if wm == null or _mount == null:
		return
	var dt := get_physics_process_delta_time()
	var fwd := Basis(Vector3.UP, visual.rotation.y) * Vector3(0, 0, 1)
	var half := INCLINE_HALF * Game.CHAR_SCALE
	var p := global_position
	var rise := wm.ground_height(p + fwd * half) - wm.ground_height(p - fwd * half)
	var want := clampf(atan2(rise, half * 2.0), -INCLINE_MAX, INCLINE_MAX)
	_incline = lerp_angle(_incline, want, 1.0 - exp(-dt * 8.0))
	_mount.rotation.x = -_incline


## The skateboard's ollie (owner 2026-11-20: "make the skate do an ollie when popping a jump"): as the rider
## jumps the tail snaps down and the nose comes up, the board rises under the feet (the knees fold: SkateStance
## pins the feet to the deck), levels out at the top, dips its nose a little on the way down and lands flat.
const OLLIE_POP := 0.56             ## rad: how far the nose comes up
const OLLIE_DIP := 0.14             ## rad: nose down before it lands
const OLLIE_TUCK := 0.2             ## m (x CHAR_SCALE): how far the board comes up under the rider
var _ollie_t := -1.0                ## s since the pop (-1: on the ground)


## The kickflip: the board turns once about its length (round the middle of the deck), rising under the rider whose
## feet pop off it and come back down on it as it lands flat; KICK_TIME seconds, cut short by landing.
const KICK_TIME := 0.5
const KICK_LIFT := 0.12              ## m (x CHAR_SCALE): the feet over the deck at the top of the flip
var _kick_t := -1.0
var _kick_off := Vector3.ZERO        ## the shift that keeps the deck's middle where it was as it spins


func _kick_step() -> void:
	if _mount == null or _skate == null or not is_instance_valid(_skate):
		_kick_t = -1.0
		return
	_mount.position -= _kick_off
	_kick_off = Vector3.ZERO
	if _kick_t < 0.0:
		return
	_kick_t += get_physics_process_delta_time()
	var k := clampf(_kick_t / KICK_TIME, 0.0, 1.0)
	if k >= 1.0 or (is_on_floor() and _kick_t > 0.1):
		_kick_t = -1.0
		_mount.rotation.z = 0.0
		_skate.flip_roll = 0.0
		_skate.feet_lift = 0.0
		return
	var roll := TAU * k * k * (3.0 - 2.0 * k)
	var b0 := Basis.from_euler(Vector3(_mount.rotation.x, _mount.rotation.y, 0.0)).scaled(_mount.scale)
	_mount.rotation.z = roll
	var pivot := Vector3(0, _skate.deck.y * 0.6, _skate.deck.z)
	_kick_off = b0 * pivot - _mount.transform.basis * pivot + Vector3(0, sin(k * PI) * 0.08 * Game.CHAR_SCALE, 0)
	_mount.position += _kick_off
	_skate.flip_roll = roll
	_skate.feet_lift = sin(k * PI) * KICK_LIFT * Game.CHAR_SCALE / maxf(_mount.scale.y, 0.001)


func _ollie_step() -> void:
	var set_y := _ollie_pose()
	if set_y:                      # (the ollie placed the board's height afresh: the flip's old lift is gone from it)
		_kick_off.y = 0.0
	_kick_step()


## The ollie's board pose; true when it set the board's height this frame.
func _ollie_pose() -> bool:
	if _ollie_t < 0.0 or _mount == null:
		return false
	_ollie_t += get_physics_process_delta_time()
	if is_on_floor() and _ollie_t > 0.12:
		_ollie_t = -1.0
		_mount.position.y = 0.0
		_mount.rotation.x = -_incline
		return true
	var u := clampf(_ollie_t / (2.0 * JUMP_VELOCITY / GRAVITY), 0.0, 1.0)
	var pitch := 0.0
	if u < 0.22:
		pitch = OLLIE_POP * sin(u / 0.22 * PI * 0.5)
	elif u < 0.55:
		pitch = OLLIE_POP * (0.5 + 0.5 * cos((u - 0.22) / 0.33 * PI))
	else:
		pitch = -OLLIE_DIP * sin((u - 0.55) / 0.45 * PI)
	_mount.rotation.x = -(_incline + pitch)
	_mount.position.y = sin(u * PI) * OLLIE_TUCK * Game.CHAR_SCALE
	return true


## A mount standing still breathes (owner 2026-10-22: "a very subtle shake, very minimal"): a few
## millimetres up and down and a fraction of a degree of roll and pitch, the rider with it; it
## fades out as the mount walks off.
var _sway_t := 0.0
var _sway := 0.0
var _sway_y := 0.0


func _idle_sway(moving: bool) -> void:
	var dt := get_physics_process_delta_time()
	_sway = move_toward(_sway, 0.0 if moving else 1.0, dt * 2.5)
	_sway_t += dt
	_sway_y = (sin(_sway_t * 2.1) * 0.004 + sin(_sway_t * 5.3 + 0.7) * 0.0012) * Game.CHAR_SCALE * _sway
	_mount.position.y = _sway_y
	_mount.rotation.z = deg_to_rad(sin(_sway_t * 1.4) * 0.35) * _sway
	_mount.rotation.x = deg_to_rad(sin(_sway_t * 1.9 + 1.0) * 0.25) * _sway


## The ridden mount takes the dye its model has now (after the Costume Tailor changed it).
func redye_mount() -> void:
	if mounted and _mount and is_instance_valid(_mount):
		Dyes.apply_mount(_mount, AssetPaths.mount(PlayerData.mount_model), PlayerData.mount_dye())
		Net.profile_changed()


func toggle_mount(model_id := "") -> void:
	# (no mount named: the one last ridden, the Rental Master's Peco Peco look among them)
	if model_id == "":
		model_id = PlayerData.mount_model if PlayerData.mount_model != "" else MOUNT
	if not AssetPaths.has_mount(model_id):
		model_id = MOUNT
	if mounted:
		mounted = false
		if _mount:
			_mount.queue_free()
		visual.position = Vector3.ZERO
		visual.rotation.x = 0.0             # (off a bike that leant on a slope)
		_incline = 0.0
		if _ride_legs and is_instance_valid(_ride_legs):
			_ride_legs.queue_free()
		_ride_legs = null
		if _ride_arms and is_instance_valid(_ride_arms):
			_ride_arms.queue_free()
		_ride_arms = null
		if _skate and is_instance_valid(_skate):
			_skate.queue_free()
		_skate = null
		_ollie_t = -1.0
		_mount = null
		_mount_anim = null
		_mount_sk = null
		_mount_body = -1
		visual.position.y = 0.0
		Game.message("You dismount.")
	else:
		if dead:
			return
		sitting = false
		mounted = true
		PlayerData.mount_model = model_id
		var mp := AssetPaths.mount(model_id)
		# the preloaded scene is kept for good: freed on dismount, the next summon would reload
		# it from disk (a ~200 ms freeze every time after the first)
		if not _mount_scenes.has(mp):
			var packed: PackedScene = ResourceLoader.load_threaded_get(mp) if ResourceLoader.load_threaded_get_status(mp) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else null
			_mount_scenes[mp] = packed if packed else load(mp)
		_mount = (_mount_scenes[mp] as PackedScene).instantiate()
		if _mount_specs.is_empty():
			_mount_specs = JSON.parse_string(FileAccess.get_file_as_string("res://data/mounts.json"))
		var spec: Dictionary = (_mount_specs as Dictionary).get(model_id, {})
		_mount.scale *= Game.CHAR_SCALE * float(spec.get("scale", 1.0))
		add_child(_mount)
		Dyes.apply_mount(_mount, mp, PlayerData.mount_dye(model_id))        # (the Costume Tailor's "Dye a mount")
		_mount_anim = _mount.find_child("AnimationPlayer", true, false)
		_mount_still = bool(spec.get("still", false))
		# a rider's mount keeps its standing stance as it runs (MountStance; RO3's Peco pitched forward)
		_stance = null
		var msk: Skeleton3D = null
		for sk3 in _mount.find_children("*", "Skeleton3D", true, false):
			msk = sk3
			break
		_mount_sk = msk
		_mount_body = msk.find_bone("Body") if msk != null else -1
		if msk != null and _mount_anim != null and _mount_anim.has_animation("Idle") and msk.find_bone("Bip001 Spine") >= 0:
			_stance = MountStance.new()
			_stance.anim = _mount_anim
			msk.add_child(_stance)
		if (_mount_anim == null or _mount_anim.get_animation_list().is_empty()) and not _mount_still:
			_mount_anim = _mount_bob(_mount)
		if _mount_anim != null and not _mount_anim.get_animation_list().is_empty():
			for n in _mount_anim.get_animation_list():
				_mount_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
			if _mount_anim.has_animation("Idle"):
				_mount_anim.play("Idle")
		else:
			_mount_anim = null
		# wheels (art/pipeline/mount_wheels.py: wheel_* parts on their axles, axles along X): they roll
		# as the mount moves (owner 2026-11-14, the motorbike)
		# [node, radius, its rest transform, its middle (own space), angle, +1 / -1: the way its X turns
		# it forward (the top of a wheel rolling forward, the bike's +Z, goes forward)]
		# a little exhaust smoke from the back (owner 2026-11-18: "make the motorbike mount smoke a little
		# from the rear"): mounts.json "exhaust" = the pipe ends in the model's own space
		_exhaust = []
		for e in spec.get("exhaust", []):
			var sm := _exhaust_smoke()
			_mount.add_child(sm)
			sm.position = Vector3(float(e[0]), float(e[1]), float(e[2]))
			_exhaust.append(sm)
		_wheels = []
		for w in _mount.find_children("wheel*", "MeshInstance3D", true, false):
			var ab: AABB = (w as MeshInstance3D).get_aabb()
			var r := maxf(ab.size.y, ab.size.z) * 0.5 * (w as Node3D).global_transform.basis.get_scale().y
			if r > 0.01:
				var axle: Vector3 = _mount.global_transform.basis.inverse() * (w as Node3D).global_transform.basis.x
				# (the origin is on the axle: art/pipeline/mount_wheel_fix.py fits the tread's circle; the box's
				# middle is not, a stray piece or a fender strip pulls it off)
				_wheels.append([w, r, (w as Node3D).transform, Vector3.ZERO, 0.0, 1.0 if axle.x >= 0.0 else -1.0])
		# its side stand (owner 2026-11-15: "put it's ground support up when moving and down when
		# stopped"): a node `stand` on its pivot; mounts.json gives the way it points down and folded
		_stand = _mount.find_child("stand*", true, false) as Node3D
		_stand_w = 0.0
		if _stand and spec.has("stand"):
			var sd: Array = spec.stand.down
			var su: Array = spec.stand.up
			_stand_rest = _stand.basis
			_stand_q = Quaternion(Vector3(sd[0], sd[1], sd[2]).normalized(), Vector3(su[0], su[1], su[2]).normalized())
		else:
			_stand = null
		_steer = _mount.find_child("steer", true, false) as Node3D
		_steer_a = 0.0
		if _steer and spec.has("steer"):
			var ax: Array = spec.steer.axis
			_steer_axis = (Vector3(ax[1][0], ax[1][1], ax[1][2]) - Vector3(ax[0][0], ax[0][1], ax[0][2])).normalized()
			_steer_rest = _steer.basis
			_steer_max = float(spec.steer.get("max", 0.55))
			_steer_yaw = visual.rotation.y
		else:
			_steer = null
		# the rider sits on the mount's back: ~60% of its height (the head stands higher)
		# the rider sits in the saddle (data/mounts.json, measured from the back profile): hips on the
		# seat, legs down the flanks; the seat lies behind the mount's centre, so it turns with it
		var box := AABB()
		var first := true
		for mi in _mount.find_children("*", "MeshInstance3D", true, false):
			var ab: AABB = (mi as MeshInstance3D).get_aabb()
			box = ab if first else box.merge(ab)
			first = false
		var seat_y := box.end.y * float(spec.get("seat_height", 0.6)) * _mount.scale.y
		_seat_back = box.size.z * float(spec.get("seat_back", 0.0)) * _mount.scale.z
		_saddle = (seat_y - RIDE_HIPS * Game.CHAR_SCALE) / Game.CHAR_SCALE + 0.07     # sit on the seat, not in it
		var skate := String(spec.get("stance", "")) == "skate"
		if skate:
			_saddle = seat_y / Game.CHAR_SCALE       # feet on the deck (seat_height = the deck's top)
		_place_rider()
		if skate and visual.skeleton:
			_skate = SkateStance.new()
			visual.skeleton.add_child(_skate)
			SkateStance.stand_on(_skate, _mount, seat_y)
		elif visual.skeleton:
			_ride_legs = RideLegs.new()
			_ride_legs.spread = clampf(box.size.x * _mount.scale.x / (0.6 * Game.CHAR_SCALE) - 1.0, 0.2, 1.0)
			visual.skeleton.add_child(_ride_legs)
			# the hands on the mount's back in front (owner 2026-10-25: the cat mount)
			_setup_ride_arms.call_deferred(spec)
		Sound.play("mount", 0.0)
		# its own voice (data/mounts.json "sound": the bike's engine, the dino's growl, the cat's meow)
		MountSound.attach(_mount, self, spec)
		# a soft glow like First Aid's, in warm gold (owner: the big summon effect was too much)
		SkillFx.heal_glow(Game.main.map, global_position, Color(1.0, 0.85, 0.45), Color(1.0, 0.92, 0.65))
		Game.message("You mount your %s. (2.5× movement speed)" % String(spec.get("name", "mount")), Game.COLOR_GOOD)
	PlayerData.mounted = mounted
	PlayerData.recalc()               # riding changes attack speed, weight and spear damage
	PlayerData.changed.emit()


## The hands on the mount's back in front (owner 2026-10-25: "when using the cat mount, make sure
## player touches the mount with their hands"), measured on the seated pose once the Ride clip plays.
func _setup_ride_arms(spec: Dictionary) -> void:
	for _i in 3:
		await get_tree().process_frame
	var vsk := visual.skeleton
	if not mounted or _mount == null or vsk == null or vsk.find_bone("LeftUpperArm") < 0 or _ride_arms:
		return
	_mount.rotation.y = visual.rotation.y      # (as it walks: the grips go on in its frame)
	var g := func(b: String) -> Vector3: return vsk.global_transform * vsk.get_bone_global_pose(vsk.find_bone(b)).origin
	var frame := Transform3D(Basis(Vector3.UP, visual.global_rotation.y), g.call("Hips"))
	var reach: float = g.call("LeftUpperArm").distance_to(g.call("LeftLowerArm")) + g.call("LeftLowerArm").distance_to(g.call("LeftHand"))
	var hold := {} if spec.has("grips") else RideArms.make_grips(_mount, frame, [g.call("LeftUpperArm"), g.call("RightUpperArm")], g.call("Spine"), reach,
		float(spec.get("grip_half", 0.12)) * Game.CHAR_SCALE)
	if spec.has("grips"):
		# a machine's own grips (data/mounts.json, mount-local metres: [left, right]; the motorbike's
		# handlebar ends): the hands go there, not to the top of its body
		var marks: Array = []
		for q in spec.grips:
			var m3 := Node3D.new()
			m3.position = Vector3(float(q[0]), float(q[1]), float(q[2]))
			_mount.add_child(m3)
			if _steer:
				m3.reparent(_steer, true)         # (the hands go round with the bars)
			marks.append(m3)
		# the rider leans over the tank just enough that the palms reach the grips with the elbows a little bent
		# (sitting upright the bars were out of reach: the hands stopped 19 cm short, owner 2026-11-30)
		var inv := frame.affine_inverse()
		var piv: Vector3 = inv * (g.call("Spine") as Vector3)
		var palm := 0.12 * reach
		var lean := 0.0
		for step in 15:
			lean = deg_to_rad(2.5 * step)
			var ok := true
			for k in 2:
				var sh: Vector3 = inv * (g.call(["LeftUpperArm", "RightUpperArm"][k]) as Vector3)
				sh = piv + Basis(Vector3.RIGHT, lean) * (sh - piv)
				if sh.distance_to(inv * (marks[k] as Node3D).global_position) - palm > 0.93 * reach:
					ok = false
			if ok:
				break
		hold = {"grips": marks, "lean": lean, "palm": palm}
	if not hold.is_empty():
		_ride_arms = RideArms.new()
		_ride_arms.grips = hold.grips
		_ride_arms.lean = float(hold.lean)
		_ride_arms.palm = float(hold.get("palm", 0.0))
		vsk.add_child(_ride_arms)


## An unrigged mount model: a pivot with generated Idle (breathing) and Walk / Run (bob + sway).
func _mount_bob(m: Node3D) -> AnimationPlayer:
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	for ch in m.get_children():
		m.remove_child(ch)
		pivot.add_child(ch)
	m.add_child(pivot)
	var ap := AnimationPlayer.new()
	m.add_child(ap)
	ap.root_node = NodePath("..")
	var lib := AnimationLibrary.new()
	for spec in [["Idle", 1.6, 0.012, 0.0], ["Walk", 0.5, 0.05, 0.05], ["Run", 0.34, 0.07, 0.07]]:
		var a := Animation.new()
		a.length = float(spec[1])
		var t := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(t, NodePath("Pivot:position:y"))
		var r := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(r, NodePath("Pivot:rotation:z"))
		for k in 5:
			var f := k / 4.0
			a.track_insert_key(t, a.length * f, float(spec[2]) * sin(f * TAU * 2.0) / maxf(m.scale.y, 0.01))
			a.track_insert_key(r, a.length * f, float(spec[3]) * sin(f * TAU))
		lib.add_animation(String(spec[0]), a)
	ap.add_animation_library("", lib)
	return ap


# ------------------------------------------------------------------ path-finding

func _follow_path(goal: Vector3, arrive := 0.15) -> Vector3:
	if _path_goal.distance_to(goal) > 0.5 or _path_t <= 0.0 or _path.is_empty():
		_repath(goal)
	while _path_i < _path.size() and _flat_dist(_path[_path_i]) < 0.2:
		_path_i += 1
	if _path_i >= _path.size() or _flat_dist(goal) < arrive:
		return Vector3.ZERO
	var to := _path[_path_i] - global_position
	to.y = 0
	return to.normalized() if to.length() > 0.001 else Vector3.ZERO


func _repath(goal: Vector3) -> void:
	_path_goal = goal
	_path_t = 0.6
	_path_i = 0
	_path = PackedVector3Array()
	var wm := Game.main.map as WorldMap
	if wm:
		if wm.clear_between(global_position, goal):
			_path = PackedVector3Array([goal])
		else:
			_path = wm.find_path(global_position, goal)
	if _path.is_empty():
		_path = PackedVector3Array([goal])


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _walk_to_ground(point: Vector3) -> void:
	var cell := point
	var wm := Game.main.map as WorldMap
	if wm and not wm.is_walkable(wm.cell_at(point)):
		cell = wm.cell_center(wm.nearest_walkable(wm.cell_at(point), 12))
	target = null
	_pending_skill = ""
	sitting = false
	_ground_goal = cell
	_path = PackedVector3Array()
	if autorun:     # a click steers the auto-run at once (even when the path resolves this frame)
		var to := cell - global_position
		to.y = 0.0
		if to.length() > 0.3:
			_autorun_dir = to.normalized()
			_autorun_clicked = true
	_dest_marker.global_position = cell + Vector3(0, 0.08, 0)
	_dest_marker.visible = bool(Settings.get_value("tile_cursor"))
	if not _lmb_held or _hold_t > 0.2:
		_click_ripple(cell)


## Ground under the cursor, or (over a unit / the sky) the cursor direction at foot height.
func _held_walk_point() -> Vector3:
	if _hover.get("kind") == "ground":
		return _hover.position
	if get_viewport().gui_get_hovered_control() != null:
		return Vector3.INF
	var mouse := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(mouse)
	var dir := camera.project_ray_normal(mouse)
	var plane := Plane(Vector3.UP, global_position.y)
	var hit = plane.intersects_ray(from, dir)
	if hit == null:
		return Vector3.INF
	var flat: Vector3 = hit - global_position
	flat.y = 0
	if flat.length() < 0.4:
		return Vector3.INF
	return global_position + flat.limit_length(12.0)


func walk_to(point: Vector3) -> void:
	_walk_to_ground(point)


var _overweight_said := -10.0


## Over the weight limit: a word now and then (not every frame the player pushes a key).
func _overweight_note(now := false) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	if not now and t - _overweight_said < 4.0:
		return
	_overweight_said = t
	Game.message("You are overweight (%d / %d): drop, sell, store or mail something to move, attack or use skills again."
		% [PlayerData.weight() / 10, PlayerData.max_weight() / 10], Game.COLOR_WARN)


# ------------------------------------------------------------------ clicking / hover

func _build_markers() -> void:
	_cell_cursor = Node3D.new()  # (kept for compatibility; nothing follows the mouse now)
	_cell_cursor.visible = false
	add_child(_cell_cursor)
	_dest_marker = _ring_mesh(Color(NavGuide.color().lightened(0.15), 0.95), 0.5)
	_ground_ring = _ring_mesh(Color(0.5, 0.85, 1.0, 0.75), 1.0)
	_lock_ring = _ground_decal(false)
	_area_disc = _ground_decal(true)


# ------------------------------------------------------------------ skill aim (owner 2026-10-21)
# A single-target skill locks on the monster under (or nearest) the pointer, a ring at its feet,
# like the original; an area skill shows the ground it covers as a washed-out purple circle.

var _lock_ring: GroundCircle
var _area_disc: GroundCircle
var _lock: Monster = null
static var _circle_tex := {}


## A circle laid on the ground (it follows slopes and steps): the purple area fill, or the red
## lock-on ring.
func _ground_decal(area: bool) -> GroundCircle:
	var key := "area" if area else "lock"
	if not _circle_tex.has(key):
		var g := Gradient.new()
		if area:
			g.offsets = PackedFloat32Array([0.0, 0.82, 0.93, 0.985, 1.0])
			g.colors = PackedColorArray([Color(0.62, 0.42, 1.0, 0.16), Color(0.62, 0.42, 1.0, 0.24), Color(0.78, 0.62, 1.0, 0.62),
				Color(0.78, 0.62, 1.0, 0.35), Color(0.78, 0.62, 1.0, 0.0)])
		else:
			g.offsets = PackedFloat32Array([0.0, 0.66, 0.74, 0.86, 0.95, 1.0])
			g.colors = PackedColorArray([Color(1, 0.3, 0.25, 0.0), Color(1, 0.3, 0.25, 0.0), Color(1, 0.38, 0.28, 0.85),
				Color(1, 0.55, 0.35, 0.95), Color(1, 0.3, 0.25, 0.3), Color(1, 0.3, 0.25, 0.0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 256
		t.height = 256
		_circle_tex[key] = t
	var c := GroundCircle.make(_circle_tex[key])
	add_child(c)
	return c


func _place_decal(d: GroundCircle, at: Vector3, r: float) -> void:
	d.place(at, r)


## The monster a single-target skill would hit: the one under the pointer, else the one nearest
## to where the pointer meets the ground (a magnet, kept while the pointer stays close).
func _lock_target() -> Monster:
	var h := hovered_monster()
	if h != null:
		return h
	if not _hover.has("position"):
		return null
	var at: Vector3 = _hover.position
	if is_instance_valid(_lock) and _lock.is_alive() and _flat(_lock.global_position, at) < 3.2:
		return _lock
	var best: Monster = null
	var bd := 2.2
	for m in Game.main.map.monsters_near(at, 3.0):
		if m.is_alive() and not m.doomed():
			var d := _flat(m.global_position, at)
			if d < bd:
				bd = d
				best = m
	return best


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _update_aim(over_ui: bool) -> void:
	_lock = null
	_lock_ring.visible = false
	_area_disc.visible = false
	if _targeting == "" or _targeting.begins_with("TAME:") or over_ui:
		return
	var r := float(SkillEngine.spec(_targeting).get("radius", 0.0))
	if SkillEngine.is_ground(_targeting):
		if _hover.has("position"):
			_place_decal(_area_disc, _hover.position, maxf(r, 1.0))
		return
	if SkillEngine.needs_enemy(_targeting):
		_lock = _lock_target()
		if _lock != null:
			var pulse := 1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.008)
			_place_decal(_lock_ring, _lock.global_position, maxf(_lock.radius * 1.5, 0.8) * pulse)
			if r > 0.0:
				_place_decal(_area_disc, _lock.global_position, r)


## A self-centred area skill marks the ground it covers for a moment as it fires.
func _flash_area(r: float) -> void:
	var d := _ground_decal(true)
	_place_decal(d, global_position, r)
	var mat := d.material_override as StandardMaterial3D
	var tw := create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.6).set_delay(0.25)
	tw.tween_callback(d.queue_free)


func _ring_mesh(color: Color, radius: float) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.86
	torus.outer_radius = radius
	torus.rings = 32
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	torus.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = torus
	mi.scale = Vector3(1, 0.25, 1)
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.visible = false
	add_child(mi)
	return mi


## Expanding ripple where the player clicked (the destination ring keeps pulsing until arrival).
func _click_ripple(at: Vector3) -> void:
	if not bool(Settings.get_value("tile_cursor")):
		return
	var r := _ring_mesh(Color(NavGuide.color(), 0.9), 0.35)      # purple, like the navigation arrows
	r.visible = true
	r.global_position = at + Vector3(0, 0.08, 0)
	var tw := r.create_tween()
	tw.set_parallel(true)
	tw.tween_property(r, "scale", Vector3(3.0, 0.25, 3.0), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(r, "transparency", 1.0, 0.45)
	tw.chain().tween_callback(r.queue_free)


func _ray_under_mouse() -> Dictionary:
	return ray_at(get_viewport().get_mouse_position())


## What the pointer at `screen` is over. A living monster always wins over loot (owner 2026-11-12:
## "always prioritize mouse attacking monster over picking up loot"): drops in the way are looked
## through, and a monster standing over them close to the pointer's line is taken even where its
## model is wider than its collider. Loot alone is picked as before.
func ray_at(screen: Vector2) -> Dictionary:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = [get_rid()]
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 300.0, CLICK_MASK, skip)
	var hit := space.intersect_ray(q)
	if not (hit.get("collider") is DropItem):
		return hit
	var loot := hit
	for i in 8:                                   # through every drop on the line
		skip.append((hit.collider as CollisionObject3D).get_rid())
		q.exclude = skip
		hit = space.intersect_ray(q)
		var c = hit.get("collider")
		if c is Monster and (c as Monster).is_alive():
			return hit
		if not (c is DropItem):
			break
	var best: Monster = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m == null or not m.is_alive() or m.global_position.distance_to(loot.position) > 4.0:
			continue
		var feet := m.global_position
		var pts := Geometry3D.get_closest_points_between_segments(from, from + dir * 300.0, feet, feet + Vector3.UP * maxf(m.model_height, 0.3))
		var d := (pts[0] as Vector3).distance_to(pts[1])
		if d < maxf(0.5, m.model_height * 0.35) and d < best_d:
			best = m
			best_d = d
	if best:
		return {"collider": best, "position": best.global_position + Vector3.UP * best.model_height * 0.5, "normal": Vector3.UP}
	return loot


## World point under the mouse (for item drops etc).
func mouse_ground_point() -> Vector3:
	var h := _ray_under_mouse()
	return h.position if h else global_position


var test_hover := {}          ## tests: a fixed pointer (what the mouse would be over)


func hovered_monster() -> Monster:
	var c = _hover.get("collider")
	return c if c is Monster and c.is_alive() else null


func _update_hover() -> void:
	if _rotating:
		return
	var over_ui := get_viewport().gui_get_hovered_control() != null
	_hover = test_hover if not test_hover.is_empty() else ({} if over_ui else _ray_under_mouse())
	var c = _hover.get("collider")
	var shape := Input.CURSOR_ARROW
	if c is Monster and c.is_alive():
		_hover.kind = "monster"
		shape = Input.CURSOR_CROSS
		c.show_hover()
	elif c is Npc or c is DropItem:
		_hover.kind = "npc" if c is Npc else "drop"
		shape = Input.CURSOR_POINTING_HAND
		c.show_hover()
	elif c is PopBot:
		_hover.kind = "player"
		c.show_hover()
	elif c is StaticBody3D and c.has_meta("pet") and c.get_parent() is PetNode:
		_hover.kind = "pet"
		shape = Input.CURSOR_POINTING_HAND
		(c.get_parent() as PetNode).show_hover()
	elif c is StaticBody3D and c.has_meta("ground"):
		_hover.kind = "ground"
	# the mouse over our own character (the pick ray skips it): our name below us, like RO
	if _tag and camera:
		var sp := camera.unproject_position(global_position + Vector3(0, 0.9 * Game.CHAR_SCALE, 0))
		var mp := get_viewport().get_mouse_position() if pointer_at == Vector2.INF else pointer_at
		var ht := 90.0 * 23.0 / maxf(_cam_dist, 4.0)
		_tag.visible = not over_ui and absf(mp.x - sp.x) < ht * 0.4 and absf(mp.y - sp.y) < ht
	_update_cursor(over_ui)
	if not over_ui:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _handle_click() -> void:
	var c = _hover.get("collider")
	if _targeting != "":
		_click_target()
		return
	match _hover.get("kind", ""):
		"npc":                        # owner: talking works from anywhere, no walking over
			_cancel_orders()
			sitting = false
			_talk_to(c)
		"monster", "drop":
			_cancel_orders()
			target = c
			sitting = false
		"ground":
			_walk_to_ground(_hover.position)


func _pursue_target() -> Vector3:
	var dist := _flat_dist(target.global_position)
	var reach := PICKUP_RANGE
	if target is Monster:
		if not target.is_alive():
			target = null
			_pending_skill = ""
			return Vector3.ZERO
		# a big monster is fought from a cell outside its body, not from inside its model (owner
		# 2026-10-27: "attack larger monsters from one cell apart, instead of colliding with their
		# models"): its body radius comes from its mesh, `radius` from its RO size
		reach = maxf(float(PlayerData.st.attack_range) + target.radius, (target as Monster).melee_reach())
		if _pending_skill != "":
			reach = maxf(SkillEngine.cast_range(_pending_skill, float(PlayerData.st.attack_range), PlayerData.skill_level(_pending_skill)) + target.radius, (target as Monster).melee_reach())
	elif target is Npc:
		reach = maxf(TALK_RANGE, (target as Npc).talk_reach)
	if dist > reach:
		var dir := _follow_path(target.global_position, 0.0)
		if dir == Vector3.ZERO:
			var to := target.global_position - global_position
			to.y = 0
			dir = to.normalized()
		return dir
	if target is Monster:
		if _pending_skill != "":
			var sk := _pending_skill
			_pending_skill = ""
			_begin_cast(sk, target)
		else:
			_try_attack(target)
	elif target is Npc:
		var npc: Npc = target
		target = null
		_talk_to(npc)
	elif target is DropItem:
		var drop: DropItem = target
		target = null
		_pick_up(drop)
	return Vector3.ZERO


# ------------------------------------------------------------------ basic attacks

func _try_attack(mon: Monster) -> void:
	# a travel mount: off it, then the swing (owner 2026-10-25: "automatically dismount when going for
	# an attack"); a Knight's or Crusader's Peco Peco fights (owner 2026-11-14: "when riding a peco peco,
	# player does not leave the mount when attacking")
	if mon.doomed():                  # (its bar is empty: a skill's last hits are landing, then it falls)
		target = null
		return
	if mounted and not PlayerData.riding():
		toggle_mount()
	if incapacitated():
		return
	_face_now(mon.global_position)
	# no swings while a skill is being cast or its strikes are landing
	if _attack_cd > 0.0 or _action_lock > 0.0 or _casting != "" or _strike_series > 0:
		return
	if PlayerData.weight_ratio() >= 0.9:          # (RO: 90% and over, no attacks; over 100%, not a step)
		if PlayerData.overweight():
			_overweight_note(true)
		else:
			Game.message("You are carrying too much weight to attack.", Game.COLOR_WARN)
		target = null
		return
	var need := GameDB.attack_ammo(String(PlayerData.st.weapon_type))     # (instruments and whips: arrows too)
	if need != "" and not PlayerData.has_ammo([need]):
		Game.message("Please equip the proper ammunition first.", Game.COLOR_WARN)
		target = null
		return
	if hidden_mode:
		toggle_hide()
	var delay: float = PlayerData.st.attack_delay
	_attack_cd = delay
	var anim_name := attack_anim()
	var timing := visual.attack_timing(anim_name, delay)     # ASPD: same rule for every class
	var play_time: float = timing[2]
	visual.replay(anim_name, timing[0])
	if _mform:
		_mform.strike()
	visual.aim_at(mon.aim_point(), play_time, float(timing[1]))       # swing / shoot at the body, not the air
	visual.nock_element = String(PlayerData.st.get("element", "Neutral"))     # (the arrow on the string)
	if String(PlayerData.st.weapon_type) == "Musical":
		visual.play_instrument(delay + 0.25)      # played with both hands, the shot off its strings, on through the next
	_action_lock = play_time
	# /nc off = classic client: one click is one swing; hold Ctrl (or Shift on a Mac) to keep attacking
	if not bool(Settings.get_value("noctrl")) and not (Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_SHIFT)):
		target = null
	await get_tree().create_timer(float(timing[1])).timeout      # the clip's own hit frame
	if dead or not is_instance_valid(mon) or not mon.is_alive():
		return
	if PlayerData.st.ranged:      # the shot in the element it strikes with: the arrow's, an endow's (owner 2026-10-22)
		ElemFx.ammo_shot(visual.shot_point(), mon.aim_point(), String(PlayerData.st.weapon_type), PlayerData.ammo_in_use(), "",
			String(PlayerData.st.get("element", "Neutral")))
	if need != "":
		PlayerData.use_ammo()          # one arrow / bullet / sphere per shot
	var hits := 1
	var mult := 100.0
	var shown_only := false
	var da_lv := double_attack_level()
	if da_lv > 0 and randf() * 100.0 < da_lv * 5:
		hits = 2
	elif String(PlayerData.st.get("weapon_type", "")) == "Revolver" and PlayerData.skill_level("GS_CHAINACTION") > 0 \
			and randf() * 100.0 < 5.0 * PlayerData.skill_level("GS_CHAINACTION"):
		hits = 2                    # Chain Action: a handgun fires twice, 5% a level (rAthena; it did nothing before)
	elif randf() * 100.0 < 30 - PlayerData.skill_level("MO_TRIPLEATTACK") and PlayerData.skill_level("MO_TRIPLEATTACK") > 0:
		hits = 3
		shown_only = true           # RO: (100+20*lv)% in all, drawn as three blows (HitCount -3)
		mult = 100.0 + 20.0 * PlayerData.skill_level("MO_TRIPLEATTACK")
		note_combo("MO_TRIPLEATTACK")       # Raging Quadruple Blow may follow
	var r := Combat.physical(fighter(), mon.fighter(), mult)
	if Buffs.has(PlayerData.buffs, "SC_SACRIFICE"):
		# Martyr's Reckoning: the next five blows strike with 9% of MaxHP x (90 + 10 a level)%, past
		# DEF and flee, Neutral, and each costs 9% of MaxHP
		var mr := fighter().duplicate()
		mr.merge({"batk": PlayerData.max_hp() * 9 / 100, "watk": 0, "weapon_type": "Fist", "arrow_atk": 0, "overrefine": 0, "refine_atk": 0, "mastery": 0}, true)
		r = Combat.physical(mr, mon.fighter(), 90.0 + 10.0 * Buffs.value(PlayerData.buffs, "SC_SACRIFICE") + 0.01, "Neutral", true, 1000)
		hits = 1
		PlayerData.heal(-mini(PlayerData.hp - 1, PlayerData.max_hp() * 9 / 100), 0)
		_absorb["SC_SACRIFICE"] = int(_absorb.get("SC_SACRIFICE", 1)) - 1
		if int(_absorb["SC_SACRIFICE"]) <= 0:
			PlayerData.buffs.erase("SC_SACRIFICE")
			PlayerData.recalc()
	var lw := PlayerData.left_weapon_id()
	if lw != "" and not r.miss:      # dual wield: right hand 50% + 10% per Righthand Mastery
		r.damage = int(r.damage) * (50 + 10 * PlayerData.skill_level("AS_RIGHT")) / 100
		if int(r.damage) == 0 and _element_ratio(mon) > 0:
			r.damage = 1
	mon.hold_death()           # a two-handed strike: the first blow can't drop it before the second
	mon.last_hit_kind = "long" if bool(PlayerData.st.get("ranged", false)) else "melee"
	mon.take_hit(int(r.damage) * (1 if shown_only else hits), r.crit, self, r.miss, hits)
	# the second blade lands on its own beat of the two-handed strike (owner 2026-10-21: "katar
	# attacks shall hit twice like dual dagger builds")
	var second_at := clampf(play_time * 0.22, 0.08, 0.25)
	if lw != "" and is_instance_valid(mon) and mon.is_alive():
		# ...and the left hand: 30% + 10% per Lefthand Mastery, its own weapon (rAthena pre-re)
		var l := Combat.physical(PlayerData.left_fighter(fighter()), mon.fighter(), mult)
		if not l.miss:
			l.damage = int(l.damage) * (30 + 10 * PlayerData.skill_level("AS_LEFT")) / 100
			if int(l.damage) == 0 and _element_ratio(mon) > 0:
				l.damage = 1
		_second_hit(mon, int(l.damage), l.crit, l.miss, second_at)
	elif PlayerData.st.weapon_type == "Katar" and not r.miss and is_instance_valid(mon) and mon.is_alive():
		# Katar: the second blade's hit is 1% + 2% per Double Attack level of the first (rAthena
		# pre-re); never less than 1 when the first one hurt
		var k2 := int(r.damage) * (1 + 2 * PlayerData.skill_level("TF_DOUBLE")) / 100
		if k2 == 0 and int(r.damage) > 0:
			k2 = 1
		if k2 != 0:
			_second_hit(mon, k2, false, false, second_at)
	if is_instance_valid(mon):
		mon.release_hold()
	if not r.miss:
		Combat.on_hit_effects(fighter(), mon)       # gear status chances (bAddEff)
		CardFx.on_attack(self, mon, int(r.damage) * hits)       # Autospell, drain, splash... (cards)
		_stance_kick(mon)
		# the falcon's own Blitz Beat (owner 2026-11-15: "falcon shall attack automatically sometimes
		# like in original RO")
		if PlayerData.falcon and PlayerData.st.weapon_type == "Bow" and PlayerData.skill_level("HT_BLITZBEAT") > 0 \
				and randi() % 1000 <= int(PlayerData.st.luk) * 10 / 3 + 1 and is_instance_valid(mon) and mon.is_alive():
			auto_blitz(mon, mini(PlayerData.skill_level("HT_BLITZBEAT"), (PlayerData.job_level + 9) / 10))
		# Hindsight (rAthena battle.cpp): 5 + 2 a level %; the chosen spell at its level, or half of it
		# (half the time), or one less (35 in 100); it costs two thirds of the spell's SP
		if Buffs.has(PlayerData.buffs, "SC_AUTOSPELL") and randf() * 100.0 < 5 + 2 * Buffs.value(PlayerData.buffs, "SC_AUTOSPELL") and is_instance_valid(mon) and mon.is_alive():
			var hv: Array = PlayerData.buffs.SC_AUTOSPELL.get("vals", [])
			var spell := String(hv[0]) if hv.size() >= 2 else "MG_FIREBOLT"
			var slv := int(hv[1]) if hv.size() >= 2 else 1
			var roll := randi() % 100
			if SkillEngine.linked(self, ["Sage"]):
				roll = 0                # the Sage's spirit: always at its full level
			if slv > 1:
				slv = slv / 2 if roll >= 50 else (slv - 1 if roll >= 15 else slv)
			var cost := SkillEngine.sp_cost(spell, slv) * 2 / 3
			if PlayerData.sp >= cost:
				PlayerData.heal(0, -cost)
				SkillEngine.execute(self, spell, slv, mon)


## The other hand's blow of a two-handed strike (dual wield, katar), a moment after the first.
func _second_hit(mon: Monster, dmg: int, crit: bool, miss: bool, after: float) -> void:
	mon.hold_death()             # (held from the first blow; released after this one)
	await get_tree().create_timer(after).timeout
	if is_instance_valid(mon):
		if mon.is_alive():
			mon.take_hit(dmg, crit, self, miss)
		mon.release_hold()


## Element modifier (%) of the player's attack element against a monster.
func _element_ratio(mon: Monster) -> int:
	var f := mon.fighter()
	return GameDB.attr_mod(String(PlayerData.st.get("element", "Neutral")), String(f.def_element), int(f.def_element_level))


## Multi-hit skill strikes: one weapon swing per hit, each hit's share of the damage on its own
## swing, then the yellow total (as RO shows a combo). A whole series takes about 1.6 s.
var _strike_series := 0          ## series running (the cast's single skill motion is skipped)


func strike_series(mon: Monster, total: int, crit: bool, hits: int) -> void:
	await strike_series_multi([[mon, total, crit]], hits)


## The same for several targets at once (area skills): one swing per hit, every target takes
## its share of that hit.
func strike_series_multi(targets: Array, hits: int) -> void:
	_strike_series += 1
	var clip := attack_anim()
	var per := clampf(1.6 / hits, 0.16, 0.32)
	var timing := visual.attack_timing(clip, per / 0.9)
	_action_lock = maxf(_action_lock, per * hits)
	var dealt := {}
	for t in targets:
		if is_instance_valid(t[0]):
			(t[0] as Monster).hold_death()      # every hit lands, then it falls
	for k in hits:
		var live := targets.filter(func(t): return is_instance_valid(t[0]) and (t[0] as Monster).is_alive())
		if live.is_empty():
			break
		_face_now((live[0][0] as Monster).global_position)
		visual.replay(clip, float(timing[0]))
		visual.aim_at((live[0][0] as Monster).aim_point(), per, float(timing[1]))
		_lunge((live[0][0] as Monster).global_position, per, float(timing[1]))
		await get_tree().create_timer(float(timing[1])).timeout
		for t in targets:
			if not is_instance_valid(t[0]):     # freed between hits: never assigned while freed
				continue
			var mon: Monster = t[0]
			if not mon.is_alive():
				continue
			var each := int(t[1]) / hits
			var part := each + (int(t[1]) - each * hits if k == hits - 1 else 0)
			mon.series_hit(part, bool(t[2]), self)
			dealt[mon] = int(dealt.get(mon, 0)) + part
		await get_tree().create_timer(maxf(per - float(timing[1]), 0.01)).timeout
	for mon in dealt:
		if is_instance_valid(mon) and int(dealt[mon]) > 0:
			Fx.damage_number(Game.main.map, mon.number_anchor(), str(dealt[mon]), Color(1.0, 0.9, 0.3), true)
	for t in targets:
		if is_instance_valid(t[0]):
			(t[0] as Monster).release_hold()
	_strike_series -= 1


## Every hit of a series is its own step in: the body lunges toward the target for the swing
## and settles back before the next one (owner 2026-10-20: "physically move at every hit").
func _lunge(at: Vector3, per: float, hit_t: float) -> void:
	var d := at - global_position
	d.y = 0.0
	if d.length() < 0.05 or mounted:
		return
	var reach := clampf(d.length() - 0.35, 0.14, 0.32)     # always a visible step, never through it
	var off := d.normalized() * reach      # the visual is the body's unrotated child
	var base := Vector3(0, visual.position.y, 0)
	var tw := create_tween()
	tw.tween_property(visual, "position", base + off, maxf(hit_t, 0.04)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(visual, "position", base, maxf(per - hit_t, 0.04)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## Basic attack motion for the equipped weapon type.
func attack_anim() -> String:
	var wt := String(PlayerData.st.get("weapon_type", "Fist"))
	var dual := PlayerData.left_weapon_id() != ""
	var shield := PlayerData.equipped_id("shield") != "" and not dual
	return visual.attack_clip(wt, shield, dual)


## Monsters currently fighting the player (for the multiple-attacker flee penalty).
func attackers_count() -> int:
	var n := 0
	for m in get_tree().get_nodes_in_group("monsters"):
		if m is Monster and (m as Monster).is_alive() and (m as Monster)._foe == self \
				and m.global_position.distance_to(global_position) < (m as Monster).attack_range() + 1.5:
			n += 1
	return n


# ------------------------------------------------------------------ monster skills, ailments

## Stunned, frozen, asleep or turned to stone: no moving, attacking or casting.
func incapacitated() -> bool:
	for sc in ["SC_STUN", "SC_FREEZE", "SC_SLEEP", "SC_STONE"]:
		if Buffs.has(PlayerData.buffs, sc):
			return true
	return false


## A monster skill's damage (MobSkills worked it out): Safety Wall / Pneuma / Kyrie stop weapon
## blows, Lex Aeterna doubles it, then it lands like any hit.
## Stone Skin / Anti Magic (gear's NPC_STONESKIN / NPC_ANTIMAGIC for 2 s: Ulfhedinn, the Mithril Magic Cape,
## the Twin Ribbon): one kind of harm 20% softer, the other 20% harder.
func _armor_change(dmg: int, magic: bool) -> int:
	if Buffs.has(PlayerData.buffs, "SC_STONESKIN"):
		dmg = int(dmg * (1.2 if magic else 0.8))
	if Buffs.has(PlayerData.buffs, "SC_ANTIMAGIC"):
		dmg = int(dmg * (0.8 if magic else 1.2))
	return dmg


func take_monster_skill(mon: Monster, dmg: int, hits := 1, magic := false) -> void:
	if dead or dmg <= 0:
		return
	var pos := number_anchor()
	var ranged := is_instance_valid(mon) and mon.global_position.distance_to(global_position) > 3.0
	if is_instance_valid(mon) and mon.has_meta("using_skill"):
		dmg = dmg * maxi(0, 100 - PlayerData.b2v("SubSkill", String(mon.get_meta("using_skill")))) / 100     # bSubSkill
		if dmg <= 0:
			return
	# Kaite: a spell thrown back at the one who cast it (a monster of level 80 or less), once or
	# twice by level (rAthena: 1 + level / 5 bounces)
	if magic and Buffs.has(PlayerData.buffs, "SC_KAITE") and is_instance_valid(mon) and mon.level <= 80:
		_absorb["SC_KAITE"] = int(_absorb.get("SC_KAITE", 1)) - 1
		if int(_absorb["SC_KAITE"]) <= 0:
			PlayerData.buffs.erase("SC_KAITE")
			PlayerData.recalc()
		Fx.damage_number(self, pos, "Reflect", Color(0.8, 0.9, 1.0))
		mon.take_hit(dmg, false, self)
		return
	# Magic Mirror (gear's NPC_MAGICMIRROR: the Platinum Shield): a spell thrown back, 20% a level
	if magic and Buffs.has(PlayerData.buffs, "SC_MAGICMIRROR") and is_instance_valid(mon) \
			and randf() * 100.0 < 20.0 * Buffs.value(PlayerData.buffs, "SC_MAGICMIRROR"):
		Fx.damage_number(self, pos, "Reflect", Color(0.8, 0.9, 1.0))
		mon.take_hit(dmg, false, self)
		return
	# bMagicDamageReturn (the Maya Card: 50%; its cosmic card: twice that): a spell thrown back at its caster.
	# The bonus was read by nothing (2026-11-29, the audit of what MVP cards do).
	if magic and is_instance_valid(mon) and randf() * 100.0 < float(PlayerData.gear_bonus.get("MagicDamageReturn", 0)):
		Fx.damage_number(self, pos, "Reflect", Color(0.8, 0.9, 1.0))
		mon.take_hit(dmg, false, self)
		return
	dmg = _armor_change(dmg, magic)
	if not magic:
		var ward := SkillEngine.ward_at(global_position, "SC_PNEUMA" if ranged else "SC_SAFETYWALL")      # (a ward on the ground here)
		if ward != null:
			if not ranged:
				ward.set_meta("hits", int(ward.get_meta("hits", 1)) - 1)
				if int(ward.get_meta("hits", 0)) <= 0:
					ward.queue_free()
			Fx.damage_number(self, pos, "Blocked", Color(0.9, 0.95, 1.0))
			return
		for sc in (["SC_PNEUMA"] if ranged else ["SC_SAFETYWALL"]):
			if Buffs.has(PlayerData.buffs, sc) and int(_absorb.get(sc, 0)) > 0:
				_absorb[sc] = int(_absorb[sc]) - 1
				Fx.damage_number(self, pos, "Blocked", Color(0.9, 0.95, 1.0))
				return
		if Buffs.has(PlayerData.buffs, "SC_KYRIE") and _kyrie_hits > 0:
			_kyrie_hits -= 1
			_kyrie_hp -= dmg
			if _kyrie_hits <= 0 or _kyrie_hp <= 0:
				PlayerData.buffs.erase("SC_KYRIE")
			Fx.damage_number(self, pos, "Blocked", Color(0.9, 0.95, 1.0))
			return
	dmg = _tuna_guard(dmg)
	if dmg <= 0:
		return
	if Buffs.has(PlayerData.buffs, "SC_LEXAETERNA"):
		PlayerData.buffs.erase("SC_LEXAETERNA")
		dmg *= 2
	if _cosmic_reflect(mon, dmg, pos):
		return
	PlayerData.take_damage(dmg)
	if is_instance_valid(mon):
		CardFx.on_hit_by(self, mon, dmg, ranged, magic)
	sitting = false
	if Buffs.has(PlayerData.buffs, "SC_SLEEP"):      # a blow wakes you
		PlayerData.buffs.erase("SC_SLEEP")
	if hits > 1:
		Fx.multi_hit_number(self, pos, _split(dmg, hits), dmg, Color(1.0, 0.35, 0.35))
	else:
		Fx.damage_number(self, pos, str(dmg), Color(1.0, 0.35, 0.35))
	if PlayerData.is_dead():
		if is_instance_valid(mon):
			Game.main.set_meta("killer", {"map": Game.current_map_id, "id": mon.monster_id, "pos": mon.global_position, "hp": mon.hp})
		_die()
	elif _casting == "" and _strike_series == 0 and not Buffs.has(PlayerData.buffs, "SC_ENDURE") \
			and not PlayerData.gear_flags.has("NoWalkDelay"):       # (the Eddga Card: no flinching, as under Endure)
		visual.replay("Hit")


static func _split(total: int, n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(total / n + (total - total / n * n if i == n - 1 else 0))
	return out


## An ailment from a monster: pre-renewal resistances (rAthena status_get_sc_def): VIT against
## stun / poison / silence / bleeding, INT against sleep, (INT+VIT)/2 against blind, LUK against
## curse, MDEF against freeze / stone; cards (bResEff) on top. Duration shortens the same way.
func suffer_status(sc: String, chance: int, seconds: float) -> void:
	if dead or seconds <= 0.0 or (sc == "SC_FREEZE" and freeze_blocked()):
		return
	var st := PlayerData.st
	var res := 0.0
	match sc:
		"SC_STUN", "SC_POISON", "SC_SILENCE", "SC_BLEEDING":
			res = float(st.vit)
		"SC_SLEEP":
			res = float(st.int)
		"SC_BLIND":
			res = (float(st.int) + float(st.vit)) / 2.0
		"SC_CURSE":
			res = float(st.luk)
		"SC_FREEZE", "SC_STONE":
			res = float(st.get("mdef", 0)) * 1.5
		"SC_CONFUSION":
			res = (float(st.str) + float(st.int)) / 2.0
	var card := float(Combat._b2(PlayerData.bonus2, "ResEff", sc.trim_prefix("SC_").capitalize())) / 100.0
	var p := chance * (1.0 - clampf(res, 0.0, 100.0) / 100.0) * (1.0 - clampf(card, 0.0, 100.0) / 100.0)
	if randf() * 100.0 >= p:
		return
	add_debuff(sc, 1, seconds * (1.0 - clampf(res, 0.0, 99.0) / 100.0))


## Already frozen, or thawed less than Buffs.FREEZE_GRACE ago: a freeze does not take.
var _was_frozen := false
var _no_freeze_until := 0.0


func freeze_blocked() -> bool:
	return Buffs.has(PlayerData.buffs, "SC_FREEZE") or Buffs.clock() < _no_freeze_until


## Each frame: the moment the ice goes (time up, cured, dispelled), the grace starts.
func _thaw_watch() -> void:
	var frozen := Buffs.has(PlayerData.buffs, "SC_FREEZE")
	if _was_frozen and not frozen:
		_no_freeze_until = Buffs.clock() + Buffs.FREEZE_GRACE
	_was_frozen = frozen


func add_debuff(sc: String, value: int, seconds: float) -> void:
	if sc == "SC_FREEZE" and freeze_blocked():
		return
	Buffs.apply(PlayerData.buffs, sc, value, maxf(seconds, 0.5))
	PlayerData.recalc()
	PlayerData.changed.emit()
	Fx.damage_number(self, number_anchor() + Vector3(0, 0.4, 0), Buffs.display_name(sc), Color(0.75, 0.6, 1.0))
	if incapacitated():
		_cancel_cast("")
		reset_orders()


## Dispell from a monster: every good status goes (rAthena: not the ailments).
func dispelled() -> void:
	for sc in PlayerData.buffs.keys():
		if not bool(Buffs.DEFS.get(sc, {}).get("debuff", false)):
			PlayerData.buffs.erase(sc)
	PlayerData.recalc()
	PlayerData.changed.emit()
	Fx.damage_number(self, number_anchor(), "Dispell", Color(0.75, 0.6, 1.0))


## The Cosmic Earrings (bonus bCosmicDrain,n; owner 2026-11-11: "a 5% chance of draining 50% of
## the damage dealt to enemies into HP/SP"): an n% chance, on any damage this character deals to
## an enemy (a blow, a skill, a spell, a reflected hit), that half of it comes back as HP and as
## SP. Called by the monster as it takes the damage. Two pairs worn: twice the chance, never more
## than half.
const COSMIC_DRAIN_SHARE := 0.5


func cosmic_drain(dmg: int) -> int:
	var chance := int(PlayerData.gear_bonus.get("CosmicDrain", 0))
	if chance <= 0 or dmg <= 0 or dead or randf() * 100.0 >= chance:
		return 0
	var got := maxi(1, int(dmg * COSMIC_DRAIN_SHARE))
	PlayerData.heal(got, got)
	Fx.damage_number(self, number_anchor(), "+%d" % got, Color(0.75, 0.6, 1.0))
	Fx.sparkle(Game.main.map, global_position + Vector3(0, 1.0, 0), Color(0.6, 0.5, 1.0), 0.8)
	return got


## The Cosmic Shield (bonus bCosmicReflect,n): an n% chance that a blow or a spell turns back on
## whoever sent it, all of it, and you take none.
func _cosmic_reflect(mon: Monster, dmg: int, pos: Vector3) -> bool:
	var chance := int(PlayerData.gear_bonus.get("CosmicReflect", 0))
	if chance <= 0 or dmg <= 0 or not is_instance_valid(mon) or not mon.is_alive() or randf() * 100.0 >= chance:
		return false
	Fx.damage_number(self, pos, "Reflected", Color(0.75, 0.6, 1.0))
	Fx.sparkle(Game.main.map, global_position + Vector3(0, 1.0, 0), Color(0.6, 0.5, 1.0), 1.0)
	mon.take_hit(dmg, false, self)
	return true


func on_monster_attack(mon: Monster) -> void:
	if dead:
		return
	if hidden_mode:
		toggle_hide()
	var me := fighter()
	# pre-renewal flee penalty (agi_penalty_count 3, 10%): 3+ attackers cut flee 10% each past 2
	var n := attackers_count()
	if n >= 3:
		me.flee = maxi(0, int(int(me.flee) * (100 - (n - 2) * 10) / 100))
		# ...and DEF (vit_penalty 3, 5%): hard and VIT DEF drop 5% for each attacker past 2
		var pen := maxi(0, 100 - (n - 2) * 5)
		me.hard_def = int(me.hard_def) * pen / 100
		me["def_penalty"] = pen
	var mrace := String(mon.data.get("race", ""))
	if mrace == "Undead" or mrace == "Demon":
		var dp := PlayerData.skill_level("AL_DP")
		me["dp_vs"] = dp * (3 + (PlayerData.base_level + 1) * 4 / 100)
	var r := Combat.physical(mon.fighter(), me)
	var pos := number_anchor()
	if r.miss:
		Fx.damage_number(self, pos, "Lucky" if r.lucky else "Miss", Color(0.8, 0.85, 1.0))
		return
	if int(PlayerData.st.get("near_atk_def", 0)) > 0 and mon.global_position.distance_to(global_position) <= 3.0:
		r.damage = int(r.damage) * maxi(0, 100 - int(PlayerData.st.near_atk_def)) / 100      # bNearAtkDef: melee blows
	# Auto Counter: a melee blow met in the stance is blocked and answered with a sure critical
	if Buffs.has(PlayerData.buffs, "SC_AUTOCOUNTER") and mon.global_position.distance_to(global_position) <= 3.0:
		PlayerData.buffs.erase("SC_AUTOCOUNTER")
		PlayerData.recalc()
		Fx.damage_number(self, pos, "Counter", Color(1.0, 0.9, 0.5))
		var mine := fighter()
		mine["crit"] = 1000
		var back := Combat.physical(mine, mon.fighter(), 100.0)
		if not back.miss:
			mon.take_hit(int(back.damage), true, self)
		return
	# Kaupe: one attack dodged (33 / 66 / 100% by level), and it is spent (rAthena status.cpp: val3 = 1)
	if Buffs.has(PlayerData.buffs, "SC_KAUPE") and randf() * 100.0 < [33, 66, 100][clampi(Buffs.value(PlayerData.buffs, "SC_KAUPE") - 1, 0, 2)]:
		PlayerData.buffs.erase("SC_KAUPE")
		PlayerData.recalc()
		Fx.damage_number(self, pos, "Dodge", Color(0.8, 0.9, 1.0))
		return
	if (Buffs.has(PlayerData.buffs, "SC_AUTOGUARD") and randf() * 100.0 < 5 * Buffs.value(PlayerData.buffs, "SC_AUTOGUARD")) \
			or randf() * 100.0 < int(PlayerData.st.get("block_rate", 0)):      # Parrying / Kaupe
		Fx.damage_number(self, pos, "Guard", Color(0.8, 0.9, 1.0))
		return
	var dmg := _tuna_guard(int(r.damage))
	if dmg <= 0:
		return
	# Safety Wall stops melee blows, Pneuma ranged ones; Cicada Skin Shed / Mirror Image take any
	var ranged := mon.global_position.distance_to(global_position) > 3.0
	# a ward on the ground where the character stands (rAthena: Safety Wall and Pneuma are places)
	var ward := SkillEngine.ward_at(global_position, "SC_PNEUMA" if ranged else "SC_SAFETYWALL")
	if ward != null:
		Fx.damage_number(self, pos, "Blocked", Color(0.9, 0.95, 1.0))
		if not ranged:
			ward.set_meta("hits", int(ward.get_meta("hits", 1)) - 1)
			if int(ward.get_meta("hits", 0)) <= 0:
				ward.queue_free()
		return
	if Buffs.has(PlayerData.buffs, "SC_ENERGYCOAT") and PlayerData.max_sp() > 0:
		# Energy Coat: the fuller the SP, the more it takes off a blow (6% per fifth of SP left, up
		# to 30%), and each blow costs SP (1% of MaxSP + 0.5% per fifth); it ends when the SP is gone
		var per := PlayerData.sp * 100 / PlayerData.max_sp()
		var fifth := clampi((per - 1) / 20, 0, 4)
		dmg -= dmg * 6 * (1 + fifth) / 100
		PlayerData.heal(0, -maxi(1, (10 + 5 * fifth) * PlayerData.max_sp() / 1000))
		if PlayerData.sp <= 0:
			PlayerData.buffs.erase("SC_ENERGYCOAT")
			PlayerData.recalc()
	for sc in (["SC_PNEUMA"] if ranged else ["SC_SAFETYWALL"]) + ["SC_UTSUSEMI", "SC_BUNSINJYUTSU"]:
		if Buffs.has(PlayerData.buffs, sc) and int(_absorb.get(sc, 0)) > 0:
			_absorb[sc] = int(_absorb[sc]) - 1
			Fx.damage_number(self, pos, "Blocked", Color(0.9, 0.95, 1.0))
			if int(_absorb[sc]) <= 0:
				PlayerData.buffs.erase(sc)
				PlayerData.recalc()
			return
	if Buffs.has(PlayerData.buffs, "SC_BLADESTOP_WAIT") and not ranged:      # Blade Stop: caught, both held
		PlayerData.buffs.erase("SC_BLADESTOP_WAIT")
		mon.apply_status("SC_STUN", 1, 2.0 + Buffs.value(PlayerData.buffs, "SC_BLADESTOP_WAIT"))
		Fx.damage_number(self, pos, "Caught", Color(0.9, 0.95, 1.0))
		return
	if Buffs.has(PlayerData.buffs, "SC_DEFENDER") and ranged:
		dmg = int(dmg * (1.0 - (5.0 + 15.0 * Buffs.value(PlayerData.buffs, "SC_DEFENDER")) / 100.0))
	dmg = _armor_change(dmg, false)
	if _cosmic_reflect(mon, dmg, pos):
		return
	if Buffs.has(PlayerData.buffs, "SC_REJECTSWORD") and not ranged and randf() < 0.15 * Buffs.value(PlayerData.buffs, "SC_REJECTSWORD"):
		dmg /= 2                                 # Counter Instinct: half back at the attacker
		mon.take_hit(dmg, false, self)
	elif Buffs.has(PlayerData.buffs, "SC_REFLECTSHIELD") and not ranged:
		mon.take_hit(maxi(1, int(dmg * (10 + 3 * Buffs.value(PlayerData.buffs, "SC_REFLECTSHIELD")) / 100.0)), false, self)
	if Buffs.has(PlayerData.buffs, "SC_KAAHI") and PlayerData.sp >= 5 * Buffs.value(PlayerData.buffs, "SC_KAAHI"):
		var kv := Buffs.value(PlayerData.buffs, "SC_KAAHI")      # Kaahi: each blow heals, for SP
		PlayerData.heal(200 * kv, -5 * kv)
	if Buffs.has(PlayerData.buffs, "SC_KYRIE") and _kyrie_hits > 0:
		_kyrie_hits -= 1
		_kyrie_hp -= dmg
		Fx.damage_number(self, pos, "Blocked", Color(0.9, 0.95, 1.0))
		if _kyrie_hits <= 0 or _kyrie_hp <= 0:
			PlayerData.buffs.erase("SC_KYRIE")
		return
	if ranged:
		dmg = int(dmg * maxf(0.0, 100.0 - int(PlayerData.st.get("long_atk_def", 0))) / 100.0)     # Horn / Alligator cards
	PlayerData.take_damage(dmg)
	CardFx.on_hit_by(self, mon, dmg, ranged)
	sitting = false
	Fx.damage_number(self, pos, str(dmg), Color(1.0, 0.35, 0.35))
	if PlayerData.is_dead():
		# the monster that knocked you out is still there when you come back (owner 2026-10-20)
		Game.main.set_meta("killer", {"map": Game.current_map_id, "id": mon.monster_id, "pos": mon.global_position, "hp": mon.hp})
		_die()
	elif _action_lock <= 0.0 and _casting == "" and _strike_series == 0 and not Buffs.has(PlayerData.buffs, "SC_ENDURE") \
			and not PlayerData.gear_flags.has("NoWalkDelay"):       # (the Eddga Card: no flinching, as under Endure)
		visual.replay("Hit")
		_action_lock = 0.25


# ------------------------------------------------------------------ transformations (active_transform)

var _mform: MonsterForm
var _mform_until := 0.0


## Turned into a monster for `seconds` (owner 2026-11-17: Smokey's Transformation Leaf and the other
## transforming gear; rAthena active_transform): the character's look gives way to the monster's while
## the item's bonuses run (CardFx). Again while turned: the time starts over. On a mount the bonuses
## still come, the look stays (a monster on a saddle).
func transform_into(mob: String, seconds: float) -> void:
	if mob == "" or not MonsterForm.exists(mob) or dead:
		return
	_mform_until = Time.get_ticks_msec() / 1000.0 + seconds
	if mounted:
		return
	if _mform and _mform.mob == mob:
		get_tree().create_timer(seconds + 0.05).timeout.connect(_mform_check)
		return
	end_transform(false)
	_mform = MonsterForm.new()
	_mform.mob = mob
	_mform.player = self
	add_child(_mform)
	visual.visible = false
	Fx.sparkle(Game.main.map if Game.main else get_parent(), global_position, Color(0.8, 0.7, 1.0), 0.9)
	Game.message("You turn into %s!" % MonsterForm.display_name(mob), Game.COLOR_GOOD)
	get_tree().create_timer(seconds + 0.05).timeout.connect(_mform_check)


func _mform_check() -> void:
	if _mform and Time.get_ticks_msec() / 1000.0 >= _mform_until - 0.02:
		end_transform()
	elif _mform:
		get_tree().create_timer(maxf(0.1, _mform_until - Time.get_ticks_msec() / 1000.0)).timeout.connect(_mform_check)


func end_transform(show := true) -> void:
	if _mform and is_instance_valid(_mform):
		_mform.queue_free()
		if show and Game.main:
			Fx.sparkle(Game.main.map, global_position, Color(0.8, 0.7, 1.0), 0.7)
	_mform = null
	if visual:
		visual.visible = true


func is_transformed() -> bool:
	return _mform != null


func _die() -> void:
	if Duel.on():
		# a duel's last blow knocks you down, it doesn't kill (anything else's does, and the duel is off)
		var k: Dictionary = Game.main.get_meta("killer", {}) if Game.main.has_meta("killer") else {}
		if String(k.get("id", "")) == String(Duel.rival.monster_id) and Pvp.last_attacker == Duel.rival:
			Game.main.remove_meta("killer")
			Duel.lost(self)
			return
		Duel.call_off()
	if Buffs.has(PlayerData.buffs, "SC_KAIZEL"):      # Kaizel: back on your feet once
		var kz := Buffs.value(PlayerData.buffs, "SC_KAIZEL")
		PlayerData.buffs.erase("SC_KAIZEL")
		PlayerData.heal(int(PlayerData.max_hp() * kz / 10.0), 0)
		Fx.sparkle(Game.main.map, global_position, Color(1, 0.95, 0.7), 1.2)
		Game.message("Kaizel brings you back!", Game.COLOR_GOOD)
		return
	if mounted:
		toggle_mount()
	end_transform()
	dead = true
	_cancel_orders()
	_cancel_cast("")
	sitting = false
	visual.replay("Die")
	# hw_town and the Yoyo PvP rooms: nopenalty; Nightmare PvP costs EXP (and maybe a worn item)
	var lost := 0 if HalloweenTown.here() or Pvp.no_penalty() or map_flag("nopenalty") else PlayerData.apply_death_penalty()
	Pvp.on_player_down()
	Game.message("You have been knocked out." + (" (Lost %d exp)" % lost if lost > 0 else ""), Game.COLOR_WARN)
	await get_tree().create_timer(1.5).timeout
	Game.main.ui.show_death()


func respawn_at_save() -> void:
	PlayerData.heal(PlayerData.max_hp(), PlayerData.max_sp())
	dead = false
	playing_dead = false
	_action_lock = 0.0
	reset_orders()
	visual.play("Idle")
	var here: Array = Quests.RESPAWN_IN_MAP.get(Game.current_map_id, [])
	if not here.is_empty():      # training field: get back up there instead of being sent away
		Game.change_map(Game.current_map_id, "cell:%d,%d" % [int(here[0]), int(here[1])])
		return
	Game.return_to_save_point()


# ------------------------------------------------------------------ skills

## What an item hotkey shows: [seconds left, seconds in all] of the item's own use delay ([0, 0]: ready).
func item_wait(id: String) -> Array:
	return [float(item_cd[id][0]), float(item_cd[id][1])] if item_cd.has(id) else [0.0, 0.0]


## What the skill bar shows on a skill's icon: [seconds left, seconds in all] of the longer of its own cooldown
## and the after-cast delay every skill waits on ([0, 0]: ready).
func skill_wait(id: String) -> Array:
	var best := [0.0, 0.0]
	if skill_cd.has(id):
		best = [float(skill_cd[id][0]), float(skill_cd[id][1])]
	if _skill_delay > best[0] and _skill_delay_total > 0.0:
		best = [_skill_delay, _skill_delay_total]
	return best


## Called from hotkeys / skill window. Enemy skills use the current or hovered target.
## The Monk combo chain (SkillReq.COMBO_AFTER): the last step and until when the next may follow
## (rAthena's combo delay, 1000 - 4 AGI - 2 DEX ms, with room for the key press).
var _combo_skill := ""
var _combo_until := 0.0


func note_combo(id: String) -> void:
	if not (id == "MO_TRIPLEATTACK" or SkillReq.COMBO_AFTER.has(id) or (id == "AC_DOUBLE" and SkillEngine.linked(self, ["Hunter"]))):
		return
	_combo_skill = id
	var st: Dictionary = PlayerData.st
	_combo_until = Time.get_ticks_msec() / 1000.0 + clampf(1.0 - 0.004 * int(st.get("agi", 1)) - 0.002 * int(st.get("dex", 1)), 0.3, 1.0) + 0.8


func in_combo(after: Array) -> bool:
	return after.has(_combo_skill) and Time.get_ticks_msec() / 1000.0 < _combo_until


func use_skill(id: String) -> void:
	var lv := PlayerData.skill_level(id)
	if dead or _casting != "":
		return
	if PlayerData.weight_ratio() >= 0.9:
		# RO: no skills at 90% of the weight limit and over (owner 2026-11-15: none when overweight)
		if PlayerData.overweight():
			_overweight_note(true)
		else:
			Game.message("You are carrying too much weight to use skills.", Game.COLOR_WARN)
		_pending_skill = ""
		return
	_item_cast = {}
	if playing_dead and id != "NV_TRICKDEAD":
		Game.message("You're playing dead. Move or use Play Dead again to get up.", Game.COLOR_WARN)
		return
	if lv <= 0:
		Game.message("You haven't learned %s." % GameDB.skill(id).get("name", id), Game.COLOR_WARN)
		return
	if mounted and not PlayerData.riding() and SkillReq.state(id) != "Riding":
		toggle_mount()             # owner 2026-10-25: casting dismounts too (not off a Peco Peco: see _try_attack)
	if not SkillEngine.is_available(id):
		Game.message("%s isn't available in this build yet." % GameDB.skill(id).get("name", id), Game.COLOR_WARN)
		return
	if SkillEngine.is_passive(id):
		Game.message("%s is a passive skill." % GameDB.skill(id).get("name", id))
		return
	if _skill_delay > 0.0:
		return
	if skill_cd.has(id):
		Game.message("%s: %.1f s" % [GameDB.skill(id).get("name", id), float(skill_cd[id][0])], Game.COLOR_WARN)
		return
	var weapons: Array = GameDB.skill(id).get("weapons", [])
	if weapons.size() > 0 and not weapons.has(PlayerData.st.weapon_type):
		Game.message("%s requires: %s." % [GameDB.skill(id).get("name", id), ", ".join(weapons)], Game.COLOR_WARN)
		return
	if PlayerData.sp < skill_sp(id, lv):
		Game.message("Not enough SP.", Game.COLOR_WARN)
		return
	if incapacitated() or Buffs.has(PlayerData.buffs, "SC_SILENCE"):
		Game.message("You can't use skills right now.", Game.COLOR_WARN)
		return
	var ammo: Array = GameDB.skill_ammo(id, lv)
	if int(ammo[1]) > 0 and not PlayerData.has_ammo(ammo[0], int(ammo[1])):
		Game.message("Please equip the proper ammunition first." if not PlayerData.has_ammo(ammo[0]) else "%s needs %d %s." % [GameDB.skill(id).get("name", id), int(ammo[1]), "/".join(ammo[0]).to_lower()], Game.COLOR_WARN)
		return
	var why := SkillReq.check(self, id, lv)        # gemstones, spheres, a shield, Hiding, a combo step...
	if why != "":
		Game.message(why, Game.COLOR_WARN)
		return
	if not song.is_empty() and not (id in SkillEngine.SONG_FREE):
		Game.message("You are performing: end it with Adaptation to Circumstances first.", Game.COLOR_WARN)
		return
	if id in KICKS:
		# a Taekwon kick only in the moment its stance opened, at the monster that opened it
		var kt = _kick_window.get("target")
		if String(_kick_window.get("skill", "")) != id or Time.get_ticks_msec() / 1000.0 > float(_kick_window.get("until", 0.0)) or not is_instance_valid(kt) or not (kt as Monster).is_alive():
			Game.message("%s can only follow its stance: keep attacking with the stance on, and press it when it calls \"ready\"." % GameDB.skill(id).get("name", id), Game.COLOR_WARN)
			return
		_kick_window = {}
		_begin_cast(id, kt)
		return
	if SkillEngine.needs_enemy(id) or SkillEngine.is_ground(id):
		# Original-client flow: press the skill, then click a monster (or the ground). Stop
		# walking meanwhile.
		_targeting = id
		_ground_goal = Vector3.INF
		_path = PackedVector3Array()
		_dest_marker.visible = false
		if not (target is Monster):
			target = null
		Game.message("%s: click %s (right-click or Esc to cancel)." % [GameDB.skill(id).get("name", id), "the ground" if SkillEngine.is_ground(id) else "a target"])
		return
	# Heal on the undead you are fighting burns it (RO: half the heal as Holy damage)
	if String(SkillEngine.spec(id).get("kind", "")) == "heal" and target is Monster and (target as Monster).is_alive() \
			and String((target as Monster).data.get("element", "")) == "Undead" and _flat_dist(target.global_position) <= SkillEngine.cast_range(id, 9.0, lv) + 1.0:
		_begin_cast(id, target)
		return
	_begin_cast(id, null)


func _click_target() -> void:
	var id := _targeting
	if id.begins_with("TAME:"):
		var m := hovered_monster()
		if m == null:
			return
		_cancel_targeting()
		if _flat_dist(m.global_position) > 9.0:
			Game.message("Too far away.", Game.COLOR_WARN)
			return
		Game.message(Pets.try_tame(m, id.substr(5)), Game.COLOR_GOOD)
		return
	if SkillEngine.is_ground(id):
		if _hover.get("kind", "") not in ["ground", "monster"]:
			return
		var point: Vector3 = _hover.position
		_cancel_targeting()
		if _flat_dist(point) > SkillEngine.cast_range(id, float(PlayerData.st.attack_range), PlayerData.skill_level(id)) + 0.5:
			Game.message("Too far away.", Game.COLOR_WARN)
			return
		_ground_point = point
		_begin_cast(id, null)
		return
	var mon := _lock_target()            # the locked-on monster (under or nearest the pointer)
	if mon == null:
		# no monster under the cursor: stay put and keep waiting for a target
		_cancel_orders()
		Game.message("Click a monster to use %s (right-click or Esc to cancel)." % GameDB.skill(id).get("name", id), Game.COLOR_WARN)
		return
	_cancel_targeting()
	var reach: float = SkillEngine.cast_range(id, float(PlayerData.st.attack_range), PlayerData.skill_level(id)) + mon.radius
	if _flat_dist(mon.global_position) > reach:
		_cancel_orders()
		target = mon
		_pending_skill = id
		return
	_begin_cast(id, mon)


func _cancel_targeting() -> void:
	_targeting = ""
	_ground_ring.visible = false
	if _lock_ring:
		_lock_ring.visible = false
		_area_disc.visible = false
	_lock = null


func is_targeting() -> bool:
	return _targeting != ""


func _update_cursor(over_ui: bool) -> void:
	if _rotating:
		return
	var state := "default"
	if not over_ui:
		match _hover.get("kind", ""):
			"monster": state = "attack"
			"npc": state = "talk"
			"drop": state = "pickup"
			"ground": state = "walk"
		if _targeting != "":
			state = "ground" if SkillEngine.is_ground(_targeting) else "target"
	Cursors.set_state(state)
	_update_aim(over_ui)
	_ground_ring.visible = _area_disc.visible and SkillEngine.is_ground(_targeting)    # (tests read it)
	_ground_ring.scale = Vector3.ZERO


func _begin_cast(id: String, tgt: Node3D) -> void:
	var lv := _cast_level(id)
	sitting = false
	if tgt:
		_face_now(tgt.global_position)
	elif _ground_point != Vector3.INF:
		_face_now(_ground_point)
	var t := Combat.cast_time(SkillEngine.cast_ms(id, lv), int(PlayerData.st.dex))
	t *= maxf(0.0, 1.0 + int(PlayerData.st.get("cast_rate", 0)) / 100.0)     # Suffragium, Poem of Bragi
	if t > 0.0:
		# gear for one skill: its cast rate (bonus2 bCastrate / bVariableCastrate / bFixedCastrate) and
		# seconds off it (bVariableCast / bFixedCast, bonus2 bSkillVariableCast / bSkillFixedCast, in ms)
		t *= maxf(0.0, 1.0 + (PlayerData.b2v("Castrate", id) + PlayerData.b2v("VariableCastrate", id) + PlayerData.b2v("FixedCastrate", id)) / 100.0)
		t = maxf(0.0, t + (int(PlayerData.st.get("cast_flat", 0)) + PlayerData.b2v("SkillVariableCast", id) + PlayerData.b2v("SkillFixedCast", id)) / 1000.0)
	if Buffs.has(PlayerData.buffs, "SC_SUFFRAGIUM"):
		PlayerData.buffs.erase("SC_SUFFRAGIUM")      # one cast only
		PlayerData.recalc()
	_casting = id
	var cast_el := String(SkillEngine.spec(id).get("element", GameDB.skill(id).get("element", "")))
	if KroFx.cast(id, self):
		pass                                     # kRO's own cast effect and sound (the Druid line)
	elif not SkillSounds.cast(id, cast_el, global_position, t > 0.0) and t > 0.0:
		Sound.play("cast", 0.03, -4.0)           # no client audio: our own cast sound
	for m in Game.main.map.monsters_near(global_position, 14.0):
		m.on_cast_nearby(self)
	_cast_target = tgt
	_cast_total = t
	_cast_t = 0.0
	# owner 2026-10-21 (Storm Gust "has no animation"): RO3's chants barely move, so the cast
	# loops our clip for the kind of spell (arms raised for areas, praying for holy and support);
	# RO3's class motion still plays on release. RO's magic circle stands under the caster.
	var cc := SkillFx.cast_anim(id)
	var rc := SkillFx.ro3_cast(id)
	if not (visual.anim and visual.anim.has_animation(cc)):
		cc = rc if rc != "" and visual.anim and visual.anim.has_animation(rc) else "Cast"
	visual.replay(cc, 1.0)
	if t > 0.05:
		SkillRecipes.end_cast_circle(_cast_circle)
		_cast_circle = SkillRecipes.cast_circle(self, id)
		Net.share_cast(self, id, true)
	if t <= 0.05:
		_finish_cast()


func _tick_cast(delta: float) -> void:
	_cast_t += delta
	cast_progress.emit(GameDB.skill(_casting).get("name", _casting), _cast_t / maxf(0.01, _cast_total))
	if _cast_target != null and (not is_instance_valid(_cast_target) or not _cast_target.is_alive()) and _ground_point == Vector3.INF:
		_cancel_cast("")
		return
	if _cast_t >= _cast_total:
		_finish_cast()


var _cast_circle: Node3D = null


func _finish_cast() -> void:
	var id := _casting
	var lv := _cast_level(id)
	var by_item := String(_item_cast.get("skill", "")) == id
	var item := String(_item_cast.get("item", ""))
	_item_cast = {}
	_casting = ""
	if _cast_circle != null:
		Net.share_cast(self, "", false)
	SkillRecipes.end_cast_circle(_cast_circle)
	_cast_circle = null
	cast_progress.emit("", -1.0)
	var cost := 0 if by_item else skill_sp(id, lv)
	if PlayerData.sp < cost:
		Game.message("Not enough SP.", Game.COLOR_WARN)
		return
	var why := "" if by_item else SkillReq.check(self, id, lv)        # still has its gem, still in the combo
	if why != "":
		Game.message(why, Game.COLOR_WARN)
		return
	if by_item and PlayerData.count(item) <= 0:
		Game.message("You don't have any %s." % GameDB.item_name(item), Game.COLOR_WARN)
		return
	var err := SkillEngine.execute(self, id, lv, _cast_target, _ground_point)
	if err == "" and id != "BD_ENCORE":
		last_skill = id
	if err == "":
		CardFx.on_skill(self, id, _cast_target)      # gear: autobonus3, bAutoSpellOnSkill
	_ground_point = Vector3.INF
	if err != "":
		Game.message(err, Game.COLOR_WARN)
		return
	if by_item:
		PlayerData.remove_item(item, 1)          # the scroll / converter goes with its skill
	else:
		SkillReq.consume(self, id, lv)
	note_combo(id)
	if hidden_mode and id in HIDE_ENDERS:
		toggle_hide()
	PlayerData.heal(0, -cost)
	PlayerData.use_ammo(int(GameDB.skill_ammo(id, lv)[1]))     # Double Strafe 1 arrow, Desperado 10 bullets...
	_skill_delay = SkillEngine.delay_s(id, lv) * maxf(0.0, 1.0 + int(PlayerData.st.get("delay_rate", 0)) / 100.0)
	_skill_delay = maxf(0.0, _skill_delay + (PlayerData.b2v("SkillDelay", id) + PlayerData.b2v("SkillCooldown", id)) / 1000.0)     # gear: this skill's wait (ms)
	_skill_delay_total = _skill_delay
	var own_cd := SkillEngine._per_level(GameDB.skill(id).get("cooldown"), lv) / 1000.0
	if own_cd > 0.0:
		skill_cd[id] = [own_cd, own_cd]
	_action_lock = maxf(_action_lock, 0.35)     # a multi-hit series keeps its own, longer lock
	var kind: String = SkillEngine.spec(id).get("kind", "")
	if kind == "aoe_self" and SkillEngine.lvv(SkillEngine.spec(id).get("radius", 0.0), lv) > 0.0:
		_flash_area(SkillEngine.lvv(SkillEngine.spec(id).radius, lv))
	var fa := SkillFx.anim_for(id)
	if kind in ["bolt", "magic", "aoe_target", "ground"] and visual.anim.has_animation("Magic_Attack"):
		fa = "Magic_Attack"     # owner's magic attack clip for spell releases
	var r3 := SkillFx.ro3_release(id)
	if r3 != "" and visual.anim.has_animation(r3):
		fa = r3                 # the class's RO3 skill motion
	if String(PlayerData.st.weapon_type) == "Musical" and kind in ["melee", "ranged"]:
		visual.play_instrument(0.9)               # Musical Strike and the rest: played, then the shot
	if not fa.begins_with("Cast") and visual.anim.has_animation(fa) and _strike_series == 0:
		visual.replay(fa, 1.3)
		_action_lock = maxf(_action_lock, visual.anim.get_animation(fa).length / 1.3 * 0.8)
		if _cast_target is Monster and kind in ["melee", "ranged"]:
			visual.aim_at((_cast_target as Monster).aim_point(), visual.anim.get_animation(fa).length / 1.3)
	if _cast_target != null and kind in ["melee", "ranged", "bolt", "magic", "aoe_target"]:
		target = _cast_target
	Speech.say(self, "%s!" % GameDB.skill(id).get("name", id), 1.6, true)


func kind_of(id: String) -> String:
	return String(SkillEngine.spec(id).get("kind", ""))


## A skill's SP cost for this character (cards: bUseSPrate).
func skill_sp(id: String, lv: int) -> int:
	# gear for one skill: SP off (bonus2 bSkillUseSP) and a rate (bSkillUseSPrate)
	return maxi(0, SkillEngine.sp_cost(id, lv) * (100 + int(PlayerData.st.get("sp_rate", 0)) - PlayerData.b2v("SkillUseSPrate", id)) / 100 - PlayerData.b2v("SkillUseSP", id))


func _cancel_cast(msg: String) -> void:
	if _casting == "":
		return
	_item_cast = {}
	_casting = ""
	if _cast_circle != null:
		Net.share_cast(self, "", false)
	SkillRecipes.end_cast_circle(_cast_circle)
	_cast_circle = null
	cast_progress.emit("", -1.0)
	if msg != "":
		Game.message(msg, Game.COLOR_WARN)


# ------------------------------------------------------------------ hotbar / items

## tab 0 = keys 1-9, tab 1 = Shift+1-9; each slot holds a skill or an item (consumable / gear).
func activate_slot(tab: int, index: int) -> void:
	var id: String = (PlayerData.skill_bar if tab == 0 else PlayerData.item_bar)[index]
	if id == "":
		return
	if GameDB.skills.has(id):
		use_skill(id)
	else:
		use_hotkey_item(id)


func use_hotkey_item(id: String) -> void:
	if GameDB.is_ammo(id):          # ammunition on a hotkey: equips that stack as ammo
		var err := PlayerData.equip_ammo(PlayerData.first_uid(id), false)
		Game.message(err if err != "" else "%s equipped as ammunition." % GameDB.item_name(id), Game.COLOR_WARN if err != "" else Game.COLOR_INFO)
		return
	if GameDB.is_equip(id):
		_equip_from_bar(id)
	else:
		use_item(id)


func _equip_from_bar(id: String) -> void:
	if PlayerData.is_equipped(id):
		Game.message("%s is already equipped." % GameDB.item_name(id))
		return
	var uid := PlayerData.first_uid(id)
	if uid == 0:
		Game.message("You don't have a %s." % GameDB.item_name(id), Game.COLOR_WARN)
		return
	var err := PlayerData.equip(uid)
	Game.message(err if err != "" else "Equipped %s." % GameDB.item_name(id), Game.COLOR_WARN if err != "" else Game.COLOR_INFO)


func use_item(id: String) -> void:
	if dead:
		return
	if PlayerData.count(id) == 0:
		Game.message("You don't have any %s." % GameDB.item_name(id), Game.COLOR_WARN)
		return
	if Pets.by_tame_item(id) != "":           # taming item: click the monster to tame
		_targeting = "TAME:" + id
		Game.message("Click the monster you want to tame (right-click or Esc to cancel).")
		return
	if Produce.KITS.has(id):                   # a cooking kit: cook from the cookbooks you carry
		await Produce.open_cooking(id)
		return
	if id == "Pet_Incubator":
		var eggs: Array = PlayerData.inventory.map(func(e): return String(e.id)).filter(func(i): return Pets.by_egg(i) != "")
		if eggs.is_empty():
			Game.message("You have no pet eggs.", Game.COLOR_WARN)
			return
		var ui: UIRoot = Game.main.ui
		await ui.dialog.say("Pet Incubator", "Which egg do you want to hatch?")
		var c := await ui.dialog.menu(eggs.map(func(i): return GameDB.item_name(i)) + ["Cancel"])
		ui.dialog.finish()
		if c >= 0 and c < eggs.size():
			PlayerData.remove_uid(PlayerData.first_uid(id), 1)
			Game.message(Pets.hatch(eggs[c]), Game.COLOR_GOOD)
		return
	var use: Dictionary = GameDB.item(id).get("use", {})
	if String(use.get("type", "")) == "mount":
		toggle_mount(String(use.get("model", MOUNT)))
		return
	if _item_busy:
		return            # an item's menu or prompt is still open
	if item_cd.has(id):
		Game.message("%s: %.1f s" % [GameDB.item_name(id), float(item_cd[id][0])], Game.COLOR_WARN)
		return
	# every other consumable: its rAthena script (ItemScript), the item used up when it worked
	_item_busy = true
	var r: int = await ItemScript.run(id)
	_item_busy = false
	match r:
		ItemScript.USED:
			if not bool(GameDB.item(id).get("reusable", false)):
				PlayerData.remove_item(id, 1)
			var idl := float(GameDB.ITEM_DELAY.get(id, 0)) / 1000.0
			if idl > 0.0:
				item_cd[id] = [idl, idl]
		ItemScript.NOTHING:
			Game.message("Nothing happens.", Game.COLOR_WARN)


var _item_tick_t := 0.0
var _mirror_t := 0.0


## Convex Mirror (SC_BOSSMAPINFO): where this map's boss is, every 10 seconds while it lasts.
func _boss_mirror() -> void:
	if not Buffs.has(PlayerData.buffs, "SC_BOSSMAPINFO"):
		_mirror_t = 0.0
		return
	_mirror_t -= 1.0
	if _mirror_t > 0.0:
		return
	_mirror_t = 10.0
	var boss: Monster = null
	for m in Game.main.map.monsters_near(global_position, 9999.0):
		if is_instance_valid(m) and m.is_alive() and String(m.data.get("class", "")) == "Boss" and m.data.get("mvp_exp", 0) > 0:
			boss = m
			break
	if boss == null:
		Game.message("Convex Mirror: no boss on this map right now.", Game.COLOR_INFO)
		return
	var d := boss.global_position - global_position
	var dirs := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	var a := fposmod(rad_to_deg(atan2(d.x, -d.z)) + 22.5, 360.0)
	var where := ""
	if Game.main.map is WorldMap:
		var c: Vector2i = (Game.main.map as WorldMap).cell_at(boss.global_position)
		where = " (%d, %d)" % [c.x, c.y]
	Game.message("Convex Mirror: %s is %d m to the %s%s." % [String(boss.data.get("name", boss.monster_id)), int(Vector2(d.x, d.z).length()), dirs[int(a / 45.0) % 8], where], Color(1.0, 0.75, 0.35))


## A skill an item casts (rAthena itemskill: scrolls, Elemental Converters, Yggdrasil Leaf...):
## at the item's level, with no SP, gemstones or weapon needed; it targets like the skill does
## and the item is used up when the skill goes off ("" or why not).
var _item_cast := {}
var _item_busy := false


func item_skill(id: String, lv: int, item: String) -> String:
	if dead or _casting != "" or incapacitated():
		return "You can't use that right now."
	if not SkillEngine.is_available(id):
		return "%s isn't available in this build yet." % GameDB.skill(id).get("name", id)
	if _skill_delay > 0.0:
		return "Wait a moment."
	_item_cast = {"skill": id, "lv": lv, "item": item}
	if SkillEngine.needs_enemy(id) or SkillEngine.is_ground(id):
		_targeting = id
		_ground_goal = Vector3.INF
		_path = PackedVector3Array()
		_dest_marker.visible = false
		if not (target is Monster):
			target = null
		Game.message("%s: click %s (right-click or Esc to cancel)." % [GameDB.skill(id).get("name", id), "the ground" if SkillEngine.is_ground(id) else "a target"])
		return ""
	_begin_cast(id, null)
	return ""


## The level a skill is cast at: the item's for an item's skill, else the learned one.
func _cast_level(id: String) -> int:
	return int(_item_cast.get("lv", 0)) if id != "" and String(_item_cast.get("skill", "")) == id else PlayerData.skill_level(id)


# ------------------------------------------------------------------ npc / items

func _talk_to(npc: Npc) -> void:
	if _interacting:
		return
	_interacting = true
	_face_now(npc.global_position)
	await npc.interact(self)
	_interacting = false


func _pick_up(drop: DropItem) -> void:
	if not is_instance_valid(drop) or drop.taken:
		return
	_face_now(drop.global_position)
	if not PlayerData.can_carry(drop.item_id, drop.amount):
		Game.message("You can't carry any more.", Game.COLOR_WARN)
		return
	if not PlayerData.has_room(drop.item_id):
		Game.message("Your inventory is full.", Game.COLOR_WARN)
		return
	visual.replay("Pickup", 1.4)
	_action_lock = 0.45
	if drop.puppet:                  # the host's drop: it hands it over (Net._drop_taken adds it)
		Net.take_drop(drop)
		return
	drop.take()
	PlayerData.add_item(drop.item_id, drop.amount, true, drop.refine, drop.extra)


func say(text: String) -> void:
	Fx.bubble(self, "%s : %s" % [PlayerData.char_name, text])
	Net.send_chat(text)             # friends online hear it too


func _toggle_sit() -> void:
	if _action_lock > 0.0:
		return
	sitting = not sitting
	_cancel_orders()


## Natural regeneration exactly as rAthena pre-renewal (status.cpp status_calc_regen /
## status_natural_heal, conf/battle/player.conf): HP every 6 s, SP every 8 s, both twice as often
## sitting; no HP while walking (SP continues); skill regen every 10 s when not walking; nothing at
## >= 50% weight, while hidden, poisoned or bleeding, or dead.
const HP_INTERVAL := 6.0
var _shrimp_t := 0.0
var _tuna_hp := 0                   ## Tuna Party: damage the fishy shield still soaks up


## Tuna Party soaks up a blow (or part of it) while it lasts.
func _tuna_guard(dmg: int) -> int:
	if _tuna_hp <= 0 or not Buffs.has(PlayerData.buffs, "SC_TUNAPARTY"):
		return dmg
	var soak := mini(dmg, _tuna_hp)
	_tuna_hp -= soak
	if _tuna_hp <= 0:
		PlayerData.buffs.erase("SC_TUNAPARTY")
		PlayerData.changed.emit()
	if soak > 0:
		Fx.damage_number(self, number_anchor(), "Soaked", Color(0.7, 0.9, 1.0))
	return dmg - soak
const SP_INTERVAL := 8.0
const SKILL_INTERVAL := 10.0


## Cards that act over time (bonus2 bHPLossRate / bHPRegenRate / bSPRegenRate: n every ms).
var _card_t := {}


var _ail_t := 0.0


## The ailments on the character, seen: a tint over the body, a mark over the head, and blindness
## closing the screen in (scripts/world/status_fx.gd).
func _status_looks() -> void:
	var ailments: Array = [] if dead else StatusFx.active(PlayerData.buffs)
	StatusFx.apply(self, visual, ailments, _visual_top())
	var blind := ailments.has("SC_BLIND")
	if blind or StatusFx.screen_open() > 0.0:
		var at := Vector2(0.5, 0.5)
		if camera and is_inside_tree():
			var vp := get_viewport().get_visible_rect().size
			var sp := camera.unproject_position(global_position + Vector3(0, _visual_top() * 0.55, 0))
			at = Vector2(sp.x / maxf(vp.x, 1.0), sp.y / maxf(vp.y, 1.0))
		StatusFx.screen_blind(blind, at)


func _card_ticks(delta: float) -> void:
	_status_looks()
	# poison / bleeding from monsters: HP lost each second, never below 1 (pre-renewal). Each loss
	# shows as a number in the ailment's colour (owner 2026-11-10: "monsters deal like 15 dmg per hit
	# but it only shows 1 dmg on screen": the blow's 1 showed, the poison's 14 a second did not)
	_ail_t += delta
	if _ail_t >= 1.0:
		_ail_t = 0.0
		for dot in [["SC_POISON", 2 + PlayerData.max_hp() * 15 / 1000, Color(0.78, 0.5, 1.0)], ["SC_BLEEDING", 2 + PlayerData.max_hp() / 100, Color(1.0, 0.25, 0.3)]]:
			if Buffs.has(PlayerData.buffs, String(dot[0])) and not dead and PlayerData.hp > 1:
				var lost := mini(int(dot[1]), PlayerData.hp - 1)
				PlayerData.heal(-lost, 0)
				Fx.damage_number(self, number_anchor(), str(lost), dot[2])
	if dead or PlayerData.gear_fx.is_empty():
		return
	for t in ["HPLossRate", "HPRegenRate", "SPRegenRate", "RegenPercentHP", "RegenPercentSP"]:
		for a in PlayerData.fx_of(t):
			if a.size() < 2 or int(a[1]) <= 0:
				continue
			var k := "%s|%s|%s" % [t, a[0], a[1]]
			_card_t[k] = float(_card_t.get(k, 0.0)) + delta
			if float(_card_t[k]) >= int(a[1]) / 1000.0:
				_card_t[k] = 0.0
				match t:
					"HPLossRate":
						if PlayerData.hp > int(a[0]) + 1:
							PlayerData.heal(-int(a[0]), 0)
					"HPRegenRate":
						PlayerData.heal(int(a[0]), 0)
					"SPRegenRate":
						PlayerData.heal(0, int(a[0]))
					"RegenPercentHP":         # Life Potions: n% of Max HP every t ms
						PlayerData.heal(PlayerData.max_hp() * int(a[0]) / 100, 0)
					"RegenPercentSP":
						PlayerData.heal(0, PlayerData.max_sp() * int(a[0]) / 100)


func _regen(delta: float) -> void:
	var pd := PlayerData
	if dead or pd.weight_ratio() >= 0.5 or hidden_mode:
		_hp_regen_t = 0.0
		_skill_regen_t = 0.0
		return
	if Buffs.has(pd.buffs, "SC_POISON") or Buffs.has(pd.buffs, "SC_BLEEDING"):
		return
	var walking := Vector2(velocity.x, velocity.z).length() > 0.1
	var multi := 2.0 if sitting else 1.0
	if walking:
		_hp_regen_t = 0.0
		_skill_regen_t = 0.0
	else:
		_hp_regen_t += delta * multi
		_skill_regen_t += delta
	# the Doram's shrimp: Fresh Shrimp gives 5% of max HP back every (11 - lv) s, Tasty Shrimp Party
	# makes HP and SP come back twice as often
	if Buffs.has(pd.buffs, "SC_FRESHSHRIMP"):
		_shrimp_t += delta
		var every := 11.0 - Buffs.value(pd.buffs, "SC_FRESHSHRIMP")
		if _shrimp_t >= every:
			_shrimp_t -= every
			pd.heal(maxi(1, pd.max_hp() / 20))
	if Buffs.has(pd.buffs, "SC_SHRIMPBLESSING"):
		_hp_regen_t += delta * multi
		_sp_regen_t += delta * multi * float(pd.st.get("sp_regen_mult", 1))
	_sp_regen_t += delta * multi * float(pd.st.get("sp_regen_mult", 1))
	var vit := int(pd.st.vit)
	var int_ := int(pd.st.int)
	if _hp_regen_t >= HP_INTERVAL:
		_hp_regen_t -= HP_INTERVAL
		if pd.hp < pd.max_hp():
			var hp_amt := vit / 5 + maxi(1, pd.max_hp() / 200)
			hp_amt *= [1, 2, 2, 3][clampi(Buffs.value(pd.buffs, "SC_REGENERATION"), 0, 3)]     # guild Regeneration
			pd.heal(hp_amt * (100 + int(pd.st.get("hp_recov_rate", 0))) / 100)
	if _sp_regen_t >= SP_INTERVAL:
		_sp_regen_t -= SP_INTERVAL
		if pd.sp < pd.max_sp() and not Buffs.has(pd.buffs, "SC_EXTREMITYFIST"):      # (no SP comes back for 5 minutes after an Asura Strike)
			var sp_amt := 1 + int_ / 6 + pd.max_sp() / 100
			if int_ >= 120:
				sp_amt += (int_ - 120) / 2 + 4
			sp_amt *= maxi(1, Buffs.value(pd.buffs, "SC_REGENERATION"))
			pd.heal(0, maxi(1, sp_amt * (100 + int(pd.st.get("sp_recov_rate", 0))) / 100))
	if _skill_regen_t >= SKILL_INTERVAL:
		_skill_regen_t -= SKILL_INTERVAL
		var rh := pd.skill_level("SM_RECOVERY")
		var rs := pd.skill_level("MG_SRECOVERY")
		var hp_bonus := (rh * 5 + rh * pd.max_hp() / 500) if pd.hp < pd.max_hp() else 0
		var sp_bonus := (rs * 3 + rs * pd.max_sp() / 500) if pd.sp < pd.max_sp() else 0
		if hp_bonus + sp_bonus > 0:
			pd.heal(hp_bonus, sp_bonus)



# ------------------------------------------------------------------ expanded-class skill helpers

## Taekwon kick stances: a basic attack may fire the stance's kick (15%, rAthena's rate).
## A song or dance begins (SkillEngine "song"): the area follows the performer (an ensemble's stays
## where it was begun), its effect lands each second, SP trickles away, and it ends with its time, the
## SP, Adaptation, or the performer's death.
func start_song(id: String, lv: int) -> void:
	stop_song()
	var so: Dictionary = SkillEngine.SONGS[id]
	var total := SkillEngine.lvv(so.time, lv)
	song = {"id": id, "lv": lv, "until": Time.get_ticks_msec() / 1000.0 + total}
	if so.get("ensemble", false):
		song["at"] = global_position
	last_song = id
	add_buff("SC_DANCING", lv, total)
	visual.song_play = String(PlayerData.st.weapon_type) == "Musical"      # a Bard plays it the whole time
	_song_loop(song)


func stop_song() -> void:
	if song.is_empty():
		return
	song = {}
	visual.song_play = false
	PlayerData.buffs.erase("SC_DANCING")
	PlayerData.recalc()
	PlayerData.changed.emit()


func _song_loop(mine: Dictionary) -> void:
	var second := 0
	var so: Dictionary = SkillEngine.SONGS[String(mine.id)]
	while is_inside_tree() and song == mine and not dead and Time.get_ticks_msec() / 1000.0 < float(mine.until):
		SkillEngine.song_tick(self, String(mine.id), int(mine.lv), mine.get("at", global_position), second)
		if visual.song_play:
			visual.combat()                       # (the instrument stays in hand while it plays)
		second += 1
		if second % int(so.get("sp_every", 5)) == 0:
			if PlayerData.sp <= 0:
				break
			PlayerData.heal(0, -1)
		await get_tree().create_timer(1.0).timeout
	if song == mine:
		stop_song()


const KICKS := ["TK_STORMKICK", "TK_DOWNKICK", "TK_TURNKICK", "TK_COUNTER"]
var _kick_window := {}       ## the kick a stance has just made ready: {"skill", "until", "target"}


func _stance_kick(mon: Monster) -> void:
	for pair in [["SC_READYSTORM", "TK_STORMKICK"], ["SC_READYDOWN", "TK_DOWNKICK"], ["SC_READYTURN", "TK_TURNKICK"], ["SC_READYCOUNTER", "TK_COUNTER"]]:
		if Buffs.has(PlayerData.buffs, pair[0]) and PlayerData.skill_level(pair[1]) > 0 and randf() < (0.2 if pair[0] == "SC_READYCOUNTER" else 0.15) and is_instance_valid(mon) and mon.is_alive():
			# RO: the stance opens a moment in which the kick may be used (2 s, less with AGI and DEX);
			# the player presses the kick, it does not fire by itself
			var open_for := maxf(0.6, (2000.0 - 4.0 * int(PlayerData.st.agi) - 2.0 * int(PlayerData.st.dex)) / 1000.0)
			_kick_window = {"skill": String(pair[1]), "until": Time.get_ticks_msec() / 1000.0 + open_for, "target": mon}
			Speech.say(self, "%s ready!" % GameDB.skill(pair[1]).get("name", pair[1]), open_for, true)
			return


## Warp Portal: the save point, then the cities visited (one more per level), as RO's memo slots.
func warp_portal_menu(lv: int) -> void:
	var ui: UIRoot = Game.main.ui
	var dests: Array = [["Save point (%s)" % WorldMap.display_name(String(PlayerData.save_point.map)).split(",")[0], String(PlayerData.save_point.map), PlayerData.save_point.cell]]
	for c in PlayerData.visited.slice(0, maxi(0, lv - 1)):
		dests.append([WorldMap.display_name(String(c)).split(",")[0], String(c), null])
	var no_gem := PlayerData.gear_flags.has("NoGemStone")       # Mistress Card
	if not no_gem and PlayerData.count("Blue_Gemstone") <= 0:
		Game.message("Warp Portal needs a Blue Gemstone.", Game.COLOR_WARN)
		return
	await ui.dialog.say("Warp Portal", "Where to?")
	var c := await ui.dialog.menu(dests.map(func(d): return String(d[0])) + ["Cancel"])
	ui.dialog.finish()
	if c < 0 or c >= dests.size():
		return
	if not no_gem:
		PlayerData.remove_item("Blue_Gemstone", 1)
	Fx.sparkle(Game.main.map, global_position, Color(0.6, 0.8, 1.0), 1.2)
	var d: Array = dests[c]
	if d[2] != null:
		Game.change_map(String(d[1]), "cell:%d,%d" % [int(d[2][0]), int(d[2][1])])
	else:
		Game.change_map(String(d[1]), "")


## High Jump: a few cells forward, onto walkable ground.
func leap_forward(cells: int) -> void:
	var wm := Game.main.map as WorldMap
	if wm == null or cells == 0:
		return
	# along the facing line, cell by cell, up to the first one that can't be stood on (never a
	# "nearest walkable" search: that could pick a cell far away behind a wall)
	var dir := Basis(Vector3.UP, visual.rotation.y) * Vector3(0, 0, 1) * signf(cells)
	var to := global_position
	for i in range(1, absi(cells) + 1):
		var c := wm.cell_at(global_position + dir * float(i) * WorldMap.CELL)
		if not wm.is_walkable(c):
			break
		to = global_position + dir * float(i) * WorldMap.CELL
	var t := 0.16 if cells < 0 else 2.0 * JUMP_VELOCITY * 0.75 / GRAVITY
	_cancel_orders()
	_action_lock = maxf(_action_lock, t)
	if cells > 0:
		velocity.y = JUMP_VELOCITY * 0.75     # High Jump: a hop over the distance
	# Back Slide: a quick slide straight back, glued to the ground, still facing the same way
	var from := global_position
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(k: float) -> void:
		var q := from.lerp(to, k)
		if cells < 0:
			q.y = wm.ground_height(q)
			velocity.y = 0.0
		else:
			q.y = global_position.y
		global_position = q, 0.0, 1.0, t)


## Taekwon Mission: a target monster of this map; every 100 defeated is a ranking point.
func taekwon_mission() -> void:
	var ids: Array = []
	for m in Game.main.map.get_children():
		if m is Monster and not (m as Monster).is_boss():
			ids.append(String((m as Monster).monster_id))
	if ids.is_empty():
		Game.message("No monsters here to take as a mission.", Game.COLOR_WARN)
		return
	var t := String(ids.pick_random())
	PlayerData.quests["tk_mission"] = {"done": true, "target": t, "count": 0, "points": int((PlayerData.quests.get("tk_mission", {}) as Dictionary).get("points", 0))}
	Game.message("Taekwon Mission: defeat %s (100 for a ranking point)." % GameDB.monster(t).get("name", t), Game.COLOR_GOOD)


## Star Gladiator: Feeling remembers a map (sun / moon / star by level), Hatred a monster;
## Warm and Comfort only work on the remembered map.
func star_gladiator(kind: String, lv: int, s: Dictionary, target_node: Node3D) -> String:
	var sg: Dictionary = PlayerData.quests.get("sg", {"done": true, "feel": ["", "", ""], "hate": ["", "", ""]})
	var names := ["Sun", "Moon", "Star"]
	match kind:
		"sg_feel":
			sg.feel[lv - 1] = Game.current_map_id
			Game.message("Feeling of the %s: %s." % [names[lv - 1], WorldMap.display_name(Game.current_map_id).split(",")[0]], Game.COLOR_GOOD)
		"sg_hate":
			if not (target_node is Monster):
				return "No target."
			sg.hate[lv - 1] = String((target_node as Monster).monster_id)
			Game.message("Hatred of the %s: %s." % [names[lv - 1], (target_node as Monster).data.get("name", "")], Game.COLOR_GOOD)
		"sg_warm", "sg_comfort":
			var slot := int(s.slot)
			if String(sg.feel[slot]) != Game.current_map_id:
				return "This is not your place of the %s (Feeling of the %s)." % [names[slot], names[slot]]
			if kind == "sg_comfort":
				add_buff(String(s.sc), lv, SkillEngine.lvv(s.time, lv))
			else:
				_sg_warm(lv, SkillEngine.lvv(s.time, lv), SkillEngine.lvv(s.radius, lv))
	PlayerData.quests["sg"] = sg
	return ""


## Warmth of the Sun / Moon / Star: a burning aura while SC_WARM lasts (it shows as a status, and
## ends with it: duration, Dispell, death).
func _sg_warm(lv: int, seconds: float, radius: float) -> void:
	add_buff("SC_WARM", lv, seconds)
	var att: Dictionary = fighter()
	while Buffs.has(PlayerData.buffs, "SC_WARM") and not dead and is_inside_tree():
		# rAthena: each 100% hit throws the monster 2..5 cells and costs 2 SP; without SP it ends
		for m in Game.main.map.monsters_near(global_position, radius):
			if PlayerData.sp < 2:
				PlayerData.buffs.erase("SC_WARM")
				PlayerData.recalc()
				return
			var r := Combat.physical(att, m.fighter(), 100.01, "", false, 0)
			if not r.miss:
				m.take_hit(int(r.damage), false, self)
				if is_instance_valid(m) and m.is_alive():
					(m as Monster).knock_back(global_position, 2 + randi() % 4)
			PlayerData.heal(0, -2)
		await get_tree().create_timer(0.5).timeout


## Merchant stalls in a single-player world: passers-by visit while you stay put.
##   vending: a few of your items (2 + level) at 1.5x their price, bought one at a time
##   buying_store: you name an item you have; passers-by sell you more at its price
##   cart_decorate: a new look for the cart
var _stall := {}


func merchant_stall(kind: String, lv: int) -> String:
	if kind == "cart_decorate":
		if not PlayerData.cart:
			return "You need a Pushcart."
		CartPicker.pop.call_deferred(Game.main.ui)      # (the five carts to pick from: ui/cart_picker.gd)
		return ""
	if not _stall.is_empty():
		_close_stall("You close your stall.")
		return ""
	if kind == "vending" and not PlayerData.cart:
		return "You need a Pushcart to vend."
	_stall_menu.call_deferred(kind, lv)
	return ""


func _stall_menu(kind: String, lv: int) -> void:
	var ui: UIRoot = Game.main.ui
	var ids: Array = []
	for e in PlayerData.inventory:
		var id := String(e.id)
		if not ids.has(id) and not PlayerData.is_equipped(id) and int(GameDB.item(id).get("price", 0)) > 0:
			ids.append(id)
	if ids.is_empty():
		Game.message("Nothing to trade.", Game.COLOR_WARN)
		return
	var picked: Array = []
	var slots := 2 + lv if kind == "vending" else 1
	while picked.size() < slots:
		await ui.dialog.say("Stall", ("Pick an item to sell (%d / %d)." if kind == "vending" else "Pick the item you want to buy more of (%d / %d).") % [picked.size() + 1, slots])
		var left := ids.filter(func(i): return not picked.has(i))
		var c := await ui.dialog.menu(left.map(func(i): return "%s (%d z)" % [GameDB.item_name(i), _stall_price(i, kind)]) + ["Done"])
		if c < 0 or c >= left.size():
			break
		picked.append(left[c])
	ui.dialog.finish()
	if picked.is_empty():
		return
	_stall = {"kind": kind, "items": picked, "at": global_position}
	sitting = true
	add_to_group("balloon")
	set_meta("balloon_kind", "sell" if kind == "vending" else "buy")
	set_meta("balloon_text", "%s's %s" % [PlayerData.char_name, "shop" if kind == "vending" else "buying store"])
	Game.message("Your stall is open. Stay here; passers-by will come.", Game.COLOR_GOOD)
	_stall_loop()


static func _stall_price(id: String, kind: String) -> int:
	var p := int(GameDB.item(id).get("price", 0))
	return int(p * 1.5) if kind == "vending" else p


func _stall_loop() -> void:
	while not _stall.is_empty():
		await get_tree().create_timer(randf_range(12.0, 25.0)).timeout
		if _stall.is_empty():
			return
		if global_position.distance_to(_stall.at) > 1.0 or dead:
			_close_stall("You left your stall.")
			return
		var id := String((_stall.items as Array).pick_random())
		var price := _stall_price(id, String(_stall.kind))
		if _stall.kind == "vending":
			if PlayerData.count(id) <= 0:
				(_stall.items as Array).erase(id)
				if (_stall.items as Array).is_empty():
					_close_stall("Sold out!")
				continue
			PlayerData.remove_item(id, 1)
			PlayerData.earn(price)
			Game.message("%s bought %s for %s z." % [Population.random_name(), GameDB.item_name(id), Hud.commas(price)], Game.COLOR_GOOD)
		else:
			if not PlayerData.pay(price):
				_close_stall("Out of zeny: the buying store closes.")
				return
			PlayerData.add_item(id, 1, false)
			Game.message("%s sold you %s for %s z." % [Population.random_name(), GameDB.item_name(id), Hud.commas(price)], Game.COLOR_GOOD)


func _close_stall(msg: String) -> void:
	_stall = {}
	remove_from_group("balloon")
	Game.message(msg)



## Greed: every item lying within a few cells comes to the bag.
func greed_pickup() -> void:
	var n := 0
	for c in Game.main.map.get_children():
		if c is DropItem and (c as Node3D).global_position.distance_to(global_position) < 1.75:      # (Greed: the 5x5 round the Blacksmith)
			_pick_up(c)
			n += 1
	Game.message("Greed: %d item%s picked up." % [n, "" if n == 1 else "s"])


## Arrow Crafting: one of your etc materials becomes a bundle of arrows.
func craft_arrows() -> String:
	var mats: Array = PlayerData.inventory.filter(func(e): return String(GameDB.item(String(e.id)).get("type", "")) == "etc")
	if mats.is_empty():
		return "Nothing to make arrows from."
	var id := String(mats.pick_random().id)
	PlayerData.remove_item(id, 1)
	var arrow := "Arrow"
	for pair in [["Red_Blood", "Fire_Arrow"], ["Crystal_Blue", "Crystal_Arrow"], ["Wind_Of_Verdure", "Arrow_Of_Wind"], ["Green_Live", "Stone_Arrow"]]:
		if id == pair[0] and GameDB.has_item(pair[1]):
			arrow = pair[1]
	PlayerData.add_item(arrow, 20, true)
	return ""


## Tension Relax: HP comes back quickly for a while.
func regen_for(seconds: float, rate: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(seconds * 1000.0) and not dead and is_inside_tree():
		PlayerData.heal(int(PlayerData.max_hp() * rate), 0)
		await get_tree().create_timer(1.0).timeout


## Weapon Refine: the refining dialog, from yourself.
func as_refiner() -> Npc:
	var n := Npc.new()
	n.display_name = PlayerData.char_name
	n.kind = "refiner"
	n.set_meta("weapons_only", true)        # Weapon Refine works on weapons only
	return n


## Call Homunculus: a companion fights at your side (a healer, as a Lif), Vaporize sends it home.
var _homun: Node3D = null


func homunculus(call: bool) -> String:
	if not call:
		if _homun and is_instance_valid(_homun):
			Game.main.mercenaries.erase(_homun)
			_homun.queue_free()
			_homun = null
			return ""
		return "No homunculus to rest."
	if _homun and is_instance_valid(_homun):
		return "Your homunculus is already here."
	if PlayerData.count("Embryo") <= 0 and GameDB.has_item("Embryo") and not PlayerData.quests.has("homunculus"):
		return "You need an Embryo to create a homunculus."
	if not PlayerData.quests.has("homunculus") and GameDB.has_item("Embryo"):
		PlayerData.remove_item("Embryo", 1)
		PlayerData.quests["homunculus"] = {"done": true}
	var m := Mercenary.new()
	m.setup("Priest", Game.main.mercenaries.size())
	Game.main.add_child(m)
	m.global_position = global_position + Vector3(1.2, 0.3, 0)
	m.reset_physics_interpolation()
	Game.main.mercenaries.append(m)
	_homun = m
	Game.message("Your homunculus answers the call.", Game.COLOR_GOOD)
	return ""


## Exhaust smoke as one soft, continuous plume (owner 2026-11-18: "continuous and fluid smoke instead of those
## smoke balls"): many faint, wide, overlapping wisps, emitted evenly and stirred a little, drifting back and up
## and widening as they fade (world space: the plume stays behind the bike as it rides on).
## `size`: 1 the motorbike's; smaller for a wisp (a lit cigarette's: fewer, slower, finer).
static func _exhaust_smoke(size := 1.0) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Exhaust"
	p.amount = 90 if size >= 1.0 else 36
	p.lifetime = 2.2
	p.explosiveness = 0.0
	p.randomness = 0.0
	p.fixed_fps = 60
	p.interpolate = true
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-3, -1, -4), Vector3(6, 5, 8))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (the materials and their textures made once per size and shared: built for every summon, the bike's took
	# ~80 ms each time, owner 2026-11-30 "the game is freezing ... when activating mounts")
	if _smoke_res.has(size):
		p.process_material = _smoke_res[size][0]
		p.draw_pass_1 = _smoke_res[size][1]
		return p
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.03 * size
	pm.direction = Vector3(0, 0.45, -1) if size >= 1.0 else Vector3(0, 1, 0)
	pm.spread = 8.0
	pm.initial_velocity_min = 0.35 * (1.0 if size >= 1.0 else 0.35)
	pm.initial_velocity_max = 0.5 * (1.0 if size >= 1.0 else 0.35)
	pm.gravity = Vector3(0, 0.22, 0) if size >= 1.0 else Vector3(0, 0.12, 0)
	pm.damping_min = 0.3
	pm.damping_max = 0.5
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 2.5
	pm.turbulence_noise_speed_random = 0.3
	pm.turbulence_influence_min = 0.04
	pm.turbulence_influence_max = 0.09
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.angular_velocity_min = -25.0
	pm.angular_velocity_max = 25.0
	pm.scale_min = 0.9
	pm.scale_max = 1.1
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.18))
	grow.add_point(Vector2(0.35, 0.55))
	grow.add_point(Vector2(1.0, 1.0))
	var gt := CurveTexture.new()
	gt.curve = grow
	pm.scale_curve = gt
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.08, 0.45, 1.0])
	fade.colors = PackedColorArray([Color(0.7, 0.7, 0.72, 0.0), Color(0.7, 0.7, 0.72, 0.16), Color(0.76, 0.76, 0.78, 0.1), Color(0.82, 0.82, 0.84, 0.0)])
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.7) * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var g := Gradient.new()            # a soft puff: no edge to read as a ball
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	m.albedo_texture = tex
	q.material = m
	p.draw_pass_1 = q
	_smoke_res[size] = [pm, q]
	return p


static var _smoke_res := {}      ## size -> [process material, puff mesh]


## The smoke of something small and lit (the Cosmic Cigarette; owner 2026-11-28: "should look natural and flow
## up"): one thin thread that leaves the tip straight, rises, then wavers, curls and widens as it thins out
## into the air. Many small soft dots laid so close they read as one line; the air stirs them only once they
## have left the tip (turbulence over life), and stirs neighbours alike, so the thread bends as one. World
## space: it trails behind a smoker who walks.
static func wisp_smoke() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Wisp"
	p.amount = 420                     # (dots laid closer: at 220 the thread showed its beads as it sped up; owner 2026-11-28: "smoother")
	p.lifetime = 3.0
	p.preprocess = 3.0                 # (already risen when it is first seen)
	p.explosiveness = 0.0
	p.randomness = 0.0
	p.fixed_fps = 60
	p.interpolate = true
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 2.0
	pm.initial_velocity_min = WISP_RISE
	pm.initial_velocity_max = WISP_RISE * 1.08
	pm.gravity = Vector3(0, WISP_LIFT, 0)          # warm air: it gathers speed as it goes
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = WISP_STIR
	pm.turbulence_noise_scale = WISP_GRAIN
	pm.turbulence_noise_speed = Vector3(0.0, 0.14, 0.0)
	pm.turbulence_noise_speed_random = 0.15
	pm.turbulence_influence_min = WISP_SWAY
	pm.turbulence_influence_max = WISP_SWAY * 1.15
	var stir := Curve.new()            # straight off the tip, loose higher up
	stir.add_point(Vector2(0.0, 0.0))
	stir.add_point(Vector2(0.12, 0.05))
	stir.add_point(Vector2(0.45, 0.7))
	stir.add_point(Vector2(1.0, 1.0))
	var st := CurveTexture.new()
	st.curve = stir
	pm.turbulence_influence_over_life = st
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.scale_min = 0.9
	pm.scale_max = 1.1
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.22))
	grow.add_point(Vector2(0.3, 0.32))
	grow.add_point(Vector2(0.7, 0.62))
	grow.add_point(Vector2(1.0, 1.0))
	var gt := CurveTexture.new()
	gt.curve = grow
	pm.scale_curve = gt
	var fade := Gradient.new()         # the wider a dot, the fainter: the thread thins out, it does not end
	fade.offsets = PackedFloat32Array([0.0, 0.03, 0.3, 0.65, 1.0])
	fade.colors = PackedColorArray([Color(0.86, 0.88, 0.92, 0.0), Color(0.86, 0.88, 0.92, WISP_ALPHA), Color(0.88, 0.9, 0.93, WISP_ALPHA * 0.5),
		Color(0.9, 0.91, 0.94, WISP_ALPHA * 0.15), Color(0.92, 0.93, 0.95, 0.0)])
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	p.process_material = pm
	# it comes and goes (owner 2026-11-28, night: "less constant and thick, shall look natural and smooth")
	p.set_script(load("res://scripts/fx/wisp_breath.gd"))
	var q := QuadMesh.new()
	q.size = Vector2.ONE * WISP_WIDTH
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.15), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 48
	tex.height = 48
	m.albedo_texture = tex
	q.material = m
	p.draw_pass_1 = q
	return p

const WISP_RISE := 0.2        ## m/s off the tip
const WISP_LIFT := 0.06        ## m/s2 upward
const WISP_STIR := 0.36        ## how hard the air pushes (0.6 kinked the thread)
const WISP_GRAIN := 9.5        ## the size of its swirls (larger = broader, slower bends)
const WISP_SWAY := 0.065        ## how much of a dot's way is the air's
const WISP_WIDTH := 0.085       ## metres across where it is widest (a fifth of it at the tip)
const WISP_ALPHA := 0.045       ## (twice the dots, each fainter)

