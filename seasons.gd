extends Node
## Seasons and their weather (owner 2026-11-10: "add weather system to the game, like: summer,
## fall, winter, spring").
##
## The year turns Spring, Summer, Fall, Winter (Settings > General "Seasons": a season a day, a
## season a week, the real calendar north or south of the equator, one season always, or off).
## Each season has its own light, ground and tree colours and its own mix of weather, which
## changes every SLOT seconds: clear, overcast, rain, storm, snow, blizzard, petals, leaves, fog.
## Everything is worked out from the clock (never stored, never sent), so two games playing
## together see the same season and the same weather.
##
## Where: outdoor maps only. A map's climate comes from its region: temperate (most of the world),
## tropical (no snow), desert (dry: dust instead of rain), polar (Lutie: always winter); the
## cosmic dimension, the realms of the dead and the like have none.
##
## What changes:
##   - light: the sun's and the sky light's tint, darker under cloud (MapBase._update_daylight)
##   - the sky: more cloud (WorldMap), fog and haze
##   - the ground: imported maps' ground and the grass tufts take the season (snow lying on it in
##     winter, green turning in fall) through the shader globals season_snow / season_leaf
##   - trees and bushes: leafy map props (their texture is mostly green) take a tint
##   - what falls: rain, snow, petals, leaves, from the client's own textures (ro_data)
##   - sound: rain, thunder, gusts of wind, crickets on summer nights (client sounds)
## Summer under a clear sky is the game's own look, untouched.
##
## The Weather switch (setting "weather"; /weather; @weather on|off) turns the weather alone off:
## a clear sky everywhere, the seasons' colours kept.
## GM: @season <spring|summer|fall|winter|auto>, @weather <kind|auto|on|off>; @snow / @sakura /
## @leaves / @fog (MapBase.set_weather) hold that weather on the map until @clearweather.
## Test runs keep summer and a clear sky unless a test asks (test_on), or SEASON_FORCE=winter:blizzard
## is in the environment.

signal changed          ## the season, or the weather where the player is, changed

enum { SPRING, SUMMER, FALL, WINTER }
const NAMES := ["Spring", "Summer", "Fall", "Winter"]
const MODES := ["daily", "weekly", "north", "south", "spring", "summer", "fall", "winter", "off"]
const SLOT := 600.0     ## seconds one spell of weather lasts (a third of a 30-minute day)
## (no fog: owner 2026-11-29, "remove fog from the weather options". It is in no season's or climate's odds and
## @weather does not take it; its share went to clear skies. A map's own distance haze is another thing.)
const KINDS := ["clear", "overcast", "rain", "storm", "snow", "blizzard", "petals", "leaves", "dust"]

## Each season's weather by climate: [kind, weight]...
const TABLE := {
	"temperate": [
		[["clear", 51], ["petals", 26], ["rain", 16], ["overcast", 7]],
		[["clear", 62], ["overcast", 10], ["rain", 14], ["storm", 14]],
		[["clear", 42], ["leaves", 34], ["rain", 14], ["overcast", 10]],
		[["clear", 34], ["snow", 44], ["blizzard", 12], ["overcast", 10]],
	],
	"tropical": [
		[["clear", 55], ["rain", 25], ["overcast", 10], ["petals", 10]],
		[["clear", 50], ["rain", 20], ["storm", 25], ["overcast", 5]],
		[["clear", 63], ["rain", 25], ["overcast", 12]],
		[["clear", 60], ["rain", 22], ["overcast", 18]],
	],
	"desert": [
		[["clear", 85], ["dust", 15]],
		[["clear", 80], ["dust", 20]],
		[["clear", 80], ["dust", 14], ["rain", 6]],
		[["clear", 78], ["overcast", 12], ["dust", 10]],
	],
	"polar": [
		[["snow", 55], ["clear", 25], ["blizzard", 20]], [["snow", 55], ["clear", 25], ["blizzard", 20]],
		[["snow", 55], ["clear", 25], ["blizzard", 20]], [["snow", 55], ["clear", 25], ["blizzard", 20]],
	],
}

## The weather of a land whose seasons are switched off: by its climate alone.
const TABLE_ANY := {
	"temperate": [["clear", 63], ["overcast", 12], ["rain", 17], ["storm", 8]],
	"tropical": [["clear", 52], ["rain", 24], ["storm", 14], ["overcast", 10]],
	"desert": [["clear", 82], ["dust", 18]],
	"polar": [["snow", 55], ["clear", 25], ["blizzard", 20]],
}
const NO_SEASON := -2            ## weather_at: the seasons are off
## The land's own look, with the seasons off.
const PLAIN := {"sun": Color(1, 1, 1), "amb": Color(1, 1, 1), "sat": 1.0, "leaf": Color(0, 0, 0, 0), "tree": Color(1, 1, 1), "snow": 0.0}

## A season's own look. sun / amb: tints of the sun and of the sky light; sat: saturation;
## leaf: what green ground turns to (rgb, by its brightness) and how much (a); tree: the tint of
## leafy props; snow: how much snow lies under a clear sky.
const LOOK := [
	{"sun": Color(1.0, 0.99, 0.96), "amb": Color(0.99, 1.01, 1.0), "sat": 1.03, "leaf": Color(0.6, 1.0, 0.42, 0.22), "tree": Color(1.03, 1.07, 0.95), "snow": 0.0},
	{"sun": Color(1, 1, 1), "amb": Color(1, 1, 1), "sat": 1.0, "leaf": Color(0, 0, 0, 0), "tree": Color(1, 1, 1), "snow": 0.0},
	{"sun": Color(1.06, 0.96, 0.86), "amb": Color(1.03, 0.98, 0.93), "sat": 1.0, "leaf": Color(1.0, 0.55, 0.14, 0.8), "tree": Color(1.75, 0.94, 0.5), "snow": 0.0},
	{"sun": Color(0.94, 0.97, 1.05), "amb": Color(0.95, 0.98, 1.07), "sat": 0.9, "leaf": Color(0.7, 0.78, 0.76, 0.55), "tree": Color(1.12, 1.2, 1.32), "snow": 0.7},
]

## What a kind of weather does. sun: the sun's strength left; cloud: sky covered; haze: fog;
## fx + amount: what falls and how thick; cool: a cold cast on the light; snow: snow lying.
const WEATHER := {
	"clear": {},
	"overcast": {"sun": 0.62, "cloud": 0.82, "haze": 0.25},
	"rain": {"sun": 0.5, "cloud": 0.92, "haze": 0.42, "fx": "rain", "amount": 0.5, "cool": 0.3},
	"storm": {"sun": 0.34, "cloud": 1.0, "haze": 0.58, "fx": "rain", "amount": 1.0, "cool": 0.45, "thunder": true, "wind": true},
	"snow": {"sun": 0.76, "cloud": 0.8, "haze": 0.32, "fx": "snow", "amount": 0.5, "snow": 1.0},
	"blizzard": {"sun": 0.56, "cloud": 0.95, "haze": 0.78, "fx": "snow", "amount": 1.0, "snow": 1.0, "wind": true},
	"petals": {"fx": "petals", "amount": 1.0},
	"leaves": {"fx": "leaves", "amount": 1.0, "wind": true},
	"fog": {"sun": 0.72, "cloud": 0.7, "haze": 1.0},
	"dust": {"sun": 0.86, "haze": 0.5, "wind": true},
}
const SAY := {
	"clear": "The sky clears.", "overcast": "Clouds cover the sky.", "rain": "Rain begins to fall.",
	"storm": "A storm breaks: thunder rolls over the land.", "snow": "Snow begins to fall.",
	"blizzard": "The wind rises: a blizzard sweeps in.", "petals": "Petals drift on the breeze.",
	"leaves": "Leaves come loose on the wind.", "fog": "Fog settles over the land.",
	"dust": "Dust rises on the desert wind.",
}
const LABEL := {"clear": "", "overcast": "cloudy", "rain": "rain", "storm": "storm", "snow": "snow",
	"blizzard": "blizzard", "petals": "petals", "leaves": "falling leaves", "fog": "fog", "dust": "dust"}
const NO_SEASONS := ["cosmic", "niflheim", "abyss", "nameless", "thanatos", "juperos", "yggdrasil", "splendide", "manuk", "magma", "airship"]
const TROPICAL := ["comodo", "jawaii", "ayothaya", "brasilis", "umbala", "turtle"]
const DESERT := ["morocc", "veins"]
const POLAR := ["lutie"]
const COLOR := Color(0.72, 0.88, 1.0)

var season_override := -1        ## @season
var weather_override := ""       ## @weather
var test_on := false             ## a test run plays summer and a clear sky unless this is set
var test_time := -1.0            ## tests: the clock (unix seconds) instead of now

var _cur := {}                   ## what is on screen now, easing toward the target
var _map: Node = null            ## the map _cur was eased on (a new one snaps)
var _last_ms := 0
var _kind := ""                  ## the weather here (announced when it changes)
var _season := -1
var _flash := 0.0                ## lightning: a moment of light
var _thunder_t := 6.0
var _gust_t := 4.0
var _rig: Node3D
var _fx := {}                    ## "rain" / "snow" / "petals" / "leaves" -> GPUParticles3D
var _loops := {}                 ## "rain" / "rain2" / "crickets" -> AudioStreamPlayer
var _leafy := {}                 ## texture path -> bool: mostly green (a tree, a bush)
var _leafy_dirty := false
var _props: Array = []           ## this map's leafy materials: [material, its own colour]
var _props_tint := Color(1, 1, 1)
var _idle := true                ## no map is asking for the season's light
const LEAFY_FILE := "user://season_foliage.json"


func _ready() -> void:
	_cur = _neutral()
	if FileAccess.file_exists(LEAFY_FILE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(LEAFY_FILE))
		if d is Dictionary:
			_leafy = d
	Settings.changed.connect(func(k): if k in ["season_mode", "weather"]: _map = null)
	# dev: SEASON_FORCE=winter:blizzard holds a season and a weather from the start (also in test
	# runs: the frame-rate sections under weather)
	var force := OS.get_environment("SEASON_FORCE").split(":")
	if force.size() == 2 and force[0] in ["spring", "summer", "fall", "winter"] and force[1] in KINDS:
		test_on = true
		season_override = ["spring", "summer", "fall", "winter"].find(force[0])
		weather_override = force[1]


# ------------------------------------------------------------------ the calendar

func now() -> float:
	return test_time if test_time >= 0.0 else Time.get_unix_time_from_system()


## Seasons and weather are two things, each with its own switch, and neither needs the other
## (owner 2026-11-11: "seasons and weather shall work independently, should no co-depend"):
##   - the seasons (Settings "Seasons", @season) turn the land: its light, its greens, the snow
##     that lies in winter. Off, the land keeps its own colours all year;
##   - the weather (Settings "Weather", /weather, @weather) is the sky: rain, storms, snow, fog,
##     what falls and blows. Off, the sky stays clear.
## With the seasons on, the weather takes after the season (petals in spring, snow in winter); with
## them off it still comes and goes, by the land's climate alone (TABLE_ANY).
func _live() -> bool:
	return not Settings.is_test_run() or test_on


func seasons_on() -> bool:
	return _live() and (String(Settings.get_value("season_mode")) != "off" or season_override >= 0)


## Either of the two has something to show.
func enabled() -> bool:
	return seasons_on() or (_live() and weather_on())


## The season at a moment (unix seconds), by the Seasons setting.
func season_at(unix: float, mode := "") -> int:
	if mode == "":
		mode = String(Settings.get_value("season_mode"))
	if mode in ["spring", "summer", "fall", "winter"]:
		return ["spring", "summer", "fall", "winter"].find(mode)
	var tz := String(Settings.get_value("clock_utc"))
	var bias := float(Time.get_time_zone_from_system().get("bias", 0)) * 60.0 if tz == "" else float(tz) * 3600.0
	var local := unix + bias
	if mode in ["north", "south"]:
		var month := int(Time.get_datetime_dict_from_unix_time(int(local)).month)
		var s := [WINTER, WINTER, SPRING, SPRING, SPRING, SUMMER, SUMMER, SUMMER, FALL, FALL, FALL, WINTER][month - 1] as int
		return s if mode == "north" else (s + 2) % 4
	var day := int(floor(local / 86400.0))
	return posmod(day / 7 if mode == "weekly" else day, 4)


func season() -> int:
	return season_override if season_override >= 0 else season_at(now())


func season_name() -> String:
	return NAMES[season()]


## "" for a map without seasons (indoors, dungeons, other worlds), else its climate.
func climate(map_id: String) -> String:
	var info: Dictionary = WorldMap.index().get(map_id, {})
	if info.is_empty() or bool(info.get("indoor", false)) or String(info.get("type", "")) in ["dungeon", "interior"]:
		return ""
	if info.has("day_phase") or map_id == "hw_town":         # a map that keeps its own hour keeps its own sky
		return ""
	var region := String(info.get("region", ""))
	if region in NO_SEASONS:
		return ""
	if region in POLAR:
		return "polar"
	if region in DESERT:
		return "desert"
	if region in TROPICAL or map_id.begins_with("lasa") or map_id.begins_with("conch"):
		return "tropical"
	return "temperate"


## The season a map shows: Lutie is always winter.
func season_on(map_id: String) -> int:
	return WINTER if climate(map_id) == "polar" else season()


## The weather a map has at a moment, by its climate and its region (a region shares its sky).
func weather_at(unix: float, map_id: String, s := -1) -> String:
	var cl := climate(map_id)
	if cl == "":
		return "clear"
	if s == -1:
		s = WINTER if cl == "polar" else season_at(unix)
	var rows: Array = TABLE_ANY[cl] if s == NO_SEASON else TABLE[cl][s]
	var region := String(WorldMap.index().get(map_id, {}).get("region", ""))
	var roll := float(("%d|%s" % [int(floor(unix / SLOT)), region]).hash() % 10000) / 100.0
	var total := 0.0
	for r in rows:
		total += float(r[1])
	var at := roll * total / 100.0
	for r in rows:
		at -= float(r[1])
		if at < 0.0:
			return String(r[0])
	return String(rows[0][0])


## The weather where the player is now.
func weather() -> String:
	var map: Node = Game.main.map if Game.main else null
	if map == null or not _live() or not weather_on() or (Account.first_boot_session and weather_override == ""):
		return "clear"
	var id := String(Game.current_map_id)
	if climate(id) == "":
		return "clear"
	if weather_override != "":
		return weather_override
	var held := String(map.get("_weather_kind")) if map is MapBase else ""
	if held in ["snow", "sakura", "leaves", "fog", "clouds", "clouds2"]:      # @snow..., or the map's own (Lutie)
		return {"sakura": "petals", "clouds": "overcast", "clouds2": "overcast"}.get(held, held)
	if not seasons_on():
		return weather_at(now(), id, NO_SEASON)
	return weather_at(now(), id, season_on(id) if season_override >= 0 else -1)


## The Weather switch (Settings > General or Graphics, /weather, @weather on|off; owner 2026-11-10:
## "i want a way to toggle weather off as well"): off, the sky stays clear everywhere: nothing
## falls, no cloud, fog, thunder or wind, on Lutie and under @snow too. The seasons keep their
## colours (winter's snow still lies on the ground).
func weather_on() -> bool:
	return bool(Settings.get_value("weather"))


## "Fall, rain" for the minimap; "" where there are no seasons.
func label() -> String:
	if not enabled() or climate(String(Game.current_map_id)) == "":
		return ""
	var w := String(LABEL.get(weather(), ""))
	if not seasons_on():
		return w.capitalize()             # the weather alone: "Rain"
	return NAMES[season_on(String(Game.current_map_id))] + ("" if w == "" else ", " + w)


# ------------------------------------------------------------------ the look

func _neutral() -> Dictionary:
	return {"sun": 1.0, "cloud": 0.0, "haze": 0.0, "cool": 0.0, "snow": 0.0, "sat": 1.0,
		"sun_tint": Color(1, 1, 1), "amb_tint": Color(1, 1, 1), "leaf": Color(0, 0, 0, 0), "tree": Color(1, 1, 1),
		"rain": 0.0, "snowfall": 0.0, "petals": 0.0, "leaves": 0.0, "wind": 0.0, "thunder": 0.0}


func _target(map_id: String) -> Dictionary:
	var t := _neutral()
	var cl := climate(map_id)
	if cl == "" or not enabled():
		return t
	var s := season_on(map_id)
	# evergreen and dry lands keep their own colours: only their weather turns with the year
	# (and every land does, with the seasons off)
	var L: Dictionary = LOOK[SUMMER if cl in ["tropical", "desert"] else s] if seasons_on() else PLAIN
	var W: Dictionary = WEATHER.get(weather(), {})
	t.sun = float(W.get("sun", 1.0))
	t.cloud = float(W.get("cloud", 0.0))
	t.haze = float(W.get("haze", 0.0))
	t.cool = float(W.get("cool", 0.0))
	t.snow = maxf(float(L.snow), float(W.get("snow", 0.0))) if cl in ["temperate", "polar"] else 0.0
	t.sat = float(L.sat)
	t.sun_tint = L.sun
	t.amb_tint = L.amb
	t.leaf = L.leaf
	t.tree = L.tree
	var fx := String(W.get("fx", ""))
	t.rain = float(W.amount) if fx == "rain" else 0.0
	t.snowfall = float(W.amount) if fx == "snow" else 0.0
	t.petals = float(W.amount) if fx == "petals" else 0.0
	t.leaves = float(W.amount) if fx == "leaves" else 0.0
	t.wind = 1.0 if W.get("wind", false) else 0.0
	t.thunder = 1.0 if W.get("thunder", false) else 0.0
	return t


## Lays the season and the weather over a map's light, right after the day's own light is set
## (MapBase._update_daylight, a few times a second). `day`: 0 night .. 1 day.
func apply_look(map: MapBase, day: float) -> void:
	# a map asks from its first frame, while it is still being built and the last map's id is
	# still the current one: wait for it (the loading screen covers it), or the season snaps to the
	# wrong map's and its trees are looked for before they exist
	if Game.main == null or Game.main.map != map or bool(Game.main.get("_loading")):
		return
	var id := String(Game.current_map_id)
	var t := _target(id)
	var ms := Time.get_ticks_msec()
	if _idle:
		_idle = false
		_map = null               # back from a map without seasons: snap
	var k := 1.0
	if map == _map:
		k = clampf(float(ms - _last_ms) / 1000.0 * 0.55, 0.0, 1.0)      # a change takes a few seconds
	_last_ms = ms
	if map != _map:
		_map = map
		_props = []
		_props_tint = Color(1, 1, 1)
		_gather_props.call_deferred(map)
		_restart_fx.call_deferred()
		_kind = ""
	for key in t:
		if t[key] is Color:
			_cur[key] = (_cur[key] as Color).lerp(t[key], k)
		else:
			_cur[key] = lerpf(float(_cur[key]), float(t[key]), k)
	_announce(id)
	var c := _cur
	if map.sun:
		map.sun.light_energy *= float(c.sun)
		map.sun.light_color = _mul(map.sun.light_color, (c.sun_tint as Color).lerp(Color(0.86, 0.92, 1.05), float(c.cool)))
		map.moon.light_energy *= lerpf(1.0, float(c.sun), 0.6)
	var env := map.env
	if env:
		env.ambient_light_color = _mul(env.ambient_light_color, (c.amb_tint as Color).lerp(Color(0.9, 0.95, 1.06), float(c.cool)))
		env.ambient_light_energy *= 0.42 + 0.58 * float(c.sun) + _flash * 1.4
		# cloud takes the blue out of the sky
		var grey := Color(0.6, 0.63, 0.68) * (0.18 + 0.82 * day)
		grey.a = 1.0
		if map.sky_mat:
			map.sky_mat.sky_top_color = map.sky_mat.sky_top_color.lerp(grey.darkened(0.12), float(c.cloud) * 0.85)
			map.sky_mat.sky_horizon_color = map.sky_mat.sky_horizon_color.lerp(grey, float(c.cloud) * 0.8)
			map.sky_mat.ground_horizon_color = map.sky_mat.sky_horizon_color.darkened(0.15)
			env.fog_light_color = map.sky_mat.sky_horizon_color
		# haze and fog (maps with their own thick fog keep it)
		if env.fog_mode == Environment.FOG_MODE_DEPTH:
			var h := float(c.haze)
			env.fog_density = lerpf(MapBase.HAZE_MAX, 0.86, h)
			env.fog_depth_begin = lerpf(MapBase.HAZE_BEGIN, 4.0, h)
			env.fog_depth_end = lerpf(MapBase.HAZE_END, 62.0, h)
		if env.adjustment_enabled:
			if not map.has_meta("season_sat"):
				map.set_meta("season_sat", env.adjustment_saturation)
			env.adjustment_saturation = float(map.get_meta("season_sat")) * float(c.sat)
	RenderingServer.global_shader_parameter_set("season_snow", float(c.snow))
	RenderingServer.global_shader_parameter_set("season_leaf", c.leaf)
	_tint_props(c.tree)


## How much of the sky is covered, 0..1 (WorldMap's sky dome).
func cloud() -> float:
	return float(_cur.get("cloud", 0.0))


static func _mul(a: Color, b: Color) -> Color:
	return Color(a.r * b.r, a.g * b.g, a.b * b.b, a.a)


func _announce(map_id: String) -> void:
	if not enabled() or climate(map_id) == "":
		return
	var s := season_on(map_id) if seasons_on() else -1
	var w := weather()
	var first := _kind == ""
	if s < 0:
		_season = -1                       # (the seasons are off: only the weather is told)
	elif s != _season:
		var was := _season
		_season = s
		if Game.main and not Settings.is_test_run():
			if was >= 0 and season_override < 0 and climate(map_id) != "polar":
				Game.main.announce("%s has come." % NAMES[s], COLOR, "star")
			Game.message("It is %s%s." % [NAMES[s].to_lower(), "" if String(LABEL.get(w, "")) == "" else ": " + String(LABEL[w])], COLOR)
		changed.emit()
	if w != _kind:
		_kind = w
		if not first and Game.main and not Settings.is_test_run():
			Game.message(String(SAY.get(w, "")), COLOR)
		changed.emit()


# ------------------------------------------------------------------ leafy props

## The map's leafy props (trees, bushes: StandardMaterial3D with a mostly green texture) take the
## season's tint. Found once per map, a few hundred nodes a frame; what a texture is, is
## remembered (user://season_foliage.json).
func _gather_props(map: Node) -> void:
	if not is_instance_valid(map) or climate(String(Game.current_map_id)) == "":
		return
	var seen := {}
	var found: Array = []
	var nodes: Array = map.find_children("*", "GeometryInstance3D", true, false)
	var n := 0
	for node in nodes:
		n += 1
		if n % 300 == 0:
			await get_tree().process_frame
			if not is_instance_valid(map) or map != _map:
				return
		if not is_instance_valid(node):
			continue
		var mats: Array = []
		if node is MeshInstance3D and (node as MeshInstance3D).mesh:
			var mi := node as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				mats.append(mi.get_surface_override_material(s) if mi.get_surface_override_material(s) else mi.mesh.surface_get_material(s))
		elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh and (node as MultiMeshInstance3D).multimesh.mesh:
			var mesh: Mesh = (node as MultiMeshInstance3D).multimesh.mesh
			for s in mesh.get_surface_count():
				mats.append(mesh.surface_get_material(s))
		mats.append((node as GeometryInstance3D).material_override)
		for m in mats:
			var sm := m as StandardMaterial3D
			if sm == null or seen.has(sm) or sm.albedo_texture == null:
				continue
			seen[sm] = true
			if _is_leafy(sm.albedo_texture):
				if not sm.has_meta("season_base"):
					sm.set_meta("season_base", sm.albedo_color)
				found.append([sm, sm.get_meta("season_base")])
	if _leafy_dirty:
		_leafy_dirty = false
		var f := FileAccess.open(LEAFY_FILE, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(_leafy))
	_props = found
	_props_tint = Color(-1, -1, -1)       # lay the tint on them now
	_tint_props(_cur.tree)


func _is_leafy(tex: Texture2D) -> bool:
	var key := tex.resource_path
	if key != "" and _leafy.has(key):
		return bool(_leafy[key])
	var img := tex.get_image()
	var leafy := false
	if img and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var sum := Vector3.ZERO
		var wsum := 0.0
		for y in 12:
			for x in 12:
				var c := img.get_pixel(int((x + 0.5) / 12.0 * img.get_width()), int((y + 0.5) / 12.0 * img.get_height()))
				sum += Vector3(c.r, c.g, c.b) * c.a
				wsum += c.a
		if wsum > 4.0:
			sum /= wsum
			leafy = sum.y > sum.x * 1.1 and sum.y > sum.z * 1.2 and sum.y - minf(sum.x, sum.z) > 0.05
	if key != "":
		_leafy[key] = leafy
		_leafy_dirty = true
	return leafy


func _tint_props(tint: Color) -> void:
	if _props.is_empty() or (absf(tint.r - _props_tint.r) + absf(tint.g - _props_tint.g) + absf(tint.b - _props_tint.b)) < 0.01:
		return
	_props_tint = tint
	for e in _props:
		var sm: StandardMaterial3D = e[0]
		if is_instance_valid(sm):
			sm.albedo_color = _mul(e[1], tint)


## How many leafy materials the map has (tests).
func leafy_count() -> int:
	return _props.size()


# ------------------------------------------------------------------ what falls, what sounds

func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 3.2)
	var p: Node3D = Game.main.player if Game.main and is_instance_valid(Game.main.player) else null
	var live: bool = p != null and Game.main.map != null and Game.main.map == _map
	# a map that never asks for the season's light (indoors, a dungeon; or no map at all): nothing
	# of the last one stays (the snow would lie on an inn's floor)
	if (not live or Time.get_ticks_msec() - _last_ms > 600) and not _idle:
		_idle = true
		_cur = _neutral()
		_props = []
		_kind = ""
		RenderingServer.global_shader_parameter_set("season_snow", 0.0)
		RenderingServer.global_shader_parameter_set("season_leaf", Color(0, 0, 0, 0))
		live = false
	if not _ensure_rig():
		_sounds(delta, false)
		return
	for kind in ["rain", "snow", "petals", "leaves"]:
		var amount := float(_cur[{"snow": "snowfall"}.get(kind, kind)]) if live else 0.0
		var e: GPUParticles3D = _fx.get(kind)
		var fresh := false
		if amount > 0.02 and e == null:
			e = _emitter(kind)
			_fx[kind] = e
			fresh = true
		if e:
			e.emitting = amount > 0.02
			e.amount_ratio = clampf(amount, 0.05, 1.0)
			if live:
				e.global_position = p.global_position + Vector3(0, float(e.get_meta("height")), 0)
			if kind == "snow":        # a blizzard: the wind drives it sideways, faster
				var wind := float(_cur.wind)
				var pm := e.process_material as ParticleProcessMaterial
				pm.direction = Vector3(0.22 + 1.3 * wind, -1, 0.08 + 0.35 * wind)
				pm.initial_velocity_min = 1.1 + 2.6 * wind
				pm.initial_velocity_max = 2.1 + 3.6 * wind
			if fresh:
				e.restart()           # with its preprocess: the air is already full
	_sounds(delta, live)


func _restart_fx() -> void:
	if not _ensure_rig():
		return
	for kind in _fx:
		var e: GPUParticles3D = _fx[kind]
		if Game.main and is_instance_valid(Game.main.player):
			e.global_position = Game.main.player.global_position + Vector3(0, float(e.get_meta("height")), 0)
		var falls := float(_cur[{"snow": "snowfall"}.get(kind, kind)]) > 0.02
		e.restart()                  # clears what was in the air on the last map
		e.emitting = falls           # (a restart alone would start one more burst of it)


## What falls lives in the game's 3D world, under Main (this autoload sits outside it: nothing
## added here is drawn); made again when a new game starts.
func _ensure_rig() -> bool:
	if _rig != null and is_instance_valid(_rig) and _rig.is_inside_tree():
		return true
	if Game.main == null or not is_instance_valid(Game.main):
		return false
	_fx.clear()
	_rig = Node3D.new()
	_rig.name = "Weather"
	_rig.top_level = true
	Game.main.add_child(_rig)
	return true


## The client's own weather pictures (ro_data). `keyed`: drawn on black, their light is their
## shape. `one`: the picture holds a scatter of shapes; the biggest alone is the sprite.
## `recolour`: the picture's light and dark in another colour (a green leaf, in fall's).
func _texture(file: String, keyed: bool, one := false, recolour := Color(0, 0, 0, 0)) -> Texture2D:
	var path := ProjectSettings.globalize_path("res://ro_data/texture/effect/" + file)
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)
	if keyed:
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				var v := maxf(c.r, maxf(c.g, c.b))
				img.set_pixel(x, y, Color(c.r / maxf(v, 0.001), c.g / maxf(v, 0.001), c.b / maxf(v, 0.001), clampf(v * 1.8, 0.0, 1.0)) if v > 0.04 else Color(0, 0, 0, 0))
	if one:
		img = _biggest_blob(img)
	if recolour.a > 0.0:                 # a green leaf in fall: its own light and dark, in the season's colour
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				var l := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
				img.set_pixel(x, y, Color(minf(l * recolour.r, 1.0), minf(l * recolour.g, 1.0), minf(l * recolour.b, 1.0), c.a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## The largest connected shape of an image, cropped (a single leaf out of a scatter of them).
func _biggest_blob(img: Image) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var seen := PackedByteArray()
	seen.resize(w * h)
	var best := Rect2i()
	var best_n := 0
	for y0 in h:
		for x0 in w:
			if seen[y0 * w + x0] == 1 or img.get_pixel(x0, y0).a < 0.35:
				continue
			var stack: Array[Vector2i] = [Vector2i(x0, y0)]
			seen[y0 * w + x0] = 1
			var box := Rect2i(x0, y0, 1, 1)
			var n := 0
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				n += 1
				box = box.expand(c).expand(c + Vector2i.ONE)
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = c + d
					if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or seen[q.y * w + q.x] == 1:
						continue
					if img.get_pixel(q.x, q.y).a >= 0.35:
						seen[q.y * w + q.x] = 1
						stack.append(q)
			if n > best_n:
				best_n = n
				best = box
	if best_n < 6:
		return img
	return img.get_region(best.grow(1).intersection(Rect2i(0, 0, w, h)))


func _emitter(kind: String) -> GPUParticles3D:
	var e := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	var quad := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.disable_receive_shadows = true
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.gravity = Vector3.ZERO
	var dot: Texture2D = load("res://assets/textures/world/fx/glow.png") if ResourceLoader.exists("res://assets/textures/world/fx/glow.png") else null
	var height := 10.0
	match kind:
		"rain":
			e.amount = 2600
			e.lifetime = 0.8
			height = 12.0
			pm.emission_box_extents = Vector3(17, 0.5, 17)
			pm.direction = Vector3(0.12, -1, 0.05)
			pm.spread = 2.5
			pm.initial_velocity_min = 17.0
			pm.initial_velocity_max = 21.0
			pm.color = Color(0.82, 0.88, 0.97, 0.55)
			quad.size = Vector2(0.05, 0.85)
			m.albedo_texture = dot
			e.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		"snow":
			e.amount = 2400
			e.lifetime = 8.0
			pm.emission_box_extents = Vector3(20, 1.0, 20)
			pm.direction = Vector3(0.22, -1, 0.08)
			pm.spread = 16.0
			pm.initial_velocity_min = 1.1
			pm.initial_velocity_max = 2.1
			pm.scale_min = 0.55
			pm.scale_max = 1.5
			pm.color = Color(1, 1, 1, 0.95)
			quad.size = Vector2(0.17, 0.17)
			m.albedo_texture = dot
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.billboard_keep_scale = true
		"petals":
			e.amount = 520
			e.lifetime = 8.0
			pm.emission_box_extents = Vector3(19, 1.0, 19)
			pm.direction = Vector3(0.5, -1, 0.2)
			pm.spread = 26.0
			pm.initial_velocity_min = 0.9
			pm.initial_velocity_max = 1.8
			pm.angle_min = -180.0
			pm.angle_max = 180.0
			pm.angular_velocity_min = -170.0
			pm.angular_velocity_max = 170.0
			pm.scale_min = 0.7
			pm.scale_max = 1.25
			pm.color = Color(1, 1, 1, 0.96)
			quad.size = Vector2(0.21, 0.29)
			m.albedo_texture = _texture("footprint_blossom/footprint_blossom/blo_petal.tga", false)
			if m.albedo_texture == null:
				pm.color = Color(1.0, 0.72, 0.82)
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.billboard_keep_scale = true
		"leaves":
			e.amount = 420
			e.lifetime = 7.0
			pm.emission_box_extents = Vector3(19, 1.0, 19)
			pm.direction = Vector3(0.8, -1, 0.3)
			pm.spread = 22.0
			pm.initial_velocity_min = 1.5
			pm.initial_velocity_max = 2.7
			pm.angle_min = -180.0
			pm.angle_max = 180.0
			pm.angular_velocity_min = -120.0
			pm.angular_velocity_max = 120.0
			pm.scale_min = 0.7
			pm.scale_max = 1.3
			var ramp := Gradient.new()                 # each leaf its own shade of the season
			ramp.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
			ramp.colors = PackedColorArray([Color(1, 1, 1), Color(1.0, 0.82, 0.45), Color(0.85, 0.6, 0.4), Color(1.0, 0.9, 0.6)])
			var rt := GradientTexture1D.new()
			rt.gradient = ramp
			pm.color_initial_ramp = rt
			quad.size = Vector2(0.27, 0.27)
			m.albedo_texture = _texture("footprint_flower_garden/footprint_flower_garden_right/flo_leaf_d.tga", false, false, Color(2.3, 1.2, 0.4))
			if m.albedo_texture == null:
				pm.color = Color(0.85, 0.5, 0.2)
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.billboard_keep_scale = true
	quad.material = m
	e.process_material = pm
	e.draw_pass_1 = quad
	e.local_coords = false
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.visibility_aabb = AABB(Vector3(-45, -40, -45), Vector3(90, 60, 90))
	e.preprocess = e.lifetime            # the air is already full when you arrive
	e.set_meta("height", height)
	e.emitting = false
	_rig.add_child(e)
	return e


func _loop(key: String, file: String) -> AudioStreamPlayer:
	if _loops.has(key):
		return _loops[key]
	var p: AudioStreamPlayer = null
	var path: String = Sound._find_client_file("data/wav/" + file)
	if path != "":
		var s := AudioStreamWAV.load_from_file(path)
		if s:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.data.size() / ((2 if s.format == AudioStreamWAV.FORMAT_16_BITS else 1) * (2 if s.stereo else 1)))
			p = AudioStreamPlayer.new()
			p.stream = s
			p.bus = "SFX"
			p.volume_db = -60.0
			add_child(p)
	_loops[key] = p
	return p


func _fade(key: String, file: String, level: float, top_db: float, delta: float) -> void:
	if level <= 0.01 and not _loops.has(key):
		return
	var p := _loop(key, file)
	if p == null:
		return
	var want := lerpf(-50.0, top_db, clampf(level, 0.0, 1.0)) if level > 0.01 else -60.0
	p.volume_db = move_toward(p.volume_db, want, delta * 30.0)
	if p.volume_db > -55.0 and not p.playing:
		p.play()
	elif p.volume_db <= -58.0 and p.playing:
		p.stop()


func _sounds(delta: float, live: bool) -> void:
	var rain := float(_cur.rain) if live else 0.0
	_fade("rain", "effect/rainstorm.wav", rain, -15.0, delta)
	_fade("rain2", "se_prtthewaterofabrook.wav", rain, -19.0, delta)
	# crickets: clear summer nights
	var night := live and sin(Game.day_phase() * TAU) < -0.15
	var crickets := 1.0 if night and enabled() and (not seasons_on() or season_on(String(Game.current_map_id)) == SUMMER) and _kind == "clear" \
		and climate(String(Game.current_map_id)) in ["temperate", "tropical"] else 0.0
	_fade("crickets", "se_pay_grassbug01.wav", crickets, -24.0, delta)
	if not live:
		return
	if float(_cur.wind) > 0.5:
		_gust_t -= delta
		if _gust_t <= 0.0:
			_gust_t = randf_range(7.0, 15.0)
			var desert := climate(String(Game.current_map_id)) == "desert"
			Sound.play_wav(["se_moc_wind_middle.wav", "se_moc_wind_strong.wav"].pick_random() if desert
				else "se_field_wind_0%d.wav" % [1, 3, 5].pick_random(), 0.05, -7.0)
	if float(_cur.thunder) > 0.5:
		_thunder_t -= delta
		if _thunder_t <= 0.0:
			_thunder_t = randf_range(8.0, 20.0)
			_flash = 1.0
			Sound.play_wav("effect/ef_thunderstorm.wav", 0.08, -5.0, 0.72)


# ------------------------------------------------------------------ commands

## @season <spring|summer|fall|winter|auto>: the answer to say.
func command_season(arg: String) -> String:
	var a := arg.to_lower()
	if a in ["auto", "off", "clear"]:
		season_override = -1
	elif a in ["spring", "summer", "fall", "autumn", "winter"]:
		season_override = ["spring", "summer", "fall", "winter"].find("fall" if a == "autumn" else a)
	elif a != "":
		return "@season <spring|summer|fall|winter|auto>"
	_map = null
	return "Season: %s%s. Weather here: %s." % [season_name(), " (held)" if season_override >= 0 else "",
		"none (no sky over this map)" if climate(String(Game.current_map_id)) == "" else weather()]


## @weather <clear|overcast|rain|storm|snow|blizzard|petals|leaves|dust|auto|on|off>: a kind
## holds it here, auto lets it come and go again, on / off is the Weather switch (the seasons
## have their own: Settings "Seasons", @season).
func command_weather(arg: String) -> String:
	var a := arg.to_lower()
	if a in ["on", "off"]:
		Settings.set_value("weather", a == "on")
	elif a == "auto":
		weather_override = ""
	elif a in KINDS:
		weather_override = a
	elif a != "":
		return "@weather <%s|auto|on|off>" % "|".join(KINDS)
	if not weather_on():
		return "Weather is off: the sky stays clear (@weather on, /weather or Settings to bring it back)."
	return "Weather here: %s%s." % ["none (no sky over this map)" if climate(String(Game.current_map_id)) == "" else weather(),
		" (held)" if weather_override != "" else ""]
