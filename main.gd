extends Node
## Root of the game: login -> character select -> world. Owns the in-world UI, the
## player, mercenaries and the current map; saves the character on map change, every
## 30 s, on logout and on quit.

var ui: UIRoot
var player: Player
var nav: NavGuide
var map: MapBase
var mercenaries: Array = []
var _screen: Node
var _backdrop: Node3D
var _backdrop_cam: Camera3D
var _loading := false
var _announce: AnnounceBalloons
var _backdrop_focus := Vector3.ZERO


func _ready() -> void:
	Game.main = self
	add_child(PostFX.new())
	if "--autotest" in OS.get_cmdline_user_args():
		_autotest_boot()
		return
	if "--worldshots" in OS.get_cmdline_user_args():
		_autotest_boot("res://scripts/dev/world_shots.gd")
		return
	if "--from-patcher" in OS.get_cmdline_user_args():
		# started by the standalone patcher (patcher/): files already checked, straight to login
		show_login()
		if "--logintime" in OS.get_cmdline_user_args():     # dev: login / character select timings
			add_child(load("res://scripts/dev/login_timing.gd").new())
		if "--loginshot" in OS.get_cmdline_user_args():     # dev: the login screen after it settles
			var a := OS.get_cmdline_user_args()
			_login_shot(a[a.find("--loginshot") + 1] if a.find("--loginshot") + 1 < a.size() else "user://loginshot")
		return
	var pw := PatcherWindow.new()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	layer.add_child(pw)
	pw.start.connect(func(): layer.queue_free())
	show_login()
	if "--uishots" in OS.get_cmdline_user_args():
		add_child(load("res://scripts/dev/ui_shots.gd").new())


# ------------------------------------------------------------------ menus

func _login_shot(path: String) -> void:
	for t in [4.0, 10.0]:
		await get_tree().create_timer(t if t == 4.0 else 6.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path + "_%d.png" % int(t))
	get_tree().quit()


func _show_backdrop() -> void:
	if _backdrop:
		return
	# the scenic city cuts (LoginCinema, owner 2026-10-22), behind the login / character screens;
	# a live map only when the stills haven't been rendered yet
	if DirAccess.dir_exists_absolute("res://assets/ui/login") and ResourceLoader.exists("res://assets/ui/login/prontera_sunset.png"):
		_backdrop = Node3D.new()
		add_child(_backdrop)
		var layer := CanvasLayer.new()
		layer.layer = -1
		layer.add_child(LoginCinema.new())
		_backdrop.add_child(layer)
		return
	_backdrop = Node3D.new()
	add_child(_backdrop)
	var m := WorldMap.new("prontera")
	_backdrop.add_child(m)
	await m.build()
	_backdrop_focus = m.cell_center(Vector2i(156, 197))
	# the city's people are there from the first frame, already on their way somewhere
	Population.populate(m)
	_backdrop_cam = Camera3D.new()
	_backdrop_cam.fov = 50
	_backdrop.add_child(_backdrop_cam)
	_backdrop_cam.make_current()


func _process(_delta: float) -> void:
	if _backdrop_cam and is_instance_valid(_backdrop_cam):
		# a slow orbit high over the fountain plaza, inside its open square (a wider, lower one
		# passed through the rooftops): the live city with its people walking by, day or night
		var t := Time.get_ticks_msec() / 1000.0 * 0.04
		_backdrop_cam.global_position = _backdrop_focus + Vector3(sin(t) * 19.0, 17.0, cos(t) * 19.0)
		_backdrop_cam.look_at(_backdrop_focus + Vector3(0, 1.5, 0))


func _clear_screen() -> void:
	if _screen:
		_screen.queue_free()
		_screen = null


func show_login() -> void:
	Sound.play_title_music()
	_show_backdrop()
	_clear_screen()
	var layer := CanvasLayer.new()
	var s := LoginScreen.new()
	layer.add_child(s)
	add_child(layer)
	_screen = layer
	s.logged_in.connect(show_char_select)


func show_char_select() -> void:
	_show_backdrop()
	_clear_screen()
	var layer := CanvasLayer.new()
	var s := CharSelect.new()
	layer.add_child(s)
	add_child(layer)
	_screen = layer
	s.character_chosen.connect(enter_world)
	s.logout_requested.connect(func():
		Account.logout()
		show_login())


# ------------------------------------------------------------------ world

func enter_world(slot: int) -> void:
	if not Account.load_character(slot):
		return
	_clear_screen()
	if _backdrop:
		_backdrop.queue_free()
		_backdrop = null
		_backdrop_cam = null
	ui = UIRoot.new()
	add_child(ui)
	player = Player.new()
	add_child(player)
	ui.hud.connect_player(player)
	nav = NavGuide.new()
	add_child(nav)
	_build_announce()
	if not PlayerData.leveled_up.is_connected(_on_level_up):
		PlayerData.leveled_up.connect(_on_level_up)
	var loc: Dictionary = _read_location(slot)
	var p: Array = loc.get("pos", [])
	var where := String(loc.get("map", ""))
	if int(loc.get("wv", 1)) < PlayerData.WORLD_VERSION or not WorldMap.exists(where):
		# Saved before the full world existed (or a brand-new character): start at the save point.
		var sp: Dictionary = PlayerData.save_point
		await load_map(String(sp.map), "cell:%d,%d" % [int(sp.cell[0]), int(sp.cell[1])])
	else:
		await load_map(where, "center", Vector3(p[0], p[1], p[2]) if p.size() == 3 else Vector3.INF)
	Game.in_world = true
	if PlayerData.mounted:
		player.toggle_mount()
	spawn_mercenaries()
	Game.message("Welcome, %s! (Cosmos tokens: %d)" % [PlayerData.char_name, Account.tokens()], Game.COLOR_GOOD)
	if Mail.unread() > 0:
		Game.message("✉ You have %d unread letter%s (Alt+M)." % [Mail.unread(), "" if Mail.unread() == 1 else "s"], Game.COLOR_GOOD)
	Game.message("Alt+E inventory · Alt+Q equipment · Alt+A status · Alt+S skills · Alt+R mercenaries · Alt+N navigation · Enter to chat · /h · @help")


func _read_location(slot: int) -> Dictionary:
	var path := "%s/char_%d.json" % [Account._dir(Account.username), slot]
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d.get("location", {}) if typeof(d) == TYPE_DICTIONARY else {}


func save_character() -> void:
	if not Game.in_world or player == null:
		return
	var pos := player.global_position
	# (the look the game shows, for the character selection screen: owner 2026-12-02, "make the character selection
	# screen always display updated clothing colors and hairstyles etc"; a test's job stand-in is not saved)
	var lk := player.net_look()
	if player.look_job_override != "" and not lk.has("form"):
		lk["job"] = PlayerData.job
	Account.save_character({"map": Game.current_map_id, "pos": [pos.x, pos.y, pos.z], "wv": PlayerData.WORLD_VERSION}, lk)


func leave_world(to: String) -> void:
	Trade.quit()                 # an open trade is off: its goods are back in the bag before the save
	save_character()
	Net.leave()
	Settings.flush()
	Game.in_world = false
	for m in mercenaries:
		m.queue_free()
	mercenaries.clear()
	if map:
		map.queue_free()
		map = null
	if nav:
		nav.queue_free()
		nav = null
	if player:
		player.queue_free()
		player = null
	if ui:
		ui.queue_free()
		ui = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Account.leave_character()
	if to == "login":
		Account.logout()
		show_login()
	else:
		show_char_select()


func load_map(map_id: String, spawn_id: String, at := Vector3.INF) -> void:
	if _loading:
		return
	if not WorldMap.exists(map_id):
		Game.message("That place isn't part of this world (%s)." % map_id, Game.COLOR_WARN)
		return
	_loading = true
	var first := map == null
	# RO's loading screen (owner 2026-10-27), from here until the new map stands: the old map goes
	# behind it, the build reports its stages to its bar
	LoadingScreen.show_for(get_tree(), WorldMap.display_name(map_id).split(",")[0])
	await get_tree().process_frame
	await get_tree().process_frame
	if not first:
		ui.close_all()
		map.queue_free()
		map = null
	player.target = null
	player.reset_orders()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	map = WorldMap.new(map_id)
	map.name = map_id
	add_child(map)
	await (map as WorldMap).build(LoadingScreen.progress)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var wm := map as WorldMap
	var pos: Vector3
	var yaw := player.camera_yaw()
	# every arrival on open ground (owner 2026-12-01: "avoid teleporting player to unwalkable spots"): a shut cell or a
	# walled-in pocket gives way to the nearest cell you can walk from (WorldMap.nearest_open)
	if at != Vector3.INF:
		var ac := wm.cell_at(at)
		var land := wm.nearest_open(ac)
		pos = wm.cell_center(land)
		if land == ac:                           # (the very spot, when it is open ground; before, the spot always)
			pos.x = at.x
			pos.z = at.z
	elif spawn_id == "pvp":                  # a PvP room: anywhere in it (rAthena warps to 0,0)
		pos = Pvp.player_spot(wm)
	elif spawn_id.begins_with("cell:"):
		var xy := spawn_id.substr(5).split(",")
		pos = wm.cell_center(wm.nearest_open(Vector2i(int(xy[0]), int(xy[1]))))
	else:
		var spawn: Dictionary = map.spawns.get(spawn_id, map.spawns.get("go", map.spawns.get("center")))
		pos = spawn.pos
		var sc := wm.cell_at(pos)
		if not wm.is_open(sc):
			pos = wm.cell_center(wm.nearest_open(sc))
	player.global_position = pos + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	player.set_camera_yaw(yaw)
	player.set_indoor_camera(String(wm.info.get("type", "")) == "interior")
	player.snap_camera()
	player.process_mode = Node.PROCESS_MODE_INHERIT
	Game.current_map_id = map_id
	Sound.play_map_music(map_id)
	if not first:
		Sound.play("warp", 0.0)
	bring_mercenaries()
	ui.hud.minimap.render_map(map)
	if Account.username != "":
		Account.see_map(map_id)
	if WorldMap.is_city(map_id) and PlayerData.visit_city(map_id):
		var place := WorldMap.display_name(map_id).split(",")[0]
		ui.hud.popups.show_discovery(place, tr("Every character of your account can now reach it by Kafra and the Warper."))
		Game.message("You can now travel to %s with Kafra teleports, the Warper or @go." % place, Game.COLOR_GOOD)
	save_character()
	Net.on_map_loaded()            # friends online: their bodies on this map, where this player is
	await LoadingScreen.finish(get_tree())
	Game.message("— %s —" % map.map_name)
	Quests.on_map_loaded(map_id)
	_loading = false
	Tutorial.show_if_due(ui, map_id)        # the account's first visit to the Training Grounds: the quick tour


# ------------------------------------------------------------------ mercenaries / party

func spawn_mercenaries() -> void:
	for m in mercenaries:
		m.queue_free()
	mercenaries.clear()
	var allowed := Mercenary.slots_for_level(PlayerData.base_level)
	var i := 0
	var classes: Array = PlayerData.mercenaries.slice(0, allowed)
	for cls in PlayerData.scroll_mercs:          # mercenary scrolls: on top of the hired ones
		if not classes.has(cls):
			classes.append(cls)
	for cls in classes:
		if not Mercenary.CLASSES.has(cls):
			continue
		var m := Mercenary.new()
		m.setup(cls, i)
		add_child(m)
		m.global_position = player.global_position + Vector3(randf_range(-2, 2), 0.3, randf_range(-2, 2))
		m.reset_physics_interpolation()
		mercenaries.append(m)
		i += 1
	if ui:
		ui.mercs.refresh()


## Everyone with you set down at once on the free walkable cells closest round you: the mercenaries and the
## party's bots on this map (owner 2026-11-30: "giant fly wing is not teleporting bots and companions along with
## player", "NEVER let bots fall into limbo, they shall be teleported all together instead, tightly closed in the
## usable titles around player"). After any teleport of yours (wings, Teleport, @commands) and on arrival.
func bring_mercenaries() -> void:
	gather_party()


func gather_party() -> void:
	if player == null or map == null:
		return
	var units: Array = []
	for m in mercenaries:
		if is_instance_valid(m) and m.is_inside_tree():
			units.append(m)
	for b in Party.bots_here():
		if (b as PopBot).is_alive():
			units.append(b)
	var spots := free_spots_near(player.global_position, units.size())
	for i in units.size():
		set_down(units[i], spots[i])


## `n` ground points on walkable cells round `at`, nearest first (never the cell `at` stands on unless there is
## nothing else); the ones further out when the close ones run out.
func free_spots_near(at: Vector3, n: int, skip: Array = [], from_r := 1) -> Array:
	var out: Array = []
	var wm := map as WorldMap
	if wm == null:
		for i in n:
			out.append(at)
		return out
	var c0 := wm.cell_at(at)
	var cells: Array = []
	for r in range(from_r, 8):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var c := c0 + Vector2i(dx, dy)
				if wm.is_walkable(c) and not skip.has(c):
					cells.append(c)
		if cells.size() >= n:
			break
	cells.sort_custom(func(a, b): return Vector2(a - c0).length() < Vector2(b - c0).length())
	for i in n:
		out.append(wm.cell_center(cells[i]) if i < cells.size() else wm.cell_center(wm.nearest_walkable(c0)))
	return out


## One companion put down on a ground point: no fall, no old path, no leftover speed.
func set_down(u: Node3D, at: Vector3) -> void:
	u.global_position = at + Vector3(0, 0.05, 0)
	if "velocity" in u:
		u.set("velocity", Vector3.ZERO)
	if u is PopBot:
		(u as PopBot).after_teleport()
	u.reset_physics_interpolation()


func rescale_mercenaries() -> void:
	for m in mercenaries:
		m.rescale()


func party_members() -> Array:
	var out: Array = [player]
	for m in mercenaries:
		if m.is_alive():
			out.append(m)
	for f in Net.party_friends_here():       # friends online in the party, within a screen
		if (f as Node3D).global_position.distance_to(player.global_position) < 18.0:
			out.append(f)
	for b in Party.bots_here():              # the party's bots (owner 2026-11-17: they buff each other)
		if (b as PopBot).is_alive() and (b as Node3D).global_position.distance_to(player.global_position) < 18.0:
			out.append(b)
	return out


## The party's fallen within a screen (Resurrection, the Yggdrasil Leaves): you, mercenaries, bots, friends.
func party_fallen() -> Array:
	var out: Array = []
	if player and player.dead:
		out.append(player)
	for m in mercenaries:
		if is_instance_valid(m) and m.get("dead") == true:
			out.append(m)
	for b in Party.bots_here():
		if not (b as PopBot).is_alive() and (b as Node3D).global_position.distance_to(player.global_position) < 18.0:
			out.append(b)
	for f in Net.party_friends_here():
		if not (f as RemotePlayer).is_alive() and (f as Node3D).global_position.distance_to(player.global_position) < 18.0:
			out.append(f)
	return out


func _on_level_up(kind: String) -> void:
	if player == null:
		return
	Net.share_event(kind)                # friends online see the angel / the job banner over this character
	# the original RO effects and sounds: the golden angel for base levels, JOB LEVEL UP for job
	if StrEffect.play("angel" if kind == "base" else "joblvup", player, "levelup.wav" if kind == "base" else "st_job_level_up.wav") == null:
		Fx.sparkle(map, player.global_position, Color(1.0, 0.95, 0.5), 1.6)
		Sound.play("levelup", 0.0)
	if kind == "base":
		Game.message("Base level up! You are now level %d." % PlayerData.base_level, Game.COLOR_EXP)
		CosmicDimension.on_base_level(PlayerData.base_level)       # 99: the Cosmic Quest calls
		rescale_mercenaries()
		var slots := Mercenary.slots_for_level(PlayerData.base_level)
		if slots > Mercenary.slots_for_level(PlayerData.base_level - 1):
			Game.message("You can now lead %d mercenar%s! Visit the Mercenary Captain in central Prontera." % [slots, "y" if slots == 1 else "ies"], Game.COLOR_GOOD)
	else:
		Game.message("Job level up! You are now job level %d." % PlayerData.job_level, Game.COLOR_EXP)


const KillCounter := preload("res://scripts/ui/kill_counter.gd")
var kill_counter: Control          ## an instance's kills, across the top of the screen


func _build_announce() -> void:
	kill_counter = KillCounter.new()
	ui.root.add_child(kill_counter)
	_announce = AnnounceBalloons.new()
	ui.root.add_child(_announce)


## A big message across the top of the screen, in a balloon (scripts/ui/announce_balloons.gd);
## `icon`: megaphone (default), castle, map, star, swords, moon.
func announce(text: String, color: Color, icon := "") -> void:
	if _announce and is_instance_valid(_announce):
		_announce.push(text, color, icon)


# ------------------------------------------------------------------ automated tests

func _autotest_boot(script := "res://scripts/dev/autotest.gd") -> void:
	# on the tests' own account (Account.TEST_USER): never the one the owner plays on
	var err := Account.login_for_tests()
	if err != "" or Account.username != Account.TEST_USER:
		push_error("tests can't log into their own account: %s" % err)
		get_tree().quit(1)
		return
	# (a second game joining the first, the two-game tests: its own slot and name, as no two characters share one)
	var guest: bool = Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--join="))
	var slot := Account.MAX_CHARS - (2 if guest else 1)
	Account.delete_character(slot)
	Account.create_character(slot, {"name": "Autotest Guest" if guest else "Autotest", "gender": "M", "hair_style": "spiky", "hair_color": 3,
		"stats": {"str": 9, "int": 1, "agi": 7, "luk": 3, "vit": 5, "dex": 5}})
	await enter_world(slot)
	add_child(load(script).new())
