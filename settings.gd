extends Node
## Player options (Esc > Settings), saved to user://settings.json and applied live.
## Also owns the rebindable key map (see DEFAULT_KEYS) and the audio buses.

signal changed(key: String)

const PATH := "user://settings.json"
const SHIPPED_DEFAULTS := "res://data/default_settings.json"

## action -> [keycode, alt, ctrl, shift]
const DEFAULT_KEYS := {
	"move_forward": [KEY_W, false, false, false], "move_back": [KEY_S, false, false, false],
	"move_left": [KEY_A, false, false, false], "move_right": [KEY_D, false, false, false],
	"jump": [KEY_SPACE, false, false, false], "dash": [KEY_SHIFT, false, false, false],
	"sit": [KEY_INSERT, false, false, false], "quick_q": [KEY_Q, false, false, false],
	"quick_e": [KEY_E, false, false, false], "chat": [KEY_ENTER, false, false, false],
	"win_inventory": [KEY_E, true, false, false], "win_equipment": [KEY_Q, true, false, false],
	"win_status": [KEY_A, true, false, false], "win_skills": [KEY_S, true, false, false],
	"win_mercs": [KEY_R, true, false, false], "chat_room": [KEY_C, true, false, false], "win_party": [KEY_Z, true, false, false], "win_mail": [KEY_M, true, false, false], "win_guild": [KEY_G, true, false, false], "win_pet": [KEY_J, true, false, false], "win_quest": [KEY_U, true, false, false], "win_friends": [KEY_H, true, false, false], "win_navi": [KEY_N, true, false, false], "win_info": [KEY_V, true, false, false], "win_gamedb": [KEY_D, true, false, false],
	"win_minimap": [KEY_TAB, false, true, false],
	"win_worldmap": [KEY_QUOTELEFT, false, true, false],
	"skill_1": [KEY_1, false, false, false], "skill_2": [KEY_2, false, false, false], "skill_3": [KEY_3, false, false, false],
	"skill_4": [KEY_4, false, false, false], "skill_5": [KEY_5, false, false, false], "skill_6": [KEY_6, false, false, false],
	"skill_7": [KEY_7, false, false, false], "skill_8": [KEY_8, false, false, false], "skill_9": [KEY_9, false, false, false],
}
const KEY_LABELS := {
	"move_forward": "Move forward", "move_back": "Move back", "move_left": "Move left", "move_right": "Move right",
	"jump": "Jump", "dash": "Run (hold)", "sit": "Sit / stand", "quick_q": "Quick slot Q", "quick_e": "Quick slot E",
	"chat": "Chat", "win_inventory": "Inventory", "win_equipment": "Equipment", "win_status": "Status",
	"win_skills": "Skills", "win_mercs": "Mercenaries", "win_navi": "Navigation", "win_info": "Menu (all windows)", "win_minimap": "Minimap size", "win_worldmap": "World map",
	"win_party": "Party", "win_mail": "Mail", "win_guild": "Guild", "win_pet": "Pet", "win_quest": "Quests", "win_friends": "Friends", "chat_room": "Chat room", "win_gamedb": "Game Database",
	"skill_1": "Hotkey 1", "skill_2": "Hotkey 2", "skill_3": "Hotkey 3", "skill_4": "Hotkey 4", "skill_5": "Hotkey 5",
	"skill_6": "Hotkey 6", "skill_7": "Hotkey 7", "skill_8": "Hotkey 8", "skill_9": "Hotkey 9",
}

const DEFAULTS := {
	# graphics
	"ssao": true, "ssil": false, "look_grade": true, "cinematic": false, "depth_of_field": false, "grass": true, "toon": true, "show_fps": true,
	"ui_skin": "Celestial", "ui_version": 2, "ui_accent": 0.0, "ui_opacity": 1.0, "hud_layout": {}, "remember_windows": true, "window_pos": {},
	"population": true, "population_bots": 15, "population_vendors": 15, "population_buyers": 15,
	"fullscreen": true, "vsync": true, "fps_cap": 0, "msaa": 2, "gfx_version": 6, "shadows": 2, "render_scale": 1.0, "auto_resolution": true,
	"renderer": "metal",
	"view_distance": 1.0, "effects": true, "day_night": true,
	# audio
	"vol_master": 0.8, "vol_bgm": 0.7, "vol_sfx": 0.8, "mute": false,
	# gameplay
	"show_damage": true, "show_monster_names": true, "show_drop_names": true, "show_bubbles": true, "enchanted_loot": true,
	"show_item_popups": true, "exp_messages": true, "world_messages": true, "woe_schedule": "evening", "tile_cursor": true, "sound_folder": "", "camera_follow": false,
	"mouse_sensitivity": 1.0, "zoom_speed": 1.0, "invert_y": false,
	# RO slash-command toggles (/nc /ns /bgm /sound)
	"nav_color": "9e52ff", "overhead_bars": true, "ro_lightmaps": true, "ro_maps": true,
	"noctrl": true, "noshift": true, "bgm_on": true, "sfx_on": true,
	# interface
	"ui_scale": 1.0, "language": "en", "language_picked": false, "patch_notes_seen": "", "chat_opacity": 0.55, "minimap_opacity": 0.85, "chat_font": 14,
	# cursor
	"cursor_hue": 0.08, "cursor_saturation": 0.75, "cursor_brightness": 1.0, "cursor_contrast": 1.0,
	"cursor_shine": 0.6, "cursor_size": 1.0, "cursor_version": 3,
	# (owner 2026-11-11: "add more cursor options")
	"cursor_style": "royal", "cursor_theme": "", "cursor_by_action": false, "cursor_outline": "auto", "cursor_glow": 0.0, "cursor_shadow": 0.0,
	"cursor_opacity": 1.0, "cursor_mirror": false,
	# server-style rules (Settings > General / Rates / Population / Accounts, after Ragnarok
	# Offline's settings window): the same for every account on this computer
	"rate_base_exp": 1.0, "rate_job_exp": 1.0, "rate_quest_exp": 1.0, "rate_item": 1.0, "rate_equip": 1.0,
	"rate_card": 1.0, "rate_mob_count": 1.0, "aspd_cap": 190, "stat_cap": 99, "zeny_drops": false,
	"free_kafra": false, "unlimited_ammo": false, "instant_teleport": true,
	"population_density": 100, "population_town_pct": 100, "population_field_pct": 100, "population_dungeon_pct": 100,
	"population_max": 60, "merc_limit": 4, "merc_hire": "guild", "merc_fee_zeny": 100, "merc_fee_item": "", "merc_fee_item_amount": 0,
	"pop_loot": false, "pop_loot_common": 30, "pop_loot_rare_rate": 1.0, "pop_loot_rare": 95, "pop_loot_forget": 50,
	"pop_loot_hp_abort": 50, "pop_loot_timeout": 20, "pop_loot_radius": 10,
	"account_creation": "anyone", "char_delete_delay": "now", "clock_mode": "cycle", "clock_utc": "",
	# the year (autoload/seasons.gd): daily / weekly / north / south / spring / summer / fall / winter / off
	# "weather": off = the sky stays clear everywhere (no rain, storms, snowfall, fog); the seasons keep their colours
	"season_mode": "daily", "weather": true,
	# the players' @commands, once the account has unlocked them (Commands.refusal): off until switched on
	"player_commands": false,
}

## The game's rules (rates, caps, population, accounts, clock): test runs always play by the
## defaults, whatever the player chose, so the checks hold.
const RULE_KEYS := ["rate_base_exp", "rate_job_exp", "rate_quest_exp", "rate_item", "rate_equip", "rate_card",
	"rate_mob_count", "aspd_cap", "stat_cap", "zeny_drops", "free_kafra", "unlimited_ammo", "instant_teleport",
	"population_density", "population_town_pct", "population_field_pct", "population_dungeon_pct", "population_max",
	"merc_limit", "merc_hire", "merc_fee_zeny", "merc_fee_item", "merc_fee_item_amount", "pop_loot", "pop_loot_common",
	"pop_loot_rare_rate", "pop_loot_rare", "pop_loot_forget", "pop_loot_hp_abort", "pop_loot_timeout", "pop_loot_radius",
	"account_creation", "char_delete_delay", "clock_mode", "clock_utc", "season_mode"]

## Applied only when a slider is released (they re-layout the whole UI / viewport).
const APPLY_ON_RELEASE := ["ui_scale", "render_scale", "ui_accent", "ui_opacity", "cursor_glow", "cursor_shadow", "cursor_opacity"]

var values: Dictionary = {}
var keys: Dictionary = {}
var _save_timer: SceneTreeTimer
var _dirty := false
## Dev / test runs (autotest, screenshots, viewers) read the player's settings but write to a
## separate file, so they never overwrite the player's saved options.
var path := PATH


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a in ["--autotest", "--worldshots", "--capture"] or a.begins_with("--shots=") or a.begins_with("--chars="):
			path = "user://settings_dev.json"
	get_tree().set_auto_accept_quit(false)
	values = DEFAULTS.duplicate()
	keys = DEFAULT_KEYS.duplicate(true)
	# the owner's settings, shipped as a tester's starting point (data/default_settings.json, tools/release/owner_defaults.py;
	# owner 2026-12-02: "export it with my own settings as the default settings"); test runs keep the built-in defaults
	if path == PATH and FileAccess.file_exists(SHIPPED_DEFAULTS):
		var sd = JSON.parse_string(FileAccess.get_file_as_string(SHIPPED_DEFAULTS))
		if typeof(sd) == TYPE_DICTIONARY:
			for k in sd.get("values", {}):
				if values.has(k) and typeof(sd.values[k]) == typeof(values[k]) or (values.has(k) and typeof(values[k]) in [TYPE_INT, TYPE_FLOAT] and typeof(sd.values[k]) in [TYPE_INT, TYPE_FLOAT]):
					values[k] = sd.values[k] if typeof(values[k]) != TYPE_INT else int(sd.values[k])
			for k in sd.get("keys", {}):
				if keys.has(k):
					keys[k] = sd["keys"][k]
	if FileAccess.file_exists(PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if typeof(d) == TYPE_DICTIONARY:
			for k in d.get("values", {}):
				if values.has(k):
					values[k] = d.values[k]
			# v2 look: the inked post-process replaces MSAA (FXAA by default) — reset once
			if int(d.get("values", {}).get("gfx_version", 1)) < 4:
				values["msaa"] = 0
				values["ssao"] = false
				values["shadows"] = mini(int(values.get("shadows", 1)), 1)
				values["auto_resolution"] = true
				values["gfx_version"] = 4
			# v5 polish: native 1080p 3D, 2x MSAA, sharper shadows (FSR upscaling showed pixels)
			if int(values.get("gfx_version", 4)) < 5:
				values["msaa"] = 1
				values["shadows"] = 2
				values["render_scale"] = 1.0
				values["auto_resolution"] = true
				values["gfx_version"] = 5
			# UI v2 (owner 2026-10-23, "revamp the UI design"): the Celestial skin, once
			if int(d.get("values", {}).get("ui_version", 1)) < 2:
				values["ui_skin"] = "Celestial"
				values["ui_version"] = 2
			# painted cursors (owner 2026-11-10: "better looking mouse cursor icons"): the colour
			# sliders were set for the old drawn shapes; the pictures start as painted, once (size kept)
			if int(d.get("values", {}).get("cursor_version", 1)) < 2:
				for k in ["cursor_hue", "cursor_saturation", "cursor_brightness", "cursor_contrast", "cursor_shine"]:
					values[k] = DEFAULTS[k]
				values["cursor_version"] = 2
			# cursor styles renamed (owner 2026-11-12: "Painted shall be called Royal. Spinning arrow
			# shall be called Classic. Classic shapes shall be called Shapes"): a saved style keeps
			# meaning the same pointers under its new name, once. The colour sliders are not touched.
			if int(values.get("cursor_version", 2)) < 3:
				values["cursor_style"] = {"painted": "royal", "classic": "shapes", "retro": "classic"}.get(String(values.get("cursor_style", "royal")), String(values.get("cursor_style", "royal")))
				values["cursor_version"] = 3
			# v6 (owner 2026-10-23): 4x MSAA, thin wing tips and feathers read jagged at 2x
			if int(values.get("gfx_version", 5)) < 6:
				values["msaa"] = maxi(int(values.get("msaa", 1)), 2)
				values["gfx_version"] = 6
			for k in d.get("keys", {}):
				if keys.has(k):
					keys[k] = d["keys"][k]
			# run moved from Ctrl to Tab (macOS turns Ctrl+click into a right-click and keeps
			# Ctrl+Space for switching input sources)
			if int((keys.get("dash", [0]) as Array)[0]) in [KEY_CTRL, KEY_TAB]:
				keys["dash"] = DEFAULT_KEYS["dash"].duplicate()     # owner: run moved to Shift, Tab = 2nd bar
	if path != PATH:
		for k in RULE_KEYS:
			values[k] = DEFAULTS[k]
	_renderer_check()
	_setup_buses()
	apply_keys()
	apply_all.call_deferred()
	get_tree().root.size_changed.connect(_apply_render_scale)


func get_value(key: String):
	return values.get(key, DEFAULTS.get(key))


func set_value(key: String, v, apply := true) -> void:
	values[key] = v
	if apply:
		_apply(key)
	changed.emit(key)
	_dirty = true
	_queue_save()


func _queue_save() -> void:
	if _save_timer == null:
		_save_timer = get_tree().create_timer(0.4)
		_save_timer.timeout.connect(func():
			_save_timer = null
			save())


## Set after a restore (Settings > Save data): the restored file must not be overwritten
## before the game restarts.
var frozen := false


func save() -> void:
	if frozen:
		return
	var tmp := path + ".tmp"     # write then rename: a crash mid-write never loses the file
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("settings: cannot write " + tmp)
		return
	f.store_string(JSON.stringify({"values": values, "keys": keys}, "  "))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	_dirty = false


## Save now if anything changed (logout, quit, window close).
func flush() -> void:
	if _dirty or _save_timer != null:
		save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		flush()
		get_tree().quit()
	elif what == NOTIFICATION_PREDELETE or what == NOTIFICATION_APPLICATION_PAUSED:
		flush()


## The language tables are script objects (I18n.Table) held by the TranslationServer: left there, the
## engine frees them after the scripts are gone and Godot crashes on quit (EXC_BAD_ACCESS in a mutex
## lock, a crash report per run since 2026-11-16). Taken out while the scripts still live.
func _exit_tree() -> void:
	I18n.shutdown()


func reset_all() -> void:
	values = DEFAULTS.duplicate()
	keys = DEFAULT_KEYS.duplicate(true)
	apply_keys()
	apply_all()
	save()
	changed.emit("")


# ------------------------------------------------------------------ key map

func apply_keys() -> void:
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var k: Array = keys[action]
		InputMap.action_add_event(action, _event(k))
		# F1-F9 always mirror the skill hotkeys, like the original client.
		if action.begins_with("skill_"):
			var n := int(action.substr(6))
			InputMap.action_add_event(action, _event([KEY_F1 + n - 1, false, false, false]))
		if action == "sit":
			InputMap.action_add_event(action, _event([KEY_X, false, false, false]))
	# Tab + hotkey = items & gear bar (Game.hotbar_slot checks Tab); the actions stay for rebinding
	for n in range(1, 10):
		var action := "item_%d" % n
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)


func _event(k: Array) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = int(k[0])
	ev.alt_pressed = bool(k[1])
	ev.ctrl_pressed = bool(k[2])
	ev.shift_pressed = bool(k[3])
	return ev


func rebind(action: String, ev: InputEventKey) -> void:
	keys[action] = [ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode, ev.alt_pressed, ev.ctrl_pressed, ev.shift_pressed]
	apply_keys()
	save()
	changed.emit("keys")


func key_text(action: String) -> String:
	var k: Array = keys.get(action, [0, false, false, false])
	var parts: Array = []
	if bool(k[2]) and int(k[0]) != KEY_CTRL:
		parts.append("Ctrl")
	if bool(k[1]):
		parts.append("Alt")
	if bool(k[3]):
		parts.append("Shift")
	parts.append(OS.get_keycode_string(int(k[0])))
	return "+".join(parts)


# ------------------------------------------------------------------ applying

## 3D resolution: the slider is the ceiling. With auto resolution the scale adapts to the GPU:
## native whenever the frame fits the 60 fps budget (owner 2026-10-23: a 120 fps budget dropped
## the 3D to 85 % with FSR in busy scenes, and the character read low res), stepping down (no lower than ~1.5 MP of 3D,
## upscaled with FSR) only in scenes too heavy for it, and back up when there is headroom.
var _auto_scale := 1.0
var _auto_t := 0.0
var _auto_frames := 0
var _auto_over := 0
var _auto_wait := 0.0
var _auto_wait_next := 10.0


func _apply_render_scale() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var sc := clampf(float(get_value("render_scale")), 0.5, 1.0)
	if bool(get_value("auto_resolution")):
		sc = minf(sc, _auto_scale)
	sc = clampf(sc, 0.5, 1.0)
	vp.scaling_3d_scale = sc
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if sc < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.fsr_sharpness = 0.15


func _auto_floor() -> float:
	var win := DisplayServer.window_get_size()
	var px := maxf(float(win.x * win.y), 1.0)
	return clampf(sqrt(1.5e6 / px), 0.5, 1.0)


func _process(delta: float) -> void:
	if not bool(values.get("auto_resolution", true)):
		return
	_auto_t += delta
	_auto_frames += 1
	if _auto_t < 0.5:
		return
	var frame_ms := _auto_t * 1000.0 / _auto_frames
	_auto_t = 0.0
	_auto_frames = 0
	var vp := get_viewport()
	var rid := vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var budget := 1000.0 / 60.0
	var s := _auto_scale
	if gpu > 0.0:
		if gpu > budget * 0.97:
			s -= 0.05
		elif gpu < budget * 0.8:
			s += 0.05
	else:
		s = _auto_by_frame(frame_ms, budget)
	s = clampf(s, _auto_floor(), 1.0)
	if absf(s - _auto_scale) > 0.001:
		_auto_scale = s
		_apply_render_scale()


## Metal reports no GPU time: the frame's own length stands in for it. It also counts loading
## and the wait for the screen, so the scale only goes down after 1.5 s under 58 fps in play,
## and comes back as soon as there is room. On a screen that holds the game at the budget (60 Hz
## with V-Sync) room cannot be seen, so a step up is tried now and then.
func _auto_by_frame(frame_ms: float, budget: float) -> float:
	var s := _auto_scale
	if Game.main == null or Game.main.get("_loading"):
		_auto_over = 0
		return s
	if frame_ms > budget * 1.03:
		_auto_over += 1
		if _auto_over >= 3:
			_auto_over = 0
			if _auto_wait > 0.0 and _auto_wait < 2.0:      # the step just tried did not hold
				_auto_wait_next = minf(_auto_wait_next * 2.0, 80.0)
			_auto_wait = 0.0
			s -= 0.05
		return s
	_auto_over = 0
	if s >= 0.999:
		return s
	_auto_wait += 0.5
	if frame_ms < budget * 0.8:
		_auto_wait_next = 10.0
		s += 0.05
	elif _auto_wait >= _auto_wait_next:
		_auto_wait = 0.0
		s += 0.05
	return s


## The renderer is picked before the game starts (project setting: Metal on macOS, measured
## 11-12% faster than Vulkan at 4x AA with SSAO and SSIL, same picture, 2026-11-10). A player who
## chose the other one in Settings gets the game started again with it, once per launch.
func _renderer_check() -> bool:
	var user := OS.get_cmdline_user_args()
	var trial := OS.get_environment("RND_RENDERER_TRIAL")           # dev: "vulkan" or "vulkan --headless"
	if OS.get_name() != "macOS" or "--renderer-set" in user or (is_test_run() and trial == ""):
		return false
	var want := String(values.get("renderer", "metal")) if trial == "" else String(trial.split(" ")[0])
	if not (want in ["metal", "vulkan"]) or want == RenderingServer.get_current_rendering_driver_name():
		return false
	var args := PackedStringArray(["--rendering-driver", want])
	for extra in trial.split(" ", false).slice(1):
		args.append(extra)
	if not OS.has_feature("template"):                 # run from the project folder: say which
		args.append_array(PackedStringArray(["--path", ProjectSettings.globalize_path("res://")]))
	args.append_array(OS.get_cmdline_args())
	args.append("--")
	args.append_array(user)
	args.append("--renderer-set")
	print("[renderer] %s asked, %s running: starting again with %s" % [want, RenderingServer.get_current_rendering_driver_name(), " ".join(args)])
	OS.set_restart_on_exit(true, args)
	get_tree().quit()
	return true


func apply_all() -> void:
	for k in values:
		_apply(k)


static func is_test_run() -> bool:
	var a := OS.get_cmdline_user_args()
	for f in ["--autotest", "--worldshots", "--uishots", "--shots", "--shot"]:
		for x in a:
			if x == f or String(x).begins_with(f + "="):
				return true
	return false


func _apply(key: String) -> void:
	var v = values.get(key)
	match key:
		"effects":         # the maps' own effects (torches, smoke...) follow /effect too
			var rm = Game.main.map.get("ro_map") if Game.main and Game.main.map else null
			if rm and is_instance_valid(rm):
				if rm.has_node("MapEffects"):
					(rm.get_node("MapEffects") as Node3D).visible = bool(v)
				elif bool(v):
					MapEffects.build(rm)
		"fullscreen":
			# tests and capture runs are always windowed (owner); the game itself opens fullscreen
			if "--fullscreen" in OS.get_cmdline_args():
				v = true          # the patcher's "Fullscreen" box
			if is_test_run():
				v = false
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if v else DisplayServer.WINDOW_MODE_WINDOWED)
		"vsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v else DisplayServer.VSYNC_DISABLED)
		"fps_cap":
			Engine.max_fps = int(v)
		"msaa":
			# 4: 2x MSAA with SMAA over it (owner 2026-11-14, "cheaper anti-aliasing"): the edges of 4x
			# for about the cost of 2x. SMAA smooths what MSAA never touches (texture and alpha edges).
			get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X, Viewport.MSAA_2X][clampi(int(v), 0, 4)]
			get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if int(v) == 0 else (Viewport.SCREEN_SPACE_AA_SMAA if int(v) == 4 else Viewport.SCREEN_SPACE_AA_DISABLED)
		"render_scale", "auto_resolution":
			_apply_render_scale()
		"shadows":
			RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][clampi(int(v), 0, 2)], true)
		"ui_skin", "ui_accent", "ui_opacity":
			UITheme.refresh()
		"cinematic":
			CinemaFilter.sync(get_tree(), bool(v))
		"language":
			I18n.apply(String(v))
		"ssao", "ssil":
			if Game.main and Game.main.map and Game.main.map.env:
				Game.main.map.env.set(key + "_enabled", bool(v))
		"vol_master", "vol_bgm", "vol_sfx", "mute", "bgm_on", "sfx_on":
			_apply_audio()
		"ui_scale":
			get_tree().root.content_scale_factor = clampf(float(v), 0.75, 1.5)
		"rate_base_exp", "rate_job_exp", "rate_quest_exp", "rate_item", "rate_equip", "rate_card", "rate_mob_count":
			Game.sync_rates()
		"aspd_cap", "stat_cap":
			if Game.in_world:
				PlayerData.recalc()
				PlayerData.changed.emit()
		_:
			if key.begins_with("cursor_"):
				Cursors.rebuild()


func _setup_buses() -> void:
	for bus in ["BGM", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")


func _apply_audio() -> void:
	var master: float = 0.0 if bool(values.mute) else float(values.vol_master)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, master)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("BGM"), linear_to_db(maxf(0.0001, float(values.vol_bgm))))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(0.0001, float(values.vol_sfx))))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("BGM"), not bool(get_value("bgm_on")))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), not bool(get_value("sfx_on")))
