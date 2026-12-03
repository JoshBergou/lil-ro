extends Node
## Crafting (owner 2026-10-20: "Alchemist recipe books, cooking"): the Alchemist's Pharmacy and
## cooking with the pre-renewal recipes (res://data/produce.json, tools/import_produce.py).
##   Pharmacy: cast AM_PHARMACY. Every potion whose recipe book is in the bag is offered; each try
##   uses one Medicine Bowl and the materials, success by skill, job level and stats.
##   Cooking: use a cooking kit. Every dish whose cookbook is in the bag is offered; the kit and
##   the ingredients go into the pot, better kits cook more reliably.
##   Forging (owner 2026-10-24: the hammers and the Portable Furnace did nothing): a hammer forges
##   weapons of its level (Iron 1, Golden 2, Oridecon 3), the furnace smelts (Iron, Steel, Star
##   Crumbs, elemental stones); each recipe needs its smithing skill (BS_SWORD, BS_IRON...).
## Rates follow the shape of rAthena's pre-renewal formulas (skill levels, job level, INT / DEX /
## LUK), rounded to a few terms.

const DATA := "res://data/produce.json"
const KITS := {"Outdoor_Cooking_Kits": 0, "Indoor_Cooking_Kits": 5, "High_end_Cooking_Kits": 10,
	"Imperial_Cooking_Kits": 15, "Fantastic_Cooking_Kits": 20}

var recipes: Dictionary = {}


func _ready() -> void:
	if FileAccess.file_exists(DATA):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		recipes = d if d is Dictionary else {}


func known(kind: String) -> Array:
	return (recipes.get(kind, []) as Array).filter(func(r): return (r.keep as Array).all(func(k): return PlayerData.count(String(k)) > 0))


func has_materials(r: Dictionary, extra := {}) -> bool:
	for u in r.uses:
		if PlayerData.count(String(u[0])) < int(u[1]) + int(extra.get(String(u[0]), 0)):
			return false
	for k in extra:
		if PlayerData.count(String(k)) < int(extra[k]):
			return false
	return true


## Success chance in percent.
func chance(kind: String, r: Dictionary, kit := "") -> float:
	var st: Dictionary = PlayerData.st
	if kind == "converter":
		return 100.0
	if kind == "pharmacy":
		var p := (PlayerData.skill_level("AM_LEARNINGPOTION") * 50 + PlayerData.skill_level("AM_PHARMACY") * 300 + PlayerData.job_level * 20
			+ int(st.get("int", 1)) * 5 + int(st.get("dex", 1)) * 10 + int(st.get("luk", 1)) * 10) / 100.0
		p += {"Red_Potion": 20.0, "Yellow_Potion": 15.0, "White_Potion": 10.0, "Blue_Potion": -5.0, "Alcohol": 10.0}.get(String(r.gives), 0.0)
		return clampf(p, 5.0, 95.0)
	if kind == "forge":
		var sk := PlayerData.skill_level(String(r.skill))
		var base := (int(st.get("dex", 1)) * 10 + int(st.get("luk", 1)) * 10 + PlayerData.job_level * 20 + sk * 500) / 100.0
		if int(r.level) >= 21:          # smelting
			return clampf(base + 20.0, 5.0, 100.0)
		return clampf(base + 50.0 + PlayerData.skill_level("BS_WEAPONRESEARCH") - (int(r.level) - 1) * 10.0, 5.0, 100.0)
	var c := 40.0 + int(st.get("dex", 1)) / 5.0 + int(st.get("luk", 1)) / 10.0 + float(KITS.get(kit, 0)) - float(r.level) * 4.0
	return clampf(c, 5.0, 95.0)


func open_pharmacy() -> void:
	await _menu("pharmacy", "Pharmacy", "")


func open_converter() -> void:
	await _menu("converter", "Create Elemental Converter", "")


func open_cooking(kit: String) -> void:
	await _menu("cooking", GameDB.item_name(kit), kit)


## A hammer (weapon level 1-3) or the Portable Furnace (21): true once something was tried.
func open_forge(level: int) -> bool:
	var list: Array = (recipes.get("forge", []) as Array).filter(func(r):
		return int(r.level) == level and PlayerData.skill_level(String(r.skill)) >= int(r.get("skill_lv", 1)))
	if list.is_empty():
		var ui: UIRoot = Game.main.ui
		await ui.dialog.say("Forging" if level < 21 else "Smelting", "You don't know how to make anything with this: it takes a Blacksmith's smithing skills.")
		ui.dialog.finish()
		return false
	return await _menu("forge", "Forging" if level < 21 else "Smelting", "", list)


func _menu(kind: String, title: String, kit: String, offer: Array = []) -> bool:
	var ui: UIRoot = Game.main.ui
	var list := offer if not offer.is_empty() else known(kind)
	if list.is_empty():
		await ui.dialog.say(title, "You don't carry any %s." % ({"pharmacy": "potion recipe books", "cooking": "cookbooks"}.get(kind, "materials for this")))
		ui.dialog.finish()
		return false
	var extra := {"Medicine_Bowl": 1} if kind == "pharmacy" else ({kit: 1} if kit != "" else {})
	var labels: Array = []
	for r in list:
		labels.append("%s%s  (%d%%)" % ["✓ " if has_materials(r, extra) else "", GameDB.item_name(String(r.gives)), int(chance(kind, r, kit))])
	labels.append("Cancel")
	await ui.dialog.say(title, "What will you make?")
	var c := await ui.dialog.menu(labels)
	if c < 0 or c >= list.size():
		ui.dialog.finish()
		return false
	var rr: Dictionary = list[c]
	if not has_materials(rr, extra):
		var need: Array = (rr.uses as Array).map(func(u): return "%d %s (%d)" % [int(u[1]), GameDB.item_name(String(u[0])), PlayerData.count(String(u[0]))])
		for k in extra:
			need.append("1 %s (%d)" % [GameDB.item_name(String(k)), PlayerData.count(String(k))])
		await ui.dialog.say(title, "You need: %s." % ", ".join(need))
		ui.dialog.finish()
		return false
	ui.dialog.finish()
	craft(kind, rr, kit)
	return true


## One attempt: the materials (and bowl / kit) are used up either way.
func craft(kind: String, r: Dictionary, kit := "") -> bool:
	var extra := {"Medicine_Bowl": 1} if kind == "pharmacy" else ({kit: 1} if kit != "" else {})
	if not has_materials(r, extra):
		return false
	for u in r.uses:
		PlayerData.remove_item(String(u[0]), int(u[1]))
	for k in extra:
		PlayerData.remove_item(String(k), int(extra[k]))
	var ok := randf() * 100.0 < chance(kind, r, kit)
	var p: Player = Game.main.player if Game.main else null
	if ok:
		PlayerData.add_item(String(r.gives), 1, true)
		Game.message("You made %s!" % GameDB.item_name(String(r.gives)), Game.COLOR_GOOD)
		if p:
			Fx.sparkle(Game.main.map, p.global_position, Color(0.7, 1.0, 0.75), 0.8)
		Sound.play("levelup", 0.0, -8.0)
	else:
		Game.message("It didn't work out... the %s is ruined." % {"pharmacy": "mixture", "forge": "metal"}.get(kind, "dish"), Game.COLOR_WARN)
	if p:
		p.visual.replay("Cast", 1.0)
	return ok
