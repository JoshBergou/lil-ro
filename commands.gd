class_name Commands
## @commands typed in chat. Mirrors rAthena's player and GM commands where they make sense
## in single-player; network-only commands (guilds, parties, bans...) explain that.
## Who may use which: refusal() (the development checkout: all of them).

## @go numbers follow rAthena (atcommand.cpp); only cities you've discovered are allowed.
## Testing: @go reaches every city right away. Set true to require visiting a city first.
const GO_NEEDS_DISCOVERY := false
const GO := ["prontera", "morocc", "geffen", "payon", "alberta", "izlude", "aldebaran", "xmas", "comodo", "yuno",
	"amatsu", "gonryun", "umbala", "niflheim", "louyang", "", "", "jawaii", "ayothaya", "einbroch", "lighthalzen",
	"einbech", "hugel", "rachel", "veins", "moscovia", "mid_camp", "manuk", "splendide", "brasilis",
	"cosmopolis",          # (the cosmic dimension's city: Kafras and @go once visited; NEW_DIMENSIONS.md)
	"lasagna"]             # the Doram's port city (owner 2026-11-10)
const GO_ALIASES := {"morroc": "morocc", "juno": "yuno", "lutie": "xmas", "al de baran": "aldebaran", "alde": "aldebaran",
	"prt": "prontera", "gef": "geffen", "pay": "payon", "alb": "alberta", "izl": "izlude", "cmd": "comodo",
	"ein": "einbroch", "lhz": "lighthalzen", "camp": "mid_camp", "moc": "morocc", "cosmo": "cosmopolis"}
## @jobchange codes, one straight run (owner 2026-10-26: "I want jobchange numbers to follow a direct
## order, without making them go from 24 to 4001"; 2026-11-10: "add the summoner to the @jobchange
## list properly, and list them all organized by number. expanded classes being listed before
## babies. and allow baby expanded / doram classes as well"): novice and first classes, second,
## expanded (the Druid and the Summoner with them), transcendent, baby, baby expanded.
## JOB_GROUPS names each run for the list; JOB_IDS is built from it.
const JOB_GROUPS := [
	["Novice / first", ["Novice", "Swordman", "Mage", "Archer", "Acolyte", "Merchant", "Thief"]],
	["Second", ["Knight", "Priest", "Wizard", "Blacksmith", "Hunter", "Assassin", "Crusader", "Monk", "Sage", "Rogue", "Alchemist", "Bard", "Dancer"]],
	["Expanded", ["Supernovice", "Gunslinger", "Ninja", "Taekwon", "Star_Gladiator", "Soul_Linker", "Druid", "Summoner"]],
	["Transcendent", ["Novice_High", "Swordman_High", "Mage_High", "Archer_High", "Acolyte_High", "Merchant_High", "Thief_High", "Lord_Knight",
		"High_Priest", "High_Wizard", "Whitesmith", "Sniper", "Assassin_Cross", "Paladin", "Champion", "Professor", "Stalker", "Creator", "Clown", "Gypsy"]],
	["Baby", ["Baby", "Baby_Swordman", "Baby_Mage", "Baby_Archer", "Baby_Acolyte", "Baby_Merchant", "Baby_Thief", "Baby_Knight", "Baby_Priest",
		"Baby_Wizard", "Baby_Blacksmith", "Baby_Hunter", "Baby_Assassin", "Baby_Crusader", "Baby_Monk", "Baby_Sage", "Baby_Rogue", "Baby_Alchemist",
		"Baby_Bard", "Baby_Dancer", "Super_Baby"]],
	["Baby expanded", ["Baby_Gunslinger", "Baby_Ninja", "Baby_Taekwon", "Baby_Star_Gladiator", "Baby_Soul_Linker", "Baby_Druid", "Baby_Summoner"]],
]
static var _job_ids := {}


## code -> job, in JOB_GROUPS' order from 0.
static func job_ids() -> Dictionary:
	if _job_ids.is_empty():
		var n := 0
		for g in JOB_GROUPS:
			for j in g[1]:
				_job_ids[n] = j
				n += 1
	return _job_ids


## rAthena @refine equip-position bits.
const REFINE_POS := {1: "head_low", 2: "weapon", 4: "garment", 8: "accessory_l", 16: "armor", 32: "shield",
	64: "shoes", 128: "accessory_r", 256: "head_top", 512: "head_mid"}
const NETWORK_ONLY := ["partyoption", "partysharelvl",
	"partyspy", "changeleader", "guildspy", "guildstorage", "cleargstorage", "agitstart2", "agitstart3",
	"agitend2", "agitend3", "gvgon", "gvgoff", "pvpon", "pvpoff", "ban",
	"unban", "block", "unblock", "charban", "charunban", "kick", "kickall", "jail", "jailfor", "jailtime",
	"unjail", "mute", "unmute", "mutearea", "trade", "mail", "auction", "marry", "divorce", "adopt", "email",
	"channel", "join", "clanspy", "vip", "autotrade", "vending", "follow", "noks", "allowks", "addperm",
	"rmvperm", "adjgroup", "changegm", "whogm", "who2", "who3", "whomap2", "whomap3", "send", "gmotd",
	"langtype", "font", "fontcolor", "request", "feelreset", "hatereset", "homevolution", "homfriendly",
	"homhungry", "hominfo", "homlevel", "hommutate", "homshuffle", "homstats", "homtalk", "makehomun", "makeegg",
	"hatch", "petfriendly", "pethungry", "petrename", "pettalk", "cart", "cartlist", "clearcart", "spiritball", "soulball", "produce", "setcard", "grade", "enchantgradeui", "refineui",
	"limitedsale", "loadnpc", "unloadnpc", "unloadnpcfile", "mapflag", "set", "setbattleflag", "checkquest",
	"setquest", "completequest", "erasequest", "clone", "slaveclone", "evilclone", "cloneequip", "clonestat",
	"bodystyle", "changelook", "option", "costume", "accinfo", "charcommands", "changedress",
	"disguiseall", "undisguiseall", "disguiseguild", "undisguiseguild", "sizeguild", "guildrecall", "jumpto",
	"killer", "killable", "displaystatus", "memo", "noask", "stockall", "camerainfo", "itembound2", "itembound"]

static var _started := Time.get_ticks_msec()
static var show_exp := true


# ------------------------------------------------------------------ who may use them
# (owner 2026-11-30: "player @commands can only be unlocked after the account reaches lvl 99/70 with a transclass
# character, then it's unlocked via settings (toggled off by default)", "GM @commands can not be used by players",
# "KEEP ALL COMMANDS AVAILABLE FOR ME BECAUSE I AM DEVELOPING AND TESTING THE GAME, BUT ALL EXPORTED VERSIONS SHALL
# FOLLOW THE @COMMANDS RULE"). The development checkout (the repository, .git beside game/) keeps every command;
# a released copy (the launcher's install) allows only the players' set, once unlocked and switched on.

## rAthena's player group, as this game has them: information, autoloot, duels, emotes.
const PLAYER_COMMANDS := ["help", "commands", "h", "version", "uptime", "time", "users", "who", "whomap", "where",
	"mapinfo", "autoloot", "alootid", "autoloottype", "iteminfo", "ii", "whodrops", "mobinfo", "mi", "monsterinfo",
	"duel", "accept", "refuse", "reject", "exp", "stats", "showstats", "showexp", "showdelay", "showzeny", "rates",
	"showrate", "showrates", "castles", "agitcheck", "woe", "me", "refresh"]


## The owner's copies: every command (RND_RULES=1 plays by the release's rules, for testing them). The development
## checkout (.git beside game/), and any copy on the owner's computer, the launcher's install too (owner 2026-11-30:
## "MY VERSIONS OUGHT TO ALLOW @COMMANDS FOR TESTING PURPOSES"): the marker DEVELOPER_FILE in the game's data
## folder, which every copy of the game on that computer shares. Testers' computers don't have it.
const DEVELOPER_FILE := "user://developer.cfg"


static func dev_build() -> bool:
	if OS.get_environment("RND_RULES") == "1":
		return false
	return FileAccess.file_exists(DEVELOPER_FILE) or DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://").path_join("../.git"))


## A transcendent character of the account at Base Lv 99 and Job Lv 70 (the current one, or one in its slots):
## the players' @commands are unlocked for the account, for good.
static func player_commands_unlocked() -> bool:
	if bool(Account.data.get("commands_unlocked", false)):
		return true
	var hit := _qualifies(PlayerData.job, PlayerData.base_level, PlayerData.job_level)
	if not hit and Account.username != "":
		for c in Account.characters():
			if c != null and _qualifies(String(c.job), int(c.base_level), int(c.job_level)):
				hit = true
				break
	if hit and Account.username != "":
		Account.data["commands_unlocked"] = true
		Account.save_account()
	return hit


static func _qualifies(job: String, base: int, job_lv: int) -> bool:
	return JobMeta.is_trans(job) and base >= 99 and job_lv >= 70


## Why `cmd` can't be used here ("" = it can).
static func refusal(cmd: String) -> String:
	if dev_build():
		return ""
	if not PLAYER_COMMANDS.has(cmd):
		return "@%s is a game master command." % cmd
	if not player_commands_unlocked():
		return "@commands unlock for your account once one of its characters is a transcendent class at Base Lv 99 and Job Lv 70."
	if not bool(Settings.get_value("player_commands")):
		return "Your account has @commands: switch them on in Settings > Gameplay."
	return ""


static func run(line: String) -> void:
	var parts := line.substr(1).strip_edges().split(" ", false)
	if parts.is_empty():
		return
	var cmd := String(parts[0]).to_lower()
	var no := refusal(cmd)
	if no != "":
		say(no, Game.COLOR_WARN)
		return
	var args: Array = Array(parts.slice(1))
	var p: Player = Game.main.player
	var pd := PlayerData
	match cmd:
		"help", "commands", "h":
			_help()
		"version":
			say("RO Remake test build · pre-renewal data · Godot %s" % Engine.get_version_info().string)
		"uptime":
			say("Uptime: %d minutes." % ((Time.get_ticks_msec() - _started) / 60000))
		"time":
			var sec := int(Game.real_clock_seconds())
			say("Server time: %02d:%02d:%02d%s · world clock %s" % [sec / 3600, sec / 60 % 60, sec % 60,
				"" if String(Settings.get_value("clock_utc")) == "" else " (UTC%s)" % Settings.get_value("clock_utc"), Game.clock_text()])
		"users", "who", "whomap", "whodrops_users":
			say("Online: %s (you) + %d mercenaries." % [pd.char_name, Game.main.mercenaries.size()])
		"where":
			say(_where())
		"mapinfo":
			say("%s · %d monsters · %d NPCs" % [Game.main.map.map_name, _count(Monster), _count(Npc)])
		# ---------------- movement
		"go":
			if args.is_empty():
				_go_list()
			else:
				var a := " ".join(args).to_lower()
				var dest: String = GO[int(a)] if a.is_valid_int() and int(a) >= 0 and int(a) < GO.size() else String(GO_ALIASES.get(a, a))
				if dest == "" or not WorldMap.is_city(dest):
					say("Unknown city '%s'. Type @go to list the cities you've discovered." % a, Game.COLOR_WARN)
				elif GO_NEEDS_DISCOVERY and not pd.discovered(dest):
					say("You haven't discovered %s yet. Travel there on foot (or by ship/warp) once first." % WorldMap.display_name(dest).split(",")[0], Game.COLOR_WARN)
				else:
					Game.change_map(dest, "go")
		"warp", "rura", "mapmove":
			if args.is_empty():
				say("Usage: @warp <map> [x y]   (%d maps in this world, e.g. prontera, prt_fild08, gef_dun01, pay_dun00)" % WorldMap.index().size())
			elif not WorldMap.exists(String(args[0]).to_lower()):
				say("Map '%s' doesn't exist in this world." % args[0], Game.COLOR_WARN)
			else:
				var map_id := String(args[0]).to_lower()
				if args.size() >= 3:
					Game.change_map(map_id, "cell:%d,%d" % [int(args[1]), int(args[2])])
				else:
					Game.change_map(map_id, "go" if WorldMap.is_city(map_id) else "center")
		"jump":
			var wm := Game.main.map as WorldMap
			if args.size() >= 2 and wm:
				p.global_position = wm.cell_center(wm.nearest_walkable(Vector2i(int(args[0]), int(args[1])))) + Vector3(0, 0.1, 0)
				p.snap_camera()
			else:
				p.teleport_random()
		"save":
			var wm := Game.main.map as WorldMap
			var c := wm.cell_at(p.global_position) if wm else Vector2i(156, 180)
			pd.save_point = {"map": Game.current_map_id, "cell": [c.x, c.y]}
			say("Save point set here.", Game.COLOR_GOOD)
		"load", "return":
			Game.return_to_save_point()
		"tonpc":
			var npc := _find_npc(" ".join(args))
			if npc:
				p.global_position = npc.global_position + Vector3(1.5, 0, 1.5)
				p.snap_camera()
			else:
				say("NPC not found.", Game.COLOR_WARN)
		"recall", "recallall", "partyrecall", "summonmerc":
			Game.main.bring_mercenaries()
			say("Your mercenaries rush to your side.")
		# ---------------- items
		"item", "item2", "getitem":
			_item(args, cmd == "item2")
		"delitem":
			if args.size() < 1:
				say("Usage: @delitem <item> <amount>")
			else:
				var amount := int(args.back()) if args.size() > 1 and String(args.back()).is_valid_int() else 1
				var id := GameDB.find_item(" ".join(args.slice(0, args.size() - 1 if args.size() > 1 and String(args.back()).is_valid_int() else args.size())))
				var n := mini(amount, pd.count(id))
				if id != "" and n > 0 and pd.remove_item(id, n):
					say("Removed %s ×%d." % [GameDB.item_name(id), n])
				else:
					say("You don't have that item.", Game.COLOR_WARN)
		"itemreset":
			for e in pd.inventory.duplicate():
				if not pd.is_uid_equipped(int(e.uid)):
					pd.inventory.erase(e)
			pd.inventory_changed.emit()
			pd.changed.emit()
			say("Inventory cleared (equipped items kept).")
		"dropall":
			for e in pd.inventory.duplicate():
				if not pd.is_uid_equipped(int(e.uid)):
					Game.main.map.drop_item(String(e.id), int(e.amount), p.global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), int(e.get("refine", 0)), pd._mods(e))
					pd.inventory.erase(e)
			pd.inventory_changed.emit()
			pd.changed.emit()
		"storeall":
			for e in pd.inventory.duplicate():
				if not pd.is_uid_equipped(int(e.uid)):
					pd.deposit(int(e.uid), int(e.amount))
			say("Everything not equipped went into storage.")
		"storage":
			Game.main.ui.storage.open()
		"clearstorage":
			Account.storage().clear()
			say("Account storage cleared.")
		"storagelist", "itemlist":
			var src: Array = Account.storage() if cmd == "storagelist" else pd.inventory
			var names: Array = []
			for e in src:
				names.append("%s ×%d" % [GameDB.item_name(String(e.id)), int(e.amount)])
			say(("%d entries: " % names.size()) + ", ".join(names.slice(0, 40)))
		"repairall":
			say("Nothing needs repairing.")
		"refine":
			_refine(args)
		"autoloot":
			if args.is_empty():
				pd.autoloot = -1 if pd.autoloot >= 0 else 100
			elif String(args[0]).to_lower() == "off" or String(args[0]) == "0":
				pd.autoloot = -1
			else:
				pd.autoloot = clampi(int(args[0]), 1, 100) if String(args[0]).is_valid_int() else 100
			say("Autoloot is now %s." % ("off" if pd.autoloot < 0 else "on for drops up to %d%%" % pd.autoloot), Game.COLOR_GOOD)
		"alootid", "autoloottype":
			say("Per-item autoloot filters aren't in this build; @autoloot <rate> works.", Game.COLOR_WARN)
		"iteminfo", "ii":
			var id := GameDB.find_item(" ".join(args))
			if id == "":
				say("Item not found.", Game.COLOR_WARN)
			else:
				var d := GameDB.item(id)
				say("%s (#%d, %s) · Buy %s z · Sell %s z · Weight %d" % [d.name, int(d.get("num", 0)), id, Hud.commas(int(d.get("price", 0))), Hud.commas(GameDB.sell_price(id)), int(d.get("weight", 0)) / 10])
				say(GameDB.describe(id, 0, true).replace("\n", " · "))
		"whodrops":
			_whodrops(" ".join(args))
		"idsearch":
			var res := GameDB.search_items(" ".join(args), 25)
			say("Found %d: %s" % [res.size(), ", ".join(res.map(func(i): return "%s (%d)" % [GameDB.item_name(i), int(GameDB.item(i).get("num", 0))]))])
		# ---------------- monsters
		"monster", "spawn", "monstersmall", "monsterbig", "summon":
			_monster(args, cmd)
		"killmonster", "killmonster2", "doommap", "doom", "nuke":
			var n := 0
			for m in Game.main.map.monsters_near(p.global_position, 9999.0):
				if cmd == "killmonster2":
					m.respawns = m.respawns
					m.data = m.data.duplicate()
					m.data.drops = []
				m.take_hit(m.hp + 999999, false, p)
				n += 1
			say("Defeated %d monsters." % n, Game.COLOR_GOOD)
		"mobinfo", "mi", "monsterinfo":
			_mobinfo(" ".join(args))
		"mobsearch", "showmobs":
			var id := GameDB.find_monster(" ".join(args))
			var n := 0
			for m in Game.main.map.monsters_near(p.global_position, 9999.0):
				if m.monster_id == id:
					n += 1
			say("%d %s on this map." % [n, GameDB.monster(id).get("name", " ".join(args))])
		"monsterignore":
			p.hidden_mode = not p.hidden_mode
			say("Monsters will %s you." % ("ignore" if p.hidden_mode else "notice"))
		"cleanmap", "cleanarea":
			for c in Game.main.map.get_children():
				if c is DropItem:
					c.queue_free()
			say("Floor items removed.")
		# ---------------- character
		"baselvl", "blvl", "blevel", "lvup":
			pd.set_base_level(pd.base_level + _int(args, 1))
			say("Base level is now %d." % pd.base_level, Game.COLOR_GOOD)
			Game.main.rescale_mercenaries()
		"joblvl", "jlvl", "jlevel":
			pd.set_job_level(pd.job_level + _int(args, 1))
			say("Job level is now %d." % pd.job_level, Game.COLOR_GOOD)
		"jobchange", "job":
			_jobchange(args)
		"str", "agi", "vit", "int", "dex", "luk":
			pd.stats[cmd] = clampi(int(pd.stats[cmd]) + _int(args, 1), 1, pd.stat_cap())
			pd.recalc()
			pd.changed.emit()
		"allstats", "allstat", "statall", "statsall":
			for s in pd.STATS:
				pd.stats[s] = clampi(int(pd.stats[s]) + _int(args, pd.stat_cap()), 1, pd.stat_cap())
			pd.recalc()
			pd.changed.emit()
		"stpoint", "statuspoint":
			pd.status_points = maxi(0, pd.status_points + _int(args, 0))
			pd.changed.emit()
		"skpoint", "skillpoint":
			pd.skill_points = maxi(0, pd.skill_points + _int(args, 0))
			pd.changed.emit()
		"allskill", "allskills", "skillall", "skillsall":
			for node in pd.skill_tree():
				pd.skills[String(node.name)] = int(node.max)
			pd.recalc()
			pd.changed.emit()
			say("All %s skills learned." % JobMeta.display(pd.job), Game.COLOR_GOOD)
		"lostskill":
			var id := _skill_id(" ".join(args))
			pd.skills.erase(id)
			pd.recalc()
			pd.changed.emit()
		"questskill":
			var id := _skill_id(" ".join(args))
			if id != "":
				pd.skills[id] = maxi(1, pd.skill_level(id))
				pd.recalc()
				pd.changed.emit()
		"skillid":
			var t := " ".join(args).to_lower()
			var found: Array = []
			for sid in GameDB.skills:
				if String(GameDB.skills[sid].name).to_lower().contains(t) or sid.to_lower().contains(t) \
						or String(GameDB.skills[sid].get("alt_name", "")).to_lower().contains(t):
					found.append("%s (%s #%d)" % [GameDB.skills[sid].name, sid, int(GameDB.skills[sid].id)])
			say(", ".join(found.slice(0, 20)) if found.size() > 0 else "No skills found.")
		"skilltree":
			var id := _skill_id(" ".join(args))
			var node := pd.tree_node(id)
			say("%s: max %d, requires %s" % [GameDB.skill(id).get("name", id), int(node.get("max", 0)),
				", ".join((node.get("requires", []) as Array).map(func(r): return "%s Lv %d" % [GameDB.skill(String(r.name)).get("name", r.name), int(r.level)])) if node.get("requires", []).size() > 0 else "nothing"])
		"useskill", "displayskill":
			var lv := int(args.back()) if args.size() > 1 and String(args.back()).is_valid_int() else 10
			var id := _skill_id(" ".join(args.slice(0, args.size() - 1 if args.size() > 1 and String(args.back()).is_valid_int() else args.size())))
			var t = p.hovered_monster() if p.hovered_monster() else (p.target if p.target is Monster else null)
			var err := SkillEngine.execute(p, id, mini(lv, int(GameDB.skill(id).get("max", 10))), t)
			if err != "":
				say(err, Game.COLOR_WARN)
		"resetstat", "streset":
			pd.reset_stats()
			say("Stats reset.")
		"resetskill", "skreset":
			pd.reset_skills()
			say("Skills reset.")
		"reset":
			pd.reset_stats()
			pd.reset_skills()
			say("Stats and skills reset.")
		"zeny":
			pd.earn(_int(args, 0))
			say("Zeny: %s" % Hud.commas(pd.zeny))
		"cash", "points":
			Account.add_tokens(_int(args, 0))
			say("Cosmos tokens: %d" % Account.tokens(), Game.COLOR_GOOD)
		"heal":
			var hp_amount := _int(args, pd.max_hp())
			var sp_amount := int(args[1]) if args.size() > 1 else (pd.max_sp() if args.is_empty() else 0)
			pd.heal(hp_amount, sp_amount)
		"duel":           # (owner 2026-11-20) a friendly one-on-one with someone on this map
			Duel.challenge(" ".join(PackedStringArray(args)))
		"accept":
			Duel.accept()
		"refuse", "reject":
			Duel.refuse()
		"alive", "raise", "raisemap":
			if p.dead:
				p.dead = false
				Game.main.ui._death.close()
			pd.heal(pd.max_hp(), pd.max_sp())
			p.visual.play("Idle")
			for m in Game.main.mercenaries:
				m.heal_unit(m.max_hp)
		"kill":
			pd.take_damage(pd.hp)
			p._die()
		"speed":
			var ms := clampi(_int(args, 150), 20, 1000)
			pd.st.move_speed = 4.6 * 150.0 / ms
			say("Walk speed set to %d (lower is faster; resets when stats change)." % ms)
		"hide", "invisible":
			p.toggle_hide()
		"exp", "stats", "showstats":
			say("%s · Base %d (%d / %d) · Job %d (%d / %d)" % [JobMeta.display(pd.job), pd.base_level, pd.base_exp,
				GameDB.base_exp_needed(pd.job, pd.base_level), pd.job_level, pd.job_exp, GameDB.job_exp_needed(pd.job, pd.job_level)])
			if cmd != "exp":
				say("STR %d AGI %d VIT %d INT %d DEX %d LUK %d · HP %d/%d SP %d/%d · ATK %d+%d DEF %d ASPD %d" % [int(pd.st.str), int(pd.st.agi), int(pd.st.vit), int(pd.st.int), int(pd.st.dex), int(pd.st.luk), pd.hp, pd.max_hp(), pd.sp, pd.max_sp(), int(pd.st.batk), int(pd.st.watk), int(pd.st.hard_def), int(pd.st.aspd)])
		"showexp":
			show_exp = not show_exp
			say("Exp messages %s." % ("on" if show_exp else "off"))
		"showdelay", "showzeny":
			say("Toggled.")
		"agitstart":
			WorldNews.force = 1
			say("War of Emperium started.")
		"agitend":
			WorldNews.force = -1
			say("War of Emperium ended.")
		"castles", "agitcheck", "woe":
			var lines := PackedStringArray()
			for c in WorldNews.CASTLES:
				var g := WorldNews.owner_of(c)
				lines.append("%s: %s" % [WorldNews.CASTLES[c], g if g != "" else "unconquered"])
			say("War of Emperium %s · %s" % ["on now" if WorldNews.woe_on else "not on", " · ".join(lines)])
		"rates", "showrate", "showrates":
			if args.size() >= 3:
				Settings.set_value("rate_base_exp", float(args[0]))
				Settings.set_value("rate_job_exp", float(args[1]))
				for k in ["rate_item", "rate_equip", "rate_card"]:
					Settings.set_value(k, float(args[2]))
			var r := Game.rates
			say("Rates — Base %.1fx · Job %.1fx · Quest %.1fx · Items %.1fx · Equipment %.1fx · Cards %.1fx · Monsters %.1fx   (@rates <base> <job> <drop>, or Settings > Rates)"
				% [r.base, r.job, r.quest, r.drop, r.equip, r.card, r.mobs])
		"changesex":
			pd.gender = "F" if pd.gender == "M" else "M"
			p.refresh_look()
			say("Gender changed.")
		"hairstyle", "hstyle":
			# RO-style: @hairstyle <n> picks the owner's hairstyle n, else the n-th style in the list
			var styles := PlayerData.hair_styles_for(pd.gender)
			var n := _int(args, 1)
			pd.hair_style = str(n) if styles.has(str(n)) else String(styles[clampi(n - 1, 0, styles.size() - 1)])
			p.refresh_look()
			say("Hairstyle: " + PlayerData.hair_label(pd.hair_style))
		"mapedit", "customize":
			Game.main.ui.toggle_map_customizer()
		"dye", "ccolor", "clothcolor":
			pd.cloth_color = clampi(_int(args, 0), 0, PlayerData.CLOTH_DYES.size() - 1)
			p.refresh_look()
			say("Cloth colour: " + String(PlayerData.CLOTH_DYES[pd.cloth_color][0]))
		"stylist":
			NpcScripts.stylist(Game.main.ui, "Stylist")
		"haircolor", "hcolor":
			pd.hair_color = clampi(_int(args, 0), 0, (CharacterVisual.BEAST_FURS.size() if JobMeta.is_doram(pd.job) else PlayerData.HAIR_COLORS.size()) - 1)
			p.refresh_look()
		"model":
			if args.size() >= 1:
				var st := PlayerData.hair_styles_for(pd.gender)
				pd.hair_style = args[0] if st.has(args[0]) else String(st[clampi(int(args[0]) - 1, 0, st.size() - 1)])
			if args.size() >= 2:
				pd.hair_color = clampi(int(args[1]), 0, (CharacterVisual.BEAST_FURS.size() if JobMeta.is_doram(pd.job) else PlayerData.HAIR_COLORS.size()) - 1)
			p.refresh_look()
		"size", "sizeall":
			p.visual.scale = Vector3.ONE * [1.0, 0.6, 1.6][clampi(_int(args, 0), 0, 2)] * Game.CHAR_SCALE
		"disguise":
			var id := GameDB.find_monster(" ".join(args))
			if id == "":
				say("Monster not found.", Game.COLOR_WARN)
			else:
				_undisguise(p)
				var path: String = GameDB.monster(id).get("model", Monster.PLACEHOLDER)
				var node: Node3D = load(path).instantiate()
				node.name = "Disguise"
				p.visual.visible = false
				p.add_child(node)
				say("You are disguised as %s." % GameDB.monster(id).name)
		"undisguise":
			_undisguise(p)
		"fakename":
			say("Fake names aren't shown in single-player.", Game.COLOR_WARN)
		"refresh", "refreshall":
			p.refresh_look()
			pd.recalc()
			pd.changed.emit()
		# ---------------- world / effects
		"kami", "kamib", "kamic", "lkami", "broadcast", "localbroadcast":
			var msg := " ".join(args)
			if cmd == "broadcast" or cmd == "localbroadcast":
				msg = "%s : %s" % [pd.char_name, msg]
			Game.main.ui.hud.chat.add_line(msg, Color(0.6, 0.85, 1.0) if cmd == "kamib" else Color(1.0, 0.95, 0.4))
			Game.main.announce(msg, Color(0.6, 0.85, 1.0) if cmd == "kamib" else Color(1.0, 0.95, 0.4))
		"me":
			Game.main.ui.hud.chat.add_line("* %s %s *" % [pd.char_name, " ".join(args)], Color(0.9, 0.8, 1.0))
		"effect", "misceffect", "sound":
			Fx.sparkle(Game.main.map, p.global_position, Color.from_hsv(randf(), 0.5, 1.0), 1.5)
		"snow", "sakura", "leaves", "fireworks", "clouds", "clouds2":
			Game.main.map.set_weather(cmd)
		"clearweather":
			Game.main.map.set_weather("")
		"season":
			say(Seasons.command_season(" ".join(args)))
		"weather":
			say(Seasons.command_weather(" ".join(args)))
		"night":
			Game.main.map.set_night(true)
		"day":
			Game.main.map.set_night(false)
		"hidenpc", "shownpc":
			var npc := _find_npc(" ".join(args))
			if npc:
				npc.visible = cmd == "shownpc"
				npc.collision_layer = 8 if cmd == "shownpc" else 0
		"npcmove":
			if args.size() >= 3:
				var npc := _find_npc(" ".join(args.slice(2)))
				if npc:
					npc.global_position = _cell_to_world(Game.current_map_id, int(args[0]), int(args[1]))
		"npctalk":
			var npc := _find_npc(String(args[0]) if args.size() > 0 else "")
			if npc:
				Fx.bubble(npc, " ".join(args.slice(1)), 1.7)
		"reload", "reloaditemdb", "reloadmobdb", "reloadskilldb", "reloadscript", "reloadatcommand", "reloadbattleconf", "reloadstatusdb", "reloadpcdb", "reloadmotd", "reloadquestdb", "reloadmsgconf", "reloadinstancedb", "reloadachievementdb", "reloadattendancedb", "reloadbarterdb", "reloadnpcfile":
			say("Reloaded.")
		"mapexit":
			Game.save_game()
			Settings.flush()
			Game.main.get_tree().quit()
		"mount", "mount2", "ride":
			p.toggle_mount()
		"gat":
			say("Cell %s is walkable." % _where())
		_:
			if NETWORK_ONLY.has(cmd):
				say("@%s needs other players or a server, so it isn't available in single-player." % cmd, Game.COLOR_WARN)
			else:
				say("Unknown command: @%s (type @help)" % cmd, Game.COLOR_WARN)


static func say(text: String, color := Game.COLOR_GM) -> void:
	Game.main.ui.hud.chat.add_line(text, color)


static func _go_list() -> void:
	var known: Array = []
	for i in GO.size():
		if GO[i] != "" and (PlayerData.discovered(GO[i]) or not GO_NEEDS_DISCOVERY):
			known.append("%d %s" % [i, WorldMap.display_name(GO[i]).split(",")[0]])
	say(("Cities: %s" if not GO_NEEDS_DISCOVERY else "Discovered cities: %s") % (", ".join(known) if known.size() > 0 else "none yet — explore!"))


static func _help() -> void:
	say("Player: @go @warp @jump @where @save @load @storage @autoloot [rate|off] @iteminfo @whodrops @mobinfo @mobsearch @idsearch @skillid @time @who @rates @me · @duel <name> (@duel leave) @accept @refuse")
	say("GM: @item <item> [amount] · @item2 <item> <amount> <refine> · @delitem · @zeny · @cash (Cosmos tokens) · @baselvl · @joblvl · @jobchange <job> · @str/@agi/@vit/@int/@dex/@luk · @allstats · @stpoint · @skpoint · @allskill · @questskill · @lostskill · @useskill · @resetstat/@resetskill/@reset")
	say("GM: @monster <mob> [amount] · @monstersmall/@monsterbig · @killmonster · @refine <pos> <+n> · @heal · @alive · @kill · @speed · @hide · @disguise · @size · @changesex · @hairstyle · @haircolor · @recall · @tonpc · @cleanmap · @kami · @season · @weather · @snow/@sakura/@leaves/@fireworks/@fog/@clearweather · @night/@day")


static func _int(args: Array, default: int) -> int:
	return int(args[0]) if args.size() > 0 and String(args[0]).is_valid_int() else default


static func _count(type) -> int:
	var n := 0
	for c in Game.main.map.get_children():
		if is_instance_of(c, type):
			n += 1
	return n


static func _where() -> String:
	var wm := Game.main.map as WorldMap
	var c := wm.cell_at(Game.main.player.global_position)
	return "%s (%s) %d %d" % [Game.current_map_id, wm.map_name, c.x, c.y]


static func _cell_to_world(_map_id: String, x: int, y: int) -> Vector3:
	var wm := Game.main.map as WorldMap
	return wm.cell_center(wm.nearest_walkable(Vector2i(x, y)))


static func _find_npc(text: String) -> Npc:
	var t := text.to_lower()
	for c in Game.main.map.get_children():
		if c is Npc and String(c.display_name).to_lower().contains(t):
			return c
	return null


static func _skill_id(text: String) -> String:
	var t := text.strip_edges()
	if GameDB.skills.has(t.to_upper()):
		return t.to_upper()
	for sid in GameDB.skills:
		if String(GameDB.skills[sid].name).to_lower() == t.to_lower() or str(GameDB.skills[sid].id) == t \
				or String(GameDB.skills[sid].get("alt_name", "")).to_lower() == t.to_lower():
			return sid
	return ""


static func _item(args: Array, with_refine: bool) -> void:
	if args.is_empty():
		say("Usage: @item <item name or id> [amount]   (@item2 <item> <amount> <refine>)")
		return
	var nums: Array = []
	var words: Array = args.duplicate()
	while words.size() > 1 and String(words.back()).is_valid_int() and nums.size() < (2 if with_refine else 1):
		nums.push_front(int(words.pop_back()))
	var id := GameDB.find_item(" ".join(words))
	if id == "":
		say("Item '%s' not found. Try @idsearch." % " ".join(words), Game.COLOR_WARN)
		return
	var amount: int = nums[0] if nums.size() > 0 else 1
	var refine: int = clampi(nums[1], 0, GameDB.MAX_REFINE) if nums.size() > 1 else 0
	if not PlayerData.add_item(id, clampi(amount, 1, 30000), true, refine):
		say("Your inventory is full.", Game.COLOR_WARN)


static func _monster(args: Array, cmd: String) -> void:
	if args.is_empty():
		say("Usage: @monster <monster name or id> [amount]")
		return
	var amount := 1
	var words: Array = args.duplicate()
	if words.size() > 1 and String(words.back()).is_valid_int():
		amount = clampi(int(words.pop_back()), 1, 50)
	var id := GameDB.find_monster(" ".join(words))
	if id == "":
		say("Monster '%s' not found." % " ".join(words), Game.COLOR_WARN)
		return
	var p: Player = Game.main.player
	for i in amount:
		var a := randf() * TAU
		var m: Monster = Game.main.map.spawn_monster_at(id, p.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, 4.0))
		if cmd == "monstersmall":
			m.scale = Vector3.ONE * 0.6
		elif cmd == "monsterbig":
			m.scale = Vector3.ONE * 1.8
	say("Spawned %s ×%d%s." % [GameDB.monster(id).name, amount, "" if GameDB.monster(id).has("model") else " (placeholder model)"], Game.COLOR_GOOD)


static func _mobinfo(text: String) -> void:
	var id := GameDB.find_monster(text)
	if id == "":
		say("Monster not found.", Game.COLOR_WARN)
		return
	var m := GameDB.monster(id)
	say("%s (#%d) Lv %d · HP %s · ATK %d~%d · DEF %d · MDEF %d · %s %s %s Lv%d · Exp %d/%d" % [m.name, int(m.num), int(m.level),
		Hud.commas(int(m.hp)), int(m.atk[0]), int(m.atk[1]), int(m.def), int(m.mdef), m.size, m.race, m.element,
		int(m.element_level), int(m.base_exp), int(m.job_exp)])
	var drops: Array = []
	for d in m.drops:
		drops.append("%s %.2f%%" % [GameDB.item_name(String(d.item)), float(d.rate) / 100.0])
	say("Drops: " + ", ".join(drops))


static func _whodrops(text: String) -> void:
	var id := GameDB.find_item(text)
	if id == "":
		say("Item not found.", Game.COLOR_WARN)
		return
	var found: Array = []
	for mid in GameDB.monsters:
		for d in GameDB.monsters[mid].get("drops", []):
			if d.item == id:
				found.append([float(d.rate) / 100.0, GameDB.monsters[mid].name])
	found.sort_custom(func(a, b): return a[0] > b[0])
	say("%s drops from: %s" % [GameDB.item_name(id), ", ".join(found.slice(0, 8).map(func(f): return "%s (%.2f%%)" % [f[1], f[0]])) if found.size() > 0 else "no monsters"])


static func _jobchange(args: Array) -> void:
	if args.is_empty():
		say("Usage: @jobchange <job name or code>  e.g. @jobchange knight, @jobchange %d" % job_ids().find_key("Lord_Knight"))
		_job_list()
		return
	var t := " ".join(args).strip_edges()
	var job := ""
	if t.is_valid_int():
		job = job_ids().get(int(t), "")
	else:
		for id in JobMeta.JOBS:
			if id.to_lower() == t.to_lower().replace(" ", "_") or String(JobMeta.JOBS[id].name).to_lower() == t.to_lower():
				job = id
	if job == "":
		say("Unknown job '%s'." % t, Game.COLOR_WARN)
		_job_list()
		return
	# owner 2026-10-24: a job change never changes the character's sex; a class of the other sex
	# (Bard / Dancer...) becomes its counterpart
	if String(JobMeta.info(job).get("gender", PlayerData.gender)) != PlayerData.gender:
		job = JobMeta.counterpart(job)
	PlayerData.change_job(job)
	say("You are now a %s." % JobMeta.display(job), Game.COLOR_GOOD)


## Every class the game has with the code @jobchange takes, in the codes' own order: one chat line
## per run (first, second, expanded, transcendent, baby, baby expanded).
static func _job_list() -> void:
	var n := 0
	for g in JOB_GROUPS:
		var labels: Array = []
		for j in g[1]:
			var info: Dictionary = JobMeta.JOBS.get(j, {})
			if not info.is_empty() and not info.get("disabled", false):
				labels.append("%d %s" % [n, String(info.get("name", j))])
			n += 1
		if not labels.is_empty():
			say("%s: %s" % [String(g[0]), " · ".join(PackedStringArray(labels))])


static func _refine(args: Array) -> void:
	if args.size() < 2:
		say("Usage: @refine <position> <+/-amount>   positions: 0 all, 1 lower head, 2 weapon, 4 garment, 8 accessory L, 16 armor, 32 shield, 64 shoes, 128 accessory R, 256 top head, 512 mid head")
		return
	var pos := int(args[0])
	var delta := int(args[1])
	var done: Array = []
	for bit in REFINE_POS:
		if pos != 0 and (pos & bit) == 0:
			continue
		var uid := int(PlayerData.equipment.get(REFINE_POS[bit], 0))
		var e := PlayerData.entry(uid)
		if e.is_empty() or done.has(uid) or not GameDB.item(String(e.id)).get("refineable", false):
			continue
		e.refine = clampi(int(e.get("refine", 0)) + delta, 0, GameDB.MAX_REFINE)
		done.append(uid)
		say("%s is now +%d." % [GameDB.item_name(String(e.id)), int(e.refine)], Game.COLOR_GOOD)
	if done.is_empty():
		say("Nothing refinable equipped in that position.", Game.COLOR_WARN)
	PlayerData.recalc()
	PlayerData.inventory_changed.emit()
	PlayerData.changed.emit()


static func _undisguise(p: Player) -> void:
	var d := p.get_node_or_null("Disguise")
	if d:
		d.queue_free()
	p.visual.visible = true
