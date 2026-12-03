extends Node
## Game data: imported pre-renewal tables (res://data/db/*.json, see tools/import_rathena.py)
## merged with the remake's own content (res://data/custom_*.json).
## Item/monster ids are rAthena AegisNames (e.g. "Red_Potion", "PORING").

const ICON_DIR := "res://assets/icons/%s.png"

const SLOT_NAMES := {
	"head_top": "Upper Headgear", "head_mid": "Middle Headgear", "head_low": "Lower Headgear",
	"armor": "Armor", "weapon": "Weapon", "shield": "Shield", "garment": "Garment", "shoes": "Footgear",
	"accessory_l": "Accessory", "accessory_r": "Accessory",
	"costume_head_top": "Costume Upper", "costume_head_mid": "Costume Middle",
	"costume_head_low": "Costume Lower", "costume_garment": "Costume Garment",
}
const LOCATION_SLOTS := {
	"Head_Top": "head_top", "Head_Mid": "head_mid", "Head_Low": "head_low", "Armor": "armor",
	"Right_Hand": "weapon", "Left_Hand": "shield", "Both_Hand": "weapon", "Garment": "garment",
	"Shoes": "shoes", "Right_Accessory": "accessory_r", "Left_Accessory": "accessory_l",
	"Both_Accessory": "accessory_l", "Costume_Head_Top": "costume_head_top",
	"Costume_Head_Mid": "costume_head_mid", "Costume_Head_Low": "costume_head_low",
	"Costume_Garment": "costume_garment",
}
const TWO_HANDED := ["2hSword", "2hSpear", "2hAxe", "2hMace", "2hStaff", "Bow", "Katar", "Huuma",
	"Revolver", "Rifle", "Gatling", "Shotgun", "Grenade"]
const WEAPON_MODELS := {
	"Dagger": "w_dagger", "1hSword": "w_sword", "2hSword": "w_greatsword", "1hSpear": "w_spear",
	"2hSpear": "w_spear", "1hAxe": "w_axe", "2hAxe": "w_axe", "Mace": "w_mace", "2hMace": "w_mace",
	"Staff": "w_rod", "2hStaff": "w_rod", "Bow": "w_bow", "Knuckle": "w_knuckle", "Musical": "w_lute",
	"Whip": "w_whip", "Book": "w_book", "Katar": "w_katar", "Huuma": "w_huuma",
	# owner 2026-11-13: "make sprites for guns and other weapons that don't have one"
	"Revolver": "w_revolver", "Rifle": "w_rifle", "Shotgun": "w_shotgun", "Gatling": "w_gatling", "Grenade": "w_grenade",
}
const RANGED_WEAPONS := ["Bow", "Musical", "Whip", "Revolver", "Rifle", "Gatling", "Shotgun", "Grenade"]

var items: Dictionary = {}
var monsters: Dictionary = {}
var jobs: Dictionary = {}
var skills: Dictionary = {}
var card_names: Dictionary = {}   ## card num -> {"word", "suffix"} from the client tables
var skill_trees: Dictionary = {}
var tables: Dictionary = {}
var shops: Dictionary = {}
var cosmos_shop: Dictionary = {}
var grading: Dictionary = {}       ## data/grading.json (tools/pipeline/grading.py): the grade steps
## owner 2026-10-22: "let's forget about suits in this game, disable them (while keeping meshes
## for now)": suit items can't be worn and aren't sold (their shop tab is "disabled"); their models
## stay in assets/costumes. true brings them back.
const SUITS := false
var mod_npcs: Dictionary = {}
var item_info: Dictionary = {}     ## RO client descriptions (tools/import_iteminfo.py)
var _item_by_num: Dictionary = {}
var _item_by_name: Dictionary = {}
var _mob_by_num: Dictionary = {}
var _mob_by_name: Dictionary = {}
var _icon_cache: Dictionary = {}
var icon_fill: Dictionary = {}     ## items the client has no icon for: a look-alike's or our own (tools/pipeline/fill_item_icons.py)


## Taken out of the game whole (owner 2026-11-29: "remove the item magnifier and all of its implications like texts
## from the game, it's not needed since we don't have unidentified items in game"): the Magnifier and the Novice
## Magnifier, and the Merchant skill that did their work (Item Appraisal). They are dropped HERE, when the tables
## load (the item table, every shop, drop list, item group, exchange and vendor stock, every skill tree), so an
## import of the data does not bring them back. A character that holds one loses it on loading
## (PlayerData.REMOVED_ITEMS); a point spent on the skill comes back.
## The client's description corrected where it is wrong, [what it says, what is true] (owner 2026-11-29: "fix the
## battle manual box description, it shall say 10 manuals instead of 100": the box gives ten). Applied when the
## table loads, so an import of the client's texts does not undo it.
const DESC_FIXES := {"Battle_Manual100_Box": ["100 Greater Battle Manual", "10 Greater Battle Manual"]}
## Items with a use delay of their own, ms (rAthena pre-re item_db "Delay": a Yggdrasil Berry can't be eaten
## again for 5 s, an Emergency Scroll for 5 min). Not applied before 2026-11-29, when the item hotkeys got their
## cooldown display (owner: "show the cooldown on item hotkeys too").
const ITEM_DELAY := {"Yggdrasilberry": 5000, "Seed_Of_Yggdrasil": 3000, "Red_Raffle_Sap": 1000, "Yellow_Raffle_Sap": 2000,
	"White_Raffle_Sap": 3000, "Mora_Hip_Tea": 5000, "Battle_Manual": 60000, "Bubble_Gum": 60000, "Emergency_Scroll1": 300000,
	"Emergency_Scroll2": 300000, "Emergency_Scroll3": 300000, "Glass_Of_Illusion": 300000, "Spark_Candy": 180000}


const GONE_ITEMS := ["Spectacles", "N_Magnifier"]
const GONE_SKILLS := ["MC_IDENTIFY"]
## The Eden Group, whole (owner 2026-11-29: "remove the eden teleporter and all eden group related stuff from the
## game"): its gear is dropped from the item table by NAME as the tables load (Eden ..., Awakened Eden Group ...,
## Paradise ..., Advanced Paradise ...; every Para_Team_* id), so a new import of the item table cannot bring it
## back; the Eden NPCs are not placed (NpcCatalog.place); vendors do not name it (Population). gone_items holds
## GONE_ITEMS and these, for every list that is filtered.
var gone_items := {}


func is_gone(id: String) -> bool:
	return gone_items.has(id)


func _eden_gear(id: String, it: Dictionary) -> bool:
	var n := String(it.get("name", ""))
	return id.begins_with("Para_Team") or n.begins_with("Eden ") or n.begins_with("Awakened Eden ") or n.begins_with("Paradise ") or n.begins_with("Advanced Paradise ")


func _ready() -> void:
	card_art = CardArt.new()
	add_child(card_art)
	items = _load_json("res://data/db/items.json")
	items.merge(_load_json("res://data/custom_items.json"), true)
	for gone in GONE_ITEMS:
		gone_items[gone] = true
	var gd = JSON.parse_string(FileAccess.get_file_as_string("res://data/gone_items.json")) if FileAccess.file_exists("res://data/gone_items.json") else null
	if gd is Dictionary:
		for gone in (gd.get("items", {}) as Dictionary):
			gone_items[String(gone)] = true
	for iid in items:
		if items[iid] is Dictionary and _eden_gear(String(iid), items[iid]):
			gone_items[String(iid)] = true
	for gone in gone_items:
		items.erase(gone)
	_costume_twins()
	_apply_item_fixes()
	# a skill taken out of the game is out of gear scripts too (the Lesser Elemental Ring's Item Appraisal autocast;
	# owner 2026-11-29: "remove the item magnifier and all of its implications")
	for iid in items:
		var sc := String((items[iid] as Dictionary).get("script", "")) if items[iid] is Dictionary else ""
		if sc != "" and GONE_SKILLS.any(func(g): return sc.contains('"%s"' % g)):
			items[iid]["script"] = "\n".join(Array(sc.split("\n")).filter(func(l): return not GONE_SKILLS.any(func(g): return String(l).contains('"%s"' % g))))
	for hm in HAND_MODELS:
		if items.has(hm) and ResourceLoader.exists(String(HAND_MODELS[hm])):
			items[hm]["hand_model"] = String(HAND_MODELS[hm])
	_parse_item_scripts()
	monsters = _load_json("res://data/db/monsters.json")
	monsters.merge(_load_json("res://data/custom_monsters.json"), true)
	for mid in monsters:
		for key in ["drops", "mvp_drops"]:
			var dl = (monsters[mid] as Dictionary).get(key)
			if dl is Array:
				monsters[mid][key] = (dl as Array).filter(func(e): return not (e is Dictionary and gone_items.has(String(e.get("item", "")))))
	item_info = _load_json("res://data/db/item_info.json")
	for fid in DESC_FIXES:           # (the client's own text, where it says what the item does not do)
		var inf = item_info.get(fid)
		if inf is Dictionary and inf.get("desc") is Array:
			var lines: Array = inf.desc
			for li in lines.size():
				lines[li] = String(lines[li]).replace(String(DESC_FIXES[fid][0]), String(DESC_FIXES[fid][1]))
	_cosmic_cards()
	jobs = _load_json("res://data/db/jobs.json")
	skills = _load_json("res://data/db/skills.json")
	# skills only items cast and the guild skills (tools/pipeline/item_scripts.py)
	skills.merge(_load_json("res://data/db/item_skills.json"), false)
	# the English client's names (Blaze Shield...); rAthena's stay findable as alt_name
	var names = _load_json("res://data/db/skill_names.json")
	for sid in names:
		if skills.has(sid) and skills[sid] is Dictionary:
			skills[sid]["alt_name"] = String(skills[sid].get("name", ""))
			skills[sid]["name"] = String(names[sid])
	skill_trees = _load_json("res://data/db/skill_trees.json")
	for gs in GONE_SKILLS:
		skills.erase(gs)
	for j in skill_trees:
		if skill_trees[j] is Array:
			skill_trees[j] = (skill_trees[j] as Array).filter(func(e): return not (e is Dictionary and GONE_SKILLS.has(String(e.get("name", "")))))
	for j in JobMeta.DERIVED_BABIES:           # baby expanded classes, the baby Doram: their parent's tables
		var parent := JobMeta.base_job(j)
		if not jobs.has(j) and jobs.has(parent):
			jobs[j] = jobs[parent]
		if not skill_trees.has(j) and skill_trees.has(parent):
			skill_trees[j] = (skill_trees[parent] as Array).duplicate(true)     # (its own list: Double Jump is added to each below)
	_kro_skills()
	tables = _load_json("res://data/db/tables.json")
	shops = _load_json("res://data/shops.json")
	mod_npcs = _load_json("res://data/mod_npcs.json")
	shops.merge(mod_npcs.get("shops", {}), false)
	for sid in shops:
		if shops[sid] is Dictionary and (shops[sid] as Dictionary).get("items") is Array:
			shops[sid]["items"] = (shops[sid].items as Array).filter(func(e): return not gone_items.has(String(e[0]) if e is Array else String(e)))
	_add_custom_skills()
	cosmos_shop = _load_json("res://data/cosmos_shop.json")
	grading = _load_json("res://data/grading.json")
	icon_fill = _load_json("res://data/item_icons.json").get("items", {})
	cosmos_shop["tabs"] = (cosmos_shop.get("tabs", []) as Array).filter(func(t): return not (t as Dictionary).get("disabled", false))
	if FileAccess.file_exists("res://data/db/card_names.json"):   # tools/import_card_names.py
		card_names = _load_json("res://data/db/card_names.json")
	# Exact AegisNames win; display names map to the first (lowest id) entry, since
	# rAthena has variants like "Slayer" / "Slayer_" (slotted) sharing one name.
	for id in items:
		_item_by_num[int(items[id].get("num", -1))] = id
		_item_by_name[id.to_lower()] = id
	for id in items:
		var n := String(items[id].name).to_lower()
		if not _item_by_name.has(n):
			_item_by_name[n] = id
	for id in monsters:
		_mob_by_num[int(monsters[id].get("num", -1))] = id
		_mob_by_name[id.to_lower()] = id
	for id in monsters:
		var n := String(monsters[id].name).to_lower()
		if not _mob_by_name.has(n):
			_mob_by_name[n] = id


## The names in the current language (owner 2026-11-16: "translate all the game content too"):
## items, monsters and skills take I18n.names (by key); the English stays in name_en and still finds
## them, the translated name finds them too. Our own items' descriptions (custom_items.json: the game's
## own writing) go through I18n.text; the client's item descriptions stay as they are. Called by
## I18n.apply at start and when the language changes.
var _custom_ids := {}


## Every headgear's costume twin (owner 2026-11-17: "an NPC that allows player to transform a regular
## equipment head gear that already has the 3D visuals in game, like the Pipe dropped from Eddga, into
## a costume head gear"; CostumeTailor): CT_<item>, worn in the costume slots of its head slots, its
## look (look_like) and none of its bonuses.
const COSTUME_PREFIX := "CT_"
const COSTUME_NUM0 := 950000
const COSTUME_DESC := "A costume of %s: worn in a costume slot, it shows that headgear's look and gives none of its bonuses."


## Whether a headgear item has a 3D model to show when worn: an EquipVisual of ours, the item's own gear_model,
## or RO3's model of it (CharacterVisual._set_socket_item reads the same three).
func headgear_has_model(id: String) -> bool:
	var it: Dictionary = items.get(id, {})
	if String(it.get("gear_model", "")) != "":
		return true
	VisualDB.load_all()
	if VisualDB.by_aegis.has(id) or VisualDB.equipment.has(int(it.get("num", -1))):
		return true
	return CharacterVisual.ro3_gear(id) != ""


func _costume_twins() -> void:
	var add := {}
	for id in items:
		var it = items[id]
		if not it is Dictionary or String(it.get("type", "")) != "armor" or bool(it.get("costume", false)) or String(id).begins_with(COSTUME_PREFIX):
			continue
		var locs: Array = it.get("locations", [])
		if locs.is_empty() or not locs.all(func(l): return String(l).begins_with("Head_")):
			continue
		# (only a headgear that HAS a 3D model gets its costume: owner 2026-11-29, "remove all costume headgears
		# that don't contain a 3D model of their own from the game database, aka the official RO costumes that
		# are not fully ported". Of RO's 900 headgears 76 have one; the other 824 costumes showed nothing worn.
		# A headgear that gets its model later gets its costume back by itself.)
		if not headgear_has_model(String(id)):
			continue
		var tw := {"num": COSTUME_NUM0 + int(it.get("num", 0)), "name": "Costume " + String(it.get("name", id)), "type": "armor",
			"price": 0, "weight": 0, "locations": locs.map(func(l): return "Costume_" + String(l)), "atk": 0, "def": 0, "slots": 0,
			"equip_level": int(it.get("equip_level", 0)), "refineable": false, "jobs": it.get("jobs", ["All"]), "costume": true,
			"costume_of": String(id), "look_like": String(id), "costume_kind": String(locs[0]).to_lower(),
			"desc": COSTUME_DESC % String(it.get("name", id))}
		# (... and where its own model sits and smokes: without these the Cosmic Cigarette's costume drew nothing,
		# CharacterVisual reads them from the item worn)
		for k in ["gender", "hides_hair", "gear_model", "gear_at", "gear_head", "smoke"]:
			if it.has(k):
				tw[k] = it[k]
		add[COSTUME_PREFIX + String(id)] = tw
	items.merge(add, false)


## Cosmic cards (owner 2026-11-17: "add cards to the cosmic monsters drops, that straight up double the
## regular cards effects, including MVP cards"): every card a cosmic monster drops has its cosmic twin
## CC_<card>, dropped by that monster as often as the card; worn, its script counts twice
## (PlayerData._equip_bonus2: "twice"), and it counts as its card for card sets.
const COSMIC_CARD_PREFIX := "CC_"
const COSMIC_CARD_NUM0 := 960000
const COSMIC_CARD_DESC := "The cosmic echo of the %s: every effect of the card counts twice."
## MVP cards whose effect cannot count twice (owner 2026-11-19: "fix cosmic mvp cards that CAN'T have their effect
## duplicated, for instance, Cosmic Drake Card. Add 15% damage to all races and sizes on top of the card's effect
## instead"): a switch (no size penalty, a full-HP revival, no gemstones, no flinching), a cap (all magic blocked,
## all DEF ignored, all MDEF ignored) or a granted skill. Their cosmic card: the effect once, +15% vs every race
## and +15% vs every size.
const COSMIC_FLAT := ["Drake_Card", "Golden_Bug_Card", "Mistress_Card", "Osiris_Card", "Eddga_Card", "Incant_Samurai_Card",
	"Thanatos_Card", "B_Katrinn_Card", "B_Eremes_Card", "B_Seyren_Card"]
const COSMIC_FLAT_BONUS := "\nbonus2 bAddRace,RC_All,15;\nbonus2 bAddSize,Size_All,15;"
const COSMIC_FLAT_DESC := "The cosmic echo of the %s: the card's effect, and 15%% more damage against every race and every size."
## Cards with nothing that counting twice can raise (owner 2026-11-30: "scan cosmic cards to find the ones that don't
## benefit from the ''every effect of this card counts twice'' and just add 5% all damage and 5% all defenses to them
## instead (besides cosmic MVP cards)"): a granted skill, an armour element, See Hidden, an immunity already whole.
## Found by what the card's script gives (_doubles), not by a list: 17 cards when it was written (Poporing, Joker,
## Creamy, Bathory, Angeling, Maya Purple, Marduk...). Their cosmic card: the effect once, +5% damage dealt (blows
## and spells) and -5% damage taken from everything.
const COSMIC_PLAIN_BONUS := "\nbonus2 bAddRace,RC_All,5;\nbonus2 bMagicAddRace,RC_All,5;\nbonus2 bSubRace,RC_All,5;"
const COSMIC_PLAIN_DESC := "The cosmic echo of the %s: the card's effect, and 5%% more damage dealt and 5%% less damage taken."


func _cosmic_cards() -> void:
	var add := {}
	for mid in monsters:
		var m = monsters[mid]
		if not (m is Dictionary) or not bool(m.get("cosmic", false)):
			continue
		# (a Warden, Thanatos: the cards of the monster it echoes, though its own table has none)
		var echoed: Dictionary = monsters.get(String(m.get("echo_of", m.get("look_as", ""))), {})
		var own_cards: Array = (m.get("drops", []) as Array).filter(func(x): return String(items.get(String(x.get("item", "")), {}).get("type", "")) == "card")
		if own_cards.is_empty() and not echoed.is_empty() and echoed != m:
			for x in echoed.get("drops", []):
				if String(items.get(String(x.get("item", "")), {}).get("type", "")) == "card":
					(m.get("drops", []) as Array).append({"item": String(x.item), "rate": int(x.get("rate", 1)), "echoed": true})
		for key in ["drops", "mvp_drops"]:
			var list: Array = m.get(key, [])
			var extra: Array = []
			for d in list:
				var cid := String(d.get("item", ""))
				var c = items.get(cid)
				if not (c is Dictionary) or String(c.get("type", "")) != "card" or c.has("card_of"):
					continue
				var tw_id := COSMIC_CARD_PREFIX + cid
				if not add.has(tw_id) and not items.has(tw_id):
					var tw: Dictionary = (c as Dictionary).duplicate(true)
					tw["num"] = COSMIC_CARD_NUM0 + int(c.get("num", 0))
					tw["name"] = "Cosmic " + String(c.get("name", cid))
					var plain := not COSMIC_FLAT.has(cid) and not _is_mvp_card(cid) and not _doubles(c)
					if COSMIC_FLAT.has(cid) or plain:
						tw["script"] = String(c.get("script", "")) + (COSMIC_PLAIN_BONUS if plain else COSMIC_FLAT_BONUS)
						tw["flat_cosmic"] = true
						# (its script READ again: the twin is a copy of a card whose script was already read, so the
						# +15 % / +15 % written above was text only and never reached the wearer. Owner 2026-11-29,
						# an Assassin Cross with the Cosmic Drake Card: "it didn't seem to increase the damage as
						# much as the cards describe": measured, it hit exactly as the plain Drake Card does.)
						var reread := parse_script(String(tw.script), {})
						for rk in reread:
							tw[rk] = reread[rk]
					else:
						tw["twice"] = true
					tw["card_of"] = cid
					tw["cosmic"] = true
					var lines: Array = []
					for l in (item_info.get(cid, {}) as Dictionary).get("desc", []):
						if String(l).begins_with("___"):
							break
						lines.append(String(l))
					tw["card_lines"] = "\n".join(lines)
					tw["desc"] = (COSMIC_FLAT_DESC if COSMIC_FLAT.has(cid) else (COSMIC_PLAIN_DESC if plain else COSMIC_CARD_DESC)) % String(c.get("name", cid)) + ("\n" + tw.card_lines if not lines.is_empty() else "")
					add[tw_id] = tw
				if not list.any(func(x): return String(x.get("item", "")) == tw_id) and not extra.any(func(x): return String(x.item) == tw_id):
					extra.append({"item": tw_id, "rate": maxi(1, int(d.get("rate", 1)))})
			list.append_array(extra)
			for i in range(list.size() - 1, -1, -1):        # (the echoed monster's card itself stays its own)
				if bool((list[i] as Dictionary).get("echoed", false)):
					list.remove_at(i)
	items.merge(add, false)


## Does counting this card's script twice raise anything? Not when all it gives is switches (an element, See
## Hidden), granted skills (the higher level wins, not the sum) or immunities already at 100%; conditional and
## formula scripts count (twice under their condition / at their refine).
static func _doubles(c: Dictionary) -> bool:
	if c.has("dyn") or not (c.get("cond", []) as Array).is_empty():
		return true
	for k in c.get("bonus", {}):
		if int(c.bonus[k]) != 0:
			return true
	for f in c.get("fx", []):
		if String(f.t) == "ResEff" and (f.a as Array).size() >= 2 and String(f.a[1]).is_valid_int() and int(f.a[1]) >= 10000:
			continue
		return true
	return false


var _mvp_card_set := {}


func _is_mvp_card(cid: String) -> bool:
	if _mvp_card_set.is_empty():
		_mvp_card_set["-"] = true
		for mid in monsters:
			var m = monsters[mid]
			if m is Dictionary and int(m.get("mvp_exp", 0)) > 0:
				for key in ["drops", "mvp_drops"]:
					for d in m.get(key, []):
						_mvp_card_set[String(d.get("item", ""))] = true
	return _mvp_card_set.has(cid)


func localize() -> void:
	if _custom_ids.is_empty():
		for id in _load_json("res://data/custom_items.json"):
			_custom_ids[id] = true
	for kind in [["items", items, _item_by_name], ["monsters", monsters, _mob_by_name], ["skills", skills, null]]:
		var table: Dictionary = I18n.names.get(kind[0], {})
		var db: Dictionary = kind[1]
		for id in db:
			var e = db[id]
			if not e is Dictionary:
				continue
			if not e.has("name_en"):
				e["name_en"] = String(e.get("name", ""))
			var n := String(table.get(id, e["name_en"]))
			e["name"] = n
			if kind[2] != null and n != String(e["name_en"]) and not (kind[2] as Dictionary).has(n.to_lower()):
				(kind[2] as Dictionary)[n.to_lower()] = id
			if kind[0] == "items" and _custom_ids.has(id) and e.get("desc") is String:
				if not e.has("desc_en"):
					e["desc_en"] = String(e["desc"])
				e["desc"] = I18n.text(String(e["desc_en"]))
	# the costume twins: named after their headgear in the language shown
	for id in items:
		var e = items[id]
		if e is Dictionary and e.has("costume_of") and items.has(String(e.costume_of)):
			var base := String(items[String(e.costume_of)].get("name", e.costume_of))
			e["name"] = I18n.text("Costume %s") % base
			e["desc"] = I18n.text(COSTUME_DESC) % base
		elif e is Dictionary and e.has("card_of") and items.has(String(e.card_of)):      # the cosmic cards
			var card := String(items[String(e.card_of)].get("name", e.card_of))
			e["name"] = I18n.text("Cosmic %s") % card
			e["desc"] = I18n.text(COSMIC_FLAT_DESC if e.has("flat_cosmic") else COSMIC_CARD_DESC) % card + ("\n" + String(e.get("card_lines", "")) if String(e.get("card_lines", "")) != "" else "")


## kRO's names, descriptions and prerequisites for the Druid line (tools/ro_import/import_druid_kro.py;
## owner 2026-10-24 "import the druid's skill ... pre requisites and everything else from kRO").
func _kro_skills() -> void:
	var k := _load_json("res://data/db/kro_skills.json")
	for sid in k:
		if not (k[sid] is Dictionary and skills.has(sid)):
			continue
		var e: Dictionary = k[sid]
		skills[sid]["alt_name"] = String(skills[sid].get("name", ""))
		skills[sid]["name"] = String(e.get("name", skills[sid].name))
		skills[sid]["desc"] = String(e.get("desc", ""))
		if e.has("form"):
			skills[sid]["form"] = String(e.form)
		for job_id in skill_trees:
			for node in skill_trees[job_id]:
				if node.name == sid:
					node["requires"] = (e.get("requires", []) as Array).duplicate(true)


## Remake-only skills (not in rAthena): Double Jump, a Novice skill every job inherits.
## Basic Skill tops out at level 5 here, leaving Novice points for Double Jump and Play Dead
## or Call Baby.
const BASIC_SKILL_MAX := 5


func _add_custom_skills() -> void:
	if skills.has("NV_BASIC"):
		skills["NV_BASIC"]["max"] = BASIC_SKILL_MAX
	for job_id in skill_trees:
		for node in skill_trees[job_id]:
			if node.name == "NV_BASIC":
				node["max"] = BASIC_SKILL_MAX
			for r in node.get("requires", []):
				if r.get("name", "") == "NV_BASIC":
					r["level"] = mini(int(r.get("level", 1)), BASIC_SKILL_MAX)
	skills["NV_DOUBLEJUMP"] = {"id": 990001, "name": "Double Jump", "max": 3, "type": "Misc", "target": "Passive",
		"sp": [0, 0, 0], "weapons": [], "desc": "Jump again in mid-air. Each level shortens the cooldown (4s / 2s / none)."}
	for job_id in skill_trees:
		var own: bool = job_id == "Novice" or job_id == "Novice_High"
		skill_trees[job_id].append({"name": "NV_DOUBLEJUMP", "max": 3, "job_level": 0, "requires": [], "inherited": not own})


func _load_json(path: String) -> Dictionary:
	var data = Patcher.load_json(path)   # patches can replace or merge into any table
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Failed to parse %s" % path)
		return {}
	return data


# ------------------------------------------------------------------ lookups

func item(id: String) -> Dictionary:
	return items.get(id, {})


func has_item(id: String) -> bool:
	return items.has(id)


## Consumables' client names, and the boxes even rAthena's renewal table lists without a script
## (tools/pipeline/box_scripts.py: data/item_fixes.json): each of those gets its contents and,
## where the contents are the game's own choice, a line saying so. A script the item table brings
## itself is left alone.
var item_fixes: Dictionary = {}


## The owner's own models of stock weapons, shown in the hand like the cosmic weapons' (2026-11-20: the Guitar
## from the cosmos weapons folder; tools/pipeline/cosmic_gear.py builds it).
const HAND_MODELS := {"Guitar": "res://assets/weapons/cosmic/guitar.glb", "Guitar_": "res://assets/weapons/cosmic/guitar.glb"}


func _apply_item_fixes() -> void:
	item_fixes = _load_json("res://data/item_fixes.json")
	var fixes: Dictionary = item_fixes.get("items", {})
	for id in fixes:
		if not items.has(id):
			continue
		var d: Dictionary = items[id]
		var f: Dictionary = fixes[id]
		if f.has("name"):
			d["name"] = String(f.name)
		if not f.has("script") or String(d.get("script", "")).strip_edges() != "":
			continue
		d["script"] = String(f.script)
		if f.has("note"):
			d["note"] = String(f.note)
		if (d.get("use", {}) as Dictionary).is_empty():
			d["use"] = {"type": "unsupported"}     # (as the importer marks every script-run item)


func item_name(id: String) -> String:
	return item(id).get("name", id)


## Resolve "501", "Red_Potion" or "red potion" to an item id ("" if unknown).
func find_item(query: String) -> String:
	var q := query.strip_edges()
	if q.is_valid_int():
		return _item_by_num.get(int(q), "")
	return _item_by_name.get(q.to_lower(), _item_by_name.get(q.to_lower().replace("_", " "), ""))


func search_items(text: String, limit := 20) -> Array:
	var t := text.to_lower()
	var out: Array = []
	for id in items:
		if String(items[id].name).to_lower().contains(t) or id.to_lower().contains(t) or String(items[id].get("name_en", "")).to_lower().contains(t):
			out.append(id)
			if out.size() >= limit:
				break
	return out


func monster(id: String) -> Dictionary:
	return monsters.get(id, {})


## Monster id from its rAthena number (mob_skill_db slaves name monsters by number).
func monster_by_num(num: int) -> String:
	return String(_mob_by_num.get(num, ""))


func find_monster(query: String) -> String:
	var q := query.strip_edges()
	if q.is_valid_int():
		return _mob_by_num.get(int(q), "")
	return _mob_by_name.get(q.to_lower(), _mob_by_name.get(q.to_lower().replace(" ", "_"), ""))


func job(id: String) -> Dictionary:
	return jobs.get(id, jobs.get("Novice", {}))


func skill(id: String) -> Dictionary:
	var s: Dictionary = skills.get(id, {})
	if s.is_empty() and id.begins_with("NPC_"):
		return {"name": npc_skill_name(id)}      # (a monster's skill a card or gear casts: its name, not its id)
	return s


## A monster skill's name as players read it (owner 2026-11-18: "Ifrit card's Earthquake shall say the regular
## name instead of NPCSKILLWHATEVER"): the client's own where it differs, else its id in words.
const NPC_SKILL_NAMES := {"NPC_CRITICALWOUND": "Critical Wound", "NPC_WIDEBLEEDING": "Wide Bleeding", "NPC_MAGICMIRROR": "Magic Mirror",
	"NPC_ANTIMAGIC": "Anti-Magic", "NPC_WIDESOULDRAIN": "Wide Soul Drain", "NPC_WIDECURSE": "Wide Curse", "NPC_VAMPIRE_GIFT": "Vampire Gift",
	"NPC_STONESKIN": "Stone Skin", "NPC_SLOWCAST": "Slow Cast", "NPC_HELLPOWER": "Hell's Power", "NPC_HELLJUDGEMENT": "Hell's Judgement",
	"NPC_WIDESILENCE": "Wide Silence", "NPC_WIDECONFUSE": "Wide Confusion", "NPC_SELFDESTRUCTION": "Self-Destruction",
	"NPC_PULSESTRIKE": "Pulse Strike", "NPC_EARTHQUAKE": "Earthquake", "NPC_DRAGONFEAR": "Dragon Fear", "NPC_DARKSTRIKE": "Dark Strike",
	"NPC_CRITICALSLASH": "Critical Slash", "NPC_DARKBREATH": "Dark Breath", "NPC_FIREBREATH": "Fire Breath", "NPC_ICEBREATH": "Ice Breath",
	"NPC_THUNDERBREATH": "Thunder Breath", "NPC_ACIDBREATH": "Acid Breath", "NPC_DARKTHUNDER": "Dark Thunder", "NPC_GRANDDARKNESS": "Grand Darkness"}


static func npc_skill_name(id: String) -> String:
	if NPC_SKILL_NAMES.has(id):
		return String(NPC_SKILL_NAMES[id])
	return id.trim_prefix("NPC_").replace("_", " ").capitalize()


func skill_tree(job_id: String) -> Array:
	return skill_trees.get(job_id, [])


# ------------------------------------------------------------------ items

func item_type(id: String) -> String:
	return item(id).get("type", "etc")


func is_equip(id: String) -> bool:
	var t := item_type(id)
	return t == "weapon" or t == "armor"


func is_ammo(id: String) -> bool:
	return item_type(id) == "ammo"


## Pre-renewal ammunition (rAthena battle.cpp / pc.cpp): what a weapon type shoots ("" = nothing).
const AMMO_FOR := {"Bow": "Arrow", "Revolver": "Bullet", "Rifle": "Bullet", "Gatling": "Bullet", "Shotgun": "Bullet", "Grenade": "Grenade"}


func ammo_need(weapon_type: String) -> String:
	return String(AMMO_FOR.get(weapon_type, ""))


## What a normal attack spends (owner 2026-12-01: "bows and instruments, cannons etc, shall not be able to attack if
## there's no ammo equipped"): the weapon's own ammunition (AMMO_FOR), and arrows for instruments and whips too, which
## in RO attack with none. Bows, guns and launchers keep RO's damage rules (AMMO_FOR); an instrument's or a whip's arrow
## adds to the shot as an arrow skill's does (its ATK, element and effects).
const SHOT_AMMO := {"Musical": "Arrow", "Whip": "Arrow"}


func attack_ammo(weapon_type: String) -> String:
	var need := ammo_need(weapon_type)
	return need if need != "" else String(SHOT_AMMO.get(weapon_type, ""))


var _skill_ammo := {}
var _skill_knock := {}


## How many cells a skill knocks its targets back at a level (rAthena Knockback,
## tools/import_skill_logic.py -> data/db/skill_knockback.json); 0 for most.
func skill_knockback(id: String, lv: int) -> int:
	if _skill_knock.is_empty():
		_skill_knock = _load_json("res://data/db/skill_knockback.json")
		if _skill_knock.is_empty():
			_skill_knock = {"": []}
	var a: Array = _skill_knock.get(id, [])
	return int(a[clampi(lv - 1, 0, a.size() - 1)]) if not a.is_empty() else 0


## A skill's ammunition cost at a level: [ammo types, amount] (rAthena pre-re skill_db Ammo /
## AmmoAmount, tools/import_skill_ammo.py); [[], 0] for skills that need none.
func skill_ammo(id: String, lv: int) -> Array:
	if _skill_ammo.is_empty():
		_skill_ammo = _load_json("res://data/db/skill_ammo.json")
		if _skill_ammo.is_empty():
			_skill_ammo = {"_": {}}
	var d: Dictionary = _skill_ammo.get(id, {})
	if d.is_empty():
		return [[], 0]
	var amt: Array = d.get("amount", [1])
	return [d.get("types", []), int(amt[clampi(lv - 1, 0, amt.size() - 1)]) if amt.size() > 0 else 1]


func is_usable(id: String) -> bool:
	return item_type(id) == "usable"


## Consumables and gear may go on hotkeys; etc/cards/materials may not.
## Name of a piece of gear the way the original client shows it:
## "+7 Triple Bloody Knife [3]", "Shoes of Champion [1]". Same cards stack as Double / Triple /
## Quadruple; prefixes keep the compound order; the slot count stays at the end.
func gear_name(e: Dictionary) -> String:
	var id := String(e.get("id", ""))
	var counts := {}
	var order: Array = []
	for c in e.get("cards", []):
		if not counts.has(c):
			order.append(c)
		counts[c] = int(counts.get(c, 0)) + 1
	var pre: Array = []
	var post: Array = []
	for c in order:
		var n: Dictionary = card_names.get(str(int(item(String(c)).get("num", 0))), {})
		var word := String(n.get("word", item_name(String(c)).trim_suffix(" Card")))
		var k := int(counts[c])
		if k > 1:
			word = ["", "", "Double", "Triple", "Quadruple"][mini(k, 4)] + " " + word
		(post if bool(n.get("suffix", false)) else pre).append(word)
	var name := item_name(id)
	if not pre.is_empty():
		name = " ".join(pre) + " " + name
	if not post.is_empty():
		name += " " + " ".join(post)
	if int(e.get("refine", 0)) > 0:
		name = "+%d %s" % [int(e.refine), name]
	if int(item(id).get("slots", 0)) > 0:
		name += " [%d]" % int(item(id).slots)
	if int(e.get("grade", 0)) > 0:         # its enchant grade (the Grade Enhancer)
		name = "[%s] %s" % [grade_letter(int(e.grade)), name]
	return name


func grade_letter(grade: int) -> String:
	var g: Array = grading.get("grades", ["", "D", "C", "B", "A"])
	return String(g[clampi(grade, 0, g.size() - 1)])


## Sockets of a piece, the client's four boxes: its card slots first, enchant stones in the ones after them
## (the owner's Universal Enchanter mod, npc/enchanter.txt: "only the sockets after its card slots").
const SOCKETS := 4


## The enchant stones set in a piece, in the order they went in (owner 2026-11-27: "allow several stones per
## piece like in my mod"). A piece from before that keeps its one stone under "enchant": it reads as the first.
func stones(e: Dictionary) -> Array:
	var out: Array = Array(e.get("enchants", [])).duplicate()
	if String(e.get("enchant", "")) != "":
		out.push_front(String(e.enchant))
	return out


## How many stones a piece holds: the four sockets less its card slots. Gear with four card slots keeps the
## one stone it could always take (the mod turns such a piece away; here nothing that worked is taken back).
func stone_room(gear_id: String) -> int:
	return maxi(1, SOCKETS - int(item(gear_id).get("slots", 0)))


## Cards and enchant stones: compounded into gear (double-click opens the gear picker).
func is_upgrade(id: String) -> bool:
	return item_type(id) in ["card", "enchant"]


## Whether a card / enchant stone may go into this gear, by equip location.
func upgrade_fits(up_id: String, gear_id: String) -> bool:
	var locs: Array = item(up_id).get("locations", [])
	if locs.has("Any"):
		return is_equip(gear_id) and not bool(item(gear_id).get("costume", false))
	var gl: Array = item(gear_id).get("locations", [])
	for l in locs:
		match String(l):
			"Right_Hand":
				if gl.has("Right_Hand") or gl.has("Both_Hand"):
					return true
			"Left_Hand":
				if gl.has("Left_Hand") and item_type(gear_id) == "armor":
					return true
			"Both_Accessory":
				if gl.has("Both_Accessory") or gl.has("Left_Accessory") or gl.has("Right_Accessory"):
					return true
			_:
				if gl.has(l):
					return true
	return false


func is_hotkeyable(id: String) -> bool:
	return is_usable(id) or is_equip(id) or is_ammo(id)


func is_stackable(id: String) -> bool:
	return not is_equip(id)


func sell_price(id: String) -> int:
	return int(item(id).get("price", 0)) / 2


func weapon_type(id: String) -> String:
	if id == "":
		return "Fist"
	# ("acts_as": a weapon that counts as another kind: the Cosmic Talisman fights as bare hands do, so a
	# Taekwon keeps its kicks and every class its own speed with it)
	return item(id).get("acts_as", item(id).get("subtype", "Fist")) if item_type(id) == "weapon" else "Fist"


## A weapon whose refinement adds MATK, not ATK (owner 2026-11-18: "refinement shall give atk or matk
## depending on the weapon"): the staves and rods.
const MAGIC_WEAPONS := ["Staff", "2hStaff"]


func refine_gives_matk(id: String) -> bool:
	return weapon_type(id) in MAGIC_WEAPONS


func is_two_handed(id: String) -> bool:
	return weapon_type(id) in TWO_HANDED


func is_ranged_weapon(id: String) -> bool:
	return weapon_type(id) in RANGED_WEAPONS


## Equipment slots an item occupies, e.g. ["head_top", "head_mid"].
func equip_slots(id: String) -> Array:
	var out: Array = []
	for loc in item(id).get("locations", []):
		var s: String = LOCATION_SLOTS.get(loc, "")
		if s != "" and not out.has(s):
			out.append(s)
	if item(id).get("locations", []).has("Both_Hand"):
		out.append("shield")
	return out


## "" if the character may equip the item, otherwise the reason.
func equip_error(id: String, job_id: String, base_level: int, gender: String) -> String:
	var d := item(id)
	if not is_equip(id):
		return "This item can't be equipped."
	if not SUITS and bool(d.get("suit", false)):
		return "Suits aren't available."
	# (a suit is a whole human body, not a garment: the Doram's cat wears every other costume)
	if bool(d.get("suit", false)) and JobMeta.is_doram(job_id):
		return "%s is cut for a human body: it won't fit a Doram." % d.name
	var allowed: Array = d.get("jobs", ["All"])
	# (a baby the item tables don't list wears what its parent job wears)
	if not allowed.has("All") and not allowed.has(job_id) and not (job_id in JobMeta.DERIVED_BABIES and allowed.has(JobMeta.base_job(job_id))):
		return "Your job can't equip %s." % d.name
	if base_level < int(d.get("equip_level", 0)):
		return "You need Base Level %d to equip %s." % [int(d.equip_level), d.name]
	var g: String = d.get("gender", "Both")
	if g != "Both" and g.substr(0, 1).to_upper() != gender:
		return "%s can only be worn by %s characters." % [d.name, g.to_lower()]
	return ""


# ------------------------------------------------------------------ tables

func base_exp_needed(job_id: String, level: int) -> int:
	var t: Array = job(job_id).get("base_exp", [])
	return 0 if level < 1 or level > t.size() or level >= max_base_level(job_id) else int(t[level - 1])


func job_exp_needed(job_id: String, level: int) -> int:
	var t: Array = job(job_id).get("job_exp", [])
	return 0 if level < 1 or level > t.size() or level >= max_job_level(job_id) else int(t[level - 1])


func max_base_level(job_id: String) -> int:
	return int(job(job_id).get("max_base_level", 99))


func max_job_level(job_id: String) -> int:
	return int(job(job_id).get("max_job_level", 50))


func statpoints_at(level: int) -> int:
	return int(tables.get("statpoints", {}).get(str(clampi(level, 1, 99)), 48))


## Element damage modifier (percent) of attacking element vs a defending element/level.
func attr_mod(atk_el: String, def_el: String, def_lv: int) -> int:
	var lv: Dictionary = tables.get("attr_fix", {}).get(str(clampi(def_lv, 1, 4)), {})
	return int(lv.get(atk_el, {}).get(def_el, 100))


func size_mod(weapon: String, size: String) -> int:
	return int(tables.get("size_fix", {}).get(weapon, {}).get(size, 100))


## Refine table row for an item at a refine level: {"bonus", "rate", "price", "material"}.
## The highest refine (owner 2026-10-25: "gear shall be allowed to be refined up to +11").
const MAX_REFINE := 11


func refine_row(id: String, level: int) -> Dictionary:
	var group := "Armor"
	if item_type(id) == "weapon":
		group = "Weapon%d" % clampi(int(item(id).get("weapon_level", 1)), 1, 4)
	var rows: Array = tables.get("refine", {}).get(group, [])
	for r in rows:
		if int(r.level) == level:
			return r
	if level == MAX_REFINE and rows.size() >= 2:
		# pre-renewal's tables end at +10: +11 goes on as +10 did (its bonus step, half its chance)
		var r10: Dictionary = rows[-1]
		var r9: Dictionary = rows[-2]
		return {"level": level, "bonus": int(r10.bonus) + int(r10.bonus) - int(r9.bonus), "rate": maxi(500, int(r10.rate) / 2),
			"price": int(r10.price), "material": String(r10.material)}
	return {}


## The materials a refine step takes (owner 2026-10-25: "refining via refiner npc should accept HD
## elunium / oridecon and enriched ones as well"): the table's own, then its Enriched and HD kinds.
## Enriched: a better chance; HD (from +7 on): a failure takes one level off instead of breaking.
func refine_materials(base: String) -> Array:
	var kind := "Elunium" if base == "Elunium" else "Oridecon"   # Phracon / Emveretarcon weapons take Oridecon's
	return [base, "Enriched_" + kind, "HD_" + kind]


## A step's success chance (%) with a material: Enriched closes a third of the gap to 100%.
func refine_rate(material: String, base_rate: int) -> int:
	if material.begins_with("Enriched_"):
		return mini(100, base_rate + (100 - base_rate) / 3)
	return base_rate


## Pre-renewal over-refine (db/pre-re/refine.yml RandomBonus): past the safe level each refine adds
## a random 1..n to the weapon's base damage. Weapon level 1-4: safe +7/+6/+5/+4, +3/+5/+8/+14 each.
func overrefine(id: String, level: int) -> int:
	if item_type(id) != "weapon" or level <= 0:
		return 0
	var wl := clampi(int(item(id).get("weapon_level", 1)), 1, 4)
	var safe: int = [7, 6, 5, 4][wl - 1]
	return maxi(0, level - safe) * int([3, 5, 8, 14][wl - 1])


## Total ATK (weapons) or DEF*100 (armor) granted by refining to `level`.
func refine_bonus(id: String, level: int) -> int:
	var total := 0
	for l in range(1, level + 1):
		total += int(refine_row(id, l).get("bonus", 0))
	return total


# ------------------------------------------------------------------ icons + text

var card_art: CardArt


## The card's illustration from the RO client (tools/import_card_art.py), null when it has none.
func card_illust(id: String) -> Texture2D:
	if item(id).has("card_of"):                # a cosmic card: its card's illustration
		return card_illust(String(item(id).card_of))
	var p := "res://assets/ui/cards/%d.webp" % int(item(id).get("num", -1))
	return load(p) if item_type(id) == "card" and ResourceLoader.exists(p) else null


func icon(id: String) -> Texture2D:
	if item(id).has("costume_of"):             # a costume twin: its headgear's icon
		return icon(String(item(id).costume_of))
	if item(id).has("card_of"):                # a cosmic card: its card's
		return icon(String(item(id).card_of))
	# an "icon" that names another item, not a picture file: that item's icon (a cosmic pet egg shows
	# its pet's egg, a cosmic taming item the item it mirrors; 105 of them showed the plain placeholder)
	var named := String(item(id).get("icon", ""))
	if named != "" and named != id and items.has(named) and not ResourceLoader.exists(ICON_DIR % named):
		return icon(named)
	# owner 2026-11-13: "fill the 134 gaps": an item without a client icon shows a look-alike's
	# client icon or one of our own (data/item_icons.json)
	var fill: Dictionary = icon_fill.get(id, {})
	if not fill.is_empty() and (not item(id).has("icon") or not ResourceLoader.exists(ICON_DIR % String(item(id).icon))):
		var p := ("res://assets/icons/ro/%d.png" % int(fill.ro)) if fill.has("ro") else (ICON_DIR % String(fill.get("icon", "")))
		if not _icon_cache.has(p):
			_icon_cache[p] = load(p) if ResourceLoader.exists(p) else null
		if _icon_cache[p] != null:
			return _icon_cache[p]
	# the RO client's own icon (cards: RO's card icon), unless the item names an icon of its own
	if not item(id).has("icon"):
		var ro := "res://assets/icons/ro/%d.png" % int(item(id).get("num", -1))
		if not _icon_cache.has(ro):
			_icon_cache[ro] = load(ro) if ResourceLoader.exists(ro) else null
		if _icon_cache[ro] != null:
			return _icon_cache[ro]
	if item_type(id) == "card" and card_art != null:     # no client icon: a render of its monster
		var t: Texture2D = card_art.texture(id)
		if t:
			return t
	var key := ItemIcons.icon_for(id, item(id))
	if not _icon_cache.has(key):
		var path := ICON_DIR % key
		_icon_cache[key] = load(path) if ResourceLoader.exists(path) else load(ICON_DIR % "etc")
	return _icon_cache[key]


func skill_icon(id: String) -> Texture2D:
	var p := "res://assets/icons/skills/%s.png" % id      # the RO client's icon (tools/import_skill_icons.py)
	if not _icon_cache.has(p):
		_icon_cache[p] = load(p) if ResourceLoader.exists(p) else null
	return _icon_cache[p] if _icon_cache[p] != null else icon("Blessing_10_Scroll")


## Generated description (no client text): stats, bonuses, requirements.
## Item text: the RO client's description (BBCode colours) when there is one; `plain` strips
## the codes for one-line labels.
## rAthena item scripts (GearScript): every item's and combo's bonuses, read once at start.
func _parse_item_scripts() -> void:
	var all_scripts: Array = []
	for id in items:
		if items[id] is Dictionary and (items[id] as Dictionary).has("script"):
			all_scripts.append(String(items[id].script))
	var combo_src: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/db/item_combos.json")) if FileAccess.file_exists("res://data/db/item_combos.json") else []
	for cmb in combo_src:
		all_scripts.append(String(cmb.script))
	GearScript.learn_names(all_scripts)
	for id in items:
		var d = items[id]
		if not (d is Dictionary) or not d.has("script"):
			continue
		var p := parse_script(String(d.script), d.get("bonus", {}))
		for k in p:
			d[k] = p[k]
	# equipment combos (rAthena item_combos): every item of a set worn adds the set's script
	combos = []
	if FileAccess.file_exists("res://data/db/item_combos.json"):
		for cmb in combo_src:
			var p := parse_script(String(cmb.script), {})
			p["items"] = cmb.items
			combos.append(p)


var combos: Array = []    ## [{"items": [...], "bonus", "b2", "grants"}]


## An item / combo script, read by GearScript: the unconditional bonuses (bonus, b2, grants, flags,
## fx) and the conditional ones (cond: refine / job / stat checks, decided when worn). The
## imported `bonus` folded conditional lines in as always-on (Nine Tail's Flee +20 at any
## refine), so the script's own reading replaces it.
func parse_script(script: String, base_bonus: Dictionary) -> Dictionary:
	var acc := GearScript.parse(script)
	var out := {}
	for k in ["b2", "grants", "flags", "fx", "cond"]:
		if not acc[k].is_empty():
			out[k] = acc[k]
	if acc.has("dyn"):
		out["dyn"] = acc.dyn
	if not (acc.bonus as Dictionary).is_empty():
		out["bonus"] = acc.bonus
	elif not base_bonus.is_empty() and script.strip_edges() == "":
		out["bonus"] = base_bonus
	elif not base_bonus.is_empty():
		out["bonus"] = {}
	return out


static var _navi_rx := RegEx.create_from_string("<NAVI>(.*?)<INFO>([^,<]+),(\\d+),(\\d+)[^<]*</INFO></NAVI>")
static var _color_rx := RegEx.create_from_string("\\[color=#([0-9A-Fa-f]{6})\\]")


## The client's item text on our windows: NAVI links read as "Name (map x,y)", and the colours
## it chose for a white panel (dark blue #0000CC...) are lifted when the window skin is dark.
var _base_level_rx := RegEx.create_from_string("Base Level (\\d+)")
var _box_count_rx := RegEx.create_from_string("contains 1 (\\d+) ")
var _crate_rx := RegEx.create_from_string("getitem \"([^\"]+)\",(\\d+);")


func _client_text(t: String) -> String:
	t = _navi_rx.sub(t, "$1 ($2 $3,$4)", true)
	# (the client's own typo on the Doram charms: "^0009900Picky Peck" is green ^009900 with a
	# stray 0 before it; read as written it gave a dark blue "0Picky Peck")
	t = t.replace("[color=#000990]0", "[color=#009900]")
	# ("A box contains 1 30 Yggdrasil Seed": the count the client meant is the second number)
	t = _box_count_rx.sub(t, "contains $1 ", true)
	if UITheme.PANEL_BG.get_luminance() >= 0.5:
		return t
	var out := ""
	var at := 0
	for m in _color_rx.search_all(t):
		var c := Color.html(m.get_string(1))
		if c.get_luminance() < 0.45:
			c = c.lerp(Color.WHITE, 0.55)
		out += t.substr(at, m.get_start() - at) + "[color=#%s]" % c.to_html(false)
		at = m.get_end()
	return out + t.substr(at)


func describe(id: String, refine := 0, plain := false) -> String:
	var d := item(id)
	if d.is_empty():
		return id
	var ri: Dictionary = item_info.get(id, {})
	if not ri.is_empty() and not (ri.desc as Array).is_empty() and not d.has("icon") and not d.has("desc"):
		var t := _client_text("\n".join(ri.desc))
		# the client's text speaks of renewal's levels ("Base Level 100" .. 200): this world ends at
		# 99, and the line says the level the game really asks for (owner 2026-11-11)
		var need := int(d.get("equip_level", 0))
		if need > 0:
			for m in _base_level_rx.search_all(t):
				if int(m.get_string(1)) > 99 or need >= 99:
					t = t.replace(m.get_string(0), "Base Level %d" % need)
		if d.has("note"):
			t += "\n[color=#3a7]%s[/color]" % String(d.note)
		if bool(d.get("gradable", false)):
			t += "\n[color=#3a7]Gradable: the Grade Enhancer can raise it to Grade D, C, B and A.[/color]"
		if refine > 0 and d.get("type", "") in ["weapon", "armor"]:
			t += "\n[color=#3a7]Refine +%d: %s +%d[/color]" % [refine, ("MATK" if refine_gives_matk(id) else "ATK") if d.type == "weapon" else "DEF", refine_bonus(id, refine) / 100]
		if plain:
			var rx := RegEx.create_from_string("\\[/?[^\\]]*\\]")
			t = rx.sub(t, "", true).replace("[lb]", "[")
		return t
	var lines: Array = []
	if d.has("desc"):
		lines.append(d.desc)
	if bool(d.get("crate", false)):
		# a Cosmos Shop crate (tools/pipeline/cosmos_boxes.py): what is inside, read from its own script, each thing
		# by the name it has in the player's language
		var inside := PackedStringArray()
		for m in _crate_rx.search_all(String(d.get("script", ""))):
			inside.append("%s x %s" % [item_name(m.get_string(1)), m.get_string(2)])
		if not inside.is_empty():
			lines.append(I18n.text("Contains: %s.") % ", ".join(inside))
	if d.has("note"):
		lines.append(String(d.note))
	match d.get("type", "etc"):
		"weapon":
			lines.append("%s · Weapon Level %d" % [String(d.get("subtype", "Weapon")).replace("1h", "One-handed ").replace("2h", "Two-handed "), int(d.get("weapon_level", 1))])
			if refine_gives_matk(id):
				lines.append("ATK %d%s" % [int(d.atk), (" (+%d MATK refine)" % (refine_bonus(id, refine) / 100)) if refine > 0 else ""])
			else:
				lines.append("ATK %d%s" % [int(d.atk), (" (+%d refine)" % (refine_bonus(id, refine) / 100)) if refine > 0 else ""])
		"armor":
			var slots: Array = []
			for s in equip_slots(id):
				slots.append(SLOT_NAMES.get(s, s))
			lines.append(" + ".join(slots))
			if int(d.get("def", 0)) > 0 or refine > 0:
				lines.append("DEF %d%s" % [int(d.get("def", 0)), (" (+%d refine)" % (refine_bonus(id, refine) / 100)) if refine > 0 else ""])
		"usable":
			var u: Dictionary = d.get("use", {})
			match u.get("type", ""):
				"heal":
					if int(u.hp[1]) > 0:
						lines.append("Restores %d ~ %d HP." % [int(u.hp[0]), int(u.hp[1])])
					if int(u.sp[1]) > 0:
						lines.append("Restores %d ~ %d SP." % [int(u.sp[0]), int(u.sp[1])])
				"percent_heal":
					lines.append("Restores %d%% HP and %d%% SP." % [int(u.hp), int(u.sp)])
				"teleport":
					lines.append("Returns you to your save point." if u.return_save else "Teleports you to a random spot on the map.")
				"status":
					lines.append(Buffs.describe(String(u.sc), int(u.get("value", 0)), int(u.get("duration", 0))))
		"card":
			lines.append("Card · Compound on: %s" % ", ".join(d.get("locations", ["?"])).replace("_", " "))
			lines.append("[color=#9fb4d8]Double-click to choose the gear to compound it into.[/color]")
		"enchant":
			var where: Array = d.get("locations", ["Any"])
			lines.append("Enchant stone · %s" % ("any gear" if where.has("Any") else ", ".join(where).replace("_", " ")))
			lines.append("[color=#9fb4d8]Double-click to choose the gear to enchant. A piece holds four stones, less its card slots.[/color]")
	if not d.has("twice"):        # (a cosmic card's text lists its card's effects, said to count twice)
		for b in d.get("bonus", {}):
			lines.append(_bonus_text(b, int(d.bonus[b])))
	if int(d.get("slots", 0)) > 0:
		lines.append("Slots: %d" % int(d.slots))
	if int(d.get("equip_level", 0)) > 0:
		lines.append("Required level: %d" % int(d.equip_level))
	if d.has("jobs") and not d.jobs.has("All"):
		var names: Array = []
		for j in d.jobs:
			if JobMeta.tier(j) <= 1 and not JobMeta.is_trans(j):
				names.append(JobMeta.display(j))
		if names.size() > 0:
			lines.append("Jobs: %s (and their advanced classes)" % ", ".join(names))
	lines.append("Weight: %s" % _weight_text(int(d.get("weight", 0))))
	return "\n".join(lines)


func _weight_text(w: int) -> String:
	return str(w / 10) if w % 10 == 0 else "%.1f" % (w / 10.0)


const BONUS_TEXT := {
	"Str": "STR", "Agi": "AGI", "Vit": "VIT", "Int": "INT", "Dex": "DEX", "Luk": "LUK",
	"AllStats": "All Stats", "MaxHP": "MaxHP", "MaxSP": "MaxSP", "MaxHPrate": "MaxHP %", "MaxSPrate": "MaxSP %",
	"BaseAtk": "ATK", "Atk": "ATK", "Def": "DEF", "Mdef": "MDEF", "Hit": "HIT", "Flee": "FLEE",
	"Flee2": "Perfect Dodge", "Critical": "CRIT", "AspdRate": "ASPD %", "MatkRate": "MATK %",
	"Matk": "MATK", "HPrecovRate": "HP Recovery %", "SPrecovRate": "SP Recovery %", "Speedrate": "Movement Speed %",
	"CastRate": "Cast Time %", "AtkRate": "ATK %", "CritAtkRate": "Critical Damage %",
}


## "STR +2, Perfect Dodge +1" for a card or enchant stone.
func bonus_summary(id: String) -> String:
	var b: Dictionary = item(id).get("bonus", {})
	var x := 2 if item(id).has("twice") else 1         # a cosmic card: twice its card
	var parts: Array = []
	for k in b:
		parts.append(_bonus_text(k, int(b[k]) * x))
	return ", ".join(parts) if parts.size() else "special effect"


func _bonus_text(name: String, v: int) -> String:
	var label: String = BONUS_TEXT.get(name, name)
	var pct := label.ends_with(" %")
	if pct:
		label = label.trim_suffix(" %")
	return "%s %s%d%s" % [label, "+" if v >= 0 else "", v, "%" if pct else ""]
