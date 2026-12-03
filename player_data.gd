extends Node
## The active character: stats, levels, skills, inventory, equipment, hotkeys.
## Formulas follow rAthena's pre-renewal rules using the imported job tables.
## Equipped items stay in the inventory (as in RO) and are referenced by uid.

signal changed                 ## anything stat-related changed
signal inventory_changed       ## inventory, storage or equipment changed
signal leveled_up(kind: String)
signal item_obtained(id: String, amount: int)
signal job_changed(job: String)

const STATS := ["str", "agi", "vit", "int", "dex", "luk"]
const EQUIP_SLOTS := ["head_top", "head_mid", "head_low", "armor", "weapon", "shield", "garment", "shoes",
	"accessory_l", "accessory_r"]
const COSTUME_SLOTS := ["costume_head_top", "costume_head_mid", "costume_head_low", "costume_garment"]
const MAX_STAT := 99
## owner 2026-10-24: "inventory ought to have 150 slots, base weight limit shall be increased by
## 25%, storage space shall be 1000 items"
const MAX_INVENTORY := 150
const STORAGE_FEE := 40
const MAX_STORAGE := 1000
const BASE_WEIGHT_MULT := 1.25   ## on each job's base weight limit (STR, Enlarge Weight Limit and Gym Passes add on top)
## Cloth dyes (stylist, @dye): [name, hue shift in turns, saturation x, value x]; 0 = the outfit's
## own colours. Applied to the outfit only (the toon shader masks skin tones).
## Clothes / costume dyes (Dyes, owner_pbr dye_*): [name, the colour's hue, saturation x (grey cloth
## takes 0.6 x it), value x, the accent tint its pale trims take, -]. A dye sets its own colour
## on the model's main colour (Crimson is always crimson); the model's other colours stay.
## Crimson: deep and saturated, a true red (owner 2026-10-23: "the crimson costumes are looking
## pink instead of red"; at grey cloth's 0.6 x saturation a bright red reads as rose). Violet the
## same way: a real purple, not lavender (owner 2026-10-23).
const CLOTH_DYES := [["Original", 0.0, 1.0, 1.0, Color.WHITE, 0.0],
	["Crimson", 0.995, 1.5, 0.78, Color(1.0, 0.84, 0.5), 0.72], ["Azure", 0.585, 1.1, 1.0, Color(0.9, 0.95, 1.0), 0.62],
	["Emerald", 0.38, 1.05, 0.92, Color(1.0, 0.84, 0.5), 0.58], ["Violet", 0.775, 1.45, 0.72, Color(0.9, 0.93, 1.0), 0.55],
	["Gold", 0.115, 1.2, 1.08, Color(1.0, 0.96, 0.9), 0.7], ["Midnight", 0.63, 0.9, 0.62, Color(0.85, 0.9, 1.0), 0.5],
	["Snow", 0.6, 0.15, 1.3, Color(1.0, 0.84, 0.5), 0.05], ["Rose", 0.93, 0.9, 1.08, Color(1.0, 0.95, 0.97), 0.48],
	["Orange", 0.07, 1.6, 1.38, Color(1.0, 0.9, 0.62), 0.66],        # owner 2026-10-23 (new dyes go at the end: saves hold indices)
	["Black", 0.62, 0.14, 0.085, Color(0.55, 0.58, 0.66), 0.05]]       # owner 2026-11-16 "add black to the clothes coloring options"; 2026-11-17 "I want the black dye option to really look BLACK instead of gray coal"
const HAIR_STYLES := ["short", "spiky", "long", "bun", "ponytail", "twintails", "bob"]
const HAIR_COLORS := [Color(0.5, 0.3, 0.18), Color(0.16, 0.14, 0.16), Color(0.92, 0.78, 0.42),
	Color(0.78, 0.22, 0.18), Color(0.25, 0.4, 0.82), Color(0.92, 0.92, 0.95), Color(0.96, 0.55, 0.72),
	Color(0.3, 0.62, 0.35), Color(0.55, 0.35, 0.75)]

## Hairstyles offered for a gender: the owner's VRoid styles ("1".."N", RO hairstyle ids)
## first, then the code-generated placeholder styles.
static func hair_styles_for(g: String) -> Array:
	VisualDB.load_all()
	var nums: Array = []
	for h in VisualDB.hair.values():
		if h.gender == g and h.style > 0 and not VisualDB.retired(h.style, g):
			nums.append(h.style)
	nums.sort()
	# (no "0" / original hairstyle any more: the owner's Novice base is bald, hair is always a style)
	var out: Array = []
	out.append_array(nums.map(func(n): return str(n)))
	if out.is_empty():         # placeholder styles only until the owner's hairstyles exist
		out.append_array(HAIR_STYLES)
	return out


static func hair_label(style: String) -> String:
	if style == "0":
		return "Original hairstyle"
	return VisualDB.hair_name(int(style)) if style.is_valid_int() else "%s (placeholder)" % style


var char_name := "Adventurer"
var gender := "M"
var hair_style := "short"
var hair_color := 0
## The face the character wears (owner 2026-11-28): an index into SharedHead.FACES for its gender; 0 = the default one.
var face := 0
var cloth_color := 0
var cloth_accent := 0                 ## the clothes' accents' dye (CLOTH_DYES index; the Stylist)
var gym_pass := 0          ## Weight Maxxer workouts (+200 carry weight each, up to 10)
var job := "Novice"
var previous_second := ""      ## 2nd job before rebirth (decides the transcendent path)
var base_level := 1
var job_level := 1
var base_exp := 0
var job_exp := 0
var stats := {"str": 5, "agi": 5, "vit": 5, "int": 5, "dex": 5, "luk": 5}
var status_points := 0
var skill_points := 0
var skills: Dictionary = {}
var zeny := 500
var hp := 1
var sp := 1
var inventory: Array = []      ## [{"uid", "id", "amount", "refine"}]
var equipment: Dictionary = {} ## slot -> uid (0 = empty)
var skill_bar: Array = []      ## keys 1-9: skill ids
var item_bar: Array = []       ## Shift+1-9: item ids (consumables/gear)
var quick_slots := {"q": "", "e": ""}  ## Q / E: consumable or gear
var save_point := {"map": "new_1-1", "cell": [52, 91]}
var friends: Array = []        ## [{"name", "job", "level"}] (Alt+H)
var mailbox: Array = []        ## letters received (Mail, Alt+M)
var mail_outbox: Array = []    ## letters waiting for a player who isn't online (Mail.on_player_seen)
var mail_known: Array = []     ## players met online: letters can be addressed to them
var mail_day := {}             ## {"date", "n"}: letters sent today (Mail.DAILY)
var visited: Array = []        ## cities discovered by entering them (Kafra / @go destinations)
var quests: Dictionary = {}    ## quest id -> {"step": int, "kills": {}, "data": {}}
var mercenaries: Array = []    ## hired mercenary class ids
var scroll_mercs := {}         ## mercenary scrolls: class -> {"name", "until": unix time}
var autoloot := -1             ## -1 off, otherwise max drop chance (%) auto-looted
var mounted := false
var mount_model := ""           ## the mount last ridden ("" = the Dino): the Rental Master's Peco Peco look, a mount item's
var mount_dyes := {}            ## mount model -> CLOTH_DYES index (the Costume Tailor's "Dye a mount"); undyed ones are absent
var cart := false          ## Pushcart rented (Merchant classes)
var cart_items: Array = []     ## what the Pushcart carries: [{"id", "amount", "refine", ...}] (it stays loaded between rentals)
const CART_MAX_WEIGHT := 80000     ## rAthena max_cart_weight (8000 as shown)
const CART_MAX_ITEMS := 100
var falcon := false        ## Falcon rented (Hunter / Sniper)
var pet_eggs := {}         ## egg item -> saved pet {name, intimacy, hunger} (returned to the egg)
var builds: Array = []     ## saved builds: stats, skills, gear, hotbars (scripts/player/builds.gd)
var buffs: Dictionary = {}     ## runtime only
var st: Dictionary = {}        ## derived stats (see recalc)
var _next_uid := 1
const WORLD_VERSION := 2   ## 2 = full imported world (cell coordinates)


func _ready() -> void:
	new_character({})


# ------------------------------------------------------------------ character lifecycle

func new_character(info: Dictionary) -> void:
	char_name = info.get("name", "Adventurer")
	gender = info.get("gender", "M")
	hair_style = info.get("hair_style", "short")
	hair_color = int(info.get("hair_color", 0))
	face = int(info.get("face", 0))
	cloth_color = int(info.get("cloth_color", 0))
	cloth_accent = int(info.get("cloth_accent", 0))
	job = "Summoner" if String(info.get("race", "Human")) == "Doram" else "Novice"     # the Doram race starts as a Summoner
	previous_second = ""
	base_level = 1
	job_level = 1
	base_exp = 0
	job_exp = 0
	stats = info.get("stats", {"str": 5, "agi": 5, "vit": 5, "int": 5, "dex": 5, "luk": 5}).duplicate()
	status_points = 0
	skill_points = 0
	skills = {"SU_BASIC_SKILL": 1} if job == "Summoner" else {"NV_FIRSTAID": 1}
	zeny = 500
	inventory = []
	equipment = {}
	for s in EQUIP_SLOTS + COSTUME_SLOTS:
		equipment[s] = 0
	ammo_uid = 0
	_next_uid = 1
	var blade := "Newbie_Foxtail" if job == "Summoner" else "Knife"          # a Doram's first weapon: the Short Foxtail Staff
	add_item(blade, 1, false)
	add_item("Doram_Only_Suit_J" if job == "Summoner" else "Cotton_Shirt", 1, false)
	add_item("Red_Potion", 5, false)
	add_item("Wing_Of_Fly", 3, false)
	add_item("Wing_Of_Butterfly", 1, false)
	equip(int(inventory[0].uid))
	equip(int(inventory[1].uid))
	skill_bar = ["" if job == "Summoner" else "NV_FIRSTAID", "", "", "", "", "", "", "", ""]
	item_bar = ["Red_Potion", "Wing_Of_Fly", "Wing_Of_Butterfly", blade, "", "", "", "", ""]
	quick_slots = {"q": "Red_Potion", "e": ""}
	save_point = {"map": "lasa_fild01", "cell": [47, 297]} if job == "Summoner" and FileAccess.file_exists("res://data/maps/lasa_fild01.json") else {"map": "new_1-1", "cell": [52, 91]}       # (owner 2026-12-01: "new characters shall start their journey at training grounds 52 91")
	visited = []
	builds = []
	quests = {("doram" if String(save_point.map) == "lasa_fild01" else "training"): {"step": 0, "kills": {}, "data": {}}}
	mercenaries = []
	scroll_mercs = {}
	autoloot = -1
	buffs = {}
	recalc()
	hp = max_hp()
	sp = max_sp()


# ------------------------------------------------------------------ derived stats

func job_bonus() -> Dictionary:
	var out := {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0}
	var table: Dictionary = GameDB.job(job).get("bonus_stats", {})
	for lv in table:
		if int(lv) <= job_level:
			for s in table[lv]:
				if out.has(s):
					out[s] += int(table[lv][s])
	return out


func _equip_bonus() -> Dictionary:
	if _gear_resolved.is_empty() and not equipment.is_empty():
		_equip_bonus2()
	var b := {}
	for r in _gear_resolved:
		var bonus: Dictionary = r.get("bonus", {})
		for k in bonus:
			b[k] = int(b.get(k, 0)) + int(bonus[k])
	var lb := Pets.loyal_bonus()          # a Loyal pet's bonus (pet_db)
	for k in lb:
		b[k] = int(b.get(k, 0)) + int(lb[k])
	# bonuses that stand for others (rAthena pc_bonus): bAgiVit, bAllTraitStats
	if b.has("AgiVit"):
		for k in ["Agi", "Vit"]:
			b[k] = int(b.get(k, 0)) + int(b.AgiVit)
	if b.has("AllTraitStats"):
		for k in ["Pow", "Sta", "Wis", "Spl", "Con", "Crt"]:
			b[k] = int(b.get(k, 0)) + int(b.AllTraitStats)
	return b


## Equipment combos whose every item is worn (cards in worn gear count, like rAthena).
func active_combos() -> Array:
	var worn := {}
	var seen := {}
	for slot in EQUIP_SLOTS:
		var uid: int = equipment.get(slot, 0)
		if uid == 0 or seen.has(uid):
			continue
		seen[uid] = true
		var e := entry(uid)
		for src in [String(e.get("id", ""))] + Array(e.get("cards", [])):
			worn[String(src)] = true
	# ...and the ammunition in the ammo slot, worn as rAthena counts it (owner 2026-11-17: "gust bow is not
	# activating wind blade skill": its Wind Blade is the Gust Bow + Arrow of Wind combo)
	if ammo_uid != 0:
		var am := entry(ammo_uid)
		if not am.is_empty():
			worn[String(am.get("id", ""))] = true
	return GameDB.combos.filter(func(c): return (c.items as Array).all(func(i): return worn.has(String(i))))


func skill_level(id: String) -> int:
	if id.begins_with("GD_"):
		return Guild.skill_level(id)        # the guild's skills, its master's to use
	return maxi(int(skills.get(id, 0)), int(granted_skills.get(id, 0)))   # gear can grant skills


var granted_skills := {}     ## skill -> level from equipment scripts (`skill "X",n`)
var bonus2 := {}             ## AddRace / SubEle / AddEff ... summed over gear, cards, enchants
var gear_flags := {}         ## NoGemStone, DefEle: "Water"... from worn gear (GearScript flags)
var gear_fx: Array = []      ## AutoSpell, AddMonsterDropItem, AddEffWhenHit... (GearScript fx)
var _gear_resolved: Array = []   ## each worn piece / card / enchant / combo, conditions decided
var gear_bonus := {}         ## the summed single-value bonuses (SPDrainValue, ClassChange...)
var temp_gear: Array = []    ## Autobonus: [GearScript acc, until msec] worn for a while


func add_temp_gear(acc: Dictionary, ms: int) -> void:
	temp_gear.append([acc, Time.get_ticks_msec() + maxi(ms, 100)])
	recalc()
	changed.emit()


## Drops the Autobonus effects whose time is up (true when something ended).
func expire_temp_gear() -> bool:
	var now := Time.get_ticks_msec()
	var n := temp_gear.size()
	temp_gear = temp_gear.filter(func(t): return int(t[1]) > now)
	if temp_gear.size() != n:
		recalc()
		changed.emit()
		return true
	return false


## Every script worn (the gear itself, its cards and enchant stone, active combos), each read with
## its own context: the piece's refine, the character's job, base stats, what else is worn.
func _equip_bonus2() -> void:
	granted_skills = {}
	bonus2 = {}
	gear_flags = {}
	gear_fx = []
	_gear_resolved = []
	var worn := {}
	var pieces: Array = []
	var seen := {}
	for slot in EQUIP_SLOTS:
		var uid: int = equipment.get(slot, 0)
		if uid == 0 or seen.has(uid):
			continue
		seen[uid] = true
		var e := entry(uid)
		for src in [String(e.get("id", ""))] + Array(e.get("cards", [])) + GameDB.stones(e):
			var sd: Dictionary = GameDB.item(String(src))
			# (the piece's grade goes with its own script and with the stone set in it: getenchantgrade())
			pieces.append([sd, int(e.get("refine", 0)), int(e.get("grade", 0))])
			worn[int(sd.get("num", -1))] = true
			if sd.has("twice"):           # a cosmic card: its card's effects twice, and it is its card for sets
				pieces.append([sd, int(e.get("refine", 0)), int(e.get("grade", 0))])
			if sd.has("card_of"):         # (a flat one, COSMIC_FLAT, counts as its card for sets too)
				worn[int(GameDB.item(String(sd.get("card_of", ""))).get("num", -1))] = true
		if RandOpts.count(e) > 0:
			pieces.append([RandOpts.acc(e.opts), 0])          # the gear's random options
	for cmb in active_combos():
		pieces.append([cmb, 0])
	# the ammunition the weapon shoots (owner 2026-11-15: "elemental ammunition shall work
	# accordingly"): its script runs as the gear's does, rAthena's ammo slot: a Stun Arrow stuns,
	# a Holy Arrow hits demons harder, an Incisive Arrow finds criticals; its element is its bAtkEle
	var shot := ammo_in_use()
	if shot != "":
		pieces.append([GameDB.item(shot), 0])
	for t in temp_gear:
		pieces.append([t[0], 0])
	# item statuses: rAthena's status scripts, worn like gear while they last (Buffs.status_acc)
	for sc in buffs:
		if Buffs.script_driven(sc) and Buffs.has(buffs, sc):
			pieces.append([Buffs.status_acc(sc, buffs[sc]), 0])
	var jb := job_bonus()
	var param := {}
	for s in STATS:
		param[s] = int(stats[s]) + int(jb[s])
	var ctx := {"job": job, "base_class": JobMeta.base_class(job), "base_job": JobMeta.base_job(job), "param": param, "worn": worn,
		"base_level": base_level, "job_level": job_level, "skill": func(id: String) -> int: return skill_level(id)}
	for pc in pieces:
		ctx["refine"] = pc[1]
		ctx["grade"] = int(pc[2]) if (pc as Array).size() > 2 else 0
		var r := GearScript.resolve(pc[0], ctx)
		# renewal gear worn in this pre-renewal world ("deep": its level before it came down to
		# 99): the DEF its script adds is on renewal's scale, a tenth of it here, as its own DEF
		if (pc[0] as Dictionary).has("deep") and int((r.get("bonus", {}) as Dictionary).get("Def", 0)) != 0:
			r = r.duplicate(true)
			r.bonus["Def"] = int(round(int(r.bonus.Def) / 10.0))
		_gear_resolved.append(r)
		_add_b2(r)
		for k in r.get("flags", {}):
			gear_flags[k] = r.flags[k]
		gear_fx.append_array(r.get("fx", []))


func _add_b2(it: Dictionary) -> void:
	for s in it.get("grants", {}):
		granted_skills[s] = maxi(int(granted_skills.get(s, 0)), int(it.grants[s]))
	for t in it.get("b2", {}):
		if not bonus2.has(t):
			bonus2[t] = {}
		for k in it.b2[t]:
			bonus2[t][k] = int(bonus2[t].get(k, 0)) + int(it.b2[t][k])


## Worn-gear effects of one type: the fx entries' argument lists (GearScript).
func fx_of(t: String) -> Array:
	var out: Array = []
	for f in gear_fx:
		if String(f.t) == t:
			out.append(f.a)
	return out


## A worn-gear bonus2 value for type `t` and key (an "All" key counts too).
func b2v(t: String, k: String) -> int:
	var d: Dictionary = bonus2.get(t, {})
	return int(d.get(k, 0)) + int(d.get("All", 0))


func recalc() -> void:
	_equip_bonus2()
	var eb := _equip_bonus()
	gear_bonus = eb
	var bm := Buffs.modifiers(buffs, GameDB.weapon_type(equipped_id("weapon")))
	var jb := job_bonus()
	var tot := {}
	var aura := Guild.aura_stats()        # Great Leadership, Glorious Wounds, Cold Heart, Sharp Gaze
	for s in STATS:
		tot[s] = maxi(1, int(stats[s]) + int(jb[s]) + int(eb.get(s.capitalize(), 0)) + int(eb.get("AllStats", 0)) + int(bm[s])
			+ (int(stats[s]) + int(jb[s])) * int(bm.get(s + "_pct", 0)) / 100 + int(aura.get(s, 0)))
	tot["dex"] = int(tot.dex) + skill_level("AC_OWL")
	var trans := 1.25 if JobMeta.is_trans(job) else 1.0
	var jd := GameDB.job(job)
	var weapon_id := equipped_id("weapon")
	var wtype := GameDB.weapon_type(weapon_id)
	var ranged := GameDB.is_ranged_weapon(weapon_id)
	var t_str: int = tot.str
	var t_agi: int = tot.agi
	var t_vit: int = tot.vit
	var t_int: int = tot.int
	var t_dex: int = tot.dex
	var t_luk: int = tot.luk

	# MaxHP / MaxSP exactly as rAthena pre-renewal (src/map/status.cpp status_calc_maxhp_pc /
	# status_calc_maxsp_pc): base from db/pre-re/job_basepoints.yml (data/db/jobs.json base_hp/base_sp)
	var lv_i := clampi(base_level, 1, 999) - 1
	var bhp: Array = jd.get("base_hp", [])
	var bsp: Array = jd.get("base_sp", [])
	var dmax_hp := float(bhp[mini(lv_i, bhp.size() - 1)]) if bhp.size() else 35.0 + base_level * 5.0
	var dmax_sp := float(bsp[mini(lv_i, bsp.size() - 1)]) if bsp.size() else 10.0 + base_level * 1.0
	if t_vit > 0:
		dmax_hp *= 1.0 + t_vit * 0.01
	if t_int > 0:
		dmax_sp *= 1.0 + t_int * 0.01
	dmax_hp *= trans
	dmax_sp *= trans
	dmax_hp += int(eb.get("Vit", 0)) + int(eb.get("AllStats", 0))       # VIT from equipment: +1 HP each
	dmax_sp += int(eb.get("Int", 0)) + int(eb.get("AllStats", 0))
	dmax_hp += int(eb.get("MaxHP", 0)) + skill_level("CR_TRUST") * 200 + int(bm.get("max_hp", 0)) + skill_level("SU_SPRITEMABLE") * 500
	dmax_sp += int(eb.get("MaxSP", 0)) + int(bm.get("max_sp", 0)) + skill_level("SU_SPRITEMABLE") * 50
	if skill_level("SU_POWEROFSEA") > 0:                         # the Doram's sea branch mastered: +10% HP / SP
		dmax_hp += int(dmax_hp * 0.1)
		dmax_sp += int(dmax_sp * 0.1)
	dmax_hp += dmax_hp * int(eb.get("MaxHPrate", 0)) / 100.0
	dmax_sp += dmax_sp * int(eb.get("MaxSPrate", 0)) / 100.0
	dmax_hp += int(dmax_hp * int(bm.get("max_hp_rate", 0)) / 100.0)   # status-change rates (Aegis rounding)
	dmax_sp += int(dmax_sp * int(bm.get("max_sp_rate", 0)) / 100.0)
	var mhp := maxi(1, int(dmax_hp))
	var msp := maxi(1, int(dmax_sp))

	var main_stat := t_dex if ranged else t_str
	var side_stat := t_str if ranged else t_dex
	var batk := main_stat + int(pow(main_stat / 10, 2)) + side_stat / 5 + t_luk / 5 + int(eb.get("BaseAtk", 0))
	var weapon_refine := int(entry(equipment.get("weapon", 0)).get("refine", 0))
	# pre-renewal: refine ATK is not part of the random weapon roll (added after DEF, see Combat)
	var watk := (int(GameDB.item(weapon_id).get("atk", 0)) + int(eb.get("Atk", 0))) * (100 + int(eb.get("WeaponAtkRate", 0))) / 100
	var refine_atk := GameDB.refine_bonus(weapon_id, weapon_refine) / 100
	var refine_matk := 0
	if GameDB.refine_gives_matk(weapon_id):      # a staff's refinement is magic (owner 2026-11-18)
		refine_matk = refine_atk
		refine_atk = 0

	var hard_def := int(eb.get("Def", 0))
	var refine_def := 0
	var seen := {}
	for slot in EQUIP_SLOTS:
		var uid: int = equipment.get(slot, 0)
		if uid == 0 or seen.has(uid) or slot == "weapon":
			continue
		seen[uid] = true
		var e := entry(uid)
		hard_def += int(GameDB.item(String(e.id)).get("def", 0))
		refine_def += GameDB.refine_bonus(String(e.id), int(e.get("refine", 0)))
	hard_def = mini(99, hard_def + refine_def / 100)

	var aspd_table: Dictionary = jd.get("base_aspd", {})
	# a weapon every job may hold (a Knife on a Druid) that the class's own table doesn't list: the
	# Novice's speed with it (the Swordman's for two-handers), not 2 s a swing (owner 2026-10-24: "aspd on druid classes looks weird")
	var amotion := float(aspd_table.get(wtype, (GameDB.job("Novice").get("base_aspd", {}) as Dictionary).get(wtype,
		(GameDB.job("Swordman").get("base_aspd", {}) as Dictionary).get(wtype, 2000))))
	if equipment.get("shield", 0) != 0:
		amotion += float(aspd_table.get("Shield", 0))
	amotion -= amotion * (4.0 * t_agi + t_dex) / 1000.0
	var aspd_rate := int(bm.aspd_rate) + int(eb.get("AspdRate", 0))
	if wtype in ["Revolver", "Rifle", "Gatling", "Shotgun", "Grenade"]:
		aspd_rate += (skill_level("GS_SINGLEACTION") + 1) / 2 if skill_level("GS_SINGLEACTION") > 0 else 0      # Single Action: 1 % a two levels
	if riding():                  # a Peco Peco: half the attack speed, Cavalier Mastery gives it back (10% a level)
		aspd_rate -= 50 - 10 * skill_level("KN_CAVALIERMASTERY")
	amotion -= 10.0 * int(eb.get("Aspd", 0))      # bAspd: flat ASPD points (rAthena: 10 ms of attack motion each)
	# ASPD 190 at most (amotion 100 ms), Settings > Rates "Attack speed cap" raises it up to 199
	var aspd_cap := clampi(int(Settings.get_value("aspd_cap")), 190, 199)
	amotion = maxf((200.0 - aspd_cap) * 10.0, amotion * (100.0 - aspd_rate) / 100.0)

	var range_m := 1.3
	if ranged:
		range_m = float(GameDB.item(weapon_id).get("range", 5)) + skill_level("AC_VULTURE") + 0.5
	if skill_level("SU_SOULATTACK") > 0:                           # Soul Attack: the Doram strikes from afar
		range_m = maxf(range_m, 8.5)
		ranged = true
	var matk_mult := 1.0 + (int(bm.matk_rate) + int(eb.get("MatkRate", 0)) + (20 if skill_level("SU_POWEROFLAND") > 0 else 0)) / 100.0
	# attack element: an endow first, then (bows) the arrow's, then the weapon's own (bAtkEle)
	var elem: String = bm.element
	# the weapon's own ammunition (arrows for bows, bullets for guns, spheres for launchers)
	var arrow := ammo_id() if GameDB.attack_ammo(wtype) != "" and ammo_type() == GameDB.attack_ammo(wtype) else ""
	var arrow_flags: Dictionary = GearScript.resolve(GameDB.item(arrow), {}).get("flags", {}) if arrow != "" else {}
	if elem == "":
		elem = String(arrow_flags.get("AtkEle", gear_flags.get("AtkEle", "")))

	st = {
		"str": t_str, "agi": t_agi, "vit": t_vit, "int": t_int, "dex": t_dex, "luk": t_luk,
		"job_bonus": jb, "max_hp": maxi(1, mhp), "max_sp": maxi(1, msp),
		"batk": batk + int(bm.atk), "watk": watk, "refine_atk": refine_atk, "mastery": _mastery_atk(wtype),
		"atk_rate": int(bm.atk_rate) + int(eb.get("AtkRate", 0)) + int(bm.get("long_atk_rate" if ranged else "short_atk_rate", 0))
			+ int(eb.get("LongAtkRate" if ranged else "ShortAtkRate", 0)),
		"weapon_type": wtype, "weapon_level": int(GameDB.item(weapon_id).get("weapon_level", 1)), "ranged": ranged,
		"ride_spear": riding() and (wtype == "1hSpear" or wtype == "2hSpear"),
		"matk_min": int((t_int + pow(t_int / 7, 2) + int(eb.get("Matk", 0)) + int(bm.get("matk", 0)) + refine_matk) * matk_mult),
		"matk_max": int((t_int + pow(t_int / 5, 2) + int(eb.get("Matk", 0)) + int(bm.get("matk", 0)) + refine_matk) * matk_mult),
		"hard_def": hard_def, "def_rate": int(bm.def_rate), "mdef": int(eb.get("Mdef", 0)) + int(bm.mdef),
		"hit": (base_level + t_dex + int(eb.get("Hit", 0)) + skill_level("AC_VULTURE") + skill_level("SU_POWEROFLIFE") * 20 + int(bm.get("hit", 0))) * (100 + int(bm.get("hit_pct", 0))) / 100,
		"flee": base_level + t_agi + int(eb.get("Flee", 0)) + int(bm.flee) + skill_level("TF_MISS") * 3 + skill_level("SU_POWEROFLIFE") * 20,
		"flee2": 1 + t_luk / 10 + int(eb.get("Flee2", 0)) + int(bm.get("flee2", 0)),
		"crit": (1.0 + t_luk * 0.3 + int(eb.get("Critical", 0)) + float(bm.get("crit", 0.0)) + skill_level("SU_POWEROFLIFE") * 20) * (2.0 if wtype == "Katar" else 1.0),
		"cast_rate": int(bm.get("cast_rate", 0)) + int(eb.get("Castrate", 0)), "block_rate": int(bm.get("block_rate", 0)),
		# card / gear rates (GearScript): SP cost, after-cast delay, Heal power, ranged defence
		"sp_rate": int(eb.get("UseSPrate", 0)), "delay_rate": int(eb.get("DelayRate", 0)) + int(eb.get("Delayrate", 0)), "heal_power": int(eb.get("HealPower", 0)),
		"long_atk_def": int(eb.get("LongAtkDef", 0)), "no_magic_damage": int(eb.get("NoMagicDamage", 0)),
		"crit_atk_rate": int(eb.get("CritAtkRate", 0)),
		"arrow_atk": int(GameDB.item(arrow).get("atk", 0)) if arrow != "" else 0,
		"overrefine": GameDB.overrefine(weapon_id, weapon_refine),
		"aspd": int((2000.0 - amotion) / 10.0), "attack_delay": amotion * 2.0 / 1000.0,
		"max_weight": int(int(jd.get("max_weight", 20000)) * BASE_WEIGHT_MULT) + t_str * 300 + skill_level("MC_INCCARRY") * 2000 + gym_pass * 2000 + (10000 if riding() else 0),
		"move_speed": 4.6 * (1.0 + (int(bm.speed_rate) + int(eb.get("SpeedRate", 0))) / 100.0),
		"element": elem if elem != "" else "Neutral", "endowed": String(bm.element) != "", "attack_range": range_m,
		"size": "Small" if JobMeta.is_baby(job) else "Medium",
		"exp_rate": int(bm.exp_rate), "job_exp_rate": int(bm.job_exp_rate), "drop_rate": int(bm.drop_rate),
		"damage_taken_rate": int(bm.damage_taken_rate), "sp_regen_mult": int(bm.sp_regen_mult),
		"hp_recov_rate": int(eb.get("HPrecovRate", 0)), "sp_recov_rate": int(eb.get("SPrecovRate", 0)),
	}
	# the level 100+ gear's own bonuses (owner 2026-11-14: "activate the skill effects / bonuses that
	# the gear from cosmic treasure 2 pulls. Just how they work in original RO"), by rAthena:
	# cast time (bVariableCastrate is pre-renewal's bCastrate; renewal's fixed cast, which this world
	# hasn't, counts as cast time too), after-cast delay, perfect hit, ranged criticals, heals received,
	# melee damage taken, and the trait stats (rAthena status_calc: P.ATK = POW / 3 + CON / 5 ...)
	# passives that were learnt and did nothing (2026-11-29, the damage audit; rAthena pre-renewal):
	#   Advanced Katar Mastery 10 + 2 a level % with a katar; Beast Bane +4 a level against Brutes and Insects;
	#   Demon Bane +3 a level against Demons and the Undead element; Dragonology +4 % a level against Dragons;
	#   Weapon Research +2 HIT a level (its +2 ATK is in _mastery_atk)
	if wtype == "Katar" and skill_level("ASC_KATAR") > 0:
		st["katar_rate"] = 10 + 2 * skill_level("ASC_KATAR")
	if skill_level("HT_BEASTBANE") > 0 or skill_level("AL_DEMONBANE") > 0:
		st["mastery_race"] = {"Brute": 4 * skill_level("HT_BEASTBANE"), "Insect": 4 * skill_level("HT_BEASTBANE"), "Demon": 3 * skill_level("AL_DEMONBANE")}
		st["mastery_ele"] = {"Undead": 3 * skill_level("AL_DEMONBANE")}
	if skill_level("SA_DRAGONOLOGY") > 0:
		st["race_rate"] = {"Dragon": 4 * skill_level("SA_DRAGONOLOGY")}
	st["hit"] = int(st.hit) + 2 * skill_level("BS_WEAPONRESEARCH")
	# the Gunslinger's passives with a gun (rAthena pre-re status_calc_pc): Single Action +2 HIT a level, Snake Eye
	# +1 HIT a level (its range is in Player); Single Action's speed is in the ASPD above. Read by nothing before.
	if wtype in ["Revolver", "Rifle", "Gatling", "Shotgun", "Grenade"]:
		st["hit"] = int(st.hit) + 2 * skill_level("GS_SINGLEACTION") + skill_level("GS_SNAKEEYE")
	st["cast_rate"] = int(st.cast_rate) + int(eb.get("VariableCastrate", 0)) + int(eb.get("FixedCastrate", 0))
	st["cast_flat"] = int(eb.get("FixedCast", 0)) + int(eb.get("VariableCast", 0))
	st["perfect_hit"] = int(eb.get("PerfectHitAddRate", 0))
	if ranged:
		st["crit"] = float(st.crit) + int(eb.get("CriticalLong", 0))
	st["heal_power2"] = int(eb.get("HealPower2", 0))
	st["near_atk_def"] = int(eb.get("NearAtkDef", 0))
	var tp := func(k: String) -> int: return int(eb.get(k, 0))
	st["patk"] = tp.call("PAtk") + tp.call("Pow") / 3 + tp.call("Con") / 5
	st["smatk"] = tp.call("SMatk") + tp.call("Spl") / 3 + tp.call("Con") / 5
	st["res"] = tp.call("Res") + tp.call("Sta") + tp.call("Sta") / 3 * 5
	st["mres"] = tp.call("MRes") + tp.call("Wis") + tp.call("Wis") / 3 * 5
	st["hplus"] = tp.call("HPlus") + tp.call("Crt")
	st["crit_atk_rate"] = int(st.crit_atk_rate) + tp.call("CRate") + tp.call("Crt") / 3
	# the trait points themselves (owner 2026-11-20: only gear gives them: its own bonuses, its cards and its
	# enchant stone; there are no trait points to spend) and what each is worth besides (rAthena status_calc):
	# POW ATK +5, SPL MATK +5, CON HIT and FLEE +2
	for tk in ["Pow", "Sta", "Wis", "Spl", "Con", "Crt"]:
		st[tk.to_lower()] = tp.call(tk)
	st["crate"] = tp.call("CRate") + tp.call("Crt") / 3
	st["batk"] = int(st.batk) + int(st.pow) * 5
	st["matk_min"] = int(st.matk_min) + int(st.spl) * 5
	st["matk_max"] = int(st.matk_max) + int(st.spl) * 5
	st["hit"] = int(st.hit) + int(st.con) * 2
	st["flee"] = int(st.flee) + int(st.con) * 2
	hp = mini(hp, max_hp())
	sp = mini(sp, max_sp())


func _mastery_atk(wtype: String) -> int:
	var m := 0
	if wtype == "Dagger" or wtype == "1hSword":
		m += skill_level("SM_SWORD") * 4
	if wtype == "2hSword":
		m += skill_level("SM_TWOHAND") * 4
	if wtype == "1hSpear" or wtype == "2hSpear":
		m += skill_level("KN_SPEARMASTERY") * (5 if riding() else 4)
	if wtype == "Katar":
		m += skill_level("AS_KATAR") * 3
	if wtype == "Knuckle" or wtype == "Fist":
		m += skill_level("MO_IRONHAND") * 3
	if wtype == "1hAxe" or wtype == "2hAxe":
		m += skill_level("AM_AXEMASTERY") * 3
	if wtype == "Mace":
		m += skill_level("PR_MACEMASTERY") * 3
	if wtype == "Book":
		m += skill_level("SA_ADVANCEDBOOK") * 3
	if wtype == "Musical" or wtype == "Whip":
		m += skill_level("BA_MUSICALLESSON") * 3 + skill_level("DC_DANCINGLESSON") * 3
	return m + skill_level("BS_HILTBINDING") * 4 + skill_level("BS_WEAPONRESEARCH") * 2      # (Weapon Research: +2 ATK a level, any weapon)


func max_hp() -> int:
	return int(st.get("max_hp", 1))


func max_sp() -> int:
	return int(st.get("max_sp", 1))


func weight() -> int:
	var total := 0
	for e in inventory:
		total += int(GameDB.item(String(e.id)).get("weight", 0)) * int(e.amount)
	return total


func max_weight() -> int:
	return int(st.get("max_weight", 20000))


func weight_ratio() -> float:
	return float(weight()) / maxf(1.0, max_weight())


## Carrying more than this character's own limit (a Peco Peco given back, STR lowered, a GM item):
## no step, no attack, no skill until something goes (owner 2026-11-15).
func overweight() -> bool:
	return weight() > max_weight()


# ------------------------------------------------------------------ hp / sp / exp / death

func heal(hp_amount: int, sp_amount := 0) -> void:
	hp = clampi(hp + hp_amount, 0, max_hp())
	sp = clampi(sp + sp_amount, 0, max_sp())
	changed.emit()


## (tests: a character that takes no damage, for shots of dangerous places)
var test_immortal := false


func take_damage(amount: int) -> void:
	if test_immortal:
		return
	hp = maxi(0, hp - amount)
	changed.emit()


func is_dead() -> bool:
	return hp <= 0


func gain_exp(base_amount: int, job_amount: int) -> void:
	base_amount = int(base_amount * (1.0 + int(st.get("exp_rate", 0)) / 100.0))
	job_amount = int(job_amount * (1.0 + int(st.get("job_exp_rate", 0)) / 100.0))
	var max_base := GameDB.max_base_level(job)
	var max_job := GameDB.max_job_level(job)
	if not Game.multi_level_up():
		# official rates: one level per kill at most, what's beyond it is lost (rAthena multi_level_up)
		if base_level < max_base - 1:
			base_amount = mini(base_amount, GameDB.base_exp_needed(job, base_level) - base_exp + GameDB.base_exp_needed(job, base_level + 1) - 1)
		if job_level < max_job - 1:
			job_amount = mini(job_amount, GameDB.job_exp_needed(job, job_level) - job_exp + GameDB.job_exp_needed(job, job_level + 1) - 1)
	if base_level < max_base:
		base_exp += maxi(0, base_amount)
	if job_level < max_job:
		job_exp += maxi(0, job_amount)
	while base_level < max_base and base_exp >= GameDB.base_exp_needed(job, base_level):
		base_exp -= GameDB.base_exp_needed(job, base_level)
		set_base_level(base_level + 1)
	while job_level < max_job and job_exp >= GameDB.job_exp_needed(job, job_level):
		job_exp -= GameDB.job_exp_needed(job, job_level)
		set_job_level(job_level + 1)
	if base_level >= max_base:
		base_exp = 0
	if job_level >= max_job:
		job_exp = 0
	changed.emit()


func set_base_level(level: int, silent := false) -> void:
	level = clampi(level, 1, GameDB.max_base_level(job))
	if level > base_level:
		status_points += GameDB.statpoints_at(level) - GameDB.statpoints_at(base_level)
	base_level = level
	recalc()
	hp = max_hp()
	sp = max_sp()
	if not silent:
		leveled_up.emit("base")
	changed.emit()


func set_job_level(level: int, silent := false) -> void:
	level = clampi(level, 1, GameDB.max_job_level(job))
	if level > job_level:
		skill_points += level - job_level
	job_level = level
	recalc()
	if not silent:
		leveled_up.emit("job")
	changed.emit()


## Pre-renewal death penalty: non-novices lose 1% of the exp needed for the next level.
func apply_death_penalty() -> int:
	if JobMeta.tier(job) == 0:
		return 0
	if Buffs.has(buffs, "SC_LIFEINSURANCE"):        # Life Insurance: no EXP lost, and it's spent
		buffs.erase("SC_LIFEINSURANCE")
		Game.message("Your Life Insurance keeps your EXP.", Game.COLOR_GOOD)
		return 0
	var loss := GameDB.base_exp_needed(job, base_level) / 100
	base_exp = maxi(0, base_exp - loss)
	changed.emit()
	return loss


func base_exp_ratio() -> float:
	var need := GameDB.base_exp_needed(job, base_level)
	return 0.0 if need == 0 else float(base_exp) / need


func job_exp_ratio() -> float:
	var need := GameDB.job_exp_needed(job, job_level)
	return 0.0 if need == 0 else float(job_exp) / need


func stat_cost(stat: String) -> int:
	return (int(stats[stat]) - 1) / 10 + 2


## Highest a base stat goes: 99, 80 for baby classes (rAthena max_baby_parameter); Settings >
## Rates "Stat cap" raises it, babies with it once it's above the default.
func stat_cap() -> int:
	var cap := maxi(MAX_STAT, int(Settings.get_value("stat_cap")))
	if JobMeta.is_baby(job) and cap == MAX_STAT:
		return 80
	return cap


func raise_stat(stat: String, times := 1) -> bool:
	var raised := false
	for i in times:
		var cost := stat_cost(stat)
		if int(stats[stat]) >= stat_cap() or status_points < cost:
			break
		status_points -= cost
		stats[stat] = int(stats[stat]) + 1
		raised = true
	if raised:
		recalc()
		changed.emit()
	return raised


func reset_stats() -> void:
	var refund := 0
	for s in STATS:
		while int(stats[s]) > 1:
			stats[s] = int(stats[s]) - 1
			refund += stat_cost(s)
	status_points += refund
	recalc()
	changed.emit()


# ------------------------------------------------------------------ skills

func skill_tree() -> Array:
	return GameDB.skill_tree(job)


func tree_node(id: String) -> Dictionary:
	for s in skill_tree():
		if s.name == id:
			return s
	return {}


func can_learn(id: String) -> String:
	var node := tree_node(id)
	if node.is_empty():
		return "Your job can't learn that skill."
	if skill_level(id) >= int(node.max):
		return "Already mastered."
	if skill_points <= 0:
		return "No skill points left."
	if job_level < int(node.get("job_level", 0)):
		return "Requires Job Level %d." % int(node.job_level)
	for r in node.get("requires", []):
		if skill_level(String(r.name)) < int(r.level):
			return "Requires %s Lv %d." % [GameDB.skill(String(r.name)).get("name", r.name), int(r.level)]
	return ""


func learn_skill(id: String) -> String:
	var err := can_learn(id)
	if err != "":
		return err
	skills[id] = skill_level(id) + 1
	skill_points -= 1
	recalc()
	changed.emit()
	return ""


## Skill points needed to reach `id` +1 including every missing prerequisite.
## Returns {"plan": [[skill, level], ...] in learn order, "cost": int, "error": String}.
func plan_skill(id: String) -> Dictionary:
	var plan := {}
	var order: Array = []
	var err := [""]
	var visit := func(self_ref: Callable, sid: String, want: int) -> void:
		var node := tree_node(sid)
		if node.is_empty():
			err[0] = "%s isn't part of your job's skill tree." % GameDB.skill(sid).get("name", sid)
			return
		if want > int(node.max):
			err[0] = "Already mastered."
			return
		if job_level < int(node.get("job_level", 0)):
			err[0] = "%s requires Job Level %d." % [GameDB.skill(sid).get("name", sid), int(node.job_level)]
			return
		for r in node.get("requires", []):
			self_ref.call(self_ref, String(r.name), int(r.level))
		var have := maxi(skill_level(sid), int(plan.get(sid, 0)))
		if want > have:
			plan[sid] = want
			if not order.has(sid):
				order.append(sid)
	visit.call(visit, id, skill_level(id) + 1)
	var cost := 0
	var steps: Array = []
	for sid in order:
		cost += int(plan[sid]) - skill_level(sid)
		steps.append([sid, int(plan[sid])])
	return {"plan": steps, "cost": cost, "error": err[0]}


## Learn a skill, first spending points on any prerequisites it still needs.
func learn_with_prereqs(id: String) -> String:
	var p := plan_skill(id)
	if p.error != "":
		return p.error
	if int(p.cost) > skill_points:
		return "Needs %d skill points (you have %d)." % [int(p.cost), skill_points]
	for step in p.plan:
		skills[step[0]] = int(step[1])
	skill_points -= int(p.cost)
	recalc()
	changed.emit()
	return ""


## Jobs whose skill tabs this character has: e.g. Novice, Swordman, Knight.
func job_lineage() -> Array:
	var chain: Array = [job]
	var j := job
	while JobMeta.info(j).has("from"):
		j = JobMeta.info(j).from
		chain.push_front(j)
	return chain


func _reset_for_job() -> void:
	var refund := 0
	for id in skills.keys():
		# (Double Jump stays too, owner 2026-12-01: "the job changer is removing double jump from player when changing
		# classes, prevent that"; a High Novice's as well. Transcending (rebirth) does take it)
		if id in ["NV_FIRSTAID", "NV_BASIC", "SU_BASIC_SKILL", "NV_DOUBLEJUMP"]:
			continue
		refund += int(skills[id])
		skills.erase(id)
	skill_points += refund
	for i in skill_bar.size():
		if String(skill_bar[i]) != "" and not skills.has(String(skill_bar[i])):
			skill_bar[i] = ""


func reset_skills() -> void:
	var refund := 0
	for id in skills.keys():
		if id == "NV_FIRSTAID":
			continue
		refund += int(skills[id])
		skills.erase(id)
	skill_points += refund
	recalc()
	changed.emit()


# ------------------------------------------------------------------ job change

## Remember a city the first time it is entered. Returns true when newly discovered, for the whole
## account (Account.discover: one character's discovery is every character's).
func visit_city(id: String) -> bool:
	var new_here := not visited.has(id)
	if new_here:
		visited.append(id)
	return Account.discover(id) if Account.username != "" else new_here


## A place found, by this character or any other of the account.
func discovered(id: String) -> bool:
	return visited.has(id) or Account.discovered(id)


## Been on this map, any character of the account (a discovered city counts).
func has_been(id: String) -> bool:
	return discovered(id) or Account.saw_map(id)


## Riding as RO counts it (rAthena pc_isriding with KN_RIDING): a Knight's or Crusader's mount. They
## fight and cast from the saddle, Brandish Spear needs it, attack speed halves (Cavalier Mastery gives
## it back), spears strike medium monsters as large ones, Spear Mastery adds 5 a level, +1000 weight.
## Anyone else's mount is for travel: an attack or a skill takes them off it.
func riding() -> bool:
	return mounted and skill_level("KN_RIDING") > 0


## The classes that push a cart (owner 2026-11-14: "carts shall be only used by merchant or super
## novice classes"): the Merchant line (Blacksmith, Alchemist, their transcendent and baby forms) and
## the Super Novice.
static func cart_class(j: String) -> bool:
	var b := JobMeta.base_class(j)
	return b == "Merchant" or b == "Supernovice" or JobMeta.base_job(j) == "Supernovice"


## The cart is taken off (the cart window's or the equipment window's Off); its load stays in it, as
## in RO, for the next cart rented.
func remove_cart() -> void:
	if not cart:
		return
	cart = false
	if Game.main and Game.main.player:
		Game.main.player.refresh_companions()
	recalc()
	changed.emit()


func change_job(new_job: String) -> void:
	if JobMeta.tier(job) == 2 and not JobMeta.is_trans(job):
		previous_second = job
	job = new_job
	job_level = 1
	job_exp = 0
	# owner 2026-11-13: "when switching to a different class or using @jobchange, player shall
	# completely reset skills, including skills on skill bar": every learned skill goes back as
	# points (Basic Skill and First Aid stay, like RO's own reset), the skill bar keeps nothing else
	_reset_for_job()
	for slot in EQUIP_SLOTS:
		var id := equipped_id(slot)
		if id != "" and GameDB.equip_error(id, job, base_level, gender) != "":
			unequip_slot(slot)
	recalc()
	hp = max_hp()
	sp = max_sp()
	if cart and not cart_class(job):
		cart = false                 # (its load stays in it)
	job_changed.emit(job)
	inventory_changed.emit()
	changed.emit()


## Transcendence: back to High Novice Lv 1/1 with 100 status points, skills reset.
func rebirth() -> void:
	previous_second = job
	job = "Novice_High"
	base_level = 1
	job_level = 1
	base_exp = 0
	job_exp = 0
	for s in STATS:
		stats[s] = 1
	status_points = 100
	# (every skill goes, Double Jump too, owner 2026-12-01: "transcending shall erase all skill points including double
	# jump, but high novices shall not lose it when changing classes": a High Novice who learns it again keeps it on)
	skills = {"NV_FIRSTAID": 1, "NV_BASIC": GameDB.BASIC_SKILL_MAX}
	skill_points = 0
	for slot in EQUIP_SLOTS:
		equipment[slot] = 0
	recalc()
	hp = max_hp()
	sp = max_sp()
	job_changed.emit(job)
	inventory_changed.emit()
	changed.emit()


# ------------------------------------------------------------------ zeny

func pay(amount: int) -> bool:
	if zeny < amount:
		return false
	zeny -= amount
	changed.emit()
	return true


func earn(amount: int) -> void:
	zeny = clampi(zeny + amount, 0, 2000000000)
	changed.emit()


# ------------------------------------------------------------------ inventory

## Items taken out of the game and what each cost in the Cosmos Shop (owner 2026-11-28: "forget about whole
## face masks ... remove those from the game"): a character that still holds one loses it on loading and
## gets its tokens back.
## The Cosmic set (owner 2026-11-29: "if player's using 7 or more cosmic gear from the set, their damage output
## straight up doubles on top of existing damage output"): every Cosmic piece of equipment counts once (the
## weapons, Shield, Helm, Sunglasses, Cigarette, Armor, Cape, Boots, Earrings, Ring); Monster.take_hit doubles
## what you deal when COSMIC_SET_DOUBLE or more are worn.
const COSMIC_SET_DOUBLE := 7


func cosmic_set_count() -> int:
	var seen := {}
	for slot in equipment:
		var uid := int(equipment[slot])
		if uid == 0 or seen.has(uid) or String(slot).begins_with("costume_"):
			continue
		var id := String(entry(uid).get("id", ""))
		if id.begins_with("Cosmic_") and GameDB.is_equip(id):
			seen[uid] = true
	return seen.size()


const REMOVED_ITEMS := {"C_Hockey_Mask": 150, "C_Pale_Stalker_Mask": 150, "C_Carved_Wooden_Mask": 150,
	"Spectacles": 0, "N_Magnifier": 0}      # (the Magnifiers, 2026-11-29: GameDB.GONE_ITEMS; nothing to refund)


func _refund_removed(tokens: int) -> void:
	Account.add_tokens(tokens, "costumes that left the game")
	Account.save_character()
	Account.save_account()


func entry(uid: int) -> Dictionary:
	for e in inventory:
		if int(e.uid) == uid:
			return e
	return {}


# ------------------------------------------------------------------ ammunition (pre-renewal arrows)

var ammo_uid := 0            ## the arrow stack in the ammo slot (a stack: it isn't gear)


func ammo_id() -> String:
	return String(entry(ammo_uid).get("id", "")) if ammo_uid != 0 else ""


## The equipped ammunition when the weapon in hand shoots it (arrows on a bow, an instrument or a whip, bullets in a
## gun), else "".
func ammo_in_use() -> String:
	var need := GameDB.attack_ammo(GameDB.weapon_type(equipped_id("weapon")))
	return ammo_id() if need != "" and ammo_type() == need else ""


## What the equipped ammunition adds to a skill that shoots it from a weapon that doesn't (Musical
## Strike from a lute, Throw Arrow from a whip): rAthena arrow_atk, its element, its effects.
func ammo_for_skill() -> Dictionary:
	var id := ammo_id()
	if id == "":
		return {}
	var r := GearScript.resolve(GameDB.item(id), {})
	return {"atk": int(GameDB.item(id).get("atk", 0)), "element": String((r.get("flags", {}) as Dictionary).get("AtkEle", "")),
		"b2": r.get("b2", {})}


func ammo_type() -> String:
	return String(GameDB.item(ammo_id()).get("subtype", "")) if ammo_uid != 0 else ""


## Puts a stack of ammunition in the ammo slot (rAthena pc_equipitem rules: arrows with a bow,
## instrument or whip; bullets with a gun; spheres with a grenade launcher; Venom Knives with the
## skill). `toggle`: the equipped stack comes off again (double-click in the bag).
func equip_ammo(uid: int, toggle := true) -> String:
	var e := entry(uid)
	if e.is_empty() or GameDB.item_type(String(e.id)) != "ammo":
		return "That isn't ammunition."
	if ammo_uid == uid:
		if toggle:
			ammo_uid = 0
			recalc()
			inventory_changed.emit()
			changed.emit()
		return ""
	var wt := String(st.get("weapon_type", "Fist"))
	match String(GameDB.item(String(e.id)).get("subtype", "")):
		"Arrow":
			if not wt in ["Bow", "Musical", "Whip"]:
				return "You need to equip a bow first."
		"Bullet", "Shell":
			if not wt in ["Revolver", "Rifle", "Gatling", "Shotgun"]:
				return "This ammunition doesn't fit your weapon."
		"Grenade":
			if wt != "Grenade":
				return "This ammunition doesn't fit your weapon."
		"Dagger":
			if skill_level("AS_VENOMKNIFE") <= 0:
				return "You can't use this item."
	ammo_uid = uid
	recalc()
	inventory_changed.emit()
	changed.emit()
	return ""


## Ammunition of one of `types` (any if empty), at least `n` of it, in the ammo slot.
func has_ammo(types: Array, n := 1) -> bool:
	if ammo_uid == 0 or entry(ammo_uid).is_empty():
		return false
	return (types.is_empty() or types.has(ammo_type())) and int(entry(ammo_uid).amount) >= n


## Uses up `n` of the equipped ammunition; the slot empties with the stack.
func use_ammo(n := 1) -> void:
	if ammo_uid == 0 or n <= 0 or bool(Settings.get_value("unlimited_ammo")):      # Settings > Rates
		return
	var e := entry(ammo_uid)
	if e.is_empty():
		ammo_uid = 0
		recalc()
		return
	e.amount = int(e.amount) - n
	if int(e.amount) <= 0:
		var what := GameDB.item_name(String(e.id))
		inventory.erase(e)
		ammo_uid = 0
		recalc()
		Game.message("You ran out of %s." % what, Game.COLOR_WARN)
	inventory_changed.emit()
	changed.emit()


func is_uid_equipped(uid: int) -> bool:
	return uid != 0 and equipment.values().has(uid)


func equipped_id(slot: String) -> String:
	return String(entry(int(equipment.get(slot, 0))).get("id", ""))


## {slot: item id} for visuals (including costumes).
func equipment_ids() -> Dictionary:
	var out := {}
	for slot in EQUIP_SLOTS + COSTUME_SLOTS:
		var id := equipped_id(slot)
		if id != "":
			out[slot] = id
	return out


## The dye a mount wears (0 = its own colours); "" = the mount last ridden.
func mount_dye(model := "") -> int:
	var m := model if model != "" else (mount_model if mount_model != "" else Player.MOUNT)
	return clampi(int(mount_dyes.get(m, 0)), 0, CLOTH_DYES.size() - 1)


## The mounts this character can call: the ones its whistles and keys name, and the one last ridden (a rental).
func my_mounts() -> Array:
	var out: Array = []
	for e in inventory:
		var use: Dictionary = GameDB.item(String(e.id)).get("use", {}) if GameDB.item(String(e.id)).get("use", {}) is Dictionary else {}
		if String(use.get("type", "")) == "mount" and String(use.get("model", "")) != "" and not out.has(String(use.model)):
			out.append(String(use.model))
	if mount_model != "" and not out.has(mount_model):
		out.append(mount_model)
	return out.filter(func(m): return AssetPaths.has_mount(String(m)))


## The dyes on what is worn (owner 2026-11-17: "costume tailor shall allow player to dye their
## transformed costumes as well"): {slot: CLOTH_DYES index}, dyed pieces only.
func equipment_dyes() -> Dictionary:
	var out := {}
	for slot in EQUIP_SLOTS + COSTUME_SLOTS:
		var uid := int(equipment.get(slot, 0))
		if uid != 0 and int(entry(uid).get("dye", 0)) > 0:
			out[slot] = int(entry(uid).dye)
	return out


func is_equipped(id: String) -> bool:
	for slot in equipment:
		if equipped_id(slot) == id:
			return true
	return false


## Unequipped amount of an item.
func count(id: String) -> int:
	var total := 0
	for e in inventory:
		if e.id == id and not is_uid_equipped(int(e.uid)):
			total += int(e.amount)
	return total


func hotbar_count(id: String) -> int:
	return count(id) + (1 if is_equipped(id) else 0)


func can_carry(id: String, amount: int) -> bool:
	return weight() + int(GameDB.item(id).get("weight", 0)) * amount <= max_weight()


func has_room(id: String) -> bool:
	if GameDB.is_stackable(id):
		for e in inventory:
			if e.id == id:
				return true
	return inventory.size() < MAX_INVENTORY


## Adds items; returns false if they don't fit. `notify` shows the "obtained" popup.
## `extra`: per-piece data for gear (cards, enchant) carried over from storage.
func add_item(id: String, amount := 1, notify := true, refine := 0, extra := {}) -> bool:
	if not GameDB.has_item(id) or amount <= 0 or not has_room(id):
		return false
	if GameDB.is_stackable(id):
		var found := false
		for e in inventory:
			if e.id == id:
				e.amount = int(e.amount) + amount
				found = true
				break
		if not found:
			inventory.append({"uid": _new_uid(), "id": id, "amount": amount, "refine": 0})
	else:
		for i in amount:
			if inventory.size() >= MAX_INVENTORY:
				break
			var e := {"uid": _new_uid(), "id": id, "amount": 1, "refine": refine}
			e.merge(extra.duplicate(true))
			inventory.append(e)
	if notify:
		item_obtained.emit(id, amount)
	inventory_changed.emit()
	changed.emit()
	return true


func remove_uid(uid: int, amount := 1) -> bool:
	var e := entry(uid)
	if e.is_empty() or int(e.amount) < amount:
		return false
	if is_uid_equipped(uid):
		unequip_uid(uid)
	e.amount = int(e.amount) - amount
	if int(e.amount) <= 0:
		inventory.erase(e)
	inventory_changed.emit()
	changed.emit()
	return true


func remove_item(id: String, amount := 1) -> bool:
	if count(id) < amount:
		return false
	var left := amount
	for i in range(inventory.size() - 1, -1, -1):
		var e: Dictionary = inventory[i]
		if e.id != id or is_uid_equipped(int(e.uid)):
			continue
		var take := mini(left, int(e.amount))
		e.amount = int(e.amount) - take
		left -= take
		if int(e.amount) <= 0:
			inventory.remove_at(i)
		if left == 0:
			break
	inventory_changed.emit()
	changed.emit()
	return true


func first_uid(id: String, unequipped_only := true) -> int:
	for e in inventory:
		if e.id == id and (not unequipped_only or not is_uid_equipped(int(e.uid))):
			return int(e.uid)
	return 0


func _new_uid() -> int:
	_next_uid += 1
	return _next_uid


# ------------------------------------------------------------------ equipment

## Equip an inventory entry. Returns "" on success or the reason it failed.
func equip(uid: int) -> String:
	var e := entry(uid)
	if e.is_empty():
		return "Item not found."
	var id: String = e.id
	var err := GameDB.equip_error(id, job, base_level, gender)
	if err != "":
		return err
	var slots := GameDB.equip_slots(id)
	if GameDB.item(id).get("locations", []).has("Both_Accessory"):
		slots = ["accessory_r"] if int(equipment.get("accessory_l", 0)) != 0 and int(equipment.get("accessory_r", 0)) == 0 else ["accessory_l"]
	# Assassin classes: a second one-handed Dagger / Sword / Axe goes to the left hand (pre-renewal)
	if slots == ["weapon"] and can_dual_wield() and GameDB.weapon_type(id) in DUAL_TYPES \
			and GameDB.weapon_type(equipped_id("weapon")) in DUAL_TYPES and int(equipment.get("shield", 0)) == 0:
		slots = ["shield"]
	if slots.has("shield") and not slots.has("weapon") and GameDB.is_two_handed(equipped_id("weapon")):
		unequip_slot("weapon")
	for s in slots:
		unequip_slot(s)
	for s in slots:
		equipment[s] = uid
	recalc()
	inventory_changed.emit()
	changed.emit()
	return ""


const DUAL_JOBS := ["Assassin", "Assassin_Cross"]
const DUAL_TYPES := ["Dagger", "1hSword", "1hAxe"]


func can_dual_wield() -> bool:
	return job in DUAL_JOBS


## The weapon in the left hand (dual wield), or "".
func left_weapon_id() -> String:
	# (a two-handed weapon holds both hand slots: one weapon, not a second one in the left hand.
	# Read as dual wield, two-handed swords, spears and bows struck twice at half strength each,
	# owner 2026-11-13: "dealing damage twice when they shouldn't")
	if int(equipment.get("shield", 0)) == int(equipment.get("weapon", 0)):
		return ""
	var id := equipped_id("shield")
	return id if id != "" and String(GameDB.item(id).get("type", "")) == "weapon" else ""


## The attacker block for the left-hand weapon: the same character, that weapon's ATK.
func left_fighter(base: Dictionary) -> Dictionary:
	var id := left_weapon_id()
	var f := base.duplicate()
	if id == "":
		return f
	var e := entry(int(equipment.get("shield", 0)))
	f["watk"] = int(GameDB.item(id).get("atk", 0))
	f["weapon_level"] = int(GameDB.item(id).get("weapon_level", 1))
	f["weapon_type"] = GameDB.weapon_type(id)
	f["refine_atk"] = GameDB.refine_bonus(id, int(e.get("refine", 0))) / 100
	return f


func unequip_slot(slot: String) -> void:
	var uid := int(equipment.get(slot, 0))
	if uid != 0:
		unequip_uid(uid)


func unequip_uid(uid: int) -> void:
	var worn := false
	for s in equipment:
		if int(equipment[s]) == uid:
			equipment[s] = 0
			worn = true
	# as in RO: what comes off goes to the bottom of the bag, the last one taken off last (owner 2026-11-28:
	# "organize items in inventory like in original RO, the last one unequipped goes to the bottom of the list")
	if worn:
		for i in inventory.size():
			if int(inventory[i].uid) == uid:
				var e: Dictionary = inventory[i]
				inventory.remove_at(i)
				inventory.append(e)
				break
	recalc()
	inventory_changed.emit()
	changed.emit()


# ------------------------------------------------------------------ cards / enchant stones

## Per-piece upgrades of a gear entry: {"cards": [...], "enchants": [...], "opts": [[option, value]...]}
## (only the keys present).
static func _mods(e: Dictionary) -> Dictionary:
	var out := {}
	if not Array(e.get("cards", [])).is_empty():
		out["cards"] = Array(e.cards).duplicate()
	if not GameDB.stones(e).is_empty():
		out["enchants"] = GameDB.stones(e)
	if not Array(e.get("opts", [])).is_empty():
		out["opts"] = Array(e.opts).map(func(o): return [String(o[0]), int(o[1])])
	if int(e.get("dye", 0)) > 0:               # a costume's dye (the Costume Tailor)
		out["dye"] = int(e.dye)
	if int(e.get("grade", 0)) > 0:             # its enchant grade (the Grade Enhancer)
		out["grade"] = int(e.grade)
	return out


# ------------------------------------------------------------------ grading (owner 2026-11-20)
## Grade enhancement as renewal's (rAthena db/re/enchantgrade.yml -> data/grading.json): only pieces flagged
## "gradable" (the level-100+ gear) take a grade, none > D > C > B > A. Their scripts and a Clockwork stone
## set in them read it (getenchantgrade()).

func gradable(e: Dictionary) -> bool:
	return bool(GameDB.item(String(e.get("id", ""))).get("gradable", false))


## The next step for this piece ({} at Grade A or when it can't be graded).
func grade_step(e: Dictionary) -> Dictionary:
	if not gradable(e):
		return {}
	for st in GameDB.grading.get("steps", []):
		if int(st.from) == int(e.get("grade", 0)):
			return st
	return {}


## Its chance of 10000 at the piece's refine level with `dust_steps` measures of Blessed Etel Dust (0 = it can't
## be tried at this refine).
func grade_chance(e: Dictionary, dust_steps := 0) -> int:
	var st := grade_step(e)
	if st.is_empty():
		return 0
	var base := int((st.chances as Dictionary).get(str(int(e.get("refine", 0))), 0))
	if base <= 0 and int(e.get("refine", 0)) > 20:
		base = int((st.chances as Dictionary).get("20", 0))
	if base <= 0:
		return 0
	return mini(10000, base + clampi(dust_steps, 0, int(st.dust_steps)) * int(st.dust_chance))


## One try. `safe`: five times the jewels and zeny, and a failure breaks nothing. Returns {"why": text} when it
## can't be tried, else {"ok": bool, "broke": bool, "chance": of 10000}. A success sets the refine back to +0.
func grade_up(uid: int, safe: bool, dust_steps := 0, roll := -1) -> Dictionary:
	var e := entry(uid)
	var st := grade_step(e)
	if e.is_empty() or st.is_empty():
		return {"why": "That piece can't be graded any further."}
	dust_steps = clampi(dust_steps, 0, int(st.dust_steps))
	var chance := grade_chance(e, dust_steps)
	if chance <= 0:
		return {"why": "It must be refined further before it can take this grade."}
	var cost: Array = st.safe if safe else st.risky
	var dust := dust_steps * int(st.dust_per_step)
	if count(String(st.material)) < int(cost[0]):
		return {"why": "You need %d %s." % [int(cost[0]), GameDB.item_name(String(st.material))]}
	if zeny < int(cost[1]):
		return {"why": "You need %d zeny." % int(cost[1])}
	if dust > 0 and count(String(st.dust)) < dust:
		return {"why": "You need %d %s." % [dust, GameDB.item_name(String(st.dust))]}
	remove_item(String(st.material), int(cost[0]))
	if dust > 0:
		remove_item(String(st.dust), dust)
	zeny -= int(cost[1])
	var r := roll if roll >= 0 else randi() % 10000
	var out := {"ok": r < chance, "broke": false, "chance": chance}
	if out.ok:
		e["grade"] = int(e.get("grade", 0)) + 1
		e["refine"] = 0
	elif not safe:
		out.broke = true
		remove_uid(uid, 1)
	recalc()
	inventory_changed.emit()
	changed.emit()
	return out


## Gear pieces (inventory and equipped) a card or enchant stone can go into, best first:
## [{"uid", "id", "equipped", "free" (card slots left), "stones" (set in it), "room" (stones it holds)}].
func compound_targets(item_id: String) -> Array:
	var out: Array = []
	var is_card := GameDB.item_type(item_id) == "card"
	for e in inventory:
		var gid := String(e.id)
		if not GameDB.is_equip(gid) or not GameDB.upgrade_fits(item_id, gid):
			continue
		var free := int(GameDB.item(gid).get("slots", 0)) - Array(e.get("cards", [])).size()
		if is_card and free <= 0:
			continue
		out.append({"uid": int(e.uid), "id": gid, "equipped": is_uid_equipped(int(e.uid)), "free": free,
			"stones": GameDB.stones(e), "room": GameDB.stone_room(gid), "refine": int(e.get("refine", 0)), "cards": Array(e.get("cards", []))})
	out.sort_custom(func(a, b): return a.equipped and not b.equipped)
	return out


## Puts a card (into a free slot) or an enchant stone (into a free socket: GameDB.stone_room) into gear.
## `replace`: the stone (index in GameDB.stones) that makes way for the new one and is lost; a full piece
## takes a stone no other way.
func compound(item_id: String, gear_uid: int, replace := -1) -> String:
	var g := entry(gear_uid)
	if g.is_empty() or count(item_id) <= 0:
		return "Item not found."
	if not GameDB.upgrade_fits(item_id, String(g.id)):
		return "%s can't go into %s." % [GameDB.item_name(item_id), GameDB.item_name(String(g.id))]
	var cards: Array = g.get("cards", [])
	if GameDB.item_type(item_id) == "card":
		if cards.size() >= int(GameDB.item(String(g.id)).get("slots", 0)):
			return "%s has no free card slot." % GameDB.item_name(String(g.id))
		cards.append(item_id)
		g["cards"] = cards
	else:
		var st := GameDB.stones(g)
		if replace >= 0 and replace < st.size():
			st[replace] = item_id
		elif st.size() < GameDB.stone_room(String(g.id)):
			st.append(item_id)
		else:
			return "%s has no free stone socket." % GameDB.item_name(String(g.id))
		g.erase("enchant")           # (a piece from before several stones: its one stone joins the list)
		g["enchants"] = st
	var uid := first_uid(item_id)
	remove_uid(uid, 1)
	recalc()
	inventory_changed.emit()
	changed.emit()
	return ""


## Takes one card back out of a piece (the Card Exchanger; owner 2026-11-25: "allowing player to remove cards
## from equipments"): the card returns to the bag, the piece keeps its refine, its other cards, its enchant
## stone, its options and its grade. "" when done, else why not.
func remove_card(gear_uid: int, index: int) -> String:
	var g := entry(gear_uid)
	var cards: Array = g.get("cards", [])
	if g.is_empty() or index < 0 or index >= cards.size():
		return "There is no such card in it."
	var card := String(cards[index])
	if not GameDB.has_item(card):
		return "That card cannot be taken out."
	if not has_room(card):
		return "Your bag is full. Make some room first."
	if not can_carry(card, 1):
		return "You cannot carry the card. Make some room first."
	cards.remove_at(index)
	if cards.is_empty():
		g.erase("cards")
	else:
		g["cards"] = cards
	add_item(card, 1, false)
	recalc()
	inventory_changed.emit()
	changed.emit()
	return ""


## Display name like the original client ("+4 Bloody Knife [3]"); enchants don't rename.
func full_name(e: Dictionary) -> String:
	return GameDB.gear_name(e) if GameDB.is_equip(String(e.get("id", ""))) else GameDB.item_name(String(e.get("id", "")))


# ------------------------------------------------------------------ the Pushcart's load

func cart_weight() -> int:
	var total := 0
	for e in cart_items:
		total += int(GameDB.item(String(e.id)).get("weight", 0)) * int(e.amount)
	return total


## From the bag into the cart (8000 weight, 100 kinds of item, as RO's).
func cart_put(uid: int, amount: int) -> String:
	var e := entry(uid)
	if e.is_empty():
		return "Item not found."
	if is_uid_equipped(uid):
		return "Unequip it first."
	amount = mini(amount, int(e.amount))
	if cart_weight() + int(GameDB.item(String(e.id)).get("weight", 0)) * amount > CART_MAX_WEIGHT:
		return "The cart can't carry that much."
	var stacked := false
	if GameDB.is_stackable(String(e.id)):
		for c in cart_items:
			if c.id == e.id:
				c.amount = int(c.amount) + amount
				stacked = true
	if not stacked:
		if cart_items.size() >= CART_MAX_ITEMS:
			return "The cart is full."
		var st := {"id": e.id, "amount": amount, "refine": int(e.get("refine", 0))}
		st.merge(_mods(e))
		cart_items.append(st)
	remove_uid(uid, amount)
	return ""


func cart_take(index: int, amount: int) -> String:
	if index < 0 or index >= cart_items.size():
		return "Item not found."
	var c: Dictionary = cart_items[index]
	amount = mini(amount, int(c.amount))
	if not can_carry(String(c.id), amount):
		return "That would be too heavy to carry."
	if not has_room(String(c.id)):
		return "Your inventory is full."
	add_item(String(c.id), amount, false, int(c.get("refine", 0)), _mods(c))
	c.amount = int(c.amount) - amount
	if int(c.amount) <= 0:
		cart_items.remove_at(index)
	inventory_changed.emit()
	return ""


# ------------------------------------------------------------------ storage (account-wide)

func deposit(uid: int, amount: int) -> String:
	var e := entry(uid)
	if e.is_empty():
		return "Item not found."
	if is_uid_equipped(uid):
		return "Unequip it first."
	amount = mini(amount, int(e.amount))
	var store: Array = Account.storage()
	var stacked := false
	if GameDB.is_stackable(String(e.id)):
		for s in store:
			if s.id == e.id:
				s.amount = int(s.amount) + amount
				stacked = true
	if not stacked:
		if store.size() >= MAX_STORAGE:
			return "Storage is full."
		var st := {"id": e.id, "amount": amount, "refine": int(e.get("refine", 0))}
		st.merge(_mods(e))
		store.append(st)
	remove_uid(uid, amount)
	return ""


func withdraw(index: int, amount: int) -> String:
	var store: Array = Account.storage()
	if index < 0 or index >= store.size():
		return "Item not found."
	var s: Dictionary = store[index]
	amount = mini(amount, int(s.amount))
	if not can_carry(String(s.id), amount):
		return "That would be too heavy to carry."
	if not has_room(String(s.id)):
		return "Your inventory is full."
	add_item(String(s.id), amount, false, int(s.get("refine", 0)), _mods(s))
	s.amount = int(s.amount) - amount
	if int(s.amount) <= 0:
		store.remove_at(index)
	inventory_changed.emit()
	return ""


# ------------------------------------------------------------------ persistence

func to_dict() -> Dictionary:
	return {
		"char_name": char_name, "gender": gender, "hair_style": hair_style, "hair_color": hair_color, "face": face,
		"cloth_color": cloth_color, "cloth_accent": cloth_accent, "gym_pass": gym_pass, "job": job, "previous_second": previous_second, "base_level": base_level, "job_level": job_level,
		"base_exp": base_exp, "job_exp": job_exp, "stats": stats, "status_points": status_points,
		"skill_points": skill_points, "skills": skills, "zeny": zeny, "hp": hp, "sp": sp,
		"inventory": inventory, "equipment": equipment, "equipment_ids": equipment_ids(), "ammo": ammo_uid,
		"skill_bar": skill_bar, "item_bar": item_bar, "quick_slots": quick_slots,
		"save_point": save_point, "mercenaries": mercenaries, "scroll_mercs": scroll_mercs, "autoloot": autoloot, "next_uid": _next_uid,
		"mounted": mounted, "mount_model": mount_model, "mount_dyes": mount_dyes, "cart": cart, "cart_items": cart_items, "falcon": falcon, "visited": visited, "friends": friends, "mailbox": mailbox, "mail_outbox": mail_outbox, "mail_known": mail_known, "mail_day": mail_day, "quests": quests, "party": Party.to_dict(), "pet": Pets.pet, "pet_eggs": pet_eggs, "pet_autofeed": Pets.autofeed, "guild": Guild.to_dict(), "builds": builds, "world_version": WORLD_VERSION,
	}


func from_dict(d: Dictionary) -> void:
	Party.from_dict(d.get("party", {}))
	Pets.pet = d.get("pet", {})
	pet_eggs = d.get("pet_eggs", {})
	Pets.autofeed = bool(d.get("pet_autofeed", false))
	Guild.from_dict(d.get("guild", {}))
	char_name = d.get("char_name", char_name)
	gender = d.get("gender", "M")
	hair_style = d.get("hair_style", "short")
	hair_color = int(d.get("hair_color", 0))
	face = int(d.get("face", 0))
	cloth_color = int(d.get("cloth_color", 0))
	cloth_accent = int(d.get("cloth_accent", 0))
	gym_pass = int(d.get("gym_pass", 0))
	job = d.get("job", "Novice")
	previous_second = d.get("previous_second", "")
	base_level = int(d.get("base_level", 1))
	job_level = int(d.get("job_level", 1))
	base_exp = int(d.get("base_exp", 0))
	job_exp = int(d.get("job_exp", 0))
	for s in STATS:
		stats[s] = int(d.get("stats", {}).get(s, 5))
	status_points = int(d.get("status_points", 0))
	skill_points = int(d.get("skill_points", 0))
	skills = {}
	var sk: Dictionary = d.get("skills", {"NV_FIRSTAID": 1})
	for k in sk:
		if GameDB.GONE_SKILLS.has(String(k)):       # (a skill taken out of the game: its points back)
			skill_points += int(sk[k])
			continue
		skills[k] = int(sk[k])
	# Basic Skill was capped at 5: refund points spent above the new maximum.
	if int(skills.get("NV_BASIC", 0)) > GameDB.BASIC_SKILL_MAX:
		if JobMeta.tier(String(d.get("job", "Novice"))) == 0:
			skill_points += int(skills.NV_BASIC) - GameDB.BASIC_SKILL_MAX
		skills["NV_BASIC"] = GameDB.BASIC_SKILL_MAX
	# past the Novice (a job change by command skips it): the Novice skills it must have had
	if JobMeta.tier(String(d.get("job", "Novice"))) > 0 and int(skills.get("NV_BASIC", 0)) < GameDB.BASIC_SKILL_MAX:
		skills["NV_BASIC"] = GameDB.BASIC_SKILL_MAX
		skills["NV_DOUBLEJUMP"] = maxi(int(skills.get("NV_DOUBLEJUMP", 0)), 3)
	zeny = int(d.get("zeny", 0))
	_next_uid = int(d.get("next_uid", 1))
	inventory = []
	var refund := 0
	for e in d.get("inventory", []):
		if not GameDB.has_item(String(e.id)):
			refund += int(REMOVED_ITEMS.get(String(e.id), 0)) * maxi(int(e.get("amount", 1)), 1)
			continue
		var uid := int(e.get("uid", 0))
		if uid == 0:
			uid = _new_uid()
		_next_uid = maxi(_next_uid, uid)
		var ne := {"uid": uid, "id": String(e.id), "amount": int(e.amount), "refine": int(e.get("refine", 0))}
		ne.merge(_mods(e))
		inventory.append(ne)
	equipment = {}
	var eq: Dictionary = d.get("equipment", {})
	for s in EQUIP_SLOTS + COSTUME_SLOTS:
		equipment[s] = int(eq.get(s, 0)) if typeof(eq.get(s, 0)) != TYPE_STRING else 0
	if not GameDB.SUITS:              # suits are disabled: one worn before comes off (stays in the bag)
		for s in COSTUME_SLOTS:
			if bool(GameDB.item(String(entry(int(equipment.get(s, 0))).get("id", ""))).get("suit", false)):
				equipment[s] = 0
	ammo_uid = int(d.get("ammo", 0)) if not entry(int(d.get("ammo", 0))).is_empty() else 0
	var mig: Dictionary = d.get("migrate_equip", {})
	for slot in mig:
		var uid := first_uid(String(mig[slot]))
		if uid != 0:
			equip(uid)
	skill_bar = _nine(d.get("skill_bar", ["NV_FIRSTAID"]))
	item_bar = _nine(d.get("item_bar", ["Red_Potion", "Wing_Of_Fly", "Wing_Of_Butterfly"]))
	quick_slots = d.get("quick_slots", {"q": "Red_Potion", "e": ""})
	save_point = d.get("save_point", {"map": "prontera", "cell": [156, 180]})
	if String(save_point.get("map", "")) == "prontera" and Array(save_point.get("cell", [])) == [156, 191]:
		save_point.cell = [156, 180]       # the old default respawn moved (owner)
	if not save_point.has("cell") or not WorldMap.exists(String(save_point.get("map", ""))):
		save_point = {"map": "prontera", "cell": [156, 180]}   # saves from before the full world
	visited = d.get("visited", [])
	friends = d.get("friends", [])
	quests = d.get("quests", {})
	builds = d.get("builds", [])
	if int(d.get("world_version", 1)) < WORLD_VERSION and JobMeta.tier(job) > 0 and not visited.has("prontera"):
		visited.append("prontera")
	mercenaries = d.get("mercenaries", [])
	scroll_mercs = d.get("scroll_mercs", {})
	autoloot = int(d.get("autoloot", -1))
	mounted = bool(d.get("mounted", false))
	mount_model = String(d.get("mount_model", ""))
	mount_dyes = (d.get("mount_dyes", {}) as Dictionary).duplicate()
	cart = bool(d.get("cart", false)) and cart_class(String(d.get("job", job)))
	mailbox = Array(d.get("mailbox", []))
	mail_outbox = Array(d.get("mail_outbox", []))
	mail_known = Array(d.get("mail_known", []))
	mail_day = Dictionary(d.get("mail_day", {}))
	cart_items = d.get("cart_items", []) if d.get("cart_items", []) is Array else []
	for ce in cart_items.duplicate():
		if ce is Dictionary and (REMOVED_ITEMS.has(String(ce.get("id", ""))) or GameDB.is_gone(String(ce.get("id", "")))):
			refund += int(REMOVED_ITEMS.get(String(ce.id), 0)) * maxi(int(ce.get("amount", 1)), 1)
			cart_items.erase(ce)
	for s in equipment:               # (a slot that held one of them)
		if int(equipment[s]) != 0 and entry(int(equipment[s])).is_empty():
			equipment[s] = 0
	if refund > 0:
		_refund_removed.call_deferred(refund)
	falcon = bool(d.get("falcon", false))
	buffs = {}
	recalc()
	hp = clampi(int(d.get("hp", max_hp())), 1, max_hp())
	sp = clampi(int(d.get("sp", max_sp())), 0, max_sp())
	inventory_changed.emit()
	changed.emit()


func _nine(a: Array) -> Array:
	var out: Array = []
	for i in 9:
		out.append(String(a[i]) if i < a.size() else "")
	return out
