extends Node
## Crafting / exchange NPCs (owner 2026-10-20): the headgear makers, the refine-material makers,
## the Alchemist recipe-book seller, the monster tamers' pet items and the gear quests of
## pre-renewal RO. Data in res://data/exchanges.json (tools/import_exchanges.py, numbers from
## rAthena): per NPC, what it makes from which items and zeny. The words are original.

const DATA := "res://data/exchanges.json"

var npcs: Dictionary = {}


func _ready() -> void:
	if FileAccess.file_exists(DATA):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		npcs = d if d is Dictionary else {}
		for k in npcs:          # (items taken out of the game are asked of no one: GameDB.GONE_ITEMS)
			for r in (npcs[k] as Dictionary).get("recipes", []):
				if r is Dictionary and r.get("needs") is Array:
					r["needs"] = (r.needs as Array).filter(func(n): return not GameDB.is_gone(String(n[0])))


func has(map_id: String, name: String) -> bool:
	return npcs.has("%s|%s" % [map_id, name])


func is_key(key: String) -> bool:
	return npcs.has(key)


const INTRO := {
	"headgear": "Hats, ribbons, masks... I make them all, if you bring me the materials. Have a look.",
	"refine": "Rough ore is no use to a smith. Give me the stones and I'll purify them for you.",
	"books": "The Guild sells what every alchemist needs: bowls to mix in and the manuals to follow.",
	"pets": "Monsters can be befriended with the right gift. I can make a few of those for you.",
	"cooking": "Hungry? I can turn what you bring into something worth eating.",
	"quest": "I could make something useful for you, if you bring me what it takes.",
}


func can_make(r: Dictionary) -> bool:
	for n in r.needs:
		if PlayerData.count(String(n[0])) < int(n[1]):
			return false
	return PlayerData.zeny >= int(r.get("zeny", 0))


func needs_text(r: Dictionary) -> String:
	var parts: Array = []
	for n in r.needs:
		parts.append("%d %s (%d)" % [int(n[1]), GameDB.item_name(String(n[0])), PlayerData.count(String(n[0]))])
	if int(r.get("zeny", 0)) > 0:
		parts.append("%s zeny" % Hud.commas(int(r.zeny)))
	return ", ".join(parts) if not parts.is_empty() else "nothing"


## Hand over the materials, receive the item. Returns "" or why not.
func make(r: Dictionary) -> String:
	if not can_make(r):
		return "Not enough materials."
	for n in r.needs:
		PlayerData.remove_item(String(n[0]), int(n[1]))
	if int(r.get("zeny", 0)) > 0:
		PlayerData.pay(int(r.zeny))
	PlayerData.add_item(String(r.gives), int(r.get("count", 1)), true)
	Sound.play("levelup", 0.0, -8.0)
	Game.message("You received %s%s." % [GameDB.item_name(String(r.gives)), (" ×%d" % int(r.count)) if int(r.get("count", 1)) > 1 else ""], Game.COLOR_GOOD)
	Game.save_game()
	return ""


func talk(ui: UIRoot, npc: Npc) -> void:
	var key := String(npc.params.get("npc_key", ""))
	var e: Dictionary = npcs[key]
	var name := npc.display_name
	await ui.dialog.say(name, String(INTRO.get(String(e.kind), INTRO.quest)))
	var shop: Array = npc.params.get("n_shop", [])
	while true:
		var recipes: Array = e.recipes
		var labels: Array = []
		for r in recipes:
			labels.append(("✓ " if can_make(r) else "") + "%s%s" % [GameDB.item_name(String(r.gives)), (" ×%d" % int(r.count)) if int(r.get("count", 1)) > 1 else ""])
		if not shop.is_empty():
			labels.append("Browse wares")
		labels.append("Leave")
		var c := await ui.dialog.menu(labels)
		if c < 0 or c == labels.size() - 1:
			return
		if c >= recipes.size():
			_open_shop(ui, npc, shop)
			return
		var r: Dictionary = recipes[c]
		await ui.dialog.say(name, "%s needs: %s." % [GameDB.item_name(String(r.gives)), needs_text(r)])
		if not can_make(r):
			await ui.dialog.say(name, "Come back when you have everything.")
			continue
		if await ui.dialog.menu(["Make it", "Not now"]) == 0:
			var err := make(r)
			await ui.dialog.say(name, "Here you go. Wear it well." if err == "" else err)


func _open_shop(ui: UIRoot, npc: Npc, shop: Array) -> void:
	var shop_id := "exch_" + String(npc.params.get("npc_key", ""))
	var ids: Array = []
	for s in shop:
		if GameDB.has_item(String(s[0])):
			ids.append(String(s[0]))
	GameDB.shops[shop_id] = {"title": npc.display_name, "items": ids}
	npc.params["shop"] = shop_id
	ui.dialog.finish()
	await NpcScripts._shop(ui, npc)
