class_name ItemScript
## Runs a consumable's rAthena item script (owner 2026-10-24: "elemental converters are not
## working, fix them and all other items that don't work currently"): its statements in order,
## with their if / else and variables (.@rnd = rand(1,10)), and every command a single-player game
## can do:
##   items      getitem / rentitem / getitembound, getgroupitem / getrandgroupitem
##              (data/item_groups.json), delitem, Zeny
##   recovery   itemheal (VIT / INT and the item heal bonuses, as rAthena), percentheal, heal
##   statuses   sc_start / sc_start2 / sc_start4 (Buffs, and rAthena's status scripts for the item
##              statuses), sc_end, bonus_script (a bonus for a while)
##   skills     itemskill: the skill at the item's level, no SP or gemstones (Player.item_skill;
##              the item goes when the skill does); Fly / Butterfly Wings
##   exp        getexp / getexp2 (the Quest EXP rate), guildgetexp
##   companions mercenary_create (the scroll's mercenary, for its time), mercenary_heal,
##              mercenary_sc_start
##   monsters   monster (Dead Branch, Bloody Branch, Poring Box: data/db/mob_summons.json)
##   travel     warp, and rAthena's cash scrolls: F_CashTele, F_CashDungeon, F_CashCity,
##              F_CashSiegeTele, F_CashPartyCall (Giant Fly Wing)
##   other      F_CashStore (Kafra Card: storage), F_CashReset (Neuralizer), F_Snowball, F_Rand,
##              produce (hammers, the Portable Furnace), searchstores (vending search), setfalcon,
##              announce (megaphones), playbgm, specialeffect / skilleffect
## run() says whether the item is used up now (USED), by its skill later (CASTING), or not at all
## (NOTHING: nothing happened; REFUSED: it said why not).

enum { NOTHING, USED, CASTING, REFUSED }

static var _groups := {}
static var _summons := {}
static var _mercs := {}
static var char_vars := {}      ## variables a script keeps on the character (Ice Cream's day)
static var sandbox := false     ## tests: run every script without leaving the map, summoning or prompting

## rAthena's weapon view types (getiteminfo(..., ITEMINFO_VIEW)) as the game's weapon types
const WEAPON_VIEW := {"W_FIST": "Fist", "W_DAGGER": "Dagger", "W_1HSWORD": "1hSword", "W_2HSWORD": "2hSword",
	"W_1HSPEAR": "1hSpear", "W_2HSPEAR": "2hSpear", "W_1HAXE": "1hAxe", "W_2HAXE": "2hAxe", "W_MACE": "Mace",
	"W_2HMACE": "2hMace", "W_STAFF": "Staff", "W_2HSTAFF": "2hStaff", "W_BOW": "Bow", "W_KNUCKLE": "Knuckle",
	"W_MUSICAL": "Musical", "W_WHIP": "Whip", "W_BOOK": "Book", "W_KATAR": "Katar", "W_REVOLVER": "Revolver",
	"W_RIFLE": "Rifle", "W_GATLING": "Gatling", "W_SHOTGUN": "Shotgun", "W_GRENADE": "Grenade", "W_HUUMA": "Huuma"}

## rAthena's cash scroll menus (npc/other/CashShop_Functions.txt): [label, map, x, y]
const CASH_TELE := {
	1: [["Prontera", "prontera", 119, 77], ["Geffen", "geffen", 119, 39], ["Al de Baran", "aldebaran", 165, 107], ["Izlude", "izlude", 91, 105]],
	2: [["Payon", "payon", 158, 55], ["Alberta", "alberta", 115, 57], ["Morocc", "morocc", 158, 48], ["Comodo", "comodo", 217, 148]],
	3: [["Luoyang", "louyang", 214, 101], ["Amatsu", "amatsu", 112, 145], ["Kunlun Field", "gonryun", 160, 118], ["Ayothaya", "ayothaya", 216, 175]],
	4: [["Lutie Field", "xmas", 148, 131], ["Umbala", "umbala", 93, 154], ["Niflheim", "niflheim", 187, 189]],
	5: [["Juno", "yuno", 157, 124], ["Einbroch", "einbroch", 230, 192], ["Lighthalzen", "lighthalzen", 158, 94], ["Hugel", "hugel", 93, 159]],
	6: [["Rachel", "rachel", 118, 132], ["Veins", "veins", 214, 125]],
}
const CASH_CITY := {
	1: [["Prontera", "prontera", 122, 87], ["Izlude", "izlude", 91, 105], ["Geffen", "geffen", 128, 48], ["Payon", "payon", 164, 123],
		["Morocc", "morocc", 160, 100], ["Alberta", "alberta", 117, 50], ["Al de Baran", "aldebaran", 140, 110]],
	2: [["Juno", "yuno", 160, 170], ["Lighthalzen", "lighthalzen", 190, 310], ["Einbroch", "einbroch", 230, 190], ["Einbech", "einbech", 187, 120], ["Hugel", "hugel", 92, 165]],
	3: [["Rachel", "rachel", 120, 125], ["Veins", "veins", 215, 105]],
	4: [["Amatsu", "amatsu", 110, 140], ["Kunlun", "gonryun", 160, 115], ["Ayothaya", "ayothaya", 220, 170], ["Luoyang", "louyang", 217, 95]],
	5: [["Amatsu", "amatsu", 110, 140], ["Kunlun", "gonryun", 160, 115], ["Ayothaya", "ayothaya", 220, 170], ["Luoyang", "louyang", 217, 95],
		["Moscovia", "moscovia", 224, 195], ["Dewata", "dewata", 200, 107], ["Brasilis", "brasilis", 196, 181]],
}
const CASH_DUNGEON := {
	1: [["Nogg Road", "mag_dun01", 125, 71], ["Mjolnir Dead Pit", "mjo_dun02", 80, 297], ["Umbala Dungeon", "um_dun02", 125, 122],
		["Einbroch Mine Dungeon", "ein_dun01", 261, 262], ["Payon Dungeon", "pay_dun03", 155, 150], ["Toy Dungeon", "xmas_dun01", 133, 130],
		["Glast Heim Underprison", "gl_prison", 140, 15], ["Luoyang Dungeon", "lou_dun03", 165, 38], ["Hermit's Checkers", "gon_dun02", 251, 263],
		["Izlude Dungeon", "iz_dun02", 350, 335], ["Turtle Island Dungeon", "tur_dun02", 165, 30], ["Clock Tower 3F", "alde_dun03", 275, 180],
		["Clock Tower B3F", "c_tower3", 34, 42], ["Glast Heim Culvert 2F", "gl_sew02", 292, 295], ["Sphinx Dungeon 4F", "in_sphinx4", 120, 120],
		["Inside Pyramid 4F", "moc_pryd04", 195, 4], ["Prontera Culvert 3F", "prt_sewb3", 20, 175], ["Amatsu Dungeon 1F", "ama_dun01", 222, 144],
		["Somatology Laboratory 1F", "lhz_dun01", 19, 153], ["Ayothaya Ancient Shrine 2F", "ayo_dun02", 70, 240]],
	2: [["Thor Volcano 2F", "thor_v02", 77, 208], ["Ice Dungeon Entrance", "ra_fild01", 237, 333], ["Nameless Island Entrance", "ve_fild07", 127, 131],
		["Niflheim", "niflheim", 206, 179], ["Labyrinth Forest 2F", "prt_maze02", 100, 174], ["Ruins of Juperos Entrance", "jupe_cave", 36, 54],
		["Ant Hell 2F", "anthell02", 36, 265], ["Kiel Hyre's Academy Entrance", "yuno_fild08", 70, 171], ["Thanatos Tower Entrance", "hu_fild01", 140, 160],
		["Abyss Lake Entrance", "hu_fild05", 168, 302], ["Rachel Sanctuary Entrance", "ra_temple", 117, 173], ["Odin Temple 2F", "odin_tem02", 257, 374]],
	3: [["Bio Lab 2F", "lhz_dun02", 145, 149], ["Ice Dungeon 3F", "ice_dun03", 150, 176], ["Odin Temple 3F", "odin_tem03", 278, 235],
		["Thor Volcano 3F", "thor_v03", 144, 170], ["Abyss Lake 3F", "abyss_03", 97, 104], ["Juperos Ruins 2F", "juperos_02", 130, 159]],
}
const CASH_SIEGE := [["Neuschwanstein", "alde_gld", 48, 91], ["Hohenschwangau", "alde_gld", 103, 245], ["Nuernberg", "alde_gld", 142, 87],
	["Wuerzburg", "alde_gld", 236, 243], ["Rothenburg", "alde_gld", 269, 90], ["Repherion", "gef_fild13", 217, 75], ["Eeyorbriggar", "gef_fild13", 307, 237],
	["Yesnelph", "gef_fild13", 77, 297], ["Bergel", "gef_fild13", 190, 276], ["Mersetzdeitz", "gef_fild13", 312, 91], ["Bright Arbor", "pay_gld", 121, 232],
	["Sacred Altar", "pay_gld", 297, 116], ["Holy Shadow", "pay_gld", 318, 293], ["Scarlet Palace", "pay_gld", 140, 164], ["Bamboo Grove Hill", "pay_gld", 202, 264],
	["Kriemhild", "prt_gld", 141, 64], ["Swanhild", "prt_gld", 240, 131], ["Fadhgridh", "prt_gld", 153, 133], ["Skoegul", "prt_gld", 126, 240], ["Gondul", "prt_gld", 195, 240]]
const CASH_SIEGE2 := [["Mardoll", "aru_gld", 159, 272], ["Cyr", "aru_gld", 86, 50], ["Horn", "aru_gld", 63, 157], ["Gefn", "aru_gld", 307, 354],
	["Badanis", "aru_gld", 298, 110], ["Himinn", "sch_gld", 300, 100], ["Andlangr", "sch_gld", 284, 249], ["Vidblainn", "sch_gld", 102, 196],
	["Hljod", "sch_gld", 140, 83], ["Schatirnil", "sch_gld", 70, 320]]


static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


static func groups() -> Dictionary:
	if _groups.is_empty():
		_groups = _json("res://data/item_groups.json")
		for gk in _groups:           # (items taken out of the game: GameDB.GONE_ITEMS)
			if _groups[gk] is Array:
				_groups[gk] = (_groups[gk] as Array).filter(func(e): return not (e is Array and not (e as Array).is_empty() and GameDB.is_gone(String(e[0]))))
		# the Cosmos Treasures' draws (owner 2026-10-24): every costume and pet egg the Cosmos Shop
		# sells, each as likely as the next
		var costumes: Array = []
		var eggs: Array = []
		for tab in GameDB.cosmos_shop.get("tabs", []):
			for t in tab.get("sub", [tab]):
				for e in t.get("items", []):
					var it := String(e.item)
					if Pets.by_egg(it) != "" or String(t.get("name", "")) == "Pet Eggs":
						eggs.append([it, 1, 1])
					elif bool(GameDB.item(it).get("costume", false)):
						costumes.append([it, 1, 1])
		_groups["COSMOS_COSTUME"] = [{"sub": 1, "algo": "Random", "list": costumes}]
		_groups["COSMOS_PET_EGG"] = [{"sub": 1, "algo": "Random", "list": eggs}]
		# Cosmos Treasure #2's rare draws (owner 2026-11-14): the gear renewal kept behind levels
		# 100+ ("deep": that level), worn here at 99, in three tiers, every piece as likely as the next
		var deep: Array = [[], [], []]
		for id in GameDB.items:
			var d = GameDB.items[id]
			if d is Dictionary and d.has("deep"):
				(deep[deep_tier(int(d.deep))] as Array).append([String(id), 1, 1])
		for t in 3:
			_groups["COSMOS_DEEP_%d" % (t + 1)] = [{"sub": 1, "algo": "Random", "list": deep[t]}]
		# Cosmos Treasure #3's one-in-10,000 (owner 2026-11-20): the cosmic echo of any MVP's card
		var mvp_cards: Array = []
		for id in GameDB.items:
			var d = GameDB.items[id]
			if d is Dictionary and d.has("card_of") and DropItem.is_mvp_card(String(d.card_of)):
				mvp_cards.append([String(id), 1, 1])
		_groups["COSMIC_MVP_CARD"] = [{"sub": 1, "algo": "Random", "list": mvp_cards}]
		# ...and its rare draw: the cosmic weapons and the Cosmic Cigarette (tools/pipeline/cosmic_gear.py)
		var cgear: Array = []
		for id in GameDB.items:
			var d = GameDB.items[id]
			if d is Dictionary and bool(d.get("cosmic_gear", false)):
				cgear.append([String(id), 1, 1])
		_groups["COSMIC_GEAR"] = [{"sub": 1, "algo": "Random", "list": cgear}]
	return _groups


## The tier of a piece of "deep" gear by the level renewal asked for it: 100-149, 150-199, 200+.
static func deep_tier(level: int) -> int:
	return 0 if level < 150 else (1 if level < 200 else 2)


static func _item_id(tok: String) -> String:
	var id := GameDB.find_item(tok.strip_edges().trim_prefix("\"").trim_suffix("\""))
	return id if id != "" and GameDB.has_item(id) else ""


## One roll from a group (rAthena: each subgroup gives one item, weighted by Rate; "All" gives
## every item of the subgroup).
static func roll_group(g: String) -> Array:
	var out: Array = []
	for sub in groups().get(g.strip_edges().trim_prefix("IG_").to_upper(), []):
		var lst: Array = sub.list
		if String(sub.get("algo", "Random")) == "All":
			for e in lst:
				out.append([String(e[0]), maxi(1, int(e[2]))])
			continue
		var total := 0
		for e in lst:
			total += int(e[1])
		if total <= 0:
			continue
		var r := randi() % total
		for e in lst:
			r -= int(e[1])
			if r < 0:
				out.append([String(e[0]), maxi(1, int(e[2]))])
				break
	return out


# ------------------------------------------------------------------ running

## Runs item `id`'s script (USED / CASTING / NOTHING).
static func run(id: String) -> int:
	var src := String(GameDB.item(id).get("script", ""))
	if src.strip_edges() == "":
		return NOTHING
	var ctx := {"item": id, "vars": {}, "did": false, "end": false, "cast": false, "got": []}
	await _block(GearScript._stmts(src), ctx)
	if not (ctx.got as Array).is_empty():
		Game.message("You got: " + ", ".join(ctx.got), Game.COLOR_GOOD)
	if ctx.cast:
		return CASTING
	if ctx.did:
		return USED
	return REFUSED if ctx.get("refused", false) else NOTHING


## The item can't be used now: why, and the script stops.
static var unknown := {}           ## (tests) script commands met that this game does not run, and how often
static var last_refusal := ""      ## (tests) why the last item could not be used


static func _refuse(ctx: Dictionary, why: String) -> void:
	last_refusal = why
	Game.message(why, Game.COLOR_WARN)
	ctx.end = true
	ctx["refused"] = true


static func _block(nodes: Array, ctx: Dictionary) -> void:
	for nd in nodes:
		if ctx.end:
			return
		if nd.has("if"):
			await _block(nd.then if truthy(_eval(String(nd["if"]), ctx)) else nd["else"], ctx)
		else:
			await _stmt(String(nd.s), ctx)


static func truthy(v) -> bool:
	if v is String:
		return v != ""
	return v != null and float(v) != 0.0


static func _stmt(text: String, ctx: Dictionary) -> void:
	text = text.strip_edges()
	# assignments: .@x = expr, Zeny += n (set .@x, expr below)
	var asg := RegEx.create_from_string("^([.@$]*[A-Za-z_]\\w*\\$?)\\s*(\\+=|-=|=)(?!=)\\s*(.+)$").search(text)
	if asg:
		_assign(asg.get_string(1), asg.get_string(2), asg.get_string(3), ctx)
		return
	var sp := text.find(" ")
	var pp := text.find("(")
	var cut := sp if pp < 0 or (sp >= 0 and sp < pp) else pp
	var cmd := text if cut < 0 else text.substr(0, cut)
	var rest := "" if cut < 0 else text.substr(cut).strip_edges()
	if rest.begins_with("(") and GearScript._match(rest, 0) == rest.length() - 1:
		rest = rest.substr(1, rest.length() - 2)
	var a: Array = _split(rest)
	var p: Player = Game.main.player if Game.main else null
	match cmd:
		"end", "close", "close2", "return":
			ctx.end = true
		"set":
			if a.size() >= 2:
				_assign(String(a[0]), "=", ",".join(a.slice(1)), ctx)
		"getitem", "rentitem", "getitembound":
			var tok := String(a[0]) if not a.is_empty() else ""
			var it := _item_id(_item_tok(tok, ctx))
			var n := maxi(1, int(_num(a, 1, ctx, 1))) if cmd != "rentitem" else 1
			if it != "":
				PlayerData.add_item(it, n)
				(ctx.got as Array).append("%s ×%d" % [GameDB.item_name(it), n])
				ctx.did = true
		"getgroupitem", "getrandgroupitem":
			var times := maxi(1, int(_num(a, 1, ctx, 1)))
			for t in times:
				for e in roll_group(_unq(String(a[0]))):
					PlayerData.add_item(String(e[0]), int(e[1]))
					(ctx.got as Array).append("%s ×%d" % [GameDB.item_name(String(e[0])), int(e[1])])
					ctx.vars[".@got$"] = GameDB.item_name(String(e[0]))      # (for the script's own words about it)
					ctx.did = true
		"delitem":
			var it := _item_id(_unq(String(a[0])) if not a.is_empty() else "")
			if it != "":
				PlayerData.remove_item(it, maxi(1, int(_num(a, 1, ctx, 1))))
				ctx.did = true
		"itemheal":
			item_heal(String(ctx.item), int(_num(a, 0, ctx)), int(_num(a, 1, ctx)))
			ctx.did = true
		"percentheal":
			_percent_heal(int(_num(a, 0, ctx)), int(_num(a, 1, ctx)))
			ctx.did = true
		"heal":
			PlayerData.heal(int(_num(a, 0, ctx)), int(_num(a, 1, ctx)))
			ctx.did = true
		"getexp", "getexp2":
			# rAthena quest_exp_rate: script EXP follows the Quest EXP rate
			PlayerData.gain_exp(int(_num(a, 0, ctx) * float(Game.rates.quest)), int(_num(a, 1, ctx) * float(Game.rates.quest)))
			ctx.did = true
		"guildgetexp":
			if Guild.active():
				Guild.gain_exp(int(_num(a, 0, ctx)))
				ctx.did = true
			else:
				_refuse(ctx, "You need a guild for that.")
		"sc_start", "sc_start2", "sc_start4":
			_sc_start(cmd, a, ctx)
		"sc_end":
			_sc_end(String(a[0]) if not a.is_empty() else "")
			ctx.did = true
		"bonus_script":
			if a.size() >= 2:
				PlayerData.add_temp_gear(GearScript.parse(_unq(String(a[0])).strip_edges().trim_prefix("{").trim_suffix("}")), int(_num(a, 1, ctx)) * 1000)
				PlayerData.recalc()
				ctx.did = true
		"itemskill":
			_item_skill(_unq(String(a[0])), int(_num(a, 1, ctx, 1)), ctx)
		"unitskilluseid":
			# a skill used on yourself by the item (the Curious Snowball's Endure)
			if a.size() >= 3:
				_item_skill(_unq(String(a[1])), int(_num(a, 2, ctx, 1)), ctx)
		"mercenary_create":
			_merc_create(int(_num(a, 0, ctx)), int(_num(a, 1, ctx, 1800000)), ctx)
		"mercenary_heal":
			var mercs: Array = (Game.main.mercenaries as Array).filter(func(m): return m.is_alive())
			for m in mercs:
				m.heal_unit(int(_num(a, 0, ctx)))
				m.sp += int(_num(a, 1, ctx))
			if mercs.is_empty():
				_refuse(ctx, "You have no mercenary to use it on.")
			else:
				ctx.did = true
		"mercenary_sc_start":
			var mercs: Array = (Game.main.mercenaries as Array).filter(func(m): return m.is_alive())
			for m in mercs:
				m.add_buff(String(a[0]).to_upper(), int(_num(a, 2, ctx)), _num(a, 1, ctx) / 1000.0)
			if mercs.is_empty():
				_refuse(ctx, "You have no mercenary to use it on.")
			else:
				ctx.did = true
		"monster":
			_summon(a, ctx)
		"warp":
			if not a.is_empty():
				_warp(_unq(String(a[0])), int(_num(a, 1, ctx)), int(_num(a, 2, ctx)), ctx)
		"callfunc":
			if not a.is_empty():
				await _callfunc(_unq(String(a[0])), a.slice(1), ctx)
		"specialeffect", "specialeffect2":
			if p:
				Fx.sparkle(Game.main.map, p.global_position, Color(1.0, 0.95, 0.7))
		"skilleffect":
			if p and not a.is_empty():
				SkillFx.play(_unq(String(a[0])), p, null, p.global_position, 1)
		"produce":
			if p:
				ctx.did = await Produce.open_forge(int(_num(a, 0, ctx)))
				if not ctx.did:
					ctx.end = true
		"searchstores":
			if not sandbox:
				await _search_stores(ctx)
		"setfalcon":
			if PlayerData.skill_level("HT_FALCON") > 0:
				PlayerData.falcon = not PlayerData.falcon
				p.refresh_companions()
				Game.message("Your falcon %s." % ("comes to your shoulder" if PlayerData.falcon else "flies off"), Game.COLOR_INFO)
				ctx.did = true
			else:
				_refuse(ctx, "Only Hunters with Falconry Mastery can call a falcon.")
		"input":
			if sandbox:
				ctx.vars[String(a[0])] = "test"
			elif not a.is_empty():
				ctx.vars[String(a[0])] = await Game.main.ui.amount.ask_text(GameDB.item_name(String(ctx.item)), "What do you want to shout?")
		"announce":
			var msg := str(_eval(String(a[0]), ctx)) if not a.is_empty() else ""
			if msg.strip_edges() != "" and not msg.strip_edges().ends_with(":"):
				if not sandbox:
					Game.main.announce(msg, Color(1.0, 0.45, 0.45), "megaphone")
				ctx.did = true
			else:
				ctx.end = true
		"playbgm":
			if not a.is_empty():
				# rand(53,58)+".mp3": a number and a string joined
				Sound.play_music("".join(Array(String(a[0]).split("+")).map(func(x): return str(_eval(String(x), ctx)))))
				ctx.did = true
		_:
			unknown[cmd] = int(unknown.get(cmd, 0)) + 1      # pet / bpet (the player), setfont, buyingstore, makerune, homevolution: not in this game


## Arguments split on commas outside quotes and brackets, quotes kept (string expressions).
static func _split(s: String) -> Array:
	var out: Array = []
	var cur := ""
	var q := false
	var depth := 0
	for c in s:
		if c == "\"":
			q = not q
			cur += c
		elif not q and (c == "(" or c == "{"):
			depth += 1
			cur += c
		elif not q and (c == ")" or c == "}"):
			depth -= 1
			cur += c
		elif not q and c == "," and depth == 0:
			out.append(cur.strip_edges())
			cur = ""
		else:
			cur += c
	if cur.strip_edges() != "" or not out.is_empty():
		out.append(cur.strip_edges())
	return out


## An item argument: "Name", 512, Red_Potion, or an expression (rand(7361,7370), .@x, F_Rand).
static func _item_tok(tok: String, ctx: Dictionary) -> String:
	tok = tok.strip_edges()
	if tok.begins_with("\"") or tok.is_valid_int() or GameDB.has_item(tok):
		return _unq(tok)
	return str(_eval(tok, ctx))


static func _unq(s: String) -> String:
	s = s.strip_edges()
	return s.substr(1, s.length() - 2) if s.length() >= 2 and s.begins_with("\"") and s.ends_with("\"") else s


static func _num(a: Array, i: int, ctx: Dictionary, dflt := 0) -> float:
	if a.size() <= i:
		return float(dflt)
	var v = _eval(String(a[i]), ctx)
	return float(v) if v != null and not (v is String) else float(dflt)


static func _assign(name: String, op: String, expr: String, ctx: Dictionary) -> void:
	var v = _eval(expr, ctx)
	if name == "Zeny":
		var z := int(v)
		if op == "+=":
			z += PlayerData.zeny
		elif op == "-=":
			z = PlayerData.zeny - z
		var diff := z - PlayerData.zeny
		if diff > 0:
			PlayerData.earn(diff)
			Game.message("You got %s zeny." % Hud.commas(diff), Game.COLOR_GOOD)
		elif diff < 0:
			PlayerData.pay(-diff)
		ctx.did = true
		return
	var store: Dictionary = ctx.vars if name.begins_with(".") or name.begins_with("@") else char_vars
	if op == "+=":
		v = float(store.get(name, 0)) + float(v)
	elif op == "-=":
		v = float(store.get(name, 0)) - float(v)
	store[name] = v


# ------------------------------------------------------------------ expressions

## An rAthena expression's value: calls and names replaced by their values, then GDScript's
## Expression (&&, ||, ! read as and, or, not). Unknown names count as 0.
static func _eval(expr: String, ctx: Dictionary):
	var e := expr.strip_edges()
	if e == "":
		return 0
	if e.is_valid_int():
		return int(e)
	# innermost calls first
	var call := RegEx.create_from_string("([A-Za-z_]\\w*)\\s*\\(([^()]*)\\)")
	for guard in 40:
		var m := call.search(_mask_strings(e))
		if m == null:
			break
		var args: Array = _split(e.substr(m.get_start(2), m.get_end(2) - m.get_start(2))).map(func(x): return _unq(String(x)) if String(x).begins_with("\"") and not String(x).contains("+") else x)
		var val = _func(m.get_string(1), args, ctx)
		e = e.substr(0, m.get_start()) + _lit(val) + e.substr(m.get_end())
	# names
	var out := ""
	var i := 0
	var name_re := RegEx.create_from_string("[.@$]*[A-Za-z_]\\w*\\$?")
	while i < e.length():
		if e[i] == "\"":
			var j := e.find("\"", i + 1)
			j = e.length() - 1 if j < 0 else j
			out += e.substr(i, j - i + 1)
			i = j + 1
			continue
		var m := name_re.search(e, i)
		if m == null or m.get_start() != i or (i > 0 and (e[i - 1].is_valid_int())):
			out += e[i]
			i += 1
			continue
		out += _lit(_name(m.get_string(), ctx))
		i = m.get_end()
	out = out.replace("&&", " and ").replace("||", " or ")
	out = RegEx.create_from_string("!(?!=)").sub(out, " not ", true)
	var ex := Expression.new()
	if ex.parse(out) != OK:
		return 0
	var r = ex.execute([], null, false)
	if ex.has_execute_failed() or r == null:
		return 0
	return (1 if r else 0) if r is bool else r


static func _mask_strings(s: String) -> String:
	var out := ""
	var q := false
	for c in s:
		if c == "\"":
			q = not q
			out += c
		elif q and (c == "(" or c == ")"):
			out += "_"
		else:
			out += c
	return out


static func _lit(v) -> String:
	if v is String:
		return "\"%s\"" % String(v).replace("\"", "'")
	if v is bool:
		return "1" if v else "0"
	if v is float and v == floorf(v):
		return str(int(v))
	return str(v)


static func _name(n: String, ctx: Dictionary):
	if (ctx.vars as Dictionary).has(n):
		return ctx.vars[n]
	if char_vars.has(n):
		return char_vars[n]
	var pd := PlayerData
	match n:
		"Zeny": return pd.zeny
		"BaseLevel": return pd.base_level
		"JobLevel": return pd.job_level
		"Hp": return pd.hp
		"MaxHp": return pd.max_hp()
		"Sp": return pd.sp
		"MaxSp": return pd.max_sp()
		"Weight": return pd.weight()
		"MaxWeight": return pd.max_weight()
		"Class": return GearScript._job_key(pd.job)
		"BaseClass": return GearScript._job_key(JobMeta.base_class(pd.job))
		"BaseJob": return GearScript._job_key(JobMeta.base_job(pd.job))
		"and", "or", "not": return n
	if n.begins_with("Job_"):
		return GearScript._job_key(n.substr(4))
	if n.begins_with("EAJ_"):
		return -1             # no third classes: (eaclass() & EAJ_THIRDMASK) == EAJ_RUNE_KNIGHT is false
	if WEAPON_VIEW.has(n):
		return WEAPON_VIEW[n]
	return 0


static func _func(f: String, a: Array, ctx: Dictionary):
	var pd := PlayerData
	match f:
		"rand":
			var lo := int(_eval(String(a[0]), ctx)) if not a.is_empty() else 0
			if a.size() >= 2:
				return randi_range(lo, int(_eval(String(a[1]), ctx)))
			return randi_range(0, maxi(0, lo - 1))
		"countitem":
			var it := _item_id(String(a[0]) if not a.is_empty() else "")
			return pd.count(it) if it != "" else 0
		"getskilllv":
			return pd.skill_level(String(a[0]).trim_prefix("\"").trim_suffix("\"")) if not a.is_empty() else 0
		"strcharinfo":
			match int(_eval(String(a[0]), ctx)) if not a.is_empty() else 0:
				0: return pd.char_name
				3: return Game.current_map_id
			return ""
		"gettime":
			var d := Time.get_datetime_dict_from_system()
			match String(a[0]) if not a.is_empty() else "":
				"DT_DAYOFMONTH": return int(d.day)
				"DT_MONTH": return int(d.month)
				"DT_YEAR": return int(d.year)
				"DT_HOUR": return int(d.hour)
				"DT_MINUTE": return int(d.minute)
				"DT_DAYOFWEEK": return int(d.weekday)
			return 0
		"checkfalcon":
			return 1 if pd.falcon else 0
		"checkcart":
			return 1 if pd.cart else 0
		"checkriding", "ismounting":
			return 1 if pd.mounted else 0
		"getequipid":
			return int(GameDB.item(pd.equipped_id("weapon")).get("num", 0))
		"getiteminfo":
			var it := GameDB.find_item(str(_eval(String(a[0]), ctx)) if not a.is_empty() else "")
			return GameDB.weapon_type(it) if it != "" else ""
		"readparam":
			return int(pd.st.get(String(a[0]).trim_prefix("b").to_lower(), 0)) if not a.is_empty() else 0
		"getstatus":
			var sc := String(a[0]).to_upper() if not a.is_empty() else ""
			if a.size() < 2:
				return 1 if Buffs.has(pd.buffs, sc) else 0
			return Buffs.val(pd.buffs, sc, int(_eval(String(a[1]), ctx)))
		"is_party_leader":
			return 1
		"callfunc":         # callfunc("F_Rand", a, b, ...) in an expression: one of them
			if not a.is_empty() and _unq(String(a[0])) == "F_Rand" and a.size() > 1:
				return _eval(String(a.slice(1).pick_random()), ctx)
			return 0
		"getarg":
			var args: Array = ctx.get("args", [])
			var k := int(_eval(String(a[0]), ctx)) if not a.is_empty() else 0
			return _eval(String(args[k]), ctx) if k < args.size() else 0
	return 0       # getpartnerid, checkmadogear, eaclass, checkoption...: nothing in this game


# ------------------------------------------------------------------ commands

## itemheal as rAthena's pc_itemheal: HP x (1 + VIT x 2%), SP x (1 + INT x 2%), plus the item
## heal bonuses of cards (bAddItemHealRate...) and statuses (Regeneration Potion).
static func item_heal(item: String, hp: int, sp: int) -> void:
	var p: Player = Game.main.player
	var rate := CardFx.item_heal_rate(item) + Buffs.val(PlayerData.buffs, "SC_INCHEALRATE", 1) + int(PlayerData.gear_bonus.get("AddItemHealRate", 0))
	var h := int(hp * (1.0 + int(PlayerData.st.vit) * 0.02) * (1.0 + rate / 100.0)) if hp > 0 else hp
	var s := int(sp * (1.0 + int(PlayerData.st.int) * 0.02)) if sp > 0 else sp
	PlayerData.heal(h, s)
	if h > 0:
		Fx.damage_number(p, p.number_anchor(), "+%d" % h, Color(0.5, 1.0, 0.5))
	if s > 0:
		Fx.damage_number_later(p, p.number_anchor(), "+%d SP" % s, Color(0.5, 0.75, 1.0), false, 0.18 if h > 0 else 0.0)


static func _percent_heal(hp_pct: int, sp_pct: int) -> void:
	var p: Player = Game.main.player
	PlayerData.heal(PlayerData.max_hp() * hp_pct / 100, PlayerData.max_sp() * sp_pct / 100)
	if hp_pct > 0:
		Fx.sparkle(Game.main.map, p.global_position, Color(0.6, 1.0, 0.6))
	if PlayerData.is_dead() and not p.dead:
		if sandbox:
			PlayerData.hp = 1
			return
		p._die()                      # Poison Bottle, for anyone but an Assassin Cross


static func _sc_start(cmd: String, a: Array, ctx: Dictionary) -> void:
	if a.size() < 2:
		return
	var sc := String(a[0]).strip_edges().to_upper()
	var ms := _num(a, 1, ctx)
	var nv: int = {"sc_start": 1, "sc_start2": 2, "sc_start4": 4}[cmd]
	var vals: Array = []
	for k in nv:
		var tok := String(a[2 + k]) if a.size() > 2 + k else "0"
		# Ele_Ghost and such stay names (SC_ELEMENTALCHANGE's armour element)
		vals.append(GearScript.key(tok) if tok.begins_with("Ele_") else int(_eval(tok, ctx)))
	var p: Player = Game.main.player
	if sc == "SC_ITEMSCRIPT":
		# another item's script for a while (renewal foods: a card's bonus)
		var it := GameDB.find_item(str(vals[0]))
		if it != "" and String(GameDB.item(it).get("script", "")) != "":
			PlayerData.add_temp_gear(GearScript.parse(String(GameDB.item(it).script)), int(ms))
			p.add_buff(sc, int(vals[0]), ms / 1000.0)
			ctx.did = true
		return
	if not (Buffs.supported(sc) or Buffs.has_script(sc)):
		_refuse(ctx, "%s isn't in this game." % Buffs.display_name(sc))
		return
	p.add_buff(sc, int(vals[0]) if vals[0] is int else 0, ms / 1000.0, true, vals)
	ctx.did = true


## sc_end: a status ends (SC_ALL: every one).
static func _sc_end(sc: String) -> void:
	sc = sc.strip_edges().to_upper()
	var pd := PlayerData
	if sc == "SC_ALL":
		pd.buffs.clear()
	else:
		pd.buffs.erase(sc)
		if sc == "SC_POISON":
			pd.buffs.erase("SC_DPOISON")
	pd.recalc()
	pd.changed.emit()


static func _item_skill(skill: String, lv: int, ctx: Dictionary) -> void:
	var p: Player = Game.main.player
	if skill == "AL_TELEPORT" and sandbox:
		ctx.did = true
		return
	if skill == "AL_TELEPORT":
		# Fly Wing (Lv 1): a random spot; Butterfly Wing (Lv 3): the save point; Lv 2: the menu
		if (lv == 1 and HalloweenTown.here()) or (lv <= 2 and Player.map_flag("noteleport")):
			_refuse(ctx, "You can't teleport here.")
			return
		ctx.did = true
		if lv >= 3:
			p._cancel_orders()
			Game.return_to_save_point()
		elif lv == 2:
			SkillEngine._teleport_menu(p, 2)
		else:
			p.teleport_random()
		return
	var err: String = p.item_skill(skill, lv, String(ctx.item))
	if err != "":
		_refuse(ctx, err)
		return
	ctx.cast = true


## A mercenary scroll: the scroll's mercenary joins for its time, as the game's class nearest
## rAthena's (archers as Hunters, swordsmen as Knights, lancers as Crusaders...).
static func _merc_create(mid: int, ms: int, ctx: Dictionary) -> void:
	if _mercs.is_empty():
		_mercs = _json("res://data/db/mercenaries.json")
	var m: Dictionary = _mercs.get(str(mid), {})
	if m.is_empty():
		_refuse(ctx, "That mercenary isn't in this game.")
		return
	if sandbox:
		ctx.did = true
		return
	var err := Mercenary.hire_scroll(Mercenary.class_for(String(m.aegis)), String(m.name), ms / 1000.0)
	if err != "":
		_refuse(ctx, err)
		return
	ctx.did = true


## Dead Branch, Bloody Branch, Poring Box...: a monster from the item's group appears beside you
## (rAthena: monster "this",-1,-1,"--ja--",-1-MOBG_<group>,n).
static func _summon(a: Array, ctx: Dictionary) -> void:
	var p: Player = Game.main.player
	if a.size() < 5:
		return
	var info = Game.main.map.get("info")
	if Player.map_flag("nobranch") or (info is Dictionary and String(info.get("type", "")) in ["town", "interior"]):
		_refuse(ctx, "You can't use that here.")
		return
	if _summons.is_empty():
		_summons = _json("res://data/db/mob_summons.json")
	var mob_expr := String(a[4])
	if sandbox:
		ctx.did = true
		return
	for k in maxi(1, int(_num(a, 5, ctx, 1))):
		var mob := ""
		var g := RegEx.create_from_string("MOBG_(\\w+)").search(mob_expr)
		if g:
			var grp: Dictionary = _summons.get(g.get_string(1).to_upper(), {})
			var lst: Array = (grp.get("list", []) as Array).filter(func(e): return not GameDB.monster(String(e[0])).is_empty())
			var total := 0
			for e in lst:
				total += int(e[1])
			if total > 0:
				var r := randi() % total
				for e in lst:
					r -= int(e[1])
					if r < 0:
						mob = String(e[0])
						break
			if mob == "":
				mob = String(grp.get("default", ""))
		else:
			mob = GameDB.find_monster(str(_eval(mob_expr, ctx)))
		if mob == "" or GameDB.monster(mob).is_empty():
			continue
		var at: Vector3 = p.global_position + Vector3(randf_range(-2.0, 2.0), 0.3, randf_range(-2.0, 2.0))
		if Game.main.map.spawn_monster_at(mob, at, false) != null:
			ctx.did = true
	if ctx.did:
		Fx.sparkle(Game.main.map, p.global_position, Color(0.8, 0.4, 1.0))


static func _warp(map_id: String, x: int, y: int, ctx: Dictionary) -> void:
	var p: Player = Game.main.player
	if sandbox:
		ctx.did = true
		return
	match map_id:
		"SavePoint":
			p._cancel_orders()
			Game.return_to_save_point()
			ctx.did = true
			return
		"Random":
			p.teleport_random()
			ctx.did = true
			return
	if not FileAccess.file_exists("res://data/maps/%s.json" % map_id):
		_refuse(ctx, "That place isn't in this game yet.")
		return
	p._cancel_orders()
	Game.change_map(map_id, "cell:%d,%d" % [x, y] if x > 0 and y > 0 else "")
	ctx.did = true


## A menu of [label, map, x, y] places (and the save point), then the warp.
static func _place_menu(title: String, places: Array, save_point: bool, ctx: Dictionary) -> void:
	var ui: UIRoot = Game.main.ui
	var have := places.filter(func(pl): return FileAccess.file_exists("res://data/maps/%s.json" % pl[1]))
	var labels: Array = have.map(func(pl): return String(pl[0]))
	if save_point:
		labels.append("Save point")
	labels.append("Cancel")
	await ui.dialog.say(title, "Where do you want to go?")
	var c: int = await ui.dialog.menu(labels)
	ui.dialog.finish()
	if c < 0 or c >= labels.size() - 1:
		ctx.end = true
		return
	if save_point and c == have.size():
		_warp("SavePoint", 0, 0, ctx)
		return
	_warp(String(have[c][1]), int(have[c][2]), int(have[c][3]), ctx)


static func _callfunc(f: String, args: Array, ctx: Dictionary) -> void:
	var p: Player = Game.main.player
	var k := int(_eval(String(args[0]), ctx)) if not args.is_empty() else 0
	match f:
		"F_CashStore":
			Game.main.ui.storage.open()            # Kafra Card: the storage, wherever you are
			ctx.did = true
		"F_CashTele":
			await _place_menu(GameDB.item_name(String(ctx.item)), CASH_TELE.get(k, []), true, ctx)
		"F_CashCity":
			await _place_menu(GameDB.item_name(String(ctx.item)), CASH_CITY.get(k, []), false, ctx)
		"F_CashDungeon":
			await _place_menu(GameDB.item_name(String(ctx.item)), CASH_DUNGEON.get(k, []), false, ctx)
		"F_CashSiegeTele":
			await _place_menu(GameDB.item_name(String(ctx.item)), CASH_SIEGE, false, ctx)
		"F_CashSiegeTele2":
			await _place_menu(GameDB.item_name(String(ctx.item)), CASH_SIEGE2, false, ctx)
		"F_CashPartyCall", "F_CashReset" when sandbox:
			ctx.did = true
		"F_CashPartyCall":
			# Giant Fly Wing: the party leader (you) to a random spot, the party with you
			if HalloweenTown.here() or Player.map_flag("noteleport"):
				_refuse(ctx, "You can't teleport here.")
				return
			p.teleport_random()
			ctx.did = true
		"F_CashReset":
			# Neuralizer: a skill reset (not for Novices)
			if PlayerData.job == "Novice":
				_refuse(ctx, "Novices can't use it.")
				return
			PlayerData.reset_skills()
			_sc_end("SC_ALL")
			Game.message("Your skills were reset.", Game.COLOR_GOOD)
			ctx.did = true
		"F_CosmicBerry":
			# Cosmic Yggdrasil Berry (owner 2026-11-17: "heal the HP/SP of all the party on screen")
			if sandbox:
				ctx.did = true
				return
			var n := party_restore()
			Game.message("%s: %d of your party restored." % [GameDB.item_name(String(ctx.item)), n], Game.COLOR_GOOD)
			ctx.did = true
		"F_CosmicLeaf":
			# Cosmic Yggdrasil Leaf (owner 2026-11-17: "...and revive them"): every fallen one on screen
			var fallen: Array = Game.main.party_fallen().filter(func(u): return u != p) if Game.main else []
			if fallen.is_empty():
				_refuse(ctx, "No one in your party has fallen.")
				return
			if sandbox:
				ctx.did = true
				return
			for u in fallen:
				Party.revive_unit(u, 1.0, true)
				Fx.sparkle(Game.main.map, (u as Node3D).global_position, Color(0.78, 0.62, 1.0), 1.4)
			Game.message("%s: %d of your party revived." % [GameDB.item_name(String(ctx.item)), fallen.size()], Game.COLOR_GOOD)
			ctx.did = true
		"F_ToolBell":
			# Tool Bell (owner 2026-11-17: "opens a basic tool shop that sells most of the basic
			# resources needed while killing monsters on a map"): buy or sell, anywhere
			if sandbox:
				ctx.did = true
				return
			var ui: UIRoot = Game.main.ui
			await ui.dialog.say("Tool Bell Dealer", "Ding-a-ling! Supplies for the hunt, right here. Buying or selling?")
			var c: int = await ui.dialog.menu(["Buy", "Sell", "Cancel"])
			ui.dialog.finish()
			if c == 0:
				ui.shop.open_buy("tool_bell")
			elif c == 1:
				ui.shop.open_sell("tool_bell")
			ctx.did = c == 0 or c == 1
		"F_Snowball":
			var ui: UIRoot = Game.main.ui
			await ui.dialog.say("Snowman", "Merry Christmas!")
			var c: int = await ui.dialog.menu(["Restore Some HP/SP", "Strengthen My Body!", "Restore My SP Fully.", "Return to Savepoint"])
			ui.dialog.finish()
			match c:
				0: _percent_heal(70, 70)
				1: p.add_buff("SC_ENDURE", 10, 37.0)
				2: _percent_heal(0, 100)
				3: _warp("SavePoint", 0, 0, ctx)
			ctx.did = c >= 0
		_:
			_refuse(ctx, "Nothing happens.")


## Everyone of the party on screen (you, mercenaries, bots, friends) to full HP and SP; how many.
static func party_restore() -> int:
	var n := 0
	for u in (Game.main.party_members() if Game.main else []):
		if not Party.standing(u):
			continue
		n += 1
		if u is Player:
			_percent_heal(100, 100)
			continue
		var mhp := int(u.get("max_hp")) if u.get("max_hp") != null else 0
		if mhp > 0:
			u.heal_unit(mhp)
		if u.get("max_sp") != null and u.get("sp") != null:
			u.set("sp", int(u.get("max_sp")))
		elif u is Mercenary:
			u.sp = 100
		Fx.sparkle(Game.main.map, (u as Node3D).global_position, Color(0.78, 0.62, 1.0))
	return n


## Vending Search Scroll: which stalls on this map sell an item you name.
static func _search_stores(ctx: Dictionary) -> void:
	var q: String = await Game.main.ui.amount.ask_text(GameDB.item_name(String(ctx.item)), "Search the stalls for which item?")
	if q.strip_edges() == "":
		ctx.end = true
		return
	ctx.did = true
	var found: Array = []
	for n in Game.main.get_tree().get_nodes_in_group("population"):
		if not (n is Npc) or (n as Npc).kind != "vendor" or bool((n as Npc).params.get("buying", false)):
			continue
		for e in (n as Npc).params.get("items", []):
			var it := String(e.get("id", ""))
			if GameDB.item_name(it).to_lower().contains(q.to_lower()):
				found.append("%s: %s, %s z" % [(n as Npc).display_name, GameDB.item_name(it), Hud.commas(int(e.get("price", 0)))])
	if found.is_empty():
		Game.message("No stall here sells \"%s\"." % q, Game.COLOR_WARN)
	for line in found.slice(0, 12):
		Game.message(line, Game.COLOR_INFO)


# ------------------------------------------------------------------ audit (tests)

const _AUDIT_OK := ["end", "close", "close2", "return", "set", "getitem", "rentitem", "getitembound", "getgroupitem",
	"getrandgroupitem", "delitem", "itemheal", "percentheal", "heal", "getexp", "getexp2", "guildgetexp", "sc_end",
	"bonus_script", "mercenary_heal", "mercenary_sc_start", "monster", "specialeffect", "specialeffect2", "skilleffect",
	"produce", "searchstores", "setfalcon", "input", "announce", "playbgm", "pet", "bpet", "cooking"]
const _FUNCS := ["F_CashStore", "F_CashTele", "F_CashCity", "F_CashDungeon", "F_CashSiegeTele", "F_CashSiegeTele2",
	"F_CashPartyCall", "F_CashReset", "F_Snowball", "F_CosmicBerry", "F_CosmicLeaf", "F_ToolBell"]
## conditions that are never true in this game (third classes, Madogears, marriage, quest maps)
const _GATES := ["eaclass", "EAJ_", "strcharinfo(3)", "checkmadogear", "getpartnerid"]


## What item `id`'s script needs that this game can't do: [] when everything works. Problems
## behind a condition that's never true here (a Rune Knight's runes...) are "gated: ...".
static func audit(id: String) -> Array:
	if String(GameDB.item(id).get("use", {}).get("type", "")) == "mount":
		return []            # mount whistles: the player
	var src := String(GameDB.item(id).get("script", ""))
	if src.strip_edges() == "":
		return ["no script"]
	var out: Array = []
	_audit_block(GearScript._stmts(src), out, false)
	return out


static func _audit_block(nodes: Array, out: Array, gated: bool) -> void:
	for nd in nodes:
		if nd.has("if"):
			var g := gated or _GATES.any(func(x): return String(nd["if"]).contains(x))
			_audit_block(nd.then, out, g)
			_audit_block(nd["else"], out, gated)
		else:
			var why := _audit_stmt(String(nd.s).strip_edges())
			if why != "":
				out.append(("gated: " if gated else "") + why)


static func _audit_stmt(text: String) -> String:
	if RegEx.create_from_string("^([.@$]*[A-Za-z_]\\w*\\$?)\\s*(\\+=|-=|=)(?!=)").search(text):
		return ""
	var sp := text.find(" ")
	var pp := text.find("(")
	var cut := sp if pp < 0 or (sp >= 0 and sp < pp) else pp
	var cmd := text if cut < 0 else text.substr(0, cut)
	var rest := "" if cut < 0 else text.substr(cut).strip_edges()
	if rest.begins_with("(") and GearScript._match(rest, 0) == rest.length() - 1:
		rest = rest.substr(1, rest.length() - 2)
	var a := _split(rest)
	match cmd:
		"sc_start", "sc_start2", "sc_start4":
			var sc := String(a[0]).to_upper() if not a.is_empty() else ""
			return "" if sc == "SC_ITEMSCRIPT" or Buffs.supported(sc) else "status " + sc
		"itemskill", "unitskilluseid":
			var sk := _unq(String(a[0 if cmd == "itemskill" else 1])) if a.size() > (0 if cmd == "itemskill" else 1) else ""
			return "" if sk == "AL_TELEPORT" or SkillEngine.is_available(sk) else "skill " + sk
		"getitem", "rentitem", "getitembound":
			var tok := String(a[0]) if not a.is_empty() else ""
			if tok.begins_with(".@") or tok.contains("("):
				return ""
			return "" if _item_id(_unq(tok)) != "" else "item " + tok
		"getgroupitem", "getrandgroupitem":
			return "" if not (groups().get(_unq(String(a[0])).trim_prefix("IG_").to_upper(), []) as Array).is_empty() else "group " + String(a[0])
		"mercenary_create":
			if _mercs.is_empty():
				_mercs = _json("res://data/db/mercenaries.json")
			return "" if _mercs.has(String(a[0])) else "mercenary " + String(a[0])
		"warp":
			var m := _unq(String(a[0])) if not a.is_empty() else ""
			return "" if m in ["SavePoint", "Random"] or FileAccess.file_exists("res://data/maps/%s.json" % m) else "map " + m
		"callfunc":
			var f := _unq(String(a[0])) if not a.is_empty() else ""
			return "" if f in _FUNCS else "function " + f
	return "" if cmd in _AUDIT_OK else "command " + cmd
