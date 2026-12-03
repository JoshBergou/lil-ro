class_name Combat
## Pre-renewal damage rules shared by the player, mercenaries and monsters.
##
## A "fighter" is a Dictionary of the stats combat needs:
##   level, str, agi, vit, int, dex, luk, batk, watk, mastery, atk_rate, weapon_type,
##   weapon_level, element, hit, flee, flee2, crit, hard_def, def_rate, mdef, matk_min,
##   matk_max, size, race, def_element, def_element_level, damage_taken_rate, is_monster
## Monsters are converted with monster_fighter().

static func monster_fighter(m: Dictionary) -> Dictionary:
	var s: Dictionary = m.get("stats", {})
	var lvl := int(m.get("level", 1))
	return {
		"level": lvl, "str": int(s.get("str", 0)), "agi": int(s.get("agi", 0)), "vit": int(s.get("vit", 0)),
		"int": int(s.get("int", 0)), "dex": int(s.get("dex", 0)), "luk": int(s.get("luk", 0)),
		"atk_min": int(m.atk[0]), "atk_max": int(m.atk[1]), "element": "Neutral",
		"hit": lvl + int(s.get("dex", 0)), "flee": lvl + int(s.get("agi", 0)), "flee2": 0, "crit": 0.0,
		"hard_def": int(m.get("def", 0)), "def_rate": 0, "mdef": int(m.get("mdef", 0)),
		# pre-renewal status_base_matk_min / max: INT + (INT/7)^2 .. INT + (INT/5)^2
		"matk_min": int(s.get("int", 0)) + (int(s.get("int", 0)) / 7) * (int(s.get("int", 0)) / 7),
		"matk_max": int(s.get("int", 0)) + (int(s.get("int", 0)) / 5) * (int(s.get("int", 0)) / 5),
		"size": m.get("size", "Medium"), "race": m.get("race", "Formless"),
		"def_element": m.get("element", "Neutral"), "def_element_level": int(m.get("element_level", 1)),
		"damage_taken_rate": 0, "is_monster": true, "boss": m.get("class", "Normal") == "Boss",
		"mob_num": str(int(m.get("num", 0))), "race2": race2_of(String(m.get("name", ""))),
	}


## rAthena race groups (RC2_) the cards name: Goblin, Kobold, Orc, Golem.
static func race2_of(name: String) -> String:
	for g in ["Goblin", "Kobold", "Orc", "Golem"]:
		if name.contains(g):
			return g
	return ""


## Player/mercenary stat dictionary (PlayerData.st style) -> fighter.
static func unit_fighter(st: Dictionary, level: int, b2: Dictionary = {}) -> Dictionary:
	var f := st.duplicate()
	f["b2"] = b2
	f["level"] = level
	f["size"] = String(st.get("size", "Medium"))     # baby classes are Small (rAthena)
	f["race"] = "DemiHuman"
	f["def_element"] = "Neutral"
	f["def_element_level"] = 1
	f["is_monster"] = false
	return f


## Outcome of one hit: {"damage": int, "miss": bool, "crit": bool, "lucky": bool}
static func physical(att: Dictionary, def: Dictionary, skill_mult := 100.0, element := "", ignore_def := false, hit_bonus := 0) -> Dictionary:
	var ab: Dictionary = att.get("b2", {})
	var db: Dictionary = def.get("b2", {})
	var crit_chance := float(att.get("crit", 0)) - int(def.get("luk", 0)) * 0.2 + _b2(ab, "CriticalAddRace", String(def.get("race", "")))
	var crit := skill_mult == 100.0 and randf() * 100.0 < crit_chance
	if not crit and not def.get("is_monster", false) and randf() * 100.0 < float(def.get("flee2", 0)):
		return {"damage": 0, "miss": true, "crit": false, "lucky": true}
	var hit_rate := clampf(80.0 + int(att.hit) - int(def.flee) + hit_bonus, 5.0, 95.0)
	# (hit_bonus 1000+: a skill that never misses, rAthena's IgnoreFlee)
	var perfect := randf() * 100.0 < float(att.get("perfect_hit", 0))        # bPerfectHitAddRate: past the dodge
	if not crit and hit_bonus < 1000 and not perfect and randf() * 100.0 > hit_rate:
		return {"damage": 0, "miss": true, "crit": false, "lucky": false}
	# rAthena pre-renewal (battle.cpp battle_calc_base_damage / battle_calc_defense)
	var dmg := 0.0
	if att.get("is_monster", false):
		var lo := int(att.atk_min)
		var hi := maxi(lo, int(att.atk_max))
		dmg = hi if crit else (randi() % (hi - lo) + lo if hi > lo else lo)
	else:
		var watk := int(att.get("watk", 0))
		var wmin := mini(watk, int(int(att.dex) * (80 + int(att.get("weapon_level", 1)) * 20) / 100))
		var bow := GameDB.ammo_need(String(att.get("weapon_type", ""))) != ""
		if bow:                       # bows and guns: the low roll scales with the weapon's own ATK
			wmin = mini(watk, wmin * watk / 100)
		var weapon := watk if crit else (randi() % (watk - wmin) + wmin if watk > wmin else watk)
		var arrow := int(att.get("arrow_atk", 0))
		var shoots := GameDB.attack_ammo(String(att.get("weapon_type", ""))) != ""      # (an instrument's or a whip's arrow too)
		if (shoots or bool(att.get("ammo_skill", false))) and arrow > 0:    # the arrow / bullet: 0..ATK-1 on a normal shot, all of it on a critical
			weapon += arrow if crit else randi() % arrow
		if not (att.get("flags", {}) as Dictionary).has("NoSizeFix"):      # Drake Card
			var sz := String(def.get("size", "Medium"))
			if sz == "Medium" and bool(att.get("ride_spear", false)):
				sz = "Large"          # a spear from a Peco Peco: medium monsters take it as large ones do (rAthena)
			weapon = int(weapon * GameDB.size_mod(String(att.get("weapon_type", "Fist")), sz) / 100.0)
		dmg = int(att.batk) + weapon
		var over := int(att.get("overrefine", 0))
		if over > 0:                  # over-refine: a random 1..n on top (part of the base damage)
			dmg += randi() % over + 1
		dmg = int(dmg * (100 + int(att.get("atk_rate", 0))) / 100.0)
	dmg = int(dmg * skill_mult / 100.0)
	dmg = int(dmg * (100.0 + float(att.get("skill_atk", 0))) / 100.0)      # bSkillAtk: this skill's damage
	var cls := "Boss" if def.get("boss", false) else "Normal"
	# the defender's cards against one monster (bAddDefMonster)
	dmg = int(dmg * maxf(0.0, 100.0 - _b2(db, "AddDefMonster", String(att.get("mob_num", "")))) / 100.0)
	var fl: Dictionary = att.get("flags", {})
	if String(fl.get("IgnoreDefClass", "")) in ["All", cls]:     # Samurai Spector: DEF ignored
		ignore_def = true
	if String(fl.get("IgnoreDefRace", "")).to_lower() in ["all", String(def.get("race", "")).to_lower()]:
		ignore_def = true
	if String(fl.get("DefRatioAtkClass", "")) in ["All", cls] and not crit:
		# Ice Pick style: the tougher the target's DEF, the harder the blow (and DEF is skipped)
		dmg = int(dmg * (100 + int(def.hard_def) + int(def.get("vit", 0))) / 100.0)
		ignore_def = true
	# DEF: hard DEF as a percentage, then VIT soft DEF; criticals ignore both (pre-renewal)
	if not crit and not ignore_def:
		# part of the DEF pierced (bIgnoreDefRaceRate / bIgnoreDefClassRate): hard and soft DEF alike
		var keep := 1.0 - minf(100.0, _b2(ab, "IgnoreDefRaceRate", String(def.get("race", ""))) + _b2(ab, "IgnoreDefClassRate", cls)) / 100.0
		dmg = int(dmg * (100 - mini(99, int(int(def.hard_def) * keep))) / 100.0) - int(_soft_def(def) * keep)
	# post-DEF: refine ATK and weapon masteries (not random, not reduced by DEF)
	dmg += int(att.get("refine_atk", 0)) + int(att.get("mastery", 0))
	# ... and the masteries against one kind of foe: Beast Bane (Brute, Insect), Demon Bane (Demon race, Undead
	# element). They were learnt and did nothing (2026-11-29, the damage audit).
	dmg += int((att.get("mastery_race", {}) as Dictionary).get(String(def.get("race", "")), 0))
	dmg += int((att.get("mastery_ele", {}) as Dictionary).get(String(def.get("def_element", "")), 0))
	dmg = maxf(dmg, 1.0)
	# Advanced Katar Mastery: 12 to 20 % more with a katar, on the whole blow (rAthena: after the masteries)
	dmg = int(dmg * (100 + int(att.get("katar_rate", 0))) / 100.0)
	# the cards and gear (race, element, size, class, one monster, a race group, critical damage) multiply the
	# blow HERE, after DEF, the refinement and the masteries, as rAthena's pre-renewal does (battle_calc_cardfix
	# comes last). They stood before DEF: a +10 weapon's refinement and every mastery were left out of every
	# card's percentage, and a well-geared character hit lower than it should (owner 2026-11-29: "even a fully
	# geared char is dealing low damage").
	dmg = int(dmg * (100.0 + _b2(ab, "AddRace", String(def.get("race", ""))) + float((att.get("race_rate", {}) as Dictionary).get(String(def.get("race", "")), 0))) / 100.0)
	dmg = int(dmg * (100.0 + _b2(ab, "AddEle", String(def.get("def_element", "")))) / 100.0)
	dmg = int(dmg * (100.0 + _b2(ab, "AddSize", String(def.get("size", "")))) / 100.0)
	dmg = int(dmg * (100.0 + _b2(ab, "AddClass", cls)) / 100.0)
	dmg = int(dmg * (100.0 + _b2(ab, "AddDamageClass", String(def.get("mob_num", "")))) / 100.0)
	if String(def.get("race2", "")) != "":
		dmg = int(dmg * (100.0 + _b2(ab, "AddRace2", String(def.race2))) / 100.0)
	if crit:
		dmg = int(dmg * (100.0 + int(att.get("crit_atk_rate", 0))) / 100.0)
	dmg = int(dmg * (100 + int(att.get("patk", 0))) / 100.0)      # P.ATK (renewal gear)
	var el := element if element != "" else String(att.get("element", "Neutral"))
	dmg = int(dmg * GameDB.attr_mod(el, String(def.def_element), int(def.def_element_level)) / 100.0)
	dmg = int(dmg * (100.0 + float((att.get("ele_dmg", {}) as Dictionary).get(el, 0))) / 100.0)      # standing in Volcano / Deluge / Violent Gale
	dmg = int(dmg * maxf(0.0, 100.0 - _b2(db, "SubRace", String(att.get("race", "")))) / 100.0)
	dmg = int(dmg * maxf(0.0, 100.0 - _b2(db, "SubEle", el)) / 100.0)
	dmg = int(dmg * maxf(0.0, 100.0 - _b2(db, "SubSize", String(att.get("size", "")))) / 100.0)
	dmg = int(dmg * maxf(0.0, 100.0 - _b2(db, "SubClass", "Boss" if att.get("boss", false) else "Normal")) / 100.0)
	if String(att.get("race2", "")) != "":
		dmg = int(dmg * maxf(0.0, 100.0 - _b2(db, "SubRace2", String(att.race2))) / 100.0)
	var res := int(def.get("res", 0))
	if res > 0:                    # RES (rAthena battle.cpp): up to 80% less, res / (res + 400)
		dmg = int(dmg - dmg * res / (res + 400.0) * 0.8)
	dmg = int(dmg * (1.0 + int(def.get("damage_taken_rate", 0)) / 100.0))
	# rAthena (attr_recover: yes): a 0% element does nothing, a negative one heals the target
	# (Enchant Poison / Dark on Undead, Neutral on Ghost 4...)
	var ratio := GameDB.attr_mod(el, String(def.def_element), int(def.def_element_level))
	return {"damage": maxi(1, int(dmg)) if ratio > 0 else (int(dmg) if ratio < 0 else 0),
		"miss": false, "crit": crit, "lucky": false}


## Magic always hits. `mult` is the skill's MATK percentage.
static func magic(att: Dictionary, def: Dictionary, mult: float, element: String) -> Dictionary:
	var matk := randi_range(int(att.get("matk_min", 1)), maxi(int(att.get("matk_min", 1)), int(att.get("matk_max", 1))))
	var dmg := matk * mult / 100.0
	var ab: Dictionary = att.get("b2", {})
	var db: Dictionary = def.get("b2", {})
	var cls := "Boss" if def.get("boss", false) else "Normal"
	dmg *= (100.0 + float(att.get("skill_atk", 0))) / 100.0        # bSkillAtk
	dmg *= (100.0 + float(att.get("smatk", 0))) / 100.0            # S.MATK (renewal gear)
	# cards that pierce MDEF (bIgnoreMdefClassRate / bIgnoreMdefRaceRate), then MDEF %, INT soft MDEF
	var mdef := int(def.mdef) * (100.0 - minf(100.0, _b2(ab, "IgnoreMdefClassRate", cls) + _b2(ab, "IgnoreMdefRaceRate", String(def.get("race", ""))))) / 100.0
	# pre-renewal soft MDEF: INT + VIT / 2 (players and monsters alike)
	dmg = dmg * (100 - mini(99, int(mdef))) / 100.0 - (int(def.get("int", 0)) + int(def.get("vit", 0)) / 2)
	dmg *= maxf(0.0, 100.0 - _b2(db, "SubEle", element)) / 100.0
	dmg *= maxf(0.0, 100.0 - _b2(db, "SubRace", String(att.get("race", "")))) / 100.0
	dmg *= maxf(0.0, 100.0 - float(def.get("no_magic_damage", 0))) / 100.0      # Golden Thief Bug Card
	if String(att.get("race2", "")) != "":
		dmg *= maxf(0.0, 100.0 - _b2(db, "SubRace2", String(att.race2))) / 100.0
	var mres := int(def.get("mres", 0))
	if mres > 0:                   # MRES: as RES, against magic
		dmg -= dmg * mres / (mres + 400.0) * 0.8
	dmg = dmg * GameDB.attr_mod(element, String(def.def_element), int(def.def_element_level)) / 100.0
	dmg *= (100.0 + float((att.get("ele_dmg", {}) as Dictionary).get(element, 0))) / 100.0
	# the caster's magic damage cards (race, race group, class, element, size, summed; then spells of an element)
	# AFTER MDEF and the element, as rAthena pre-renewal applies its magic cardfix (they stood before MDEF: the
	# soft MDEF came off the bonus too). 2026-11-29, the damage audit.
	dmg *= (100.0 + _b2(ab, "MagicAddRace", String(def.get("race", ""))) + _b2(ab, "MagicAddClass", cls)
		+ _b2(ab, "MagicAddEle", String(def.get("def_element", ""))) + _b2(ab, "MagicAddSize", String(def.get("size", "")))
		+ (_b2(ab, "MagicAddRace2", String(def.race2)) if String(def.get("race2", "")) != "" else 0.0)) / 100.0
	dmg *= (100.0 + _b2(ab, "MagicAtkEle", element)) / 100.0      # bMagicAtkEle: spells of an element
	dmg *= 1.0 + int(def.get("damage_taken_rate", 0)) / 100.0
	var ratio := GameDB.attr_mod(element, String(def.def_element), int(def.def_element_level))
	return {"damage": maxi(1, int(dmg)) if ratio > 0 else (mini(0, int(dmg)) if ratio < 0 else 0), "miss": false, "crit": false, "lucky": false}


## A bonus2 value for `key` (race / element / size / class), counting the "All" entry too.
## Keys match without case (monster data says "Demihuman", card scripts RC_DemiHuman).
static func _b2(b: Dictionary, t: String, key: String) -> float:
	var m: Dictionary = b.get(t, {})
	if m.is_empty():
		return 0.0
	var v := float(m.get(key, 0))
	if v == 0.0 and key != "":
		var lk := key.to_lower()
		for k in m:
			if String(k).to_lower() == lk:
				v = float(m[k])
				break
	return v + float(m.get("All", 0))


## Status chances on hit from gear (bAddEff: rate in 1/100 %) and the target's resists.
static func on_hit_effects(att: Dictionary, target: Node) -> void:
	var ae: Dictionary = (att.get("b2", {}) as Dictionary).get("AddEff", {})
	if ae.is_empty() or not target.has_method("apply_status"):
		return
	for eff in ae:
		if randf() * 10000.0 < float(ae[eff]):
			target.apply_status("SC_" + String(eff).to_upper(), 1, 5.0)


static func _soft_def(def: Dictionary) -> int:
	var vit := int(def.get("vit", 0))
	var base := 0
	if def.get("is_monster", false):
		# VIT + rnd(0, [VIT/20]^2 - 1)
		var r := (vit / 20) * (vit / 20)
		base = vit + (randi() % r if r > 0 else 0)
	else:
		# rAthena pre-re battle_calc_defense (players): VIT/2 + rnd() % (VIT*(VIT-15)/150)
		var r := vit * (vit - 15) / 150
		base = vit / 2 + (randi() % r if r > 0 else 0)
		# Divine Protection against Undead / Demon attackers: +lv * (3 + (BaseLv+1)*4/100)
		base += int(def.get("dp_vs", 0))
	return int(base * (1.0 + int(def.get("def_rate", 0)) / 100.0) * int(def.get("def_penalty", 100)) / 100.0)


## Pre-renewal Heal formula.
static func heal_amount(level: int, int_stat: int, skill_lv: int) -> int:
	return int((level + int_stat) / 8.0) * (4 + 8 * skill_lv)


## Cast time in seconds (pre-renewal: reduced by DEX, instant at 150 DEX).
static func cast_time(base_ms: float, dex: int) -> float:
	return maxf(0.0, base_ms / 1000.0 * (1.0 - dex / 150.0))
