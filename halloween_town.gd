extends Node
## Halloween Town: the owner's halloween-town mod (Lil Art), its Blue Moon run (owner 2026-10-21:
## "import the halloween town instance to the game (blue moon only)"). The story, its lines and
## the numbers are the mod's (npc/halloween_instance.txt); the map is its hw_town
## (tools/import_halloween_town.py).
##
## Casper (Niflheim 185,190) flies the hero to Halloween Town (Base 90+): the pumpkin barrier ->
## Horde 1 -> Blair (cemetery) -> MVP 1 -> Casper's house -> Horde 2 -> Casper -> MVP 2 -> Blair
## (old hill) -> Horde 3 -> Casper -> Blair transforms at the sky portal (final MVP) -> her
## cleansed soul -> her hoard -> Casper flies home. 90 minutes, 8 h cooldown from entry, every
## instance monster gives 1 Halloween Coin, every MVP 15; the Halloween Exchanger (Niflheim
## 180,191) trades them. Leaving and coming back (a knock-out) keeps the run and its monsters.

signal updated

const MAP := "hw_town"
const PORTAL := Vector2i(261, 158)
const CEMETERY := Vector2i(202, 240)
const HOUSE := Vector2i(236, 229)
const HILL := Vector2i(336, 328)
const CASPER_START := Vector2i(255, 154)
const GATE := Vector2i(185, 190)                   ## Casper in Niflheim
const HOME := ["niflheim", 182, 190]
const TIME := 5400.0
const COOLDOWN := 28800
const MIN_LEVEL := 90
const KEY := "inst:halloween_town"
const COIN := "Halloween_Coin"
const AREA := Rect2i(90, 46, 255, 313)            ## 90,46 - 344,358: where the hordes roam
const SAFE := Rect2i(251, 148, 21, 21)             ## no monster stays this close to the portal...
const SAFE_SPAWN := Rect2i(241, 138, 41, 41)       ## ...and they're moved / spawned outside this
## Blue Moon (the mod's L_Cfg / HW_Boss, tier 1)
const HORDES := [
	{"mobs": ["RAYDRIC", "ANCIENT_MUMMY", "WANDER_MAN"], "goal": 100, "spawn": 150},
	{"mobs": ["BLOODY_KNIGHT", "KNIGHT_OF_ABYSS", "DARK_ILLUSION"], "goal": 150, "spawn": 200},
	{"mobs": ["CHIMERA", "GHOSTRING", "HYDRO"], "goal": 200, "spawn": 250},
]
const BOSSES := ["BAPHOMET", "INCANTATION_SAMURAI", "DARK_SNAKE_LORD"]
const REWARD := {"coins": 100, "packs": 5, "zeny": 1500000, "base": 50000000, "job": 30000000}
## The Exchanger's prizes this (pre-renewal) game has: [item, coins]
const PRIZES := [["Pet_Egg_Scroll7", 50], ["Old_Card_Album", 150000]]
## the eight jack-o'-lanterns on the ring of blocked cells 3 cells around the portal: x, y, dir
const PUMPKINS := [[264, 158, 2], [264, 161, 3], [261, 161, 4], [258, 161, 5], [258, 158, 6], [258, 155, 7], [261, 155, 0], [264, 155, 1]]

const M_CASPER := "res://assets/npcs/npc_casper.glb"          ## the owner's own Casper (2026-12-01)
const M_BLAIR := "res://ro3_import/monsters/SOHEE.glb"
const M_JAKK := "res://ro3_import/monsters/JAKK.glb"
const M_PUMPKIN := "res://ro_import/models/크리스마스마을/xmas_호박머리.glb"
const M_BOX := "res://ro_import/models/내부소품/보물상자01.glb"

## stages (the mod's $@HW_Stage)
enum { ARRIVE, HORDE1, BLAIR1, MVP1, HOUSE_TALK, HORDE2, CASPER2, MVP2, BLAIR2, HORDE3, CASPER3, PORTAL_BLAIR, FINAL, SOUL, BOX, DONE }

var run: Dictionary = {}          ## {"stage", "left", "kills" [3], "coins", "saved" [...]}
var _npcs := {}                   ## name -> Npc on hw_town
var _barrier: Array = []          ## colliders / cells of the pumpkin ring
var _safe_t := 0.0
var _busy := false                ## a horde is spawning


func _ready() -> void:
	pass


func active() -> bool:
	return not run.is_empty()


func stage() -> int:
	return int(run.get("stage", -1))


func cooldown_left() -> int:
	return maxi(0, int((PlayerData.quests.get(KEY, {}) as Dictionary).get("until", 0)) - int(Time.get_unix_time_from_system()))


## Map rules on hw_town (the mod's mapflags): no teleport (players or monsters), no exp loss.
func here() -> bool:
	return Game.current_map_id == MAP


# ------------------------------------------------------------------ text

static func _c(col: String, t: String) -> String:
	return "[color=#%s]%s[/color]" % [col, t]


static func red(t: String) -> String:
	return _c("ff6a5a", t)


static func blue(t: String) -> String:
	return _c("8fb8ff", t)


static func orange(t: String) -> String:
	return _c("ffa040", t)


static func purple(t: String) -> String:
	return _c("c27aff", t)


static func navi(t: String, c: Vector2i) -> String:
	return DialogBox.nav_link(t, MAP, c.x, c.y)


## The speaker filmed live (owner 2026-11-13: "all npcs shall have live cut ins instead of static cut in arts"; owner
## 2026-12-01: "for every npc related to halloween town: use the live cut in of the 3D mesh"): Casper at Niflheim's gate
## as in town, the Exchanger, Blair, the hoard (rigid models too: bust_rigid). A speaker not standing on the map just now
## (Casper's voice between his appearances) is filmed parked out of sight under the ground, and put away after
## (_unpark). The owner's painted art only when there is no model at all.
const SPEAKERS := {"casper": ["hw|casper", "hw|gate"], "blair": ["hw|blair"], "jakk": ["hw|jakk"], "box": ["hw|box"]}
const PARK_DEPTH := 300.0
var _parked: Array = []


func _portrait(ui: UIRoot, who: String) -> void:
	var npc: Npc = null
	if Game.main and Game.main.map:
		for n in Game.main.map.find_children("*", "Npc", true, false):
			if String((n as Npc).params.get("npc_key", "")) in SPEAKERS.get(who, ["hw|" + who]):
				npc = n
				break
	if npc != null and not npc.visible and not npc.hide_model:
		_park(npc)
	if ui.dialog.portrait_live(npc):
		return
	var p := "res://assets/ui/illust/hw_%s.png" % who
	ui.dialog.portrait(load(p) if ResourceLoader.exists(p) else null, who == "casper")


func _park(npc: Npc) -> void:
	if not npc.has_meta("parked_at"):
		npc.set_meta("parked_at", npc.position)
		npc.position.y -= PARK_DEPTH
		_parked.append(npc)
	npc.visible = true


## The speakers filmed out of sight go back as they were (hidden, in their place).
func _unpark() -> void:
	for npc in _parked:
		if is_instance_valid(npc) and npc.has_meta("parked_at"):
			npc.position = npc.get_meta("parked_at")
			npc.remove_meta("parked_at")
			npc.visible = false
	_parked = []


func _say_all(ui: UIRoot, name: String, lines: Array) -> void:
	for l in lines:
		await ui.dialog.say(name, l)


func _announce(text: String, col := Color(1.0, 0.55, 0.15)) -> void:
	if Game.main:
		Game.main.announce(text, col, "moon")
	Game.message(text, col)


# ------------------------------------------------------------------ NPCs

func handles(key: String) -> bool:
	return key.begins_with("hw|")


## Places the run's NPCs: Casper and the Exchanger in Niflheim; Casper, Blair, the pumpkins and
## the hoard on hw_town (shown as the story needs them), plus the bats over the town.
func decorate(map: WorldMap) -> void:
	if map.map_id == "niflheim":
		_npc(map, "Casper", "hw|gate", M_CASPER, GATE, 4, 1.25, "npc_townsfolk_b")
		_npc(map, "Halloween Exchanger", "hw|jakk", M_JAKK, Vector2i(180, 191), 4, 2.2, "npc_merchant")
	elif map.map_id == MAP:
		_npcs = {}
		_npcs["casper"] = _npc(map, "Casper", "hw|casper", M_CASPER, CASPER_START, 6, 1.25, "npc_townsfolk_b")
		_npcs["blair"] = _npc(map, "Blair", "hw|blair", M_BLAIR, CEMETERY, 4, 2.9, "npc_townsfolk_a")
		_npcs["box"] = _npc(map, "Halloween Box", "hw|box", M_BOX, Vector2i(1, 1), 4, 1.1, "")
		for i in PUMPKINS.size():
			var e: Array = PUMPKINS[i]
			_npcs["pumpkin%d" % i] = _npc(map, "Pumpkin", "hw|pumpkin", M_PUMPKIN, Vector2i(e[0], e[1]), int(e[2]), 1.3, "")
		map.add_child(_bats())
		map.tree_exiting.connect(_left_town.bind(map))
		_barrier = []
		_sync()


func _bats() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "HalloweenBats"
	layer.layer = -1                 # over the world, under every window
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/hw_bats.gdshader")
	r.material = m
	layer.add_child(r)
	return layer


func _npc(map: WorldMap, name: String, key: String, model: String, cell: Vector2i, dir: int, height: float, fallback: String) -> Npc:
	var npc := Npc.new()
	npc.display_name = name
	npc.kind = "quest"
	npc.params = {"npc_key": key, "lines": ["..."]}
	var path := model if ResourceLoader.exists(model) else (AssetPaths.character(fallback) if fallback != "" else "")
	if path == "":
		npc.hide_model = true
		path = AssetPaths.character("npc_priest")
	npc.model_path = path
	npc.set_meta("bust_rigid", true)          # (its live cut-in even from a model without bones: Casper, the hoard)
	npc.model_scale = height / maxf(0.05, _model_height(path) * Game.CHAR_SCALE)
	npc.position = map.cell_center(map.nearest_walkable(cell, 4))
	npc.rotation_degrees.y = 180.0 + dir * 45.0
	map.add_child(npc)
	if npc._label:
		npc._label.position.y = height + 0.35
		if name == "Pumpkin":
			npc._label.visible = false
	if model == M_CASPER and npc._model:
		_hover(npc)
	return npc


## Casper is a ghost: he hovers a little off the ground and bobs slowly.
func _hover(npc: Npc) -> void:
	var m := npc._model
	var y0 := m.position.y + 0.3
	m.position.y = y0
	if npc._label:
		npc._label.position.y += 0.3
	var tw := npc.create_tween().set_loops()
	tw.tween_property(m, "position:y", y0 + 0.12, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(m, "position:y", y0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


static var _heights := {}


## A model's standing height (its meshes' bounds), to give every NPC model the size it needs.
static func _model_height(path: String) -> float:
	if _heights.has(path):
		return _heights[path]
	var h := 1.0
	var ps := load(path) as PackedScene
	if ps:
		var root := ps.instantiate() as Node3D
		var box := AABB()
		var first := true
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var xf := Transform3D()
			var n: Node = mi
			while n != null and n != root:
				if n is Node3D:
					xf = (n as Node3D).transform * xf
				n = n.get_parent()
			var b: AABB = xf * (mi as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
		if not first:
			h = box.size.y
		root.free()
	_heights[path] = h
	return h


func _place(key: String, cell: Vector2i, show: bool) -> void:
	var npc: Npc = _npcs.get(key)
	if not is_instance_valid(npc):
		return
	if npc.has_meta("parked_at"):            # (filmed out of sight a moment ago: its own place again first)
		npc.position = npc.get_meta("parked_at")
		npc.remove_meta("parked_at")
	var wm := Game.main.map as WorldMap
	if show and wm:
		npc.position = wm.cell_center(wm.nearest_walkable(cell, 4))
	npc.visible = show
	npc.process_mode = Node.PROCESS_MODE_INHERIT if show else Node.PROCESS_MODE_DISABLED
	npc.collision_layer = 8 if show else 0


func _player_cell(dx := 0) -> Vector2i:
	var wm := Game.main.map as WorldMap
	var c := wm.cell_at(Game.main.player.global_position) if wm and Game.main.player else PORTAL
	return c + Vector2i(dx, 0)


## NPCs where the current stage wants them (the mod's hideonnpc / movenpc).
func _sync() -> void:
	if not here() or _npcs.is_empty():
		return
	var st := stage() if active() else ARRIVE
	var casper_at := {ARRIVE: CASPER_START, HOUSE_TALK: HOUSE, CASPER2: _player_cell(1), CASPER3: _player_cell(1), BOX: _player_cell(-1)}
	_place("casper", casper_at.get(st, CASPER_START), casper_at.has(st) and active() or not active())
	var blair_at := {ARRIVE: CEMETERY, HORDE1: CEMETERY, BLAIR1: CEMETERY, BLAIR2: HILL, PORTAL_BLAIR: PORTAL, SOUL: PORTAL}
	_place("blair", blair_at.get(st, CEMETERY), blair_at.has(st) or not active())
	_place("box", _player_cell(1), st == BOX)
	for i in PUMPKINS.size():
		_place("pumpkin%d" % i, Vector2i(PUMPKINS[i][0], PUMPKINS[i][1]), st == ARRIVE)
	_set_barrier(st == ARRIVE)


## The ring of cells exactly 3 from the portal: closed while the pumpkins stand (monsters keep
## off the hill, the hero waits for Casper), open after.
func _set_barrier(closed: bool) -> void:
	var wm := Game.main.map as WorldMap
	if wm == null:
		return
	if closed and _barrier.is_empty():
		for dx in range(-3, 4):
			for dy in range(-3, 4):
				if absi(dx) != 3 and absi(dy) != 3:
					continue
				var c := PORTAL + Vector2i(dx, dy)
				if not wm.in_map(c):
					continue
				var i := c.y * wm.w + c.x
				var body := StaticBody3D.new()
				body.collision_layer = 32
				body.collision_mask = 0
				var cs := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(WorldMap.CELL, 4.0, WorldMap.CELL)
				cs.shape = box
				body.add_child(cs)
				wm.add_child(body)
				body.global_position = wm.cell_center(c) + Vector3(0, 2.0, 0)
				_barrier.append([body, i, wm.walkable[i]])
				wm.walkable[i] = 0
	elif not closed and not _barrier.is_empty():
		for b in _barrier:
			if is_instance_valid(b[0]):
				(b[0] as Node).queue_free()
				wm.walkable[int(b[1])] = int(b[2])
		_barrier = []


func talk(ui: UIRoot, npc: Npc) -> void:
	match String(npc.params.get("npc_key", "")):
		"hw|gate": await _talk_gate(ui)
		"hw|jakk": await _talk_jakk(ui)
		"hw|casper": await _talk_casper(ui)
		"hw|blair": await _talk_blair(ui)
		"hw|box": await _talk_box(ui)
	ui.dialog.portrait(null)
	_unpark()


# ------------------------------------------------------------------ Casper in Niflheim

func _talk_gate(ui: UIRoot) -> void:
	_portrait(ui, "casper")
	await ui.dialog.say("Casper", "You... you can see me? Then there's still time. Please, listen. It's %s, and in one minute the portal to Halloween Town closes from this side." % red("11:59pm"))
	if active():
		var rem := int(float(run.left))
		await ui.dialog.say("Casper", "You're already in Halloween Town under the %s! The portal stays open for %s more." % [blue("Blue Moon"), blue("%dm %ds" % [rem / 60, rem % 60])])
		if await ui.dialog.menu(["Fly to Halloween Town", "Not now"]) == 0:
			ui.dialog.finish()
			Game.change_map(MAP, "cell:%d,%d" % [PORTAL.x, PORTAL.y])
		return
	var cd := cooldown_left()
	if cd > 0:
		await ui.dialog.say("Casper", "You've already had your Halloween night. The broom needs to rest before it can fly again.\nCome back in %s." % blue("%dh %dm" % [cd / 3600, (cd % 3600) / 60]))
		return
	await _say_all(ui, "Casper", [
		"There was a witch called Blair. The people of Halloween Town tied her to a stake and burned her alive.",
		"But her soul didn't leave. It stayed behind, white as ash and twisted with hate, roaming the town and hunting the ones who had set her skin on fire.",
		"The woods took her in. She made her home in them, deep in the shadows... and the deeper she went, the less it mattered who she killed. Revenge wasn't enough anymore.",
		"She destroyed the whole town. The ones she killed became monsters. The ones who survived ran all the way to Umbala and never came back.",
		"Me? I was the last soul she siphoned. She was tired by then, and her power was fading, so she couldn't corrupt me. I came out of it like this: a shadow... but still myself.",
		"Tonight is Halloween night. Tonight the shadows are strongest, and Blair wants them to swallow all of Midgard. Nobody has ever been strong enough to face her.",
		"Only a noble warrior of the light could stop her. And by luck, or by fate, I found you with one minute left before the portal closes.",
		"Here, take this broom. It's dusty, but it knows the way. Choose which moon to fly to... and the brighter the moon, the angrier the dead."])
	if await ui.dialog.menu(["Blue Moon (90+)", "I'm too scared..."]) != 0:
		await ui.dialog.say("Casper", "Scared? Of ghosts? ...I'm trying not to take that personally.")
		return
	if PlayerData.base_level < MIN_LEVEL:
		await ui.dialog.say("Casper", "The Blue Moon would swallow you whole! You need to be at least %s to fly there." % red("Base Level %d" % MIN_LEVEL))
		return
	await ui.dialog.say("Casper", "The %s it is. Hold on tight, and whatever you do... don't look down!" % blue("Blue Moon"))
	ui.dialog.finish()
	begin()


func begin() -> void:
	run = {"stage": ARRIVE, "left": TIME, "kills": [0, 0, 0], "coins": 0, "saved": []}
	PlayerData.quests[KEY] = {"done": true, "until": int(Time.get_unix_time_from_system()) + COOLDOWN}    # starts on entry
	Game.save_game()
	_emit()
	Game.change_map(MAP, "cell:%d,%d" % [PORTAL.x, PORTAL.y])
	await get_tree().create_timer(1.0).timeout
	if here():
		_announce("Halloween Town: Blue Moon | Hero: %s | Time Limit: 90 Minutes" % PlayerData.char_name)


# ------------------------------------------------------------------ inside

func _talk_casper(ui: UIRoot) -> void:
	_portrait(ui, "casper")
	match stage():
		ARRIVE:
			await _say_all(ui, "Casper", [
				"We made it! Hear that? The church bell. Midnight. The portal behind us is sealed until this is over.",
				"Welcome to Halloween Town... or what's left of it.",
				"It used to be the liveliest place in all the realms. Pumpkin lanterns on every porch, candy on every doorstep, children in costumes running through the square until sunrise.",
				"Now look at it. Ruins, graves and dead trees. Every monster out there was one of my neighbours once.",
				"Blair is down in the %s, pulling the lost souls out of their graves and binding them to the shadows." % navi("cemetery", CEMETERY),
				"Cut them down before she raises enough of them to cross over into Midgard. The pumpkins are the only thing keeping them off this hill... I'll let them go. Ready? Here they come!"])
			ui.dialog.finish()
			_set_stage(HORDE1)
			_start_horde(0)
		HOUSE_TALK:
			await _say_all(ui, "Casper", [
				"You see this house? The dark one, with the shutters hanging off and the door that won't close anymore?",
				"I lived here. When Blair came, my mother stood in that doorway between her and me. She didn't even have a broom to fight with... just her two hands.",
				"She sacrificed herself to save me. It didn't work, in the end. But Blair was so worn out after taking her that she couldn't finish the job on me.",
				"We can't let Blair escape. If she gets through the portal, every son in Midgard loses his mother the way I lost mine.",
				orange("Every child deserves to go trick or treating!") + " Every single one of them has the right to!",
				"...Sorry. Ghosts get emotional. She's sending more of them. Let's go!"])
			ui.dialog.finish()
			_set_stage(HORDE2)
			_start_horde(1)
		CASPER2:
			await _say_all(ui, "Casper", [
				"Whew! I thought you'd be one of them by now.",
				"Blair ran off across the bridge, up to the %s. She's hiding in the shadows behind her strongest servant." % navi("old hill", HILL),
				"And... it already found us. I'm going to go be invisible somewhere. Good luck!"])
			ui.dialog.finish()
			_set_stage(MVP2)
			_spawn_boss(2)
		CASPER3:
			await _say_all(ui, "Casper", [
				"You did it! The woods are quiet... too quiet.",
				"This has to end where it began. Blair has gone back to the %s, right where we arrived. She's trying to slip through into Midgard!" % navi("sky portal", PORTAL),
				"Hurry, before the portal opens for her!"])
			ui.dialog.finish()
			_set_stage(PORTAL_BLAIR)
			_announce("[Casper]: Blair is at the sky portal! Stop her!")
		_:
			await ui.dialog.say("Casper", "Keep going! I'll find you when it's safe. Probably.")


func _talk_blair(ui: UIRoot) -> void:
	_portrait(ui, "blair")
	match stage():
		BLAIR1:
			await _say_all(ui, "Blair", [
				"Hehehe... so you're the little light Casper dragged through the portal at the last minute.",
				"Look at you. A mere mortal. The tiniest grain of stardust, drifting through eternity.",
				"They burned me, you know. Tied me up and watched my skin crackle. Every soul you cut down tonight was one of them... and you think that means anything?",
				"Cut down a thousand and you've changed nothing in the grand scheme of all things. The shadows don't run out.",
				red("You will never reach me again. The next horde will send you to the void!")])
			ui.dialog.finish()
			_set_stage(MVP1)
			_spawn_boss(1)
		BLAIR2:
			await ui.dialog.menu(["I will stop your madness, Blair!"])
			await _say_all(ui, "Blair", [
				purple("Mwahahaha... HAHAHAHAHA!"),
				"Stop me? These woods took me in when the fire was still on my skin. Every root, every branch, every thing that crawls in their shadows answers to me.",
				"And their only wish tonight is the same as mine: %s" % red("to never be bothered by you again.")])
			ui.dialog.finish()
			_set_stage(HORDE3)
			_start_horde(2)
		PORTAL_BLAIR:
			await _say_all(ui, "Blair", [
				"YOU AGAIN?! One more step and I'd have been through the portal!",
				red("An ant! An insignificant ANT will not ruin my plans!"),
				"There's nothing you can do to stop it. The shadows will swallow Midgard, and it will be my Halloween realm, forever and ever!",
				purple("Blair's pale skin splits like old, burned parchment. Something enormous claws its way out of her.")])
			ui.dialog.finish()
			var at: Vector3 = (_npcs.blair as Node3D).global_position
			Fx.ring(Game.main.map, at + Vector3(0, 0.1, 0), 5.0, Color(0.6, 0.1, 0.8))
			Fx.sparkle(Game.main.map, at + Vector3(0, 1.0, 0), Color(0.5, 0.05, 0.6), 2.5)
			_set_stage(FINAL)
			_spawn_boss(3, PORTAL)
			_announce("[Blair]: Behold my true form!", Color(1.0, 0.25, 0.25))
		SOUL:
			await _say_all(ui, "Blair", [
				"...It's quiet. For the first time since the fire, it's so quiet.",
				"The shadows are gone. I can feel my own soul again... white, and clean, the way it was before they lit the pyre.",
				"Thank you, warrior of the light. You cleansed every bit of evil out of me.",
				"Now, at last... I may rest in peace."])
			ui.dialog.finish()
			var at2: Vector3 = (_npcs.blair as Node3D).global_position
			Fx.sparkle(Game.main.map, at2 + Vector3(0, 1.2, 0), Color(1.0, 0.97, 0.85), 2.5)
			Fx.ring(Game.main.map, at2 + Vector3(0, 0.1, 0), 3.0, Color(1.0, 0.95, 0.7))
			_set_stage(BOX)
			_announce("[Casper]: She's at peace... and she left her hoard behind. Open it!")
		_:
			await ui.dialog.say("Blair", "Hehehe... my souls will rip you to pieces long before you get to me.")


func _talk_box(ui: UIRoot) -> void:
	if stage() != BOX:
		return
	_set_stage(DONE)            # no double claim
	_portrait(ui, "box")
	await ui.dialog.say("Blair's Hoard", "Candy wrappers, cursed coins, and the dusty treasures of a hundred Halloweens. Enough for everyone who flew in tonight.")
	_coins(int(REWARD.coins), true)
	PlayerData.add_item("Pet_Egg_Scroll7", int(REWARD.packs))
	PlayerData.earn(int(REWARD.zeny))
	PlayerData.gain_exp(int(int(REWARD.base) * float(Game.rates.quest)), int(int(REWARD.job) * float(Game.rates.quest)))
	await ui.dialog.say("Blair's Hoard", "You received your rewards!")
	_portrait(ui, "casper")
	await _say_all(ui, "Casper", [
		"It's over. It's really over. You stopped Blair's madness once and for all.",
		"The children of Midgard will knock on doors tonight and never know how close the shadows came. That's the best kind of ending, isn't it?",
		"Thank you, hero. Whenever evil rises again, call for me. I'll fight it at your side.",
		"Now hold on to that broom. Let's go home."])
	ui.dialog.finish()
	await get_tree().create_timer(1.5).timeout
	_end()
	Game.change_map(String(HOME[0]), "cell:%d,%d" % [int(HOME[1]), int(HOME[2])])


# ------------------------------------------------------------------ the Exchanger

func _talk_jakk(ui: UIRoot) -> void:
	_portrait(ui, "jakk")
	await ui.dialog.say("Halloween Exchanger", "Trick or treat! Got any %s? Blair's ghosts drop them all over Halloween Town.\nMy prices are in coins, not zeny. You have %s coins." % [orange("Halloween Coins"), blue(str(PlayerData.count(COIN)))])
	if await ui.dialog.menu(["Show me your treats", "Never mind"]) != 0:
		return
	while true:
		var opts: Array = PRIZES.filter(func(p): return GameDB.has_item(String(p[0]))).map(func(p): return "%s — %d coins" % [GameDB.item_name(String(p[0])), int(p[1])])
		opts.append("That's all")
		var c := await ui.dialog.menu(opts)
		if c < 0 or c >= opts.size() - 1:
			return
		var prize: Array = PRIZES.filter(func(p): return GameDB.has_item(String(p[0])))[c]
		var price := int(prize[1])
		if PlayerData.count(COIN) < price:
			await ui.dialog.say("Halloween Exchanger", "That one costs %s coins. Come back with more! Hehehe." % blue(str(price)))
			continue
		if not PlayerData.can_carry(String(prize[0]), 1) or not PlayerData.has_room(String(prize[0])):
			await ui.dialog.say("Halloween Exchanger", "Your bag's too full for treats!")
			return
		PlayerData.remove_item(COIN, price)
		PlayerData.add_item(String(prize[0]), 1)
		await ui.dialog.say("Halloween Exchanger", "A fine choice! Happy Halloween!")


# ------------------------------------------------------------------ run

func _set_stage(st: int) -> void:
	run.stage = st
	_sync()
	_emit()


func _end() -> void:
	run = {}
	_emit()


func _coins(n: int, notify := false) -> void:
	if n <= 0:
		return
	PlayerData.add_item(COIN, n, notify)
	if active():
		run.coins = int(run.coins) + n


## Spawns horde `h` all over town at once (no refills), a batch per frame.
func _start_horde(h: int) -> void:
	run.kills = [0, 0, 0]
	var hd: Dictionary = HORDES[h]
	var list: Array = []
	for i in 3:
		for k in int(hd.spawn):
			list.append([String(hd.mobs[i]), {"kind": "horde", "i": i}, null])
	await _spawn_list(list)
	var names := (hd.mobs as Array).map(func(m): return String(GameDB.monster(m).get("name", m)))
	_announce("[Casper]: Horde %d! Slay %d each of %s, %s and %s!" % [h + 1, int(hd.goal), names[0], names[1], names[2]])


## [[monster, hw meta, cell or null (anywhere in town)], ...] -> monsters, ~40 per frame.
func _spawn_list(list: Array) -> void:
	_busy = true
	var wm := Game.main.map as WorldMap
	for j in list.size():
		if not here() or not active() or Game.main.map != wm:
			break
		var e: Array = list[j]
		var c: Vector2i = e[2] if e[2] != null else _town_cell(wm)
		var m: Monster = wm.spawn_monster_at(String(e[0]), wm.cell_center(wm.nearest_walkable(c, 8)), false)
		m.set_meta("hw", e[1])
		if e.size() > 3 and e[3] != null:          # restored: where and as it was
			m.global_position = e[3]
			if e.size() > 4:
				m.hp = clampi(int(e[4]), 1, m.max_hp)
		if j % 40 == 39:
			await get_tree().process_frame
	_busy = false


func _town_cell(wm: WorldMap) -> Vector2i:
	for t in 30:
		var c := Vector2i(randi_range(AREA.position.x, AREA.end.x - 1), randi_range(AREA.position.y, AREA.end.y - 1))
		if not SAFE_SPAWN.has_point(c) and wm.is_walkable(c):
			return c
	return Vector2i(AREA.position.x + 10, AREA.position.y + 10)


## MVP `n` (1 / 2 / final 3) beside the hero (or at `at`).
func _spawn_boss(n: int, at := Vector2i(-1, -1)) -> void:
	var c := at if at.x >= 0 else _player_cell()
	await _spawn_list([[BOSSES[n - 1], {"kind": "boss", "i": n}, c + Vector2i(randi_range(-3, 3), randi_range(-3, 3))]])
	if n < 3:
		_announce("[Blair]: " + ("Let's see you survive THIS!" if n == 1 else "My servant will drag you into the shadows!"), Color(1.0, 0.25, 0.25))


func on_monster_died(m: Monster, _killer: Node3D) -> void:
	if not active() or not m.has_meta("hw"):
		return
	var tag: Dictionary = m.get_meta("hw")
	m.remove_meta("hw")
	match String(tag.kind):
		"horde":
			_coins(1)
			var hi := {HORDE1: 0, HORDE2: 1, HORDE3: 2}.get(stage(), -1) as int
			if hi < 0:
				return
			var i := int(tag.i)
			var goal := int(HORDES[hi].goal)
			run.kills[i] = mini(goal, int(run.kills[i]) + 1)
			_emit()
			if (run.kills as Array).all(func(k): return int(k) >= goal):
				_clear_monsters()
				if stage() == HORDE1:
					_set_stage(BLAIR1)
					_announce("[Casper]: The souls are scattering! Blair is still in the cemetery!")
					_guide("The souls are scattering! Blair is still in the %s. Go get her!" % navi("cemetery", CEMETERY))
				else:
					_set_stage(CASPER2 if stage() == HORDE2 else CASPER3)
					_announce("[Casper]: Psst! Over here! Talk to me!")
		"filler":
			_coins(1)
		"boss":
			_coins(15, true)
			match int(tag.i):
				1:
					if Game.main.player:
						Game.main.player.say("I need to stop her, no matter what!")
					_set_stage(HOUSE_TALK)
					_announce("[Casper]: Over here, by the old house past the cemetery!")
					_guide("You beat it! Come find me by the %s past the cemetery. There's something I need to tell you." % navi("old house", HOUSE))
				2:
					_set_stage(BLAIR2)
					_spawn_fillers()
					_announce("[Casper]: The way is open! Blair is on the old hill, and the dead are wandering all over town!")
					_guide("Her servant is down, the way is open! Blair is waiting on the %s.\nCareful, the dead are wandering all over town..." % navi("old hill", HILL))
				3:
					_clear_monsters()
					_set_stage(SOUL)
					_announce("[Casper]: She's... she's not a monster anymore. Look at the portal!")
					_guide("Look, at the %s... that's Blair. The real Blair. Go to her." % navi("sky portal", PORTAL))


## The dead of Hordes 1 and 2 on the road to the old hill: a fifth of each horde's total in five
## patches from the hero to the hill (coins only, no count).
func _spawn_fillers() -> void:
	var s := _player_cell()
	var list: Array = []
	for h in 2:
		var hd: Dictionary = HORDES[h]
		for i in 3:
			var each := maxi(1, int(hd.spawn) / 25)
			for k in range(1, 6):
				var cx := s.x + (HILL.x - s.x) * k / 6
				var cy := s.y + (HILL.y - s.y) * k / 6
				for j in each:
					list.append([String(hd.mobs[i]), {"kind": "filler", "i": i}, Vector2i(cx + randi_range(-20, 20), cy + randi_range(-20, 20))])
	await _spawn_list(list)


func _clear_monsters() -> void:
	if Game.main == null or Game.main.map == null:
		return
	for c in Game.main.map.get_children():
		if c is Monster and c.has_meta("hw"):
			(c as Node).queue_free()


## Casper's voice after a milestone (the mod's HW_Guide): a short message with a navigation link.
func _guide(text: String) -> void:
	await get_tree().create_timer(0.8).timeout
	var ui: UIRoot = Game.main.ui if Game.main else null
	if ui == null or not here() or ui.dialog.is_active():
		Game.message("[Casper]: " + RegEx.create_from_string("\\[[^\\]]*\\]").sub(text, "", true), Color(1.0, 0.65, 0.3))
		return
	_portrait(ui, "casper")
	await ui.dialog.say("Casper", text)
	ui.dialog.finish()
	ui.dialog.portrait(null)
	_unpark()


# ------------------------------------------------------------------ leaving / coming back

## The hero left town (knocked out, warped): its monsters are kept to come back with them.
func _left_town(map: WorldMap) -> void:
	_npcs = {}
	_barrier = []
	if not active():
		return
	var saved: Array = []
	for c in map.get_children():          # (out of the tree by now: map-local positions)
		if c is Monster and c.has_meta("hw") and (c as Monster).is_alive():
			var m := c as Monster
			saved.append([m.monster_id, m.get_meta("hw"), m.position, m.hp])
	run.saved = saved


func on_map_loaded(map_id: String) -> void:
	if map_id != MAP or not active():
		return
	var saved: Array = run.get("saved", [])
	run.saved = []
	if not saved.is_empty():
		var wm := Game.main.map as WorldMap
		_spawn_list(saved.map(func(s): return [s[0], s[1], wm.cell_at(s[2]), s[2], s[3]]))
	_sync()
	_emit()


# ------------------------------------------------------------------ per second

func _process(delta: float) -> void:
	if not active():
		return
	run.left = float(run.left) - delta
	if float(run.left) <= 0.0:
		var inside := here()
		_end()
		if inside:
			_announce("[Casper]: Midnight is over! The portal is closing, hold on to your broom!", Color(1.0, 0.25, 0.25))
			await get_tree().create_timer(2.0).timeout
			Game.change_map(String(HOME[0]), "cell:%d,%d" % [int(HOME[1]), int(HOME[2])])
		return
	_safe_t -= delta
	if _safe_t <= 0.0:
		_safe_t = 1.0
		var rem := int(float(run.left))
		if rem in [1800, 600, 300, 60]:
			Game.message("[Halloween Town] %d minute(s) left before the portal closes!" % (rem / 60), Color(1.0, 0.65, 0.3))
		if here() and stage() in [HORDE1, HORDE2, BLAIR2, HORDE3]:
			_safe_zone()
		_emit()


## While monsters roam, none may stay by the sky portal (where the hero arrives and comes back):
## they're moved elsewhere in town, not killed. Off for the final fight, which is there.
func _safe_zone() -> void:
	var wm := Game.main.map as WorldMap
	if wm == null:
		return
	for c in wm.get_children():
		if c is Monster and (c as Monster).is_alive() and SAFE.has_point(wm.cell_at((c as Node3D).global_position)):
			(c as Node3D).global_position = wm.cell_center(_town_cell(wm))


# ------------------------------------------------------------------ tracker

## The run's line for the top of the screen (ui/kill_counter.gd): a horde's three kinds with their
## kills against the goal, as the mod's own HUD line; what to do between hordes; the coins.
func hud() -> Dictionary:
	if not active():
		return {}
	var counts: Array = []
	var info := ""
	match stage():
		HORDE1, HORDE2, HORDE3:
			var n: int = {HORDE1: 0, HORDE2: 1, HORDE3: 2}[stage()]
			var hd: Dictionary = HORDES[n]
			info = "Horde %d" % (n + 1)
			for i in 3:
				counts.append([String(GameDB.monster(hd.mobs[i]).get("name", hd.mobs[i])), int(run.kills[i]), int(hd.goal)])
		ARRIVE, CASPER2, CASPER3: info = "Talk to Casper"
		BLAIR1: info = "Find Blair in the cemetery"
		MVP1, MVP2, FINAL: info = "Defeat the MVP"
		HOUSE_TALK: info = "Find Casper by the ruined house"
		BLAIR2: info = "Find Blair on the old hill"
		PORTAL_BLAIR: info = "Stop Blair at the sky portal"
		SOUL: info = "Talk to Blair at the sky portal"
		_: info = "Open Blair's hoard"
	return {"title": "Halloween Town", "time": float(run.left), "info": "%s · Coins %d" % [info, int(run.coins)], "counts": counts}


func objective_text() -> String:
	if not active():
		return ""
	var t := int(float(run.left))
	var time := "%d:%02d" % [t / 60, t % 60]
	var info := ""
	match stage():
		ARRIVE, CASPER2, CASPER3: info = "Talk to Casper"
		HORDE1, HORDE2, HORDE3:
			var hd: Dictionary = HORDES[{HORDE1: 0, HORDE2: 1, HORDE3: 2}[stage()]]
			var parts: Array = []
			for i in 3:
				parts.append("%s %d/%d" % [String(GameDB.monster(hd.mobs[i]).get("name", hd.mobs[i])), int(run.kills[i]), int(hd.goal)])
			info = "Horde %d: %s" % [{HORDE1: 1, HORDE2: 2, HORDE3: 3}[stage()], " · ".join(parts)]
		BLAIR1: info = "Find Blair in the cemetery"
		MVP1, MVP2, FINAL: info = "Defeat the MVP"
		HOUSE_TALK: info = "Find Casper by the ruined house"
		BLAIR2: info = "Find Blair on the old hill"
		PORTAL_BLAIR: info = "Stop Blair at the sky portal"
		SOUL: info = "Talk to Blair at the sky portal"
		_: info = "Open Blair's hoard"
	return "Halloween Town — Blue Moon\n%s\nTime left: %s · Halloween Coins: %d" % [info, time, int(run.coins)]


## The instance's entry in the Alt+U quest log (owner 2026-12-01: "notify players about the instance via
## alt u objectives"): the run while it lasts; otherwise where Casper waits, the rules, and whether the
## broom is ready. {"title", "text", "link", "running"}
func log_entry() -> Dictionary:
	if active():
		var lines := objective_text().split("\n")
		return {"title": lines[0], "text": "\n".join(lines.slice(1)), "link": "", "running": true}
	var t := "Casper waits in Niflheim with a broom: fly to Halloween Town under the Blue Moon and lay the witch Blair to rest.\nBase Level %d+ · %d minutes · once every %d hours" % [MIN_LEVEL, int(TIME / 60.0), COOLDOWN / 3600]
	var cd := cooldown_left()
	if PlayerData.base_level < MIN_LEVEL:
		t += "\n[color=#ff8a8a]Opens at Base Level %d.[/color]" % MIN_LEVEL
	elif cd > 0:
		t += "\n[color=#99aabb]The broom is resting: ready again in %dh %02dm.[/color]" % [cd / 3600, (cd % 3600) / 60]
	else:
		t += "\n[color=#8fd88f]Ready now.[/color]"
	return {"title": "Halloween Town", "text": t, "link": Quests.place_link(["niflheim", "Casper", [GATE.x, GATE.y]]), "running": false}


func _emit() -> void:
	updated.emit()
	Quests.updated.emit()
