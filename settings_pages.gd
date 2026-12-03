class_name SettingsPages
## The settings window's game-rules and data pages, after Ragnarok Offline's settings window
## (owner 2026-10-21: "add these settings functions to the remake, while respecting pertinent
## differences between projects"). The remake runs on this computer only, pre-renewal only, with
## its own client, so the app's era, client text / packet version, server start / stop,
## multiplayer and internet sharing, online mod catalog, updates and AI agent have no counterpart
## here; everything else does:
##   General     world clock (cycle or real time, time zone), diagnostics, repair
##   Rates       EXP, drops, monster population, ASPD / stat caps, zeny, Kafra, arrows, Teleport
##   Population  fake players by kind of map, the limit, mercenaries (the companions), their loot
##   Accounts    the local accounts, who may create one, character deletion delay
##   Save data   back up / restore characters & accounts and settings & mods
##   Mods        the patcher's mods: on / off, add, open the folder, restart to apply
##   Tools       the map customizer / editor and the viewers, each in its own window

const UTC_OFFSETS := ["-12", "-11", "-10", "-9", "-8", "-7", "-6", "-5", "-4", "-3", "-2", "-1", "+0", "+1", "+2", "+3",
	"+4", "+5", "+5.5", "+6", "+7", "+8", "+9", "+9.5", "+10", "+11", "+12", "+13", "+14"]


static func _status() -> Label:
	var l := GameWindow.label("", true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 660
	l.visible = false                 # shown with its first message
	return l


static func _buttons(pairs: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for p in pairs:
		var b := GameWindow.button(String(p[0]), p[1])
		row.add_child(b)
	return row


static func _say(l: Label, text: String, bad := false) -> void:
	l.text = text
	l.visible = text != ""
	if bad:
		l.add_theme_color_override("font_color", Color(0.85, 0.3, 0.25))
	else:
		l.remove_theme_color_override("font_color")


# ------------------------------------------------------------------ General

static func general(win: SettingsWindow) -> VBoxContainer:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var here := "This computer (UTC%s%s)" % ["+" if bias >= 0 else "-", _hours(absi(bias))]
	var zones: Array = [[here, ""]]
	for o in UTC_OFFSETS:
		zones.append(["UTC" + o, o])
	var v := win._page([
		["header", "World clock"],
		["option", "Day and night follow", "clock_mode", [["The game's 30-minute cycle", "cycle"], ["The real time of day", "real"]]],
		["option", "Time zone", "clock_utc", zones],
		["option", "Seasons", "season_mode", [["A new season every day", "daily"], ["A new season every week", "weekly"],
			["The real calendar (north of the equator)", "north"], ["The real calendar (south of the equator)", "south"],
			["Always spring", "spring"], ["Always summer", "summer"], ["Always fall", "fall"], ["Always winter", "winter"], ["Off", "off"]]],
		["check", "Weather (rain, storms, snow; works with or without seasons)", "weather"],
		["note", "Two separate things, each with its own switch. Seasons turn the land: spring, summer, fall and winter in that order, each with its own light and colours (winter's snow lies on the ground); deserts stay dry, the tropics never freeze, Lutie is always winter. Weather is the sky: rain, storms, snow, fog, what falls and blows. Each works without the other: with Seasons off the land keeps its own colours and the weather still comes and goes; with Weather off the sky stays clear and the seasons still turn. With both on the weather takes after the season (petals in spring, snow in winter). Dungeons and interiors have neither. The minimap shows what is on; /weather switches the weather from the chat."],
		["note", "The clock the world keeps. The 30-minute cycle gives you a whole day and night in half an hour of play. Real time follows this computer's clock, or the time zone you pick: day at noon, night at midnight. @time shows it. Day / night can be switched off in Graphics."],
	])
	v.add_child(SettingsWindow.header("Diagnostics"))
	var status := _status()
	v.add_child(_buttons([
		["Copy diagnostics", func():
			DisplayServer.clipboard_set(diagnostics())
			_say(status, "Copied: versions, this computer's graphics, your non-default settings and the mods loaded. Paste it into a report.")],
		["Repair & restart", func():
			_flush_game()
			repair()
			SaveBackup.restart_game(win.get_tree())],
		["Open data folder", func(): OS.shell_open(ProjectSettings.globalize_path("user://"))],
	]))
	v.add_child(status)
	v.add_child(win._page([["note", "Repair restarts the game and clears what it rebuilds by itself: the patched-data cache (mods are packed into it at every start) and the saved window positions. Characters, accounts, settings and mods stay as they are. Open data folder shows where all of it is kept."]]))
	v.add_child(GameWindow.label("RO Remake · pre-renewal · Godot %s · %s" % [Engine.get_version_info().string, OS.get_name()], true))
	return v


static func _hours(minutes: int) -> String:
	return "%d" % (minutes / 60) if minutes % 60 == 0 else "%d:%02d" % [minutes / 60, minutes % 60]


## A report to paste: versions, the graphics, non-default settings, patches and their errors.
static func diagnostics() -> String:
	var lines := PackedStringArray()
	lines.append("RO Remake diagnostics — %s" % Time.get_datetime_string_from_system())
	lines.append("Godot %s · %s %s · %s" % [Engine.get_version_info().string, OS.get_name(), OS.get_version(), OS.get_processor_name()])
	lines.append("GPU %s (%s) · renderer %s · screen %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor(),
		RenderingServer.get_current_rendering_method(), DisplayServer.screen_get_size()])
	lines.append("data: %s" % ProjectSettings.globalize_path("user://"))
	var changed := PackedStringArray()
	for k in Settings.DEFAULTS:
		if k in ["hud_layout", "window_pos"]:
			continue
		if str(Settings.get_value(k)) != str(Settings.DEFAULTS[k]):
			changed.append("%s=%s" % [k, Settings.get_value(k)])
	lines.append("settings changed: %s" % (", ".join(changed) if not changed.is_empty() else "none"))
	lines.append("accounts: %d · in world: %s · map: %s" % [Account.list_accounts().size(), Game.in_world, Game.current_map_id])
	for a in Patcher.applied:
		lines.append("patch %s (%s) %s" % [a.name, a.kind, a.get("note", "")])
	for e in Patcher.errors:
		lines.append("patch error: %s" % e)
	return "\n".join(lines)


## Forgets the window positions and has the patcher clear its cache at the next start (the
## packs in it are mounted while the game runs).
static func repair() -> void:
	Settings.set_value("window_pos", {})
	Settings.flush()
	var f := FileAccess.open(Patcher.REPAIR_FLAG, FileAccess.WRITE)
	if f:
		f.store_string(Time.get_datetime_string_from_system())
		f.close()


# ------------------------------------------------------------------ Rates

static func rates(win: SettingsWindow) -> VBoxContainer:
	return win._page([
		["slider", "Base EXP", "rate_base_exp", 0.5, 50.0, 0.5, "%.1fx"],
		["slider", "Job EXP", "rate_job_exp", 0.5, 50.0, 0.5, "%.1fx"],
		["slider", "Quest EXP", "rate_quest_exp", 0.5, 50.0, 0.5, "%.1fx"],
		["slider", "Item drops", "rate_item", 0.5, 50.0, 0.5, "%.1fx"],
		["slider", "Equipment drops", "rate_equip", 0.5, 50.0, 0.5, "%.1fx"],
		["slider", "Card drops", "rate_card", 0.5, 50.0, 0.5, "%.1fx"],
		["note", "Any EXP rate above 1x also lifts the one-level-per-kill cap, which otherwise discards everything a kill gives beyond the level it fills (rAthena's official rule). Quest EXP is what scripts give: EXP manuals, quest and instance rewards."],
		["slider", "Monster population", "rate_mob_count", 1.0, 10.0, 0.25, "%.2fx"],
		["note", "Multiplies the counts in each map's spawn table: 2x is twice as many monsters. Spawns of a single monster are left alone, so MVPs and bosses stay unique. It stops at 10x, as every extra monster costs frames. It's read when a map loads: the next map you enter."],
		["spin", "Attack speed cap", "aspd_cap", 190, 199, 1],
		["spin", "Stat cap", "stat_cap", 99, 32767, 1],
		["note", "Both raise only. Attack speed is 190 by default and 199 the ceiling: a small number, but it's the whole gap between fast and instant. Stat cap is 99 by default; baby classes (80) are lifted with it once it's raised."],
		["check", "Monsters drop Zeny (amount scales with level)", "zeny_drops"],
		["check", "Free Kafra services (warps and storage at no cost)", "free_kafra"],
		["check", "Unlimited arrows (ammo is never used up)", "unlimited_ammo"],
		["check", "Instant Teleport Lv 1 (no Random / Cancel menu)", "instant_teleport"],
		["note", "Rates apply at once: there's no server to restart here, they're the game's own. @rates shows them."],
	])


# ------------------------------------------------------------------ Population

static func population(win: SettingsWindow) -> VBoxContainer:
	return win._page([
		["check", "Fake players (fills the world with AI characters)", "population"],
		["slider", "How busy", "population_density", 25, 300, 25, "%d%%"],
		["slider", "In towns", "population_town_pct", 0, 100, 5, "%d%%"],
		["slider", "In fields", "population_field_pct", 0, 100, 5, "%d%%"],
		["slider", "In dungeons", "population_dungeon_pct", 0, 100, 5, "%d%%"],
		["slider", "Limit (on one map)", "population_max", 5, 150, 5, "%d"],
		["slider", "Vending stalls per city", "population_vendors", 0, 40, 1, "%d"],
		["slider", "Buying stalls per city", "population_buyers", 0, 40, 1, "%d"],
		["note", "They walk, fight, sit, open chat rooms and vending stalls, and never touch your characters or your save. How busy scales the usual crowd (15 on a map); towns, fields and dungeons each take a share of it: 100% is all of it, 0% leaves those maps empty (towns at 0% have no stalls either). Limit is a ceiling for any one map. Changes show on the next map you enter."],
		["header", "Companions (mercenaries)"],
		["slider", "Party invitations", "merc_limit", 4, 11, 1, "%d"],
		["option", "Companions", "merc_hire", [["Free, at the Mercenary Guild", "guild"], ["Free choice, from the Mercenaries window too", "free"],
			["Hired, from the Mercenaries window", "panel"], ["Hired, at the Mercenary Guild", "npc"]]],
		["spin", "Fee per level (zeny)", "merc_fee_zeny", 0, 1000000, 100],
		["text", "Fee item (item name, e.g. Red_Potion)", "merc_fee_item", "none"],
		["spin", "Fee item amount", "merc_fee_item_amount", 0, 30000, 1],
		["note", "Party invitations is how many mercenaries you can lead once you've reached Base Lv 90 (fewer below, as before). Hired makes them something you pay for: the fee per your Base Lv and/or the item, from the Mercenaries window (Alt+R) or at the Guild in Prontera. Mercenaries come with their class's own weapon and skills, so the app's weapon rules, companion bags, roaming and unequipped start have no counterpart here."],
		["header", "Loot"],
		["check", "Fake players loot (they pick up what their kills drop)", "pop_loot"],
		["slider", "Picks up common drops", "pop_loot_common", 0, 100, 5, "%d%%"],
		["slider", "Rare from (drop chance)", "pop_loot_rare_rate", 0.0, 5.0, 0.05, "%.2f%%"],
		["slider", "Picks up rare drops", "pop_loot_rare", 50, 100, 1, "%d%%"],
		["slider", "Forgets after a fight", "pop_loot_forget", 0, 100, 5, "%d%%"],
		["slider", "Rare mid-fight above (HP)", "pop_loot_hp_abort", 0, 90, 5, "%d%%"],
		["slider", "Gives up after", "pop_loot_timeout", 5, 60, 5, "%d s"],
		["slider", "Looks around", "pop_loot_radius", 3, 20, 1, "%d cells"],
		["note", "Without this, fake players leave every drop on the ground. With it they walk over and pick up what their own kills dropped, deciding once per drop: Picks up common drops is how often they bother with an ordinary one; a drop is rare when it's a card or the monster drops it at most as often as Rare from, and those they want Picks up rare drops of the time. Rare drops are fetched straight away, even while being hit, as long as their HP is above Rare mid-fight; the rest wait until nothing is attacking them, and when the fight is over they forget them with the Forgets chance. A drop not reached after Gives up after is left (rare ones get twice as long). Your mercenaries and party aren't affected: what they kill is yours to pick up."],
	])


# ------------------------------------------------------------------ Accounts

static func accounts(win: SettingsWindow) -> VBoxContainer:
	var v := win._page([
		["note", "The accounts on this computer. Each has its own characters (up to 9) and shared storage."],
		["option", "New account creation", "account_creation", [["Anyone, at the login screen", "anyone"], ["Only here, through Settings", "settings"]]],
		["note", "Only through Settings hides Create a new account on the login screen; existing accounts keep working."],
	])
	var list := OptionButton.new()
	var info := GameWindow.label("", true)
	var users: Array = []
	var fill := func():
		list.clear()
		users.clear()                 # in place: the lambdas share this array
		users.append_array(Account.list_accounts())
		for a in users:
			list.add_item(String(a.user) + ("  (disabled)" if a.disabled else "") + ("  (logged in)" if a.user == Account.username else ""))
	var describe := func(i: int):
		if i < 0 or i >= users.size():
			info.text = ""
			return
		var a: Dictionary = users[i]
		info.text = "%d character%s · created %s%s" % [a.chars, "" if a.chars == 1 else "s", String(a.created).replace("T", " "), " · disabled" if a.disabled else ""]
	fill.call()
	list.item_selected.connect(func(i): describe.call(i))
	var keep := maxi(0, users.map(func(a): return a.user).find(Account.username))
	if not users.is_empty():
		list.select(keep)
		describe.call(keep)
	var row := HBoxContainer.new()
	var l := GameWindow.label("Account")
	l.custom_minimum_size.x = 280
	row.add_child(l)
	row.add_child(list)
	v.add_child(row)
	v.add_child(info)
	var pw := _secret_row(v, "New password")
	var pw2 := _secret_row(v, "Confirm password")
	var status := _status()
	var selected := func() -> String:
		return String(users[list.selected].user) if list.selected >= 0 and list.selected < users.size() else ""
	v.add_child(_buttons([
		["Change password", func():
			var err := Account.set_password(selected.call(), pw.text, pw2.text)
			_say(status, err if err != "" else "Password changed for %s." % selected.call(), err != "")
			if err == "":
				pw.text = ""
				pw2.text = ""],
		["Disable account", func():
			var err := Account.set_disabled(selected.call(), true)
			_say(status, err if err != "" else "%s can't log in now; its characters stay." % selected.call(), err != "")
			var i := list.selected
			fill.call()
			list.select(i)
			describe.call(i)],
		["Enable account", func():
			var err := Account.set_disabled(selected.call(), false)
			_say(status, err if err != "" else "%s can log in again." % selected.call(), err != "")
			var i := list.selected
			fill.call()
			list.select(i)
			describe.call(i)],
	]))
	v.add_child(win._page([["note", "Passwords need at least 4 characters. A new password also forgets that account's \"Remember me\"."]]))
	v.add_child(win._page([
		["option", "Character deletion", "char_delete_delay", [["As soon as you confirm", "now"], ["A day after it is requested", "day"]]],
		["note", "A day after: Delete on the character screen starts a 24-hour countdown on the slot (Delete again cancels it), and only the Delete after the countdown removes the character. A safety net against deleting the wrong one."],
	]))
	v.add_child(SettingsWindow.header("New account"))
	var new_row := HBoxContainer.new()
	var nl := GameWindow.label("User name (uses the password above)")
	nl.custom_minimum_size.x = 280
	new_row.add_child(nl)
	var new_user := LineEdit.new()
	new_user.custom_minimum_size.x = 200
	new_row.add_child(new_user)
	new_row.add_child(GameWindow.button("Create account", func():
		var err := Account.create_account(new_user.text, pw.text, pw2.text)
		_say(status, err if err != "" else "Account %s created." % new_user.text.strip_edges().to_lower(), err != "")
		if err == "":
			new_user.text = ""
			fill.call()))
	v.add_child(new_row)
	v.add_child(status)
	return v


static func _secret_row(v: VBoxContainer, text: String) -> LineEdit:
	var row := HBoxContainer.new()
	var l := GameWindow.label(text)
	l.custom_minimum_size.x = 280
	row.add_child(l)
	var e := LineEdit.new()
	e.secret = true
	e.custom_minimum_size.x = 200
	row.add_child(e)
	v.add_child(row)
	return e


# ------------------------------------------------------------------ Save data

static func save_data(win: SettingsWindow) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	var status := _status()
	var restore_box := VBoxContainer.new()
	restore_box.visible = false
	var picks: Dictionary = {}
	var chosen := [""]
	var pick_file := func(save: bool, parts: Array):
		var fd := FileDialog.new()
		fd.access = FileDialog.ACCESS_FILESYSTEM
		fd.file_mode = FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
		fd.filters = PackedStringArray(["*.zip ; Backups"])
		fd.use_native_dialog = true
		fd.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
		if save:
			fd.current_file = "ro-remake-%s-%s.zip" % ["everything" if parts.size() > 1 else String(parts[0]),
				Time.get_date_string_from_system()]
		win.add_child(fd)
		fd.file_selected.connect(func(path: String):
			if save:
				_flush_game()
				var err := SaveBackup.make(path, parts)
				_say(status, err if err != "" else "Saved %s." % path, err != "")
			else:
				_offer_restore(restore_box, picks, chosen, path, parts, status)
			fd.queue_free())
		fd.canceled.connect(fd.queue_free)
		fd.popup_centered(Vector2i(720, 480))
	v.add_child(win._page([["note", "Your characters, accounts, settings and mods live in the game's data folder. A backup is one .zip you can keep anywhere."]]))
	v.add_child(SettingsWindow.header("Characters & accounts"))
	v.add_child(_buttons([
		["Back up characters…", func(): pick_file.call(true, ["accounts"])],
		["Restore characters…", func(): pick_file.call(false, ["accounts"])],
		["Open data folder", func(): OS.shell_open(ProjectSettings.globalize_path("user://"))],
	]))
	v.add_child(SettingsWindow.header("Everything"))
	v.add_child(_buttons([
		["Back up everything…", func(): pick_file.call(true, ["accounts", "settings"])],
		["Restore everything…", func(): pick_file.call(false, ["accounts", "settings"])],
	]))
	v.add_child(restore_box)
	v.add_child(status)
	return v


## The restore choice: which parts of the backup to bring back.
static func _offer_restore(box: VBoxContainer, picks: Dictionary, chosen: Array, path: String, wanted: Array, status: Label) -> void:
	for c in box.get_children():
		c.queue_free()
	picks.clear()
	var have := SaveBackup.parts_in(path)
	if have.is_empty():
		_say(status, "%s isn't a RO Remake backup." % path.get_file(), true)
		box.visible = false
		return
	chosen[0] = path
	box.add_child(SettingsWindow.header("Restore %s" % path.get_file()))
	for part in SaveBackup.PARTS:
		var c := CheckBox.new()
		c.text = SaveBackup.PART_NAMES[part]
		c.disabled = not have.has(part)
		c.button_pressed = have.has(part) and wanted.has(part)
		picks[part] = c
		box.add_child(c)
	var n := GameWindow.label("What you leave unticked stays as it is now. Everything as it is now is saved first, and you'll be shown where. The game then restarts to load what was restored.", true)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD
	n.custom_minimum_size.x = 660
	box.add_child(n)
	box.add_child(_buttons([
		["Cancel", func(): box.visible = false],
		["Restore selected", func():
			var parts: Array = picks.keys().filter(func(k): return (picks[k] as CheckBox).button_pressed)
			if parts.is_empty():
				_say(status, "Tick what to restore.", true)
				return
			_flush_game()
			var r := SaveBackup.restore(String(chosen[0]), parts)
			if String(r[0]) != "":
				_say(status, String(r[0]), true)
				return
			_say(status, "Restored. What was there before is in %s. Restarting…" % ProjectSettings.globalize_path(String(r[1])))
			box.visible = false
			SaveBackup.restart_game.call_deferred(box.get_tree())],
	]))
	box.visible = true
	_say(status, "")


## What's in play is on disk before a backup or restore.
static func _flush_game() -> void:
	if Game.in_world:
		Game.save_game()
	elif Account.is_logged_in():
		Account.save_account()
	Settings.flush()


# ------------------------------------------------------------------ Mods

static func mods(win: SettingsWindow) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.add_child(win._page([["note", "A mod is a folder (loose files mirroring the game's own, *.merge.json tables, an optional patch.json) or a .zip / .pck pack. Drop one in the mods folder, or add it here. The patcher loads them before any game data at start-up, so switches and new mods apply when the game restarts."]]))
	var status := _status()
	var changed := [false]
	var list := installed_rows(changed, status)
	v.add_child(list)
	var add_mod := func(dir_mode: bool):
		var fd := FileDialog.new()
		fd.access = FileDialog.ACCESS_FILESYSTEM
		fd.file_mode = FileDialog.FILE_MODE_OPEN_DIR if dir_mode else FileDialog.FILE_MODE_OPEN_FILE
		if not dir_mode:
			fd.filters = PackedStringArray(["*.zip, *.pck ; Mod packs"])
		fd.use_native_dialog = true
		win.add_child(fd)
		var done := func(path: String):
			var err := ModList.add(path)
			_say(status, err if err != "" else "Added %s. Restart to load it." % path.trim_suffix("/").get_file(), err != "")
			changed[0] = changed[0] or err == ""
			fd.queue_free()
		fd.dir_selected.connect(done)
		fd.file_selected.connect(done)
		fd.canceled.connect(fd.queue_free)
		fd.popup_centered(Vector2i(720, 480))
	v.add_child(_buttons([
		["Add mod from folder…", func(): add_mod.call(true)],
		["Add mod file…", func(): add_mod.call(false)],
		["Open mods folder", func():
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://mods"))
			OS.shell_open(ProjectSettings.globalize_path("user://mods"))],
		["Apply & restart", func():
			_flush_game()
			SaveBackup.restart_game(win.get_tree())],
	]))
	v.add_child(status)
	v.add_child(win._page([["note", "Ragnarok Offline's reviewed mod catalog, favourites and updates come from its online registry; the remake has no registry, so mods come from folders and files you add."]]))
	return v


## One row per mod: a switch for yours, the game's own patches listed as they are.
static func installed_rows(changed: Array, status: Label) -> VBoxContainer:
	var v := VBoxContainer.new()
	var mods := ModList.installed()
	if mods.is_empty():
		v.add_child(GameWindow.label("No mods installed.", true))
	for m in mods:
		var row := HBoxContainer.new()
		if bool(m.own):
			var c := CheckBox.new()
			c.button_pressed = bool(m.enabled)
			c.toggled.connect(func(on):
				ModList.set_enabled(String(m.dir), String(m.name), on)
				changed[0] = true
				_say(status, "Restart to apply (Apply & restart)."))
			row.add_child(c)
		else:
			row.add_child(GameWindow.label("  game  ", true))
		var t := GameWindow.label("%s%s" % [m.name, (" " + String(m.version)) if String(m.version) != "" else ""])
		t.custom_minimum_size.x = 260
		row.add_child(t)
		var d := GameWindow.label(("%s · %s" % [m.description, m.note]) if String(m.description) != "" else String(m.note), true)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD
		d.custom_minimum_size.x = 360
		row.add_child(d)
		v.add_child(row)
	return v


# ------------------------------------------------------------------ Tools

## owner 2026-10-22: "remove the monster and character viewer from settings, I just want the
## in-game item / monster / map DB for player to search stuff": the Game Database for players; the
## model / monster / dress-up viewers and the table editor (DatabaseWindow) are off the page.
const VIEWERS := [["Map editor", "res://scenes/dev/map_editor.tscn"]]


static func tools(win: SettingsWindow) -> VBoxContainer:
	# The Game Database is in the Esc menu while playing (owner 2026-11-11); on the title screen,
	# where there is no Esc menu, it stays here.
	var v := win._page([["note", "The Game Database (every item, monster and map: who drops what, where it lives, where a map leads) is in the Esc menu while you play."
		if Game.in_world else "Game Database: search every item, monster and map. An item shows who drops it, a monster its drops and where it lives, a map its monsters and where it leads."]])
	if not Game.in_world:
		v.add_child(GameWindow.button("Game Database", func(): open_game_db(win)))
	v.add_child(GameWindow.button("Patch notes", func(): PatchNotesWindow.open_in(win.get_parent())))
	v.add_child(win._page([["note", "Map tools: the Map Customizer works on the map you're on; the Map editor opens in its own window. Saved maps go to the patches folder and apply the next time the game starts."]]))
	var cust := GameWindow.button("Map Customizer (this map)", func():
		win.close()
		Game.main.ui.toggle_map_customizer())
	cust.disabled = not (Game.in_world and Game.main and Game.main.ui)
	v.add_child(cust)
	for t in VIEWERS:
		var path := String(t[1])
		var b := GameWindow.button(String(t[0]), func(): open_tool(path))
		b.disabled = not ResourceLoader.exists(path)
		v.add_child(b)
	return v


## The Game Database, next to the settings window (in game or on the title screen).
static func open_game_db(win: SettingsWindow) -> GameDbWindow:
	return open_game_db_in(win.get_parent())


## The Game Database among `parent`'s windows (the Esc menu opens it there).
static func open_game_db_in(parent: Node) -> GameDbWindow:
	var w: GameDbWindow = null
	for c in parent.get_children():
		if c is GameDbWindow:
			w = c
	if w == null:
		w = GameDbWindow.new()
		parent.add_child(w)
	w.open()
	w.move_to_front()
	return w


## The Database window, next to the settings window (in game or on the title screen).
static func open_database(win: SettingsWindow) -> DatabaseWindow:
	var parent := win.get_parent()
	var dbw: DatabaseWindow = null
	for c in parent.get_children():
		if c is DatabaseWindow:
			dbw = c
	if dbw == null:
		dbw = DatabaseWindow.new()
		parent.add_child(dbw)
	dbw.open()
	dbw.move_to_front()
	return dbw


## Starts the game again on a tool scene, in its own window.
static func open_tool(scene: String) -> int:
	var args: Array = []
	if not OS.has_feature("template"):
		args += ["--path", ProjectSettings.globalize_path("res://")]
	args.append(scene)
	if scene.contains("map_editor") and Game.in_world:
		args += ["--", "--map=" + Game.current_map_id]
	return OS.create_process(OS.get_executable_path(), PackedStringArray(args))
