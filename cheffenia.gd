class_name Cheffenia
## The Cheffenia MVP Dungeon (owner 2026-10-23: "add the MVP dungeon to the game, following the
## same Cheffenia principles of my other mod, but with WAY reduced mob density inside"), the
## standart-npc mod's enable_mvp feature (npc/when/enable_mvp/):
##   - the Cheffenia Gatekeeper in Prontera (140,180) sells a timed pass: 60 / 30 / 15 / 5 minutes
##     or 60 seconds, in Zeny (33,333,333 / 20,000,000 / 10,666,666 / 4,000,000 / 1,000,000) or in
##     the cash shop's currency, here Cosmos tokens (5,000 / 3,000 / 1,600 / 600 / 150: the mod's
##     Cash Point prices);
##   - the pass is the character's and runs on the real clock, inside or out, online or not; with
##     time left the Gatekeeper just lets you back in;
##   - inside (bossnia_01, Geffenia's layout): when it runs out, "TIMES UP!" and back to Prontera
##     (140,178); no teleport, no memo, no saving, no death penalty;
##   - every hour on the hour the dungeon resets: drops cleared, MVPs fresh;
##   - MVPs only, each back 5 s after it falls. The mod keeps three of every MVP (150 at once);
##     here only MVP_SLOTS at a time, drawn from the dungeon's pre-renewal MVPs and changing as
##     they fall, so each fight is its own;
##   - only MVPs with a 3D model of their own (owner 2026-10-23: "use only MVPs that already have
##     3D meshes, we will update the list later"): Monster.has_model, so a new mesh joins the
##     dungeon by itself.
## Data: data/cheffenia.json (tools/import_cheffenia.py).

const DATA := "res://data/cheffenia.json"
const MAP := "bossnia_01"
const GATEKEEPER := "Cheffenia Gatekeeper"
const GATE_AT := ["prontera", [140, 180]]
const EXIT := ["prontera", 140, 178]
const MVP_SLOTS := 10                 ## MVPs in the dungeon at once (the mod: ~150)
const RESPAWN := 5.0                  ## seconds, the mod's spawn delay (5000 ms)
const COLOR := Color(1.0, 0.45, 0.4)
## [label, seconds, zeny, Cosmos tokens]
const TIERS := [["60 Minutes", 3600, 33333333, 5000], ["30 Minutes", 1800, 20000000, 3000], ["15 Minutes", 900, 10666666, 1600],
	["5 Minutes", 300, 4000000, 600], ["60 Seconds", 60, 1000000, 150]]

static var _db := {}
static var _map: WorldMap = null
static var _mvps: Array = []          ## the dungeon's live MVPs
static var _pending := 0              ## MVPs on their way back
static var _hud: Label = null
static var _hour := -1
static var _ending := false


static func data() -> Dictionary:
	if _db.is_empty() and FileAccess.file_exists(DATA):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_db = d if d is Dictionary else {}
	return _db


static func here() -> bool:
	return Game.current_map_id == MAP and _map != null and is_instance_valid(_map)


## Seconds of pass left (0 = none).
static func time_left() -> int:
	var st: Dictionary = PlayerData.quests.get("cheffenia", {})
	return maxi(0, int(st.get("expire", 0)) - int(Time.get_unix_time_from_system()))


static func _set_expire(t: int) -> void:
	PlayerData.quests["cheffenia"] = {"expire": t}


# ------------------------------------------------------------------ the Gatekeeper

static func extra_npcs() -> Array:
	return [[GATE_AT[0], GATEKEEPER, GATE_AT[1], "ro3:Model_NPC_1KnightblackHigh.glb", 180.0 + 5 * 45.0]]     # left of the street: looks to its middle (owner 2026-11-27)


static func handles(key: String) -> bool:
	return key == "%s|%s" % [GATE_AT[0], GATEKEEPER]


static func talk(ui: UIRoot, npc: Npc) -> void:
	var n := npc.display_name
	await ui.dialog.say(n, "Welcome to the [color=#ff0000]Cheffenia MVP Dungeon[/color]!")
	var left := time_left()
	if left > 0:
		await ui.dialog.say(n, "Your character's access pass is [color=#00c000]Active[/color].\nTime Remaining: [color=#3060ff]%s[/color]." % (
			("%d minutes" % (left / 60)) if left >= 60 else ("%d seconds" % left)))
		if await ui.dialog.menu(["Enter Dungeon", "Cancel"]) == 0:
			ui.dialog.finish()
			enter()
		return
	await ui.dialog.say(n, "Select payment method:")
	var cur := await ui.dialog.menu(["Cosmos Tokens", "Zeny", "Cancel"])
	if cur < 0 or cur == 2:
		return
	await ui.dialog.say(n, "Select access duration:")
	var opts: Array = TIERS.map(func(t): return "%s (%s)" % [String(t[0]), ("%s tokens" % Hud.commas(int(t[3]))) if cur == 0 else ("%sz" % Hud.commas(int(t[2])))])
	var c := await ui.dialog.menu(opts + ["Cancel"])
	if c < 0 or c >= TIERS.size():
		return
	var tier: Array = TIERS[c]
	if cur == 0:
		if not Account.spend_tokens(int(tier[3])):
			await ui.dialog.say(n, "You do not have enough Cosmos tokens!\nRequired: %s | Current: %s" % [Hud.commas(int(tier[3])), Hud.commas(Account.tokens())])
			return
	elif not PlayerData.pay(int(tier[2])):
		await ui.dialog.say(n, "You do not have enough Zeny!\nRequired: %sz | Current: %sz" % [Hud.commas(int(tier[2])), Hud.commas(PlayerData.zeny)])
		return
	_set_expire(int(Time.get_unix_time_from_system()) + int(tier[1]))
	Game.save_game()
	Game.message("[Cheffenia] Pass activated! Real-time countdown started.", COLOR)
	ui.dialog.finish()
	enter()


static func enter() -> void:
	var e: Array = data().get("entry", [100, 150])
	Game.change_map(MAP, "cell:%d,%d" % [int(e[0]), int(e[1])])


# ------------------------------------------------------------------ inside

## Called as a map is built (MapExtras.decorate).
static func decorate(map: WorldMap) -> void:
	_map = map if map.map_id == MAP else null
	_mvps = []
	_pending = 0
	_ending = false
	if _map == null:
		return
	if time_left() <= 0:                 # an expired pass on entry or log-in: out at once
		_time_up.call_deferred()
		return
	_build_hud(map)
	_hour = int(Time.get_datetime_dict_from_system().hour)
	_fill(map)
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(func(): _tick(map))
	map.add_child(t)
	var left := time_left()
	Game.message("[Cheffenia] Time remaining: %dm %ds." % [left / 60, left % 60], COLOR)
	_update_hud()


static func _fill(map: WorldMap) -> void:
	while _mvps.size() + _pending < MVP_SLOTS:
		_spawn(map)


## One MVP the dungeon doesn't have standing yet, on one of its places.
static func _spawn(map: WorldMap) -> void:
	var pool: Array = data().get("mvps", [])
	var standing := _mvps.map(func(m): return String((m as Monster).monster_id))
	var choices := pool.filter(func(id): return not standing.has(id) and not GameDB.monster(String(id)).is_empty() and Monster.has_model(String(id)))
	if choices.is_empty():
		return
	var spots: Array = data().get("spots", [])
	var c: Array = spots.pick_random() if not spots.is_empty() else [map.w / 2, map.h / 2]
	var pos := map.cell_center(map.nearest_walkable(Vector2i(int(c[0]), int(c[1]))))
	var m: Monster = map.spawn_monster_at(String(choices.pick_random()), pos, false)
	m.add_to_group("cheffenia_mvp")
	_mvps.append(m)


static func _tick(map: WorldMap) -> void:
	if not is_instance_valid(map) or map != _map:
		return
	# the fallen come back after RESPAWN seconds (as whichever MVP is next)
	var alive: Array = []
	for m in _mvps:
		if is_instance_valid(m) and (m as Monster).is_alive():
			alive.append(m)
		else:
			_pending += 1
			_back_later(map)
	_mvps = alive
	# every hour on the hour: drops cleared, spawns reset (the mod's OnMinute00 cleanmap)
	var hr := int(Time.get_datetime_dict_from_system().hour)
	if hr != _hour:
		_hour = hr
		reset(map)
	if time_left() <= 0 and not _ending:
		_time_up()
	_update_hud()


static func _back_later(map: WorldMap) -> void:
	await map.get_tree().create_timer(RESPAWN).timeout
	_pending = maxi(0, _pending - 1)
	if is_instance_valid(map) and map == _map:
		_spawn(map)
		_update_hud()


## The hourly reset.
static func reset(map: WorldMap) -> void:
	Game.message("[Cheffenia System] Hourly map reset initiated! Clearing drops and resetting spawns.", Color(0.4, 1.0, 0.4))
	for c in map.get_children():
		if c is DropItem:
			c.queue_free()
	for m in _mvps:
		if is_instance_valid(m):
			for sl in (m as Monster).slaves:
				if is_instance_valid(sl):
					sl.queue_free()
			(m as Monster).queue_free()
	_mvps = []
	_fill(map)


## The pass ran out inside: "TIMES UP!" and back to Prontera.
static func _time_up() -> void:
	if _ending:
		return
	_ending = true
	_set_expire(0)
	while Game.main and Game.main._loading:      # a map change asked mid-load is dropped: wait it out
		await Game.main.get_tree().process_frame
	var ui: UIRoot = Game.main.ui if Game.main else null
	if ui and not ui.dialog.scripted:
		ui.dialog.finish()
		await ui.dialog.say("Cheffenia System", "[color=#ff0000]TIMES UP![/color]\nYour access pass has expired.")
		ui.dialog.finish()
	var p: Player = Game.main.player if Game.main else null
	if p and p.dead:
		PlayerData.heal(1, 0)
		p.dead = false
	Game.change_map(String(EXIT[0]), "cell:%d,%d" % [int(EXIT[1]), int(EXIT[2])])


# ------------------------------------------------------------------ the bar

static func _build_hud(map: WorldMap) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	map.add_child(layer)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.04, 0.05, 0.82)
	sb.border_color = Color(COLOR, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 5
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_top = 6
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	_hud = Label.new()
	_hud.add_theme_font_size_override("font_size", 20)
	_hud.add_theme_color_override("font_color", Color(1.0, 0.86, 0.8))
	_hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_hud.add_theme_constant_override("shadow_offset_y", 1)
	panel.add_child(_hud)
	if Game.main and "_announce" in Game.main and is_instance_valid(Game.main._announce):
		Game.main._announce.position.y = 60.0


static func _update_hud() -> void:
	if _hud == null or not is_instance_valid(_hud):
		return
	var s := time_left()
	_hud.text = "Cheffenia MVP Dungeon    %02d:%02d left    MVPs %d" % [s / 60, s % 60, _mvps.filter(func(m): return is_instance_valid(m) and (m as Monster).is_alive()).size()]


static func hud_text() -> String:
	return _hud.text if _hud and is_instance_valid(_hud) else ""


static func mvps() -> Array:
	return _mvps.filter(func(m): return is_instance_valid(m) and (m as Monster).is_alive())
