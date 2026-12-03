class_name CardFx
## The card / gear effects that happen at a moment (GearScript fx, rAthena pre-renewal semantics):
##   on_attack  a landed blow: Autospell, HP / SP drain, Splash, Coma, Class Change, Autobonus,
##              bonus3 AddEff
##   on_hit_by  a monster's blow: Autospell When Hit, status on the attacker, melee damage return,
##              Autobonus2
##   on_kill    extra drops (AddMonsterDropItem / Group), SP / HP gain, zeny
##   exp_bonus  ExpAddRace
## Rates follow rAthena: Autospell / drain / autobonus per 1000, status and drop chances per 10000.


static func _race_val(d: Dictionary, race: String) -> int:
	var v := int(d.get("All", 0))
	for k in d:
		if String(k).to_lower() == race.to_lower():
			v += int(d[k])
	return v


## What sets an autospell off and how it is cast (rAthena pc_bonus_autospell): bonus3 [skill, lv, rate];
## bonus4 [.., flag]; bonus5 [.., trigger, flag] (a bAutoSpellOnSkill has one more at the front). The
## trigger is BF_ words (the script reader drops the first's prefix: "WEAPON|BF_MAGIC"), with rAthena's
## defaults: no range = near and far; no type = weapon; no kind = magic / misc are skills, a weapon is plain
## blows. (Owner 2026-11-17, "check if any other items like the gust bow are not behaving properly when
## autocasting skills": a BF_MAGIC autospell went off on plain blows, the flag after it was never read.)
## Returns {"t": {WEAPON, MAGIC, MISC, SHORT, LONG, NORMAL, SKILL: true}, "flag": int}.
static func trigger(a: Array, first := 3) -> Dictionary:
	var t := {}
	var flag := 0
	if a.size() > first:
		var x := String(a[first]).strip_edges()
		if x.is_valid_int():
			flag = int(x)
		else:
			for part in x.to_upper().split("|", false):
				t[part.strip_edges().trim_prefix("BF_").trim_prefix("ATF_")] = true
			if a.size() > first + 1 and String(a[first + 1]).strip_edges().is_valid_int():
				flag = int(String(a[first + 1]))
	if not (t.has("SHORT") or t.has("LONG")):
		t["SHORT"] = true
		t["LONG"] = true
	if not (t.has("WEAPON") or t.has("MAGIC") or t.has("MISC")):
		t["WEAPON"] = true
	if not (t.has("NORMAL") or t.has("SKILL")):
		if t.has("MAGIC") or t.has("MISC"):
			t["SKILL"] = true
		if t.has("WEAPON"):
			t["NORMAL"] = true
	return {"t": t, "flag": flag}


## Casts a gear autospell: support skills on the wearer, attacks on the foe (bonus4 flag &1: self).
static func cast(p: Player, skill: String, lv: int, foe: Node3D, flag := 0) -> void:
	var kind := String(SkillEngine.spec(skill).get("kind", ""))
	if kind == "" or not is_instance_valid(p):
		return
	if flag & 2:
		lv = randi_range(1, maxi(1, lv))
	var on_self := (flag & 1) != 0 or kind in ["buff", "heal", "party_buff", "party_heal", "cure", "stance"]
	if not on_self and (foe == null or not is_instance_valid(foe) or not (foe is Monster) or not (foe as Monster).is_alive()):
		return
	SkillEngine.execute(p, skill, maxi(1, lv), null if on_self else foe)
	Speech.say(p, "%s!" % GameDB.skill(skill).get("name", skill), 1.2, true)


static func on_attack(p: Player, mon: Monster, dmg: int) -> void:
	var pd := PlayerData
	if dmg > 0:
		var sp := int(pd.gear_bonus.get("SPDrainValue", 0))
		for a in pd.fx_of("HPDrainRate"):
			if randf() * 1000.0 < float(a[0]):
				pd.heal(maxi(1, dmg * int(a[1]) / 100), 0)
		for a in pd.fx_of("SPDrainRate"):
			if randf() * 1000.0 < float(a[0]):
				sp += maxi(1, dmg * int(a[1]) / 100)
		if sp > 0:
			pd.heal(0, sp)
	# plain weapon blows: the autospells for them, near or far as the blow was
	var far := bool(pd.st.get("ranged", false))
	for a in pd.fx_of("AutoSpell"):
		if a.size() < 3:
			continue
		var tr := trigger(a)
		if tr.t.has("WEAPON") and tr.t.has("NORMAL") and tr.t.has("LONG" if far else "SHORT") and randf() * 1000.0 < float(a[2]):
			cast(p, String(a[0]), int(a[1]), mon, int(tr.flag))
	for a in pd.fx_of("autobonus"):
		if a.size() >= 3 and (not _magic_only(a) or transforms(a)) and randf() * 1000.0 < float(a[1]):
			autobonus(p, a)
	for a in pd.fx_of("AddEff2"):         # bonus2 bAddEff2,eff,rate: a status on yourself as you strike (per 10000)
		if a.size() >= 2 and randf() * 10000.0 < float(a[1]):
			p.add_debuff("SC_" + String(a[0]).to_upper(), 1, 5.0)
	# Splash (the Baphomet Card): the blow's damage to every monster round the one struck. BEFORE the check
	# below: a blow that KILLS its target splashes too. It used to come after it, so a character strong enough
	# to fell a monster in one blow never splashed at all (owner 2026-11-29, a level 99 with the Cosmic Baphomet
	# Card: "seems to be missing the splash damage feature").
	var splash := int(pd.gear_bonus.get("SplashRange", 0))
	if splash > 0 and dmg > 0 and is_instance_valid(mon) and Game.main and Game.main.map:
		for m in Game.main.map.monsters_near(mon.global_position, (splash + 0.5) * WorldMap.CELL):
			if m != mon and m.is_alive():
				m.take_hit(dmg, false, p, false)
	if not is_instance_valid(mon) or not mon.is_alive():
		return
	# bBreakWeaponRate / bBreakArmorRate (Whitesmith Howard's card; per 10000): a monster has no gear to break,
	# so it is stripped of it for a while, as rAthena does (ATK / DEF down: Monster's SC_STRIPWEAPON / SC_STRIPARMOR).
	# Read by nothing before 2026-11-29. Ten seconds is my choice.
	for br in [["BreakWeaponRate", "SC_STRIPWEAPON"], ["BreakArmorRate", "SC_STRIPARMOR"]]:
		var rate := float(pd.gear_bonus.get(br[0], 0))
		if rate > 0.0 and dmg > 0 and randf() * 10000.0 < rate:
			mon.apply_status(String(br[1]), 1, 10.0)
	for a in pd.fx_of("AddEff"):          # bonus3 bAddEff,eff,rate,flag (bonus2 is in Combat.on_hit_effects)
		if a.size() >= 3 and randf() * 10000.0 < float(a[1]):
			mon.apply_status("SC_" + String(a[0]).to_upper(), 1, 5.0)
	if not mon.is_boss():
		for a in pd.fx_of("ComaClass"):    # Coma: the monster drops to 1 HP
			if randf() * 10000.0 < float(a[1]) and (String(a[0]) in ["All", "Normal"]):
				mon.take_hit(maxi(0, mon.hp - 1), false, p, false)
				Fx.damage_number(Game.main.map, mon.number_anchor(), "Coma", Color(0.85, 0.6, 1.0))
				break
		var cc := int(pd.gear_bonus.get("ClassChange", 0))
		if cc > 0 and randf() * 10000.0 < cc and mon.is_alive():
			_class_change(mon)
			return


## An autobonus that fired: its bonuses for its time, and its other script (rAthena's fifth part, run as
## it fires): active_transform <monster>,<ms> turns the player into that monster for that long
## (owner 2026-11-17: "make items like the one attached actually transform player into the effect
## monster and activate bonuses").
static func autobonus(p: Player, a: Array) -> void:
	PlayerData.add_temp_gear(GearScript.parse(String(a[0]).trim_prefix("{").trim_suffix("}")), int(a[2]))
	if a.size() < 5 or not is_instance_valid(p):
		return
	var m := RegEx.create_from_string("active_transform\\s+\\\\?\"?([A-Za-z0-9_]+)\\\\?\"?\\s*,\\s*(\\d+)").search(String(a[4]))
	if m == null:
		return
	var who := m.get_string(1)
	var mob := GameDB.monster_by_num(int(who)) if who.is_valid_int() else who.to_upper()
	p.transform_into(mob, int(m.get_string(2)) / 1000.0)


## An autobonus that turns its wearer into a monster (its fifth part: active_transform).
static func transforms(a: Array) -> bool:
	return a.size() >= 5 and String(a[4]).contains("active_transform")


## A weapon-hit autobonus that is only for magic (rAthena flag BF_MAGIC without BF_WEAPON).
static func _magic_only(a: Array) -> bool:
	var f := String(a[3]) if a.size() > 3 else ""
	return f.contains("BF_MAGIC") and not f.contains("BF_WEAPON")


## Class Change: the monster turns into a random ordinary monster.
static func _class_change(mon: Monster) -> void:
	var ids := GameDB.monsters.keys().filter(func(k): return String(GameDB.monster(k).get("class", "Normal")) == "Normal" and int(GameDB.monster(k).get("level", 1)) <= 99)
	if ids.is_empty():
		return
	var at := mon.global_position
	var map: WorldMap = Game.main.map
	mon.queue_free()
	var nm: Monster = map.spawn_monster_at(String(ids.pick_random()), at, false)
	if nm:
		Fx.sparkle(map, at, Color(0.8, 0.7, 1.0), 0.8)


## A skill the player used (rAthena: autobonus3 "{...}",rate,duration,skill; bonus4
## bAutoSpellOnSkill,skill,spell,level,rate), rates per 1000.
static func on_skill(p: Player, id: String, target: Node3D) -> void:
	var pd := PlayerData
	var foe: Node3D = target if target is Monster else null
	for a in pd.fx_of("AutoSpellOnSkill"):
		if a.size() >= 4 and String(a[0]) == id and randf() * 1000.0 < float(a[3]):
			cast(p, String(a[1]), int(a[2]), foe, int(String(a[4]).to_int()) if a.size() > 4 else 0)
	# an attacking skill: the autospells set off by skills (rAthena BF_SKILL: magic, a weapon skill, misc)
	var sk_type := String(GameDB.skill(id).get("type", ""))
	if foe != null and sk_type in ["Magic", "Weapon", "Misc"] and String(GameDB.skill(id).get("target", "")) in ["Attack", "Ground"]:
		var near := float(GameDB.skill(id).get("range", 1)) <= 3.0
		for a in pd.fx_of("AutoSpell"):
			if a.size() < 3:
				continue
			var tr := trigger(a)
			if tr.t.has("SKILL") and tr.t.has(sk_type.to_upper()) and (sk_type == "Magic" or tr.t.has("SHORT" if near else "LONG")) \
					and randf() * 1000.0 < float(a[2]):
				cast(p, String(a[0]), int(a[1]), foe, int(tr.flag))
	for a in pd.fx_of("autobonus3"):
		if a.size() >= 4 and String(a[3]).strip_edges().trim_prefix("\"").trim_suffix("\"") == id and randf() * 1000.0 < float(a[1]):
			autobonus(p, a)
	# autobonus on magic (rAthena BF_MAGIC): a magic skill cast, here. Gear that transforms its wearer
	# rolls on every attacking skill, magic, ranged or melee (owner 2026-11-17: "magic and ranged attacks
	# shall trigger transformations as well")
	var kind := String(GameDB.skill(id).get("type", ""))
	var attacking := kind in ["Magic", "Weapon", "Misc"] and String(GameDB.skill(id).get("target", "")) in ["Attack", "Ground"]
	for a in pd.fx_of("autobonus"):
		if a.size() < 4:
			continue
		var fires := attacking and (transforms(a) or (kind == "Magic" and String(a[3]).contains("BF_MAGIC")))
		if fires and randf() * 1000.0 < float(a[1]):
			autobonus(p, a)


## A blow or spell that hurt you: the autospells for that kind of hit (BF_WEAPON near / far, BF_MAGIC).
static func on_hit_by(p: Player, mon: Monster, dmg: int, ranged: bool, magic := false) -> void:
	var pd := PlayerData
	for a in pd.fx_of("AutoSpellWhenHit"):
		if a.size() < 3:
			continue
		var tr := trigger(a)
		var fits: bool = tr.t.has("MAGIC") if magic else (tr.t.has("WEAPON") and tr.t.has("LONG" if ranged else "SHORT"))
		if fits and randf() * 1000.0 < float(a[2]):
			cast(p, String(a[0]), int(a[1]), mon, int(tr.flag))
	for a in pd.fx_of("autobonus2"):
		if a.size() >= 3 and randf() * 1000.0 < float(a[1]):
			autobonus(p, a)
	if not is_instance_valid(mon) or not mon.is_alive():
		return
	for a in pd.fx_of("AddEffWhenHit"):    # status on the one who hit you (bonus2 / bonus3)
		if a.size() >= 2 and randf() * 10000.0 < float(a[1]):
			mon.apply_status("SC_" + String(a[0]).to_upper(), 1, 5.0)
	var ret := int(pd.gear_bonus.get("ShortWeaponDamageReturn", 0))
	if ret > 0 and not ranged and dmg > 0:
		mon.take_hit(maxi(1, dmg * ret / 100), false, p, false)


static func on_kill(p: Player, mon: Monster) -> void:
	# HP / SP back for a kill by magic or from range (bMagicHPGainValue, bLongSPGainValue...)
	var gb: Dictionary = PlayerData.gear_bonus
	var pre := "Magic" if mon.last_hit_kind == "magic" else ("Long" if mon.last_hit_kind == "long" else "")
	if pre != "":
		var ghp := int(gb.get(pre + "HPGainValue", 0))
		var gsp := int(gb.get(pre + "SPGainValue", 0))
		if ghp > 0 or gsp > 0:
			PlayerData.heal(ghp, gsp)
	var pd := PlayerData
	var race := String(mon.data.get("race", ""))
	for a in pd.fx_of("AddMonsterDropItem"):
		# bonus2: item, rate; bonus3: item, race, rate (negative rates scale with the monster's level)
		var item := String(a[0])
		var r_race := String(a[1]) if a.size() >= 3 else "All"
		var rate := absf(float(a[a.size() - 1]))
		if (r_race == "All" or r_race.to_lower() == race.to_lower()) and randf() * 10000.0 < rate:
			var id := GameDB.find_item(item) if not GameDB.has_item(item) else item
			if id != "" and GameDB.has_item(id):
				_give(id)
	for a in pd.fx_of("AddMonsterDropItemGroup"):
		if a.size() >= 2 and randf() * 10000.0 < absf(float(a[1])):
			for e in ItemScript.roll_group(String(a[0])):
				_give(String(e[0]))
	var sp := _race_val(pd.bonus2.get("SPGainRace", {}), race) + int(pd.gear_bonus.get("SPGainValue", 0))
	var hp := int(pd.gear_bonus.get("HPGainValue", 0))
	if hp > 0 or sp > 0:
		pd.heal(hp, sp)
	for a in pd.fx_of("GetZenyNum"):
		if a.size() >= 2 and randf() * 100.0 < float(a[1]):
			var z := randi_range(1, maxi(1, int(a[0])))
			pd.zeny += z
			Game.message("You got %d zeny." % z, Game.COLOR_GOOD)


static func _give(id: String) -> void:
	if PlayerData.can_carry(id, 1) and PlayerData.add_item(id, 1):
		Game.message("You got %s." % GameDB.item_name(id), Game.COLOR_GOOD)


## Extra healing (%) from a potion (bonus2 bAddItemHealRate item / bAddItemGroupHealRate group).
static func item_heal_rate(id: String) -> int:
	var num := str(int(GameDB.item(id).get("num", -1)))
	var r := 0
	for a in PlayerData.fx_of("AddItemHealRate"):
		if a.size() >= 2 and (String(a[0]) == id or String(a[0]) == num):
			r += int(a[1])
	for a in PlayerData.fx_of("AddItemGroupHealRate"):
		if a.size() >= 2 and _in_group(id, String(a[0])):
			r += int(a[1])
	return r


static func _in_group(id: String, group: String) -> bool:
	var g = ItemScript.groups().get(group, ItemScript.groups().get("IG_" + group.trim_prefix("IG_"), null))
	if g == null:
		return false
	return JSON.stringify(g).contains("\"%s\"" % id)


## Extra base / job EXP (%) for this monster's race (bonus2 bExpAddRace).
static func exp_bonus(mon: Monster) -> int:
	return _race_val(PlayerData.bonus2.get("ExpAddRace", {}), String(mon.data.get("race", "")))
