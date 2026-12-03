extends Node
## Instance engine: the pre-renewal instances (Endless Tower, Orc's Memory, Sealed Shrine,
## Nidhoggur's Nest). Data in res://data/instances.json (tools/import_instances.py, numbers
## from rAthena): an entry NPC, a level, a time limit, a cooldown and an ordered list of stages,
## each a map, an arrival cell and the monsters to defeat (spawn areas from the original
## scripts). Clearing a stage opens the next one; the last ends it. Dialogue is original.
##
## The run survives leaving its maps (a knock-out, a fly wing): talk to the entry NPC again to
## return to the current stage while the time lasts. Its monsters come back with it.

signal updated

const DATA := "res://data/instances.json"
const NEXT_DELAY := 2.5         ## s between a cleared stage and the next one

var defs: Dictionary = {}
var run: Dictionary = {}        ## {"id", "stage", "left" (s), "spawned"}
var _advancing := false


func _ready() -> void:
	if FileAccess.file_exists(DATA):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		defs = d if d is Dictionary else {}


# ------------------------------------------------------------------ entry NPCs

func entry_for(map_id: String, name: String) -> String:
	for id in defs:
		var npc: Array = defs[id].npc
		if String(npc[0]) == map_id and String(npc[1]) == name:
			return id
	return ""


func is_entry_key(key: String) -> bool:
	var p := key.split("|")
	return p.size() == 2 and entry_for(p[0], p[1]) != ""


## Seconds until the instance can be entered again (0 = open). Kept per character (PlayerData.quests).
## A "daily" instance opens again at the next local midnight (owner 2026-11-17, the Cosmic Endless
## Tower: "it shall be able to run once a day only", "per character"); a wait saved under an older,
## longer cooldown ends then too.
func cooldown_left(id: String) -> int:
	var until := int((PlayerData.quests.get("inst:" + id, {}) as Dictionary).get("until", 0))
	var now := int(Time.get_unix_time_from_system())
	if bool(defs.get(id, {}).get("daily", false)) and until > now:
		until = mini(until, next_midnight(now))
	return maxi(0, until - now)


## The next local midnight after `now` (unix seconds).
static func next_midnight(now: int) -> int:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return (floori(float(now + bias) / 86400.0) + 1) * 86400 - bias


## Why the instance won't let you in now ("" = it will): the level, the quest it follows, the
## party, the cooldown.
func blocked(id: String) -> String:
	var d: Dictionary = defs[id]
	if PlayerData.base_level < int(d.min_level):
		return "It would swallow you whole. Come back at Base Level %d." % int(d.min_level)
	# (owner 2026-11-17: "the cosmic endless tower shall be available only after finishing the New
	# Dimensions quest")
	if String(d.get("after", "")) == "new_dimensions" and CosmicDimension.stage() < 7:
		return "The tower opens only for those who closed the Cosmic Fissure. Finish New Dimensions first."
	# a party of at least party_min (the player and their party members; the Cosmic Endless Tower,
	# owner 2026-10-27: "can only be entered with a group of at least two people")
	var party_min := int(d.get("party_min", 0))
	if party_min > 0 and Party.headcount() < party_min:
		return "No one goes in alone. Come back with a party of at least %d." % party_min
	var cd := cooldown_left(id)
	if cd > 0:
		if bool(d.get("daily", false)):
			return "You have climbed it today. The way opens again in %s." % _span(cd)
		return "The way is sealed for now. It opens again in %s." % _span(cd)
	return ""


func talk(ui: UIRoot, npc: Npc) -> void:
	var key := String(npc.params.get("npc_key", ""))
	var p := key.split("|")
	var id := entry_for(p[0], p[1])
	var d: Dictionary = defs[id]
	var name := npc.display_name
	var title := String(d.title)
	if not run.is_empty() and String(run.id) == id:
		await ui.dialog.say(name, "The way into the %s is still open behind you. %s left." % [title, _clock(float(run.left))])
		var c := await ui.dialog.menu(["Go back in", "Abandon it", "Not now"])
		if c == 0:
			ui.dialog.finish()
			_warp_to_stage()
		elif c == 1 and await ui.dialog.menu(["Yes, abandon the %s" % title, "No"]) == 0:
			abandon("You turned back from the %s." % title)
		return
	await ui.dialog.say(name, String(INTRO.get(id, "Beyond here lies the %s." % title)))
	var why := blocked(id)
	if why != "":
		await ui.dialog.say(name, why)
		return
	if not run.is_empty():
		await ui.dialog.say(name, "You are already bound to the %s. Finish or abandon it first." % String(defs[String(run.id)].title))
		return
	var stages: Array = d.stages
	if await ui.dialog.menu(["Enter the %s (%d stages, %s)" % [title, stages.size(), _clock(float(d.time))], "Not now"]) != 0:
		return
	ui.dialog.finish()
	begin(id)


const INTRO := {
	"endless_tower": "Out past the reefs stands a tower with no top that anyone has seen. Each floor holds something worse than the last. I can row you there, if you're sure.",
	"orcs_memory": "This shard of the gorge remembers a war. Touch it and you'll live the orcs' last battle as if you were there.",
	"sealed_shrine": "Beneath the monastery the old seal is failing. Something with horns is pushing at it from below. We need someone to go down and hold it.",
	"nidhoggs_nest": "Past this gate the roots of the World Tree rot around a nest. Its shadow is waking, and the guardians answer only to it.",
	"cosmic_endless_tower": "The Endless Tower has an echo in the Starsea: a hundred floors of monsters that remember being killed, and the things that ruled them. Only those at the very top of their timeline climb it, and never alone.",
}


# ------------------------------------------------------------------ run

func begin(id: String, at_stage := 0) -> void:
	run = {"id": id, "stage": at_stage, "left": float(defs[id].time), "spawned": false}
	Game.message("You entered the %s. Time limit: %s." % [String(defs[id].title), _clock(float(defs[id].time))], Game.COLOR_GOOD)
	_emit()
	_warp_to_stage()


func stage() -> Dictionary:
	if run.is_empty():
		return {}
	var stages: Array = defs[String(run.id)].stages
	return stages[clampi(int(run.stage), 0, stages.size() - 1)]


func abandon(msg: String) -> void:
	if run.is_empty():
		return
	var id := String(run.id)
	run = {}
	_set_cooldown(id)
	Game.message(msg, Game.COLOR_WARN)
	_emit()


func _set_cooldown(id: String) -> void:
	var now := int(Time.get_unix_time_from_system())
	var until := next_midnight(now) if bool(defs[id].get("daily", false)) else now + int(float(defs[id].cooldown_h) * 3600.0)
	PlayerData.quests["inst:" + id] = {"done": true, "until": until}
	Game.save_game()


func _warp_to_stage() -> void:
	var st := stage()
	run.spawned = false
	var cell: Array = st.start
	if Game.current_map_id == String(st.map) and Game.main and Game.main.map is WorldMap:
		var wm := Game.main.map as WorldMap
		var p: Player = Game.main.player
		p.global_position = wm.cell_center(wm.nearest_walkable(Vector2i(int(cell[0]), int(cell[1]))))
		p.reset_physics_interpolation()
		_spawn_stage()
	else:
		Game.change_map(String(st.map), "cell:%d,%d" % [int(cell[0]), int(cell[1])])


func on_map_loaded(map_id: String) -> void:
	if run.is_empty():
		return
	if map_id == String(stage().map):
		if run.get("gate", false):          # cleared, the portal open: it stands again, no monsters
			_open_gate(stage(), _take_gate)
		elif not run.spawned:
			_spawn_stage()
	else:
		run.spawned = false       # its monsters went with the map; they return with the player
	_emit()


func _spawn_stage() -> void:
	var st := stage()
	var wm := Game.main.map as WorldMap
	if wm == null:
		return
	run.spawned = true
	run.spawned_at = Time.get_ticks_msec()
	var start: Array = st.start
	var at := wm.cell_center(wm.nearest_walkable(Vector2i(int(start[0]), int(start[1]))))
	for e in st.mobs:
		var key := String(e[0])
		if GameDB.monster(key).is_empty():
			continue
		for i in int(e[1]):
			var pos: Vector3
			if e.size() > 2 and e[2] is Array:
				var r: Array = e[2]
				var c := Vector2i(randi_range(int(r[0]), int(r[2])), randi_range(int(r[1]), int(r[3])))
				pos = wm.cell_center(wm.nearest_walkable(c, 8))
			else:
				pos = wm.random_point_near(at, 14.0)
			var m: Monster = wm.spawn_monster_at(key, pos, false)
			m.set_meta("instance", String(run.id))
	var stages: Array = defs[String(run.id)].stages
	Game.main.announce("%s — %s" % [String(defs[String(run.id)].title), String(st.title)], Color(0.75, 0.85, 1.0), "swords")
	Game.message("Stage %d / %d: %s. Defeat every monster (%d)." % [int(run.stage) + 1, stages.size(), String(st.title), remaining()], Game.COLOR_GOOD)


## Monsters of the current stage still standing.
func remaining() -> int:
	if run.is_empty() or Game.main == null or Game.main.map == null:
		return 0
	var n := 0
	for c in Game.main.map.get_children():
		if c is Monster and c.has_meta("instance") and c.is_alive():
			n += 1
	return n


func on_kill(_monster_id: String) -> void:
	if run.is_empty() or not run.spawned or _advancing:
		return
	await get_tree().process_frame
	if run.is_empty() or _advancing or remaining() > 0:     # a whole floor's kills arrive together
		_emit()
		return
	_advancing = true
	var id := String(run.id)
	var stages: Array = defs[id].stages
	var last := int(run.stage) >= stages.size() - 1
	var cleared: Dictionary = stages[int(run.stage)]
	if last:
		Game.main.announce("%s cleared!" % String(defs[id].title), Color(1.0, 0.9, 0.5), "star")
		Game.message("You cleared the %s! The way out opens." % String(defs[id].title), Game.COLOR_GOOD)
		Sound.play("levelup", 0.0)
		run = {}
		_set_cooldown(id)
		CosmicDimension.on_instance_cleared(id)       # Endless Dimensions: the Cosmic Endless Tower's quest
		_emit()
		var ex: Array = defs[id].exit
		var out := func() -> void:
			_stop_guide()
			Game.change_map(String(ex[0]), "cell:%d,%d" % [int(ex[1]), int(ex[2])])
		if cleared.get("gate") is Array:        # a portal out, by the throne
			await get_tree().create_timer(NEXT_DELAY).timeout
			_advancing = false
			_open_gate(cleared, out)
			return
		await get_tree().create_timer(NEXT_DELAY * 2.0).timeout
		_advancing = false
		out.call()
		return
	Game.message("%s cleared. The way forward opens..." % String(stages[int(run.stage)].title), Game.COLOR_GOOD)
	await get_tree().create_timer(NEXT_DELAY).timeout
	_advancing = false
	if run.is_empty() or String(run.id) != id:
		return
	if cleared.get("gate") is Array:            # the Endless Tower: a portal opens, the player steps in
		run.gate = true
		_emit()
		_open_gate(cleared, _take_gate)
		return
	run.stage = int(run.stage) + 1
	_emit()
	_warp_to_stage()


## The Endless Tower's gates (owner 2026-11-12: "display actual portals inside endless tower and
## cosmic endless tower"): a cleared floor opens a warp portal in its room, on rAthena's gate cell
## (<n>FGate102tower; the 100th floor's by the Lucid Crystal, the throne's leading out), and the
## player steps in to climb on. Navigation arrows lead to it unless another goal is being guided.
const GATE_LABEL := "the portal"
var _gate: Warp


func _open_gate(st: Dictionary, on_enter: Callable) -> void:
	var wm := Game.main.map as WorldMap if Game.main else null
	if wm == null or wm.map_id != String(st.map) or not (st.get("gate") is Array):
		return
	if is_instance_valid(_gate):
		_gate.queue_free()
	var cell := wm.nearest_walkable(Vector2i(int(st.gate[0]), int(st.gate[1])))
	var w := Warp.new()
	w.name = "TowerGate"
	w.extent = Vector2(2.0, 2.0) * WorldMap.CELL
	w.on_enter = on_enter
	w.position = wm.cell_center(cell)
	wm.add_child(w)
	_gate = w
	Game.message("A portal has opened. Step into it to go on.", Game.COLOR_GOOD)
	if NavGuide.instance and (NavGuide.instance.goal.is_empty() or String(NavGuide.instance.goal.get("label", "")) == GATE_LABEL):
		NavGuide.guide({"kind": "cell", "map": wm.map_id, "cell": [cell.x, cell.y], "label": GATE_LABEL})


## A floor's portal stepped into: the next floor.
func _take_gate() -> void:
	if run.is_empty() or not run.get("gate", false):
		return
	if is_instance_valid(_gate):
		_gate.queue_free()
	_stop_guide()
	run.gate = false
	run.stage = int(run.stage) + 1
	_emit()
	_warp_to_stage()


func _stop_guide() -> void:
	if NavGuide.instance and String(NavGuide.instance.goal.get("label", "")) == GATE_LABEL:
		NavGuide.stop(true)


var _check_t := 0.0


func _process(delta: float) -> void:
	if run.is_empty():
		return
	run.left = float(run.left) - delta
	# a floor emptied however its monsters fell (a pet's, a summon's, a friend's last hit): it opens
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 1.0
		if bool(run.get("spawned", false)) and not _advancing and not bool(run.get("gate", false)) \
				and Time.get_ticks_msec() - int(run.get("spawned_at", 0)) > 2000 and Game.current_map_id == String(stage().map) and remaining() == 0:
			on_kill("")
	if float(run.left) <= 0.0:
		var id := String(run.id)
		var ex: Array = defs[id].exit
		var inside := Game.current_map_id == String(stage().map)
		abandon("Time ran out. The %s closes." % String(defs[id].title))
		if inside:
			Game.change_map(String(ex[0]), "cell:%d,%d" % [int(ex[1]), int(ex[2])])


# ------------------------------------------------------------------ tracker

## The run's line for the top of the screen (ui/kill_counter.gd): the stage, and for each kind of
## monster of it how many are down against how many there are.
func hud() -> Dictionary:
	if run.is_empty():
		return {}
	var id := String(run.id)
	var stages: Array = defs[id].stages
	var st := stage()
	var here := Game.current_map_id == String(st.map) and bool(run.spawned) and Game.main != null and Game.main.map != null
	var alive := {}
	if here:
		for c in Game.main.map.get_children():
			if c is Monster and c.has_meta("instance") and c.is_alive():
				alive[String(c.monster_id)] = int(alive.get(String(c.monster_id), 0)) + 1
	var totals := {}                # in the stage's own order
	for e in st.mobs:
		var key := String(e[0])
		if not GameDB.monster(key).is_empty():
			totals[key] = int(totals.get(key, 0)) + int(e[1])
	var counts: Array = []
	for key in totals:
		counts.append([String(GameDB.monster(key).get("name", key)), int(totals[key]) - int(alive.get(key, 0)) if here else 0, int(totals[key])])
	return {"title": String(defs[id].title), "time": float(run.left),
		"info": "Stage %d/%d: %s%s" % [int(run.stage) + 1, stages.size(), String(st.title), " · the portal is open" if run.get("gate", false) else ""], "counts": counts}


func objective_text() -> String:
	if run.is_empty():
		return ""
	var stages: Array = defs[String(run.id)].stages
	var st := stage()
	return "%s\nStage %d / %d: %s\nMonsters left: %d · Time left: %s" % [String(defs[String(run.id)].title), int(run.stage) + 1, stages.size(),
		String(st.title), remaining() if Game.current_map_id == String(st.map) else 0, _clock(float(run.left))]


func _emit() -> void:
	updated.emit()
	Quests.updated.emit()


static func _clock(s: float) -> String:
	var t := int(s)
	return "%d:%02d:%02d" % [t / 3600, (t / 60) % 60, t % 60] if t >= 3600 else "%d:%02d" % [t / 60, t % 60]


static func _span(s: int) -> String:
	if s >= 86400:
		return "%d day%s %d h" % [s / 86400, "" if s / 86400 == 1 else "s", (s % 86400) / 3600]
	if s >= 3600:
		return "%d h %d min" % [s / 3600, (s % 3600) / 60]
	return "%d min" % maxi(1, s / 60)


func _warp(dest: Array) -> void:
	Game.change_map(String(dest[0]), "cell:%d,%d" % [int(dest[1]), int(dest[2])])
