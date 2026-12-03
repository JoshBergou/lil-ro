extends Node
## Global game flow: input map, messages, map changes and rates.

signal message_posted(text: String, color: Color)

const COLOR_INFO := Color(0.85, 0.9, 1.0)
const COLOR_GOOD := Color(0.55, 1.0, 0.55)
## Collision radius of walking characters: under half a cell (WorldMap.CELL 0.7 m), so every
## walkable one-cell passage of the RO cell grid can be walked. Scaling it with CHAR_SCALE
## (0.48 m) made one-cell gaps impassable (Izlude, 2026-10-19).
const WALK_RADIUS := 0.3
const COLOR_WARN := Color(1.0, 0.75, 0.4)
const COLOR_EXP := Color(1.0, 0.95, 0.55)
const COLOR_GM := Color(1.0, 0.55, 0.9)

var main: Node = null      ## set by main.gd
var current_map_id := ""
var in_world := false
## Server-style rates (1.0 = official), from Settings > Rates (and @rates): base / job / quest
## EXP, item / equipment / card drops ("drop" = items), monster population.
var rates := {"base": 1.0, "job": 1.0, "quest": 1.0, "drop": 1.0, "equip": 1.0, "card": 1.0, "mobs": 1.0}


func sync_rates() -> void:
	rates = {"base": float(Settings.get_value("rate_base_exp")), "job": float(Settings.get_value("rate_job_exp")),
		"quest": float(Settings.get_value("rate_quest_exp")), "drop": float(Settings.get_value("rate_item")),
		"equip": float(Settings.get_value("rate_equip")), "card": float(Settings.get_value("rate_card")),
		"mobs": clampf(float(Settings.get_value("rate_mob_count")), 1.0, 10.0)}


## rAthena multi_level_up: at official rates a kill fills one level at most (the rest is lost);
## any EXP rate above 1x lifts that, as Ragnarok Offline's Rates do.
func multi_level_up() -> bool:
	return maxf(float(rates.base), maxf(float(rates.job), float(rates.quest))) > 1.0


## Day/night: one full cycle every 30 real minutes (shared by every map).
const DAY_CYCLE_SECONDS := 1800.0
## Characters, NPCs and monsters against the imported RO maps (owner: RO's sprite scale, a
## character reads about half a lamp post / most of a doorway). Speeds stay RO's.
## RO's scale (roBrowser: 1 sprite px = 1/35 cell): the Novice sprite is 94 px = 2.69 cells =
## 1.88 m. RO sprites face the camera; our upright models show cos(50 deg) of their height at
## the RO camera pitch, so the same on-screen size needs 1.88 / 0.64 = 2.93 m -> 1.725 m x 1.7.
const CHAR_SCALE := 1.7
const PLAYER_H := 1.725 * CHAR_SCALE     ## the Novice's height in the world (m)
var time_offset := 0.0
## Monsters of maps the player left (map id -> {"t": msec, "mobs": [...]}): coming back (after a
## death, a warp...) finds them where and as they were. Kept for SNAPSHOT_MS, this session only.
var map_snapshots := {}
const SNAPSHOT_MS := 30 * 60 * 1000


func _ready() -> void:
	_add_keys("cancel", [KEY_ESCAPE], false)


## 0.0 = dawn, 0.25 = noon, 0.5 = dusk, 0.75 = midnight.
func day_phase() -> float:
	if current_map_id == "hw_town":
		return 0.75               # Halloween Town: always midnight
	# a map that keeps its own hour (the cosmic dimension: always the first hour of the night)
	var fixed = WorldMap.index().get(current_map_id, {}).get("day_phase", null)
	if fixed != null:
		return float(fixed)
	if not bool(Settings.get_value("day_night")):
		return 0.3
	if String(Settings.get_value("clock_mode")) == "real":
		# the real time of day (this computer's, or the chosen time zone's): 06:00 dawn, noon, 18:00 dusk
		return fposmod((real_clock_seconds() / 86400.0) - 0.25 + time_offset, 1.0)
	return fposmod(Time.get_unix_time_from_system() / DAY_CYCLE_SECONDS + time_offset, 1.0)


## Seconds since midnight on the world clock (Settings > General: this computer's time zone, or
## a chosen UTC offset).
func real_clock_seconds() -> float:
	var now := Time.get_unix_time_from_system()
	var tz := String(Settings.get_value("clock_utc"))
	var bias := float(Time.get_time_zone_from_system().get("bias", 0)) * 60.0 if tz == "" else float(tz) * 3600.0
	return fposmod(now + bias, 86400.0)


func set_phase(phase: float) -> void:
	var raw := fposmod(Time.get_unix_time_from_system() / DAY_CYCLE_SECONDS, 1.0)
	if String(Settings.get_value("clock_mode")) == "real":
		raw = fposmod(real_clock_seconds() / 86400.0 - 0.25, 1.0)
	time_offset = phase - raw


## In-game clock text, e.g. "21:30".
func clock_text() -> String:
	var minutes := int(fposmod(day_phase() + 0.25, 1.0) * 24 * 60)
	return "%02d:%02d" % [minutes / 60, minutes % 60]


func _add_keys(action: String, codes: Array, shift: bool) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for code in codes:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.shift_pressed = shift
		InputMap.action_add_event(action, ev)


## A hotkey: N = skill bar slot N, Tab + N = item / gear bar slot N (Shift is the run key).
func hotbar_slot(event: InputEvent) -> Vector2i:
	if not (event is InputEventKey) or not event.pressed or event.echo or event.alt_pressed or event.meta_pressed:
		return Vector2i(-1, -1)
	var bar := 1 if Input.is_key_pressed(KEY_TAB) else 0
	for i in 9:
		if event.is_action_pressed("skill_%d" % (i + 1)):
			return Vector2i(bar, i)
	return Vector2i(-1, -1)


func message(text: String, color := COLOR_INFO) -> void:
	message_posted.emit(I18n.text(text), color)


## Where every way into Cosmopolis lands (owner 2026-11-17: "when teleporting to cosmopolis in any
## way, player shall arrive at 156 187"): the Warper, Kafras, the Fissure Gate, the Soul, the tower's
## exits, a save point there, commands. (Coming back into the game where you logged out is not a trip:
## Main.load_map, not this.)
const COSMOPOLIS_ARRIVE := Vector2i(156, 187)


func change_map(map_id: String, spawn_id: String, at := Vector3.INF) -> void:
	if map_id == "cosmopolis":
		spawn_id = "cell:%d,%d" % [COSMOPOLIS_ARRIVE.x, COSMOPOLIS_ARRIVE.y]
		at = Vector3.INF
	if main:
		main.load_map.call_deferred(map_id, spawn_id, at)


func return_to_save_point() -> void:
	var sp: Dictionary = PlayerData.save_point
	var cell: Array = sp.get("cell", [156, 180])
	change_map(String(sp.get("map", "prontera")), "cell:%d,%d" % [int(cell[0]), int(cell[1])])


func save_game() -> void:
	if main and main.has_method("save_character"):
		main.save_character()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and in_world:
		save_game()
