extends Node
## World messages (owner 2026-10-21: "allow world messages to the game, like who conquered a
## castle etc."): the server broadcasts of a live RO world, in yellow in the chat, the big ones
## also across the top of the screen.
##   War of Emperium  sessions on the world clock (every in-game evening, or the real weekly
##                    schedule); the fake players' guilds take the 20 castles from each other,
##                    "The [Kriemhild] castle has been conquered by the [guild] guild."
##   the world        fake players' MVP kills, rare drops, +10 refines and Base Lv 99s now and then
##   you              your own MVP kills, drops of 0.02% or rarer and +10 refines
## During WoE five MVPs hold every guild castle (WoeMvps, scripts/woe/woe_mvps.gd).
## Castle owners are kept in user://world_state.json, the same for every character (a server's).
## Settings > Gameplay: world_messages, woe_schedule ("evening" | "weekly" | "off").

const COLOR := Color(1.0, 0.93, 0.35)          ## RO broadcast yellow
var state_path := "user://world_state.json"  ## tests use their own
const CASTLES := {
	"prtg_cas01": "Kriemhild", "prtg_cas02": "Swanhild", "prtg_cas03": "Fadhgridh", "prtg_cas04": "Skoegul", "prtg_cas05": "Gondul",
	"payg_cas01": "Bright Arbor", "payg_cas02": "Scarlet Palace", "payg_cas03": "Holy Shadow", "payg_cas04": "Sacred Altar", "payg_cas05": "Bamboo Grove Hill",
	"gefg_cas01": "Repherion", "gefg_cas02": "Eeyolbriggar", "gefg_cas03": "Yesnelph", "gefg_cas04": "Bergel", "gefg_cas05": "Mersetzdeitz",
	"aldeg_cas01": "Neuschwanstein", "aldeg_cas02": "Hohenschwangau", "aldeg_cas03": "Nuenberg", "aldeg_cas04": "Wuerzburg", "aldeg_cas05": "Rothenburg"}
const REALMS := {"prtg": "Valkyrie Realms (Prontera)", "payg": "Greenwood Lake (Payon)", "gefg": "Britoniah (Geffen)", "aldeg": "Luina (Al De Baran)"}
## The fake players' guilds (original names).
const GUILDS := ["Iron Rune", "Valkyrie's Oath", "Crimson Lotus", "Twilight Hounds", "Silver Fang", "Azure Order", "Ymir's Heart",
	"Last Light", "Black Lantern", "Moonfall", "Emperium Breakers", "Northwind Pact", "Golden Thistle", "Ashen Crown",
	"Seventh Gate", "Wandering Bards", "Midgard Vanguard", "Pale Raven"]
## rAthena's usual WoE hours (local time on the world clock): Tue & Thu 20-22, Sat 16-18.
const WEEKLY := [[2, 20, 22], [4, 20, 22], [6, 16, 18]]

var castles: Dictionary = {}           ## castle id -> {"guild", "since"}
var woe_on := false
var force := 0                         ## @agitstart (1) / @agitend (-1): until the schedule agrees
var _t_news := 60.0
var _t_siege := 0.0
var _loaded := false
var enabled_for_tests := false         ## autotests keep the world quiet unless they test it


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _load() -> void:
	_loaded = true
	if FileAccess.file_exists(state_path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(state_path))
		if d is Dictionary:
			castles = d.get("castles", {})


func _save() -> void:
	var f := FileAccess.open(state_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"castles": castles}, "  "))
		f.close()


func on() -> bool:
	if Settings.is_test_run() and not enabled_for_tests:
		return false
	return bool(Settings.get_value("world_messages")) and Game.in_world


## A broadcast: yellow in the chat; `big` ones also across the top of the screen.
func broadcast(text: String, big := false) -> void:
	Game.message(text, COLOR)
	if big and Game.main and Game.main.has_method("announce"):
		Game.main.announce(text, COLOR, "castle" if text.contains("castle") or text.contains("Emperium") else "megaphone")


# ------------------------------------------------------------------ War of Emperium

## WoE now, for the world's rules (the castles' MVPs): @agitstart / @agitend win, then the
## schedule; tests only when they ask (force).
func woe_active() -> bool:
	if force != 0:
		return force > 0
	if Settings.is_test_run() and not enabled_for_tests:
		return false
	return woe_time()


## Whether a WoE session is on now (Settings > Gameplay "War of Emperium").
func woe_time() -> bool:
	match String(Settings.get_value("woe_schedule")):
		"evening":         # every in-game evening, 19:00-22:00 on the world clock
			var h := fposmod(Game.day_phase() + 0.25, 1.0) * 24.0
			return h >= 19.0 and h < 22.0
		"weekly":
			var now := Time.get_unix_time_from_system()
			var tz := String(Settings.get_value("clock_utc"))
			var bias := float(Time.get_time_zone_from_system().get("bias", 0)) * 60.0 if tz == "" else float(tz) * 3600.0
			var d := Time.get_datetime_dict_from_unix_time(int(now + bias))
			for w in WEEKLY:
				if int(d.weekday) == int(w[0]) and int(d.hour) >= int(w[1]) and int(d.hour) < int(w[2]):
					return true
	return false


func owner_of(castle: String) -> String:
	if not _loaded:
		_load()
	return String((castles.get(castle, {}) as Dictionary).get("guild", ""))


## A guild takes a castle: the broadcast and the record.
func conquer(castle: String, guild: String) -> void:
	if not _loaded:
		_load()
	castles[castle] = {"guild": guild, "since": Time.get_datetime_string_from_system()}
	_save()
	broadcast("The [%s] castle has been conquered by the [%s] guild." % [CASTLES.get(castle, castle), guild], true)


func _start_woe() -> void:
	woe_on = true
	_t_siege = randf_range(8.0, 20.0)
	broadcast("The War of Emperium has begun!", true)
	broadcast("Five MVPs have taken up positions in every guild castle!", true)


func _end_woe() -> void:
	woe_on = false
	var held := 0
	for c in CASTLES:
		held += int(owner_of(c) != "")
	broadcast("The War of Emperium has ended. %d of %d castles are held by guilds." % [held, CASTLES.size()], true)


## One siege: a guild (often a strong one again) breaks a castle's Emperium.
func _siege() -> void:
	var c: String = CASTLES.keys().pick_random()
	var g: String = GUILDS.pick_random()
	if g == owner_of(c):
		g = GUILDS.pick_random()
	if g != owner_of(c):
		conquer(c, g)


# ------------------------------------------------------------------ the world's news

func _news() -> void:
	var who := Population.random_name()
	match randi() % 5:
		0, 1:
			var mvp := _random_mvp()
			if mvp != "":
				broadcast("%s has defeated %s!" % [who, GameDB.monster(mvp).get("name", mvp)])
		2:
			var d := _random_rare_drop()
			if not d.is_empty():
				broadcast("%s got %s from %s (chance: %s%%)." % [who, GameDB.item_name(String(d.item)), d.monster, _pct(int(d.rate))])
		3:
			var gear := _random_gear()
			if gear != "":
				broadcast("%s has refined a +10 %s!" % [who, GameDB.item_name(gear)])
		_:
			broadcast("Congratulations! %s has reached Base Level 99!" % who)


static func _pct(rate: int) -> String:
	return ("%.2f" % (rate / 100.0)).trim_suffix("0").trim_suffix(".") if rate >= 10 else "%.2f" % (rate / 100.0)


var _mvps: Array = []


func _random_mvp() -> String:
	if _mvps.is_empty():
		for id in GameDB.monsters:
			if int((GameDB.monsters[id] as Dictionary).get("mvp_exp", 0)) > 0:
				_mvps.append(id)
	return String(_mvps.pick_random()) if not _mvps.is_empty() else ""


func _random_rare_drop() -> Dictionary:
	for i in 20:
		var id: String = GameDB.monsters.keys().pick_random()
		var m: Dictionary = GameDB.monsters[id]
		for d in m.get("drops", []):
			if int(d.rate) <= 2 and GameDB.has_item(String(d.item)):
				return {"item": String(d.item), "rate": int(d.rate), "monster": String(m.get("name", id))}
	return {}


func _random_gear() -> String:
	for i in 30:
		var id: String = GameDB.items.keys().pick_random()
		if GameDB.item_type(id) in ["weapon", "armor"] and bool(GameDB.item(id).get("refineable", true)):
			return id
	return ""


# ------------------------------------------------------------------ you

func player_mvp(mon_name: String) -> void:
	if on():
		broadcast("%s has defeated %s!" % [PlayerData.char_name, mon_name])


func player_drop(item: String, rate: int, mon_name: String) -> void:
	if on() and rate <= 2:
		broadcast("%s got %s from %s (chance: %s%%)." % [PlayerData.char_name, GameDB.item_name(item), mon_name, _pct(rate)])


func player_refine(item: String, level: int) -> void:
	if on() and level >= 10:
		broadcast("%s has refined a +%d %s!" % [PlayerData.char_name, level, GameDB.item_name(item)], true)


func _process(delta: float) -> void:
	WoeMvps.watch(delta)              # the castles' MVPs come and go with the WoE (scripts/woe/)
	if not on():
		return
	if not _loaded:
		_load()
	var t := woe_time()
	if force != 0:
		if (force > 0) == t:
			force = 0                  # the schedule caught up
		else:
			t = force > 0
	if t and not woe_on:
		_start_woe()
	elif not t and woe_on:
		_end_woe()
	if woe_on:
		_t_siege -= delta
		if _t_siege <= 0.0:
			_t_siege = randf_range(25.0, 60.0)
			_siege()
	_t_news -= delta
	if _t_news <= 0.0:
		_t_news = randf_range(90.0, 240.0)
		_news()
