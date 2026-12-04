class_name ItemIcons
## Maps any item (imported or custom) to one of the Blender-rendered icons in
## res://assets/icons/. Specific icons first, then archetypes picked from the item's
## type, slot and name keywords, with a color guessed from the name.

const SPECIFIC := {
	"Apple": "apple", "Unripe_Apple": "apple", "Grape": "grape", "Carrot": "carrot", "Meat": "meat",
	"Wing_Of_Fly": "fly_wing", "Wing_Of_Butterfly": "butterfly_wing", "Jellopy": "jellopy",
	"Sticky_Mucus": "mucus", "Empty_Bottle": "bottle", "Cosmos_Token": "cosmos_token",
	"Mercenary_Contract": "contract", "Garlet": "ore", "Elunium": "ore", "Oridecon": "ore",
	"Phracon": "ore", "Emveretarcon": "ore", "Feather": "feather", "Battle_Manual": "scroll",
	"Bubble_Gum": "candy", "Guarana_Candy": "candy", "Yggdrasilberry": "grape", "Seed_Of_Yggdrasil": "herb_green",
}
const COLOR_WORDS := {
	"red": "red", "crimson": "red", "ruby": "red", "garnet": "red", "blood": "red",
	"orange": "orange", "yellow": "yellow", "gold": "yellow", "topaz": "yellow", "citrine": "yellow",
	"white": "white", "silver": "white", "diamond": "white", "pearl": "white", "holy": "white",
	"blue": "blue", "sapphire": "blue", "aquamarine": "blue", "ice": "blue", "azure": "blue",
	"green": "green", "emerald": "green", "jade": "green", "poison": "green",
	"purple": "purple", "violet": "purple", "amethyst": "purple", "lilac": "purple",
	"pink": "pink", "rose": "pink", "black": "black", "dark": "black", "obsidian": "black",
}


static func icon_for(id: String, d: Dictionary) -> String:
	if d.has("icon"):
		return d.icon
	if SPECIFIC.has(id):
		return SPECIFIC[id]
	var n := String(d.get("name", id)).to_lower()
	match d.get("type", "etc"):
		"weapon":
			return GameDB.WEAPON_MODELS.get(d.get("subtype", "Dagger"), "w_dagger")
		"armor":
			return _armor_icon(n, d.get("locations", []))
		"usable":
			return _usable_icon(n)
		"card":
			return "card"
		"ammo":
			return "arrow"
		"petegg":
			return "egg"
		"petarmor":
			return "hg_ribbon"
	return _etc_icon(n)


static func _color(n: String, fallback: String) -> String:
	for w in COLOR_WORDS:
		if n.contains(w):
			return COLOR_WORDS[w]
	return fallback


static func _armor_icon(n: String, locs: Array) -> String:
	if locs.has("Head_Top") or locs.has("Head_Mid") or locs.has("Head_Low"):
		if not locs.has("Head_Top"):
			if n.contains("glass") or n.contains("goggle") or n.contains("monocle"):
				return "c_round_glasses"
			return "c_masquerade"
		for pair in [["helm", "hg_helm"], ["crown", "c_starlight_crown"], ["tiara", "c_starlight_crown"],
				["circlet", "hg_hairband"], ["band", "hg_hairband"], ["ribbon", "hg_ribbon"], ["bow", "hg_ribbon"],
				["flower", "hg_flower"], ["bandana", "hg_bandana"], ["beret", "hg_beret"], ["cap", "hg_cap"],
				["horn", "c_devil_horns"], ["ear", "c_cat_beret"], ["halo", "c_halo"], ["witch", "c_witch_hat"]]:
			if n.contains(pair[0]):
				return pair[1]
		return "hg_hat"
	if locs.has("Armor"):
		if n.contains("robe") or n.contains("coat") or n.contains("dress") or n.contains("mantle"):
			return "armor_robe"
		if n.contains("mail") or n.contains("plate") or n.contains("armor") or n.contains("chain"):
			return "armor_plate"
		return "armor_shirt"
	if locs.has("Left_Hand"):
		if n.contains("guard"):
			return "sh_guard"
		if n.contains("buckler"):
			return "sh_buckler"
		return "sh_kite"
	if locs.has("Garment"):
		if n.contains("muffler") or n.contains("scarf"):
			return "gm_muffler"
		if n.contains("hood"):
			return "gm_hood"
		return "gm_manteau"
	if locs.has("Shoes"):
		return "shoes"
	if locs.has("Both_Accessory") or locs.has("Right_Accessory") or locs.has("Left_Accessory"):
		if n.contains("necklace") or n.contains("pendant") or n.contains("rosary") or n.contains("brooch"):
			return "accessory_necklace"
		return "accessory_ring"
	return "armor_shirt"


static func _usable_icon(n: String) -> String:
	if n.contains("potion") or n.contains("juice") or n.contains("milk") or n.contains("water") or n.contains("elixir") or n.contains("slim"):
		return "potion_" + _color(n, "red" if not n.contains("milk") else "white")
	if n.contains("herb") or n.contains("leaf") or n.contains("seed"):
		return "herb_" + _color(n, "green")
	if n.contains("scroll") or n.contains("manual") or n.contains("book"):
		return "scroll"
	if n.contains("box") or n.contains("bag") or n.contains("package") or n.contains("present") or n.contains("gift"):
		return "box"
	if n.contains("cake") or n.contains("pie") or n.contains("cookie"):
		return "cake"
	if n.contains("candy") or n.contains("chocolate") or n.contains("gum"):
		return "candy"
	if n.contains("bomb") or n.contains("grenade"):
		return "bomb"
	if n.contains("ticket") or n.contains("coupon") or n.contains("voucher"):
		return "ticket"
	if n.contains("key"):
		return "key"
	if n.contains("bean"):
		return "bean"
	if n.contains("berry") or n.contains("grape"):
		return "grape"
	if n.contains("meat") or n.contains("fish") or n.contains("chicken"):
		return "meat"
	if n.contains("bread") or n.contains("rice") or n.contains("dish"):
		return "bread"
	if n.contains("apple") or n.contains("fruit") or n.contains("banana") or n.contains("lemon"):
		return "apple"
	if n.contains("carrot") or n.contains("potato") or n.contains("root"):
		return "carrot"
	if n.contains("mushroom"):
		return "mushroom"
	if n.contains("wing"):
		return "fly_wing"
	if n.contains("gem") or n.contains("stone"):
		return "gem_" + _color(n, "blue")
	return "potion_" + _color(n, "orange")


const ETC_WORDS := [
	["ticket", "ticket"], ["coupon", "ticket"], ["voucher", "ticket"], ["lotto", "ticket"], ["pass", "ticket"], ["entry", "ticket"],
	["letter", "letter"], ["invitation", "letter"], ["note", "letter"], ["report", "letter"], ["paper", "letter"], ["certificate", "letter"],
	["document", "letter"], ["proof", "letter"], ["recommendation", "letter"], ["brochure", "letter"], ["photo", "letter"],
	["cookbook", "book"], ["book", "book"], ["diary", "book"], ["guide", "book"], ["manual", "book"], ["album", "book"], ["journal", "book"],
	["stanza", "book"], ["map", "map"], ["key", "key"], ["doll", "doll"], ["puppet", "doll"], ["heart", "heart"],
	["badge", "badge"], ["medal", "badge"], ["emblem", "badge"], ["crest", "symbol"], ["symbol", "symbol"], ["cross", "symbol"],
	["tablet", "tablet"], ["rune", "tablet"], ["plate", "plate"], ["armor", "plate"], ["bomb", "bomb"], ["explosive", "bomb"],
	["anvil", "anvil"], ["hammer", "anvil"], ["mask", "mask"], ["skull", "skull"], ["bone", "bone"], ["tail", "tail"],
	["leaf", "leaf"], ["trunk", "wood"], ["wood", "wood"], ["branch", "wood"], ["log", "wood"], ["stick", "wood"],
	["fish", "fish"], ["bag", "bag"], ["sack", "bag"], ["pouch", "bag"], ["cake", "cake"], ["cookie", "cake"], ["yuebing", "cake"],
	["bean", "bean"], ["tube", "vial"], ["vial", "vial"], ["sample", "vial"], ["bell", "bell"], ["candle", "candle"],
	["coin", "gold_coin"], ["gold", "gold_coin"], ["ball", "ball"], ["paint", "paint"], ["dyestuff", "paint"], ["dye", "paint"],
	["needle", "needle"], ["pin", "needle"], ["spirit", "orb_*"], ["orb", "orb_*"], ["soul", "orb_*"], ["bead", "orb_*"], ["moon", "orb_yellow"],
	["fragment", "shard_*"], ["piece", "shard_*"], ["shard", "shard_*"], ["splinter", "shard_*"], ["bradium", "shard_purple"],
	["star", "shard_yellow"], ["ring", "accessory_ring"], ["necklace", "accessory_necklace"], ["amulet", "accessory_necklace"],
	["pendant", "accessory_necklace"], ["wing", "fly_wing"],
]


static func _etc_icon(n: String) -> String:
	var gem_words := ["gem", "jewel", "ruby", "sapphire", "emerald", "topaz", "amethyst", "aquamarine",
		"opal", "garnet", "diamond", "pearl", "crystal", "zircon", "cardinal"]
	for w in gem_words:
		if n.contains(w):
			return "gem_" + _color(n, "blue")
	for pair in [["jellopy", "jellopy"], ["mucus", "mucus"], ["slime", "mucus"], ["goo", "mucus"],
			["bottle", "bottle"], ["feather", "feather"], ["plume", "feather"], ["fang", "fang"], ["tooth", "fang"],
			["claw", "fang"], ["horn", "fang"], ["nail", "fang"], ["talon", "fang"], ["shell", "shell"],
			["scale", "shell"], ["skin", "hide"], ["hide", "hide"], ["fur", "hide"], ["leather", "hide"],
			["pelt", "hide"], ["powder", "powder"], ["dust", "powder"], ["sand", "powder"], ["cloth", "cloth"],
			["silk", "cloth"], ["thread", "cloth"], ["ribbon", "cloth"], ["ore", "ore"], ["iron", "ore"],
			["steel", "ore"], ["coal", "ore"], ["elunium", "ore"], ["oridecon", "ore"], ["mushroom", "mushroom"],
			["flower", "flower"], ["petal", "flower"], ["egg", "egg"], ["coin", "cosmos_token"], ["scroll", "scroll"],
			["herb", "herb_green"], ["seed", "herb_green"], ["box", "box"], ["stone", "ore"]]:
		if n.contains(pair[0]):
			return pair[1]
	for pair in ETC_WORDS:
		if n.contains(pair[0]):
			var icon: String = pair[1]
			if icon.ends_with("*"):
				icon = icon.trim_suffix("*") + _color(n, "blue" if icon.begins_with("orb") else "white")
				if not ResourceLoader.exists("res://assets/icons/%s.png" % icon):
					icon = icon.get_slice("_", 0) + "_blue"
			return icon
	return "etc"
