class_name Buffs
## Status changes (rAthena "SC_*" ids) and what they do to stats.
## A unit stores active buffs as {sc: {"until": seconds, "value": int}} (see clock()).

const DEFS := {
	"SC_BLESSING": {"name": "Blessing", "icon": "potion_yellow"},
	"SC_INCREASEAGI": {"name": "Increase AGI", "icon": "potion_green"},
	"SC_DECREASEAGI": {"name": "Decrease AGI", "icon": "potion_black", "debuff": true},
	"SC_ASPDPOTION0": {"name": "Concentration", "icon": "potion_orange"},
	"SC_ASPDPOTION1": {"name": "Awakening", "icon": "potion_orange"},
	"SC_ASPDPOTION2": {"name": "Berserk", "icon": "potion_red"},
	"SC_EXPBOOST": {"name": "Battle Manual", "icon": "scroll"},
	"SC_JEXPBOOST": {"name": "Job Manual", "icon": "scroll"},
	"SC_ITEMBOOST": {"name": "Bubble Gum", "icon": "candy"},
	"SC_ANGELUS": {"name": "Angelus", "icon": "potion_white"},
	"SC_GLORIA": {"name": "Gloria", "icon": "potion_white"},
	"SC_MAGNIFICAT": {"name": "Magnificat", "icon": "potion_blue"},
	"SC_IMPOSITIO": {"name": "Impositio Manus", "icon": "potion_white"},
	"SC_KYRIE": {"name": "Kyrie Eleison", "icon": "potion_white"},
	"SC_ASPERSIO": {"name": "Aspersio", "icon": "potion_white"},
	"SC_ENCPOISON": {"name": "Enchant Poison", "icon": "potion_green"},
	"SC_FIREWEAPON": {"name": "Flame Launcher", "icon": "potion_red"},
	"SC_WATERWEAPON": {"name": "Frost Weapon", "icon": "potion_blue"},
	"SC_WINDWEAPON": {"name": "Lightning Loader", "icon": "potion_yellow"},
	"SC_EARTHWEAPON": {"name": "Seismic Weapon", "icon": "potion_orange"},
	"SC_ENDURE": {"name": "Endure", "icon": "potion_red"},
	"SC_TWOHANDQUICKEN": {"name": "Two-Hand Quicken", "icon": "potion_orange"},
	"SC_ADRENALINE": {"name": "Adrenaline Rush", "icon": "potion_orange"},
	"SC_OVERTHRUST": {"name": "Power-Thrust", "icon": "potion_red"},
	"SC_AUTOGUARD": {"name": "Guard", "icon": "sh_kite"},
	"SC_WINDWALK": {"name": "Wind Walk", "icon": "feather"},
	"SC_ASSUMPTIO": {"name": "Assumptio", "icon": "potion_white"},
	"SC_HIDING": {"name": "Hiding", "icon": "cloth"},
	# the Summoner's (Doram, owner 2026-11-09)
	"SC_SUHIDE": {"name": "Hide", "icon": "cloth"}, "SC_SU_STOOP": {"name": "Stoop", "icon": "sh_kite"},
	"SC_ARCLOUSEDASH": {"name": "Arclouse Dash", "icon": "feather"}, "SC_SHRIMP": {"name": "Bunch of Shrimp", "icon": "potion_orange"},
	"SC_CHATTERING": {"name": "Chattering", "icon": "potion_yellow"}, "SC_HISS": {"name": "Hiss", "icon": "feather"},
	"SC_GROOMING": {"name": "Grooming", "icon": "potion_white"}, "SC_SHRIMPBLESSING": {"name": "Tasty Shrimp Party", "icon": "potion_red"},
	"SC_FRESHSHRIMP": {"name": "Fresh Shrimp", "icon": "potion_red"}, "SC_TUNAPARTY": {"name": "Tuna Party", "icon": "sh_kite"},
	"SC_NYANGGRASS": {"name": "Nyang Grass", "icon": "potion_green"}, "SC_CATNIPPOWDER": {"name": "Catnip Powdering", "icon": "potion_green"},
	"SC_SV_ROOTTWIST": {"name": "Silvervine Root Twist", "icon": "potion_green"}, "SC_BITESCAR": {"name": "Scar of Tarou", "icon": "potion_purple"},
	"SC_PROVOKE": {"name": "Provoke", "icon": "potion_red", "debuff": true},
	"SC_POISON": {"name": "Poison", "icon": "potion_green", "debuff": true},
	"SC_STUN": {"name": "Stun", "icon": "ore", "debuff": true},
	"SC_FREEZE": {"name": "Frozen", "icon": "gem_blue", "debuff": true},
	"SC_SLEEP": {"name": "Sleep", "icon": "feather", "debuff": true},
	"SC_STONE": {"name": "Stone Curse", "icon": "ore", "debuff": true},
	"SC_SILENCE": {"name": "Silence", "icon": "potion_purple", "debuff": true},
	"SC_CURSE": {"name": "Curse", "icon": "potion_purple", "debuff": true},
	"SC_BLIND": {"name": "Blind", "icon": "potion_blue", "debuff": true},
	"SC_BLEEDING": {"name": "Bleeding", "icon": "potion_red", "debuff": true},
	"SC_CONFUSION": {"name": "Confusion", "icon": "potion_yellow", "debuff": true},
	"SC_LEXAETERNA": {"name": "Lex Aeterna", "icon": "potion_white", "debuff": true},
	"SC_MAGICPOWER": {"name": "Mystical Amplification", "icon": "potion_purple"},
	"SC_STRFOOD": {"name": "STR Food", "icon": "meat"}, "SC_AGIFOOD": {"name": "AGI Food", "icon": "apple"},
	"SC_VITFOOD": {"name": "VIT Food", "icon": "bread"}, "SC_INTFOOD": {"name": "INT Food", "icon": "grape"},
	"SC_DEXFOOD": {"name": "DEX Food", "icon": "carrot"}, "SC_LUKFOOD": {"name": "LUK Food", "icon": "candy"},
}


## Data-driven status effects (pre-renewal values from rAthena status.cpp; `v` = the status level):
## the class buffs the generated skill specs cast. Approximations are marked.
const MODS := {
	"SC_LOUD": {"name": "Crazy Uproar", "mods": {"str": "4"}},
	"SC_CONCENTRATE": {"name": "Improve Concentration", "mods": {"agi_pct": "2+v", "dex_pct": "2+v"}},
	"SC_ENERGYCOAT": {"name": "Energy Coat", "mods": {}},          # 6-30% by the SP left, at an SP cost a blow (Player.on_monster_attack)
	"SC_SIGHTBLASTER": {"name": "Sight Blaster", "mods": {}},
	"SC_CONCENTRATION": {"name": "Spear Dynamo", "mods": {"atk_rate": "5*v", "hit": "5*v", "def_rate": "-5*v"}},
	"SC_AURABLADE": {"name": "Aura Blade", "mods": {"atk": "20*v"}},
	"SC_PARRYING": {"name": "Parrying", "mods": {"block_rate": "20+3*v"}},
	"SC_BERSERK": {"name": "Frenzy", "mods": {"atk_rate": "100", "max_hp_rate": "200", "aspd_rate": "30", "flee": "-50"}},
	"SC_ONEHAND": {"name": "One-Hand Quicken", "mods": {"aspd_rate": "30"}},
	"SC_SPEARQUICKEN": {"name": "Spear Quicken", "mods": {"aspd_rate": "20+v"}},
	"SC_ADRENALINE2": {"name": "Full Adrenaline Rush", "mods": {"aspd_rate": "30"}},
	"SC_MAXOVERTHRUST": {"name": "Maximum Power-Thrust", "mods": {"atk_rate": "20*v"}},
	"SC_CARTBOOST": {"name": "Cart Boost", "mods": {"speed_rate": "25"}},
	"SC_EXPLOSIONSPIRITS": {"name": "Fury", "mods": {"crit": "7.5+2.5*v"}},
	"SC_STEELBODY": {"name": "Mental Strength", "mods": {"mdef": "90", "damage_taken_rate": "-50", "aspd_rate": "-25", "speed_rate": "-25"}},
	"SC_SUFFRAGIUM": {"name": "Suffragium", "mods": {"cast_rate": "-15*v"}},
	"SC_AUTOCOUNTER": {"name": "Auto Counter", "mods": {}},                      # the next melee blow is blocked and answered
	"SC_EXTREMITYFIST": {"name": "Asura's Toll", "mods": {}},                    # no SP comes back by itself (Player._regen)
	"SC_WATK_ELEMENT": {"name": "Magnum Break", "mods": {"atk_rate": "v"}},      # ~: RO adds 20% of the weapon's ATK as Fire
	"SC_TRUESIGHT": {"name": "True Sight", "mods": {"all": "5", "crit": "v", "hit": "3*v", "atk_rate": "2*v"}},
	"SC_MADNESSCANCEL": {"name": "Madness Canceller", "mods": {"atk": "100", "aspd_rate": "20"}},
	"SC_ADJUSTMENT": {"name": "Adjustment", "mods": {"flee": "30", "hit": "-30"}},
	"SC_INCREASING": {"name": "Increasing Accuracy", "mods": {"agi": "4", "dex": "4", "hit": "20"}},
	"SC_GATLINGFEVER": {"name": "Gatling Fever", "mods": {"atk": "20+10*v", "flee": "-5*v", "speed_rate": "-25"}},
	"SC_NEN": {"name": "Soul", "mods": {"str": "v", "int": "v"}},
	"SC_RUN": {"name": "Running", "mods": {"speed_rate": "55"}},
	"SC_DANCING": {"name": "Performing", "mods": {"speed_rate": "-40"}},      # a performer moves slowly while the song lasts
	"SC_SPURT": {"name": "Spurt", "mods": {"str": "10"}},
	"SC_KAUPE": {"name": "Kaupe", "mods": {}},          # one dodge, then gone (Player.on_monster_attack)
	"SC_EDP": {"name": "Enchant Deadly Poison", "mods": {"atk_rate": "50+50*v"}},              # ~: a final multiplier
	"SC_SIGHT": {"name": "Sight", "mods": {}}, "SC_RUWACH": {"name": "Ruwach", "mods": {}},
	"SC_POEMBRAGI": {"name": "A Poem of Bragi", "mods": {"cast_rate": "-3*v"}},
	"SC_ASSNCROS": {"name": "Impressive Riff", "mods": {"aspd_rate": "10+v"}},
	"SC_WHISTLE": {"name": "Perfect Tablature", "mods": {"flee": "v"}},
	"SC_APPLEIDUN": {"name": "Magic Strings", "mods": {"max_hp_rate": "5+2*v"}},
	"SC_HUMMING": {"name": "Focus Ballet", "mods": {"hit": "2*v"}},
	"SC_FORTUNE": {"name": "Lady Luck", "mods": {"crit": "10+v"}},
	"SC_SERVICE4U": {"name": "Gypsy's Kiss", "mods": {"max_sp_rate": "10+v"}},
	"SC_DRUMBATTLE": {"name": "Battle Theme", "mods": {"atk": "25+25*v"}},
	"SC_NIBELUNGEN": {"name": "Harmonic Lick", "mods": {"atk": "75+25*v"}},
	"SC_SIEGFRIED": {"name": "Acoustic Rhythm", "mods": {"damage_taken_rate": "-5*v"}},
	# expanded classes + the first-class skills the Super Novice learns (owner 2026-10-20);
	# hit-absorbing walls / shadows are counted by the player (player.gd add_buff / damage intake)
	"SC_SAFETYWALL": {"name": "Safety Wall", "mods": {}},
	"SC_PNEUMA": {"name": "Pneuma", "mods": {}},
	"SC_DODGE": {"name": "Tumbling", "mods": {"flee": "20"}},                                  # ~: dodges kicks / bolts in RO
	"SC_READYSTORM": {"name": "Tornado Stance", "mods": {}}, "SC_READYDOWN": {"name": "Heel Drop Stance", "mods": {}},
	"SC_READYTURN": {"name": "Roundhouse Stance", "mods": {}}, "SC_READYCOUNTER": {"name": "Counter Kick Stance", "mods": {}},
	"SC_SEVENWIND": {"name": "Mild Wind", "mods": {}},
	"SC_WARM": {"name": "Warmth", "mods": {}},                                                      # Warmth of the Sun / Moon / Star (burning aura)
	"SC_SUN_COMFORT": {"name": "Comfort of the Sun", "mods": {"def_rate": "10+5*v"}},              # ~: DEF + (BaseLv+DEX+LUK)/2
	"SC_MOON_COMFORT": {"name": "Comfort of the Moon", "mods": {"flee": "10+5*v"}},
	"SC_STAR_COMFORT": {"name": "Comfort of the Stars", "mods": {"aspd_rate": "5+3*v"}},
	"SC_FUSION": {"name": "Union of the Sun, Moon and Stars", "mods": {"hit": "200", "atk_rate": "10"}},
	"SC_SPIRIT": {"name": "Soul Link", "mods": {}},     # each class's own gift while linked (SkillEngine.linked), as in RO
	"SC_KAIZEL": {"name": "Kaizel", "mods": {}}, "SC_KAAHI": {"name": "Kaahi", "mods": {}},
	"SC_KAITE": {"name": "Kaite", "mods": {}},                                       # a spell thrown back (Player.take_monster_skill)
	"SC_SKE": {"name": "Eske", "mods": {"atk_rate": "200", "def_rate": "-50"}},
	"SC_SKA": {"name": "Eska", "mods": {"damage_taken_rate": "-30", "aspd_rate": "-25"}},
	"SC_HIGHSPIRIT": {"name": "Spirit of the High", "mods": {"all": "v"}},
	"SC_UTSUSEMI": {"name": "Cicada Skin Shed", "mods": {}}, "SC_BUNSINJYUTSU": {"name": "Mirror Image", "mods": {}},
	"SC_TRUTH_OF_ICE": {"name": "Truth of Ice", "mods": {"matk_rate": "10"}},                     # ~: the fork's values aren't in pre-re data
	"SC_TRUTH_OF_WIND": {"name": "Truth of Wind", "mods": {"matk_rate": "10"}},
	"SC_TRUTH_OF_EARTH": {"name": "Truth of Earth", "mods": {"matk_rate": "10"}},
	"SC_AUTOBERSERK": {"name": "Auto Berserk", "mods": {"atk_rate": "32", "def_rate": "-55"}},            # ~: always on, not only under 25% HP
	"SC_BENEDICTIO": {"name": "B.S. Sacramenti", "mods": {"damage_taken_rate": "-10"}},                  # ~: Holy armour in RO
	"SC_WEAPONPERFECTION": {"name": "Weapon Perfection", "mods": {}},                    # no size penalty (Player.fighter)
	"SC_MAXIMIZEPOWER": {"name": "Maximize Power", "mods": {"atk_rate": "10"}},                          # ~: always the top damage roll
	"SC_REFLECTSHIELD": {"name": "Reflect Shield", "mods": {}},
	"SC_DEVOTION": {"name": "Devotion", "mods": {"damage_taken_rate": "-30"}},                           # ~
	"SC_PROVIDENCE": {"name": "Providence", "mods": {"damage_taken_rate": "-5*v"}},                      # ~: vs Demon / Holy
	"SC_DEFENDER": {"name": "Defender", "mods": {"speed_rate": "-30", "aspd_rate": "-20"}},
	"SC_SHRINK": {"name": "Shrink", "mods": {"block_rate": "5"}},                                          # ~
	"SC_BLADESTOP_WAIT": {"name": "Root (Blade Stop)", "mods": {}},
	"SC_MAGICROD": {"name": "Magic Rod", "mods": {"mdef": "20*v"}},                                        # ~
	"SC_AUTOSPELL": {"name": "Hindsight", "mods": {}},
	# the Sage's fields, while standing in them: +10..20% to attacks of their element (Player.fighter:
	# "ele_dmg"); their stat bonus only on armour of that element, as in RO
	"SC_VOLCANO": {"name": "Volcano", "mods": {}}, "SC_DELUGE": {"name": "Deluge", "mods": {}},
	"SC_VIOLENTGALE": {"name": "Violent Gale", "mods": {}},
	"SC_CP_WEAPON": {"name": "Chemical Protection (Weapon)", "mods": {}}, "SC_CP_SHIELD": {"name": "Chemical Protection (Shield)", "mods": {}},
	"SC_CP_ARMOR": {"name": "Chemical Protection (Armor)", "mods": {}}, "SC_CP_HELM": {"name": "Chemical Protection (Helm)", "mods": {}},
	"SC_RICHMANKIM": {"name": "Mr. Kim A Rich Man", "mods": {"exp_rate": "10+10*v"}},
	"SC_INTOABYSS": {"name": "Into the Abyss", "mods": {"cast_rate": "-10"}},                               # ~: no gemstones in RO
	"SC_BASILICA": {"name": "Basilica", "mods": {"damage_taken_rate": "-100"}},
	"SC_MELTDOWN": {"name": "Meltdown", "mods": {"atk_rate": "10"}},                                       # ~: breaks gear in RO
	"SC_SACRIFICE": {"name": "Martyr's Reckoning", "mods": {"atk_rate": "20+5*v"}},                       # ~
	"SC_GOSPEL": {"name": "Gospel", "mods": {"all": "5", "atk_rate": "10", "damage_taken_rate": "-10"}},  # ~: random blessings in RO
	"SC_MEMORIZE": {"name": "Foresight", "mods": {"cast_rate": "-50"}},
	"SC_DOUBLECAST": {"name": "Double Casting", "mods": {}},
	"SC_REJECTSWORD": {"name": "Counter Instinct", "mods": {}},
	"SC_PRESERVE": {"name": "Preserve", "mods": {}},
	"SC_MOONLIT": {"name": "Sheltering Bliss", "mods": {"flee": "30"}},                                    # ~
	"SC_MARIONETTE": {"name": "Marionette Control", "mods": {"all": "5"}},                                 # ~
	"SC_LONGING": {"name": "Longing for Freedom", "mods": {"speed_rate": "10"}},
	"SC_HERMODE": {"name": "Wand of Hermode", "mods": {"damage_taken_rate": "-20"}},                       # ~
	"SC_IRON_HOWLING": {"name": "Iron Howling", "mods": {"atk_rate": "10"}}, "SC_WIND_VEIL": {"name": "Wind Veil", "mods": {"flee": "20"}},
	"SC_NATURE_PROTECTION": {"name": "Nature Protection", "mods": {"damage_taken_rate": "-15"}},
	"SC_BABY": {"name": "Mom, Dad, I Love You!", "mods": {"damage_taken_rate": "-10"}},
	# item statuses rAthena gives no status script (pre-re status.cpp values; v = val1, v2.. = val2..)
	"SC_ENCHANTARMS": {"name": "Elemental Converter", "mods": {}},                                   # the weapon's element: modifiers()
	"SC_ASPDPOTION3": {"name": "Deadly Poison Bottle", "mods": {"aspd_rate": "25"}},
	"SC_INCALLSTATUS": {"name": "All Stats Up", "mods": {"all": "v"}},
	"SC_INCFLEE": {"name": "Flee Up", "mods": {"flee": "v"}},
	"SC_INCMHPRATE": {"name": "Max HP Up", "mods": {"max_hp_rate": "v"}},
	"SC_INCMSPRATE": {"name": "Max SP Up", "mods": {"max_sp_rate": "v"}},
	"SC_INCHITRATE": {"name": "Hit Up", "mods": {"hit_pct": "v"}},
	"SC_DEF_RATE": {"name": "DEF Up", "mods": {"def_rate": "v"}},
	"SC_MDEF_RATE": {"name": "MDEF Up", "mods": {"mdef": "v"}},                                     # ~: MDEF x (1 + v%) in RO
	"SC_PROMOTE_HEALTH_RESERCH": {"name": "HP Increase Potion", "mods": {"max_hp": "500*v2"}},      # ~: by potion size
	"SC_ENERGY_DRINK_RESERCH": {"name": "SP Increase Potion", "mods": {"max_sp": "100*v2"}},        # ~: by potion size
	"SC_SLOWDOWN": {"name": "Slow Down Potion", "mods": {"speed_rate": "-v/2"}},
	"SC_STOMACHACHE": {"name": "Stomachache", "mods": {"str": "-v", "agi": "-v", "vit": "-v", "int": "-v", "dex": "-v", "luk": "-v"}, "debuff": true},
	"SC_INCHEALRATE": {"name": "Regeneration Potion", "mods": {}},                                   # item heals +v%: ItemScript.item_heal
	"SC_LIFEINSURANCE": {"name": "Life Insurance", "mods": {}},                                      # no EXP lost on death: Player._die
	"SC_BOSSMAPINFO": {"name": "Convex Mirror", "mods": {}},                                         # where this map's boss is: Player
	"SC_ELEMENTALCHANGE": {"name": "Armor Element", "mods": {}},                                     # the armour's element: Player.fighter
	"SC_PARTYFLEE": {"name": "Party Flee", "mods": {"flee": "10"}},
	"SC_ORCISH": {"name": "Orcish Face", "mods": {}},
	"SC_XMAS": {"name": "Santa Suit", "mods": {}}, "SC_SUMMER": {"name": "Summer Outfit", "mods": {}},
	"SC_INTRAVISION": {"name": "Intravision", "mods": {}},
	"SC_ITEMSCRIPT": {"name": "Item Bonus", "mods": {}},                                              # another item's script: temp gear
	"SC_DPOISON": {"name": "Deadly Poison", "mods": {"def_rate": "-25"}, "debuff": true},
	"SC_PARALYSE": {"name": "Paralyse", "mods": {"flee": "-10", "speed_rate": "-10", "aspd_rate": "-10"}, "debuff": true},
	"SC_DEATHHURT": {"name": "Death Hurt", "mods": {}, "debuff": true},
	"SC_PYREXIA": {"name": "Pyrexia", "mods": {"hit": "-25", "flee": "-25"}, "debuff": true},
	"SC_VENOMBLEED": {"name": "Venom Bleed", "mods": {"max_hp_rate": "-15"}, "debuff": true},
	"SC_LEECHESEND": {"name": "Leech End", "mods": {}, "debuff": true}, "SC_OBLIVIONCURSE": {"name": "Oblivion Curse", "mods": {}, "debuff": true},
	"SC_TOXIN": {"name": "Toxin", "mods": {}, "debuff": true}, "SC_MAGICMUSHROOM": {"name": "Magic Mushroom", "mods": {}, "debuff": true},
	# guild skills (pre-re status.cpp): Battle Orders, Regeneration (regen: Player._regen)
	"SC_BATTLEORDERS": {"name": "Battle Orders", "mods": {"str": "5", "int": "5", "dex": "5"}},
	"SC_REGENERATION": {"name": "Regeneration", "mods": {}},
}
## the converters' elements by ITEM_ENCHANTARMS level (rAthena skill_db)
const ENCHANT_ELEMENTS := ["Neutral", "Water", "Earth", "Fire", "Wind", "Poison", "Holy", "Dark", "Ghost", "Undead"]
## weapon endows: a new one replaces the one before (rAthena status_change_start)
const ENDOWS := ["SC_ASPERSIO", "SC_ENCPOISON", "SC_FIREWEAPON", "SC_WATERWEAPON", "SC_WINDWEAPON", "SC_EARTHWEAPON", "SC_ENCHANTARMS"]
## names for the statuses rAthena's status scripts drive (the rest by their id)
const SCRIPT_NAMES := {"SC_ATKPOTION": "ATK Potion", "SC_MATKPOTION": "MATK Potion", "SC_SPEEDUP0": "Speed Potion", "SC_SPEEDUP1": "Speed Up Potion",
	"SC_FLEEFOOD": "Flee Food", "SC_HITFOOD": "Hit Food", "SC_MATKFOOD": "MATK Food", "SC_BATKFOOD": "ATK Food", "SC_INCSTR": "STR Up",
	"SC_INCAGI": "AGI Up", "SC_INCVIT": "VIT Up", "SC_INCINT": "INT Up", "SC_INCDEX": "DEX Up", "SC_INCLUK": "LUK Up", "SC_INCCRI": "Critical Up",
	"SC_INCFLEE2": "Perfect Dodge Up", "SC_S_LIFEPOTION": "Small Life Potion", "SC_L_LIFEPOTION": "Medium Life Potion", "SC_G_LIFEPOTION": "Life Water",
	"SC_ARMOR_ELEMENT_FIRE": "Fire Resistance", "SC_ARMOR_ELEMENT_WATER": "Water Resistance", "SC_ARMOR_ELEMENT_EARTH": "Earth Resistance",
	"SC_ARMOR_ELEMENT_WIND": "Wind Resistance", "SC_ARMOR_RESIST": "Elemental Resistance", "SC_INCREASE_MAXHP": "Gold Pill (HP)",
	"SC_INCREASE_MAXSP": "Gold Pill (SP)", "SC_SPCOST_RATE": "SP Cost Down", "SC_COMMONSC_RESIST": "Status Resistance",
	"SC_FOOD_STR_CASH": "STR Dish", "SC_FOOD_AGI_CASH": "AGI Dish", "SC_FOOD_VIT_CASH": "VIT Dish", "SC_FOOD_INT_CASH": "INT Dish",
	"SC_FOOD_DEX_CASH": "DEX Dish", "SC_FOOD_LUK_CASH": "LUK Dish", "SC_MANU_ATK": "Manuk's Opportunity", "SC_MANU_DEF": "Manuk's Courage",
	"SC_MANU_MATK": "Manuk's Faith", "SC_SPL_ATK": "Pinguicula's Fruit Jam", "SC_SPL_DEF": "Luciola's Honey Jam", "SC_SPL_MATK": "Cornus' Tears",
	"SC_BOOST500": "Boost 500", "SC_FULL_SWING_K": "Full Swing K", "SC_MANA_PLUS": "Mana Plus", "SC_MUSTLE_M": "Mustle M", "SC_LIFE_FORCE_F": "Life Force F",
	"SC_VITATA_500": "Vitata 500", "SC_STR_SCROLL": "STR Scroll", "SC_INT_SCROLL": "INT Scroll", "SC_SPARKCANDY": "Spark Candy",
	"SC_MENTAL_POTION": "Mental Potion", "SC_POPECOOKIE": "Pope's Cookie", "SC_VITALIZE_POTION": "Vitalize Potion", "SC_ACARAJE": "Acaraje"}
static var _scripts := {}
static var _acc_cache := {}
static var _data_mods := {}


## MODS plus the generated Druid statuses (data/db/status_mods.json).
static func mod_table() -> Dictionary:
	if _data_mods.is_empty():
		_data_mods = MODS.duplicate()
		if FileAccess.file_exists("res://data/db/status_mods.json"):
			var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/db/status_mods.json"))
			if d is Dictionary:
				_data_mods.merge(d)
	return _data_mods


static func _mod_value(expr: String, v: int, vals: Array = []) -> float:
	var e := Expression.new()
	if e.parse(expr, ["v", "v2", "v3", "v4"]) != OK:
		return 0.0
	var vv: Array = [v]
	for i in range(1, 4):
		vv.append(int(vals[i]) if i < vals.size() and (vals[i] is int or vals[i] is float) else 0)
	var r = e.execute(vv)
	return float(r) if r != null else 0.0


## What a buff does right now (hover text in the buff list).
static func effect_text(sc: String, v: int) -> String:
	match sc:
		"SC_BLESSING": return "STR, INT and DEX +%d. Hit +%d." % [v, v * 2]
		"SC_INCREASEAGI": return "AGI +%d. Movement speed increased." % (v + 2)
		"SC_DECREASEAGI": return "AGI -%d. Movement speed reduced." % (v + 2)
		"SC_ASPDPOTION0": return "Attack speed +10%."
		"SC_ASPDPOTION1": return "Attack speed +15%."
		"SC_ASPDPOTION2": return "Attack speed +20%."
		"SC_EXPBOOST": return "Base EXP from monsters +%d%%." % v
		"SC_JEXPBOOST": return "Job EXP from monsters +%d%%." % v
		"SC_ITEMBOOST": return "Item drop rate +%d%%." % v
		"SC_ANGELUS": return "VIT-based DEF +%d%%." % (v * 5)
		"SC_GLORIA": return "LUK +30."
		"SC_MAGNIFICAT": return "SP (and HP) regeneration doubled."
		"SC_IMPOSITIO": return "Weapon ATK +%d." % (v * 5)
		"SC_KYRIE": return "A holy barrier blocks the next few hits."
		"SC_ASPERSIO": return "Weapon element: Holy."
		"SC_ENCPOISON": return "Weapon element: Poison. Hits may poison."
		"SC_FIREWEAPON": return "Weapon element: Fire."
		"SC_WATERWEAPON": return "Weapon element: Water."
		"SC_WINDWEAPON": return "Weapon element: Wind."
		"SC_EARTHWEAPON": return "Weapon element: Earth."
		"SC_ENCHANTARMS": return "Weapon element: %s." % ENCHANT_ELEMENTS[clampi(v - 1, 0, ENCHANT_ELEMENTS.size() - 1)]
		"SC_ENDURE": return "No flinching when hit. MDEF +%d." % v
		"SC_TWOHANDQUICKEN": return "Attack speed +30% with two-handed swords."
		"SC_ADRENALINE": return "Attack speed +30% with axes and maces."
		"SC_OVERTHRUST": return "ATK +%d%%." % (v * 5)
		"SC_AUTOGUARD": return "%d%% chance to block physical attacks." % (v * 5)
		"SC_WINDWALK": return "Movement speed and Flee increased."
		"SC_ASSUMPTIO": return "Damage taken halved."
		"SC_HIDING": return "Hidden from monsters. SP drains while hidden."
		"SC_SUHIDE": return "Hidden from monsters, the Doram way."
		"SC_SU_STOOP": return "Damage taken -90% for a moment."
		"SC_ARCLOUSEDASH": return "AGI +%d." % (2 * v)
		"SC_SHRIMP": return "ATK and MATK +10%."
		"SC_CHATTERING": return "ATK and MATK +%d%%." % (2 * v)
		"SC_HISS": return "Flee +%d." % (10 * v)
		"SC_GROOMING": return "Flee +50; ailments shaken off."
		"SC_SHRIMPBLESSING": return "HP and SP recover twice as often."
		"SC_FRESHSHRIMP": return "5%% of max HP back every %d s." % (11 - v)
		"SC_TUNAPARTY": return "A fishy shield soaks up damage worth %d%% of max HP." % (5 * v)
		"SC_NYANGGRASS": return "DEF -50%%, MDEF -%d." % (5 * v)
		"SC_CATNIPPOWDER": return "ATK and MATK halved."
		"SC_SV_ROOTTWIST": return "Rooted and bleeding."
		"SC_BITESCAR": return "Bleeding from a bite."
		"SC_PROVOKE": return "ATK up, DEF down."
		"SC_POISON": return "Losing HP over time; DEF -25%. No natural SP regen."
		"SC_STUN": return "Cannot move or act."
		"SC_FREEZE": return "Frozen solid: Water element, cannot act."
		"SC_MAGICPOWER": return "Next spell's MATK +%d%%." % (v * 5)
		"SC_STRFOOD": return "STR +%d." % v
		"SC_AGIFOOD": return "AGI +%d." % v
		"SC_VITFOOD": return "VIT +%d." % v
		"SC_INTFOOD": return "INT +%d." % v
		"SC_DEXFOOD": return "DEX +%d." % v
		"SC_LUKFOOD": return "LUK +%d." % v
	var mods: Dictionary = mod_table().get(sc, {}).get("mods", {})
	if not mods.is_empty():
		var parts: Array = []
		for k in mods:
			var x := _mod_value(String(mods[k]), v)
			parts.append("%s %s%s" % [String(k).replace("_", " ").replace("pct", "%").capitalize(), "+" if x >= 0 else "", str(snappedf(x, 0.1))])
		return ", ".join(parts) + "."
	return display_name(sc)


static var _icons := {}


## iRO style: a skill's buff shows that skill's icon, an item's buff the item's icon; the old
## generic potion pictures only when neither is known.
static var _source := {}
const BORROWED := ["CASH_", "NPC_", "ALL_", "ITEM_", "EVT_", "MER_", "MS_", "MA_", "ML_", "HLIF_", "HAMI_", "HFLI_", "HVAN_", "MH_"]


static func source_of(sc: String) -> Dictionary:
	if _source.is_empty():
		# a class's own skill first (Blessing is the Acolyte's, not the cash scroll's CASH_BLESSING or
		# a monster's NPC_ copy of it)
		var auto := SkillEngine.auto_specs()
		for own in [true, false]:
			for specs in [SkillEngine.SPECS, auto]:
				for id in specs:
					var s: Dictionary = specs[id]
					if s.has("sc") and not _source.has(s.sc) and (not own or not BORROWED.any(func(p): return String(id).begins_with(p))):
						_source[s.sc] = {"skill": id}
		for id in GameDB.items:
			var u = GameDB.items[id].get("use", {})
			if u is Dictionary and u.has("sc") and not _source.has(u.sc):
				_source[u.sc] = {"item": id}
		_source["_built"] = {}
	return _source.get(sc, {})


static func icon(sc: String) -> Texture2D:
	var src := source_of(sc)
	if src.has("skill"):
		var t := GameDB.skill_icon(String(src.skill))
		if t:
			return t
	if src.has("item"):
		var t2 := GameDB.icon(String(src.item))
		if t2:
			return t2
	var key: String = DEFS.get(sc, {}).get("icon", "potion_yellow")
	if not _icons.has(key):
		var path := "res://assets/icons/%s.png" % key
		_icons[key] = load(path) if ResourceLoader.exists(path) else load("res://assets/icons/potion_yellow.png")
	return _icons[key]


## Frozen is not frozen again (owner 2026-11-11: "frozen status cannot keep being reapplied after
## one's already frozen. It shall thaw player / bot, releasing them from frost and giving a 3
## seconds delay for another freeze to be possible"): on a player or a bot a new freeze neither
## lands nor lengthens the one running; that one runs out, and for this long after the thaw no
## freeze takes (Player.freeze_blocked, StatusFx.suffer).
const FREEZE_GRACE := 3.0


static func clock() -> float:
	return Time.get_ticks_msec() / 1000.0


static func supported(sc: String) -> bool:
	return DEFS.has(sc) or mod_table().has(sc) or has_script(sc)


## rAthena's status scripts (data/db/status_scripts.json, tools/pipeline/item_scripts.py).
static func status_scripts() -> Dictionary:
	if _scripts.is_empty() and FileAccess.file_exists("res://data/db/status_scripts.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/db/status_scripts.json"))
		_scripts = d if d is Dictionary else {"_": {}}
	return _scripts


static func has_script(sc: String) -> bool:
	return status_scripts().has(sc)


## Driven by its rAthena status script (no hand-made effect here).
static func script_driven(sc: String) -> bool:
	return has_script(sc) and not DEFS.has(sc) and not mod_table().has(sc)


## The bonuses a status gives (GearScript): rAthena's status script with getstatus() and its
## .@variables put in, read like gear worn while the status lasts (PlayerData._equip_bonus2).
static func status_acc(sc: String, b: Dictionary) -> Dictionary:
	var vals: Array = b.get("vals", [b.get("value", 0)])
	var key := "%s%s" % [sc, vals]
	if _acc_cache.has(key):
		return _acc_cache[key]
	var src := String(status_scripts().get(sc, {}).get("script", ""))
	var gs := RegEx.create_from_string("getstatus\\(\\s*(SC_\\w+)\\s*(?:,\\s*(\\d+)\\s*)?\\)")
	var out := src
	var m := gs.search(out)
	while m:
		var other := m.get_string(1).to_upper()
		var v := 0
		if m.get_string(2) == "":
			v = 1 if (other == sc or has(PlayerData.buffs, other)) else 0
		elif other == sc:
			var i := int(m.get_string(2)) - 1
			v = int(vals[i]) if i < vals.size() and (vals[i] is int or vals[i] is float) else 0
		else:
			v = val(PlayerData.buffs, other, int(m.get_string(2)))
		out = out.substr(0, m.get_start()) + str(v) + out.substr(m.get_end())
		m = gs.search(out)
	# .@x = expr; -> the value in its place (inside if blocks too)
	var vars := {}
	var am_re := RegEx.create_from_string("(\\.@\\w+)\\s*=\\s*([^;]+);")
	var am := am_re.search(out)
	while am:
		vars[am.get_string(1)] = _calc(_put(am.get_string(2), vars))
		out = out.substr(0, am.get_start()) + out.substr(am.get_end())
		am = am_re.search(out)
	out = _put(out, vars)
	# bonus arguments that are sums (-5, 5 * 1000): their values
	var b_re := RegEx.create_from_string("bonus\\d?\\s+([^;]+);")
	var num_re := RegEx.create_from_string("^[-+*/0-9 ().]+$")
	var done := ""
	var at := 0
	for bm in b_re.search_all(out):
		var args: Array = Array(bm.get_string(1).split(",")).map(func(x):
			var y := String(x).strip_edges()
			return str(_calc(y)) if num_re.search(y) and not y.is_valid_int() else y)
		done += out.substr(at, bm.get_start(1) - at) + ",".join(args)
		at = bm.get_end(1)
	out = done + out.substr(at)
	var acc := GearScript.parse(out)
	_acc_cache[key] = acc
	return acc


static func _put(s: String, vars: Dictionary) -> String:
	for k in vars:
		s = s.replace(String(k), str(vars[k]))
	return s


static func _calc(expr: String) -> int:
	var e := Expression.new()
	if e.parse(expr.replace("!", " not ")) != OK:
		return 0
	var r = e.execute([], null, false)
	return 0 if e.has_execute_failed() or r == null else int(r)


static func display_name(sc: String) -> String:
	return DEFS.get(sc, {}).get("name", mod_table().get(sc, {}).get("name", SCRIPT_NAMES.get(sc, sc.trim_prefix("SC_").capitalize())))


static func describe(sc: String, value: int, duration_ms: int) -> String:
	var mins := duration_ms / 60000
	var t := ("%d min" % mins) if mins > 0 else ("%d sec" % (duration_ms / 1000))
	match sc:
		"SC_BLESSING": return "Blessing Lv %d: STR, INT and DEX +%d for %s." % [value, value, t]
		"SC_INCREASEAGI": return "Increase AGI Lv %d: AGI +%d and faster movement for %s." % [value, value + 2, t]
		"SC_ASPDPOTION0": return "Attack speed +10% for %s." % t
		"SC_ASPDPOTION1": return "Attack speed +15% for %s." % t
		"SC_ASPDPOTION2": return "Attack speed +20% for %s." % t
		"SC_EXPBOOST": return "Base EXP from monsters +%d%% for %s." % [value, t]
		"SC_JEXPBOOST": return "Job EXP from monsters +%d%% for %s." % [value, t]
		"SC_ITEMBOOST": return "Item drop rate +%d%% for %s." % [value, t]
	if supported(sc):
		return "%s (%s)." % [display_name(sc), t]
	return "Grants %s (effect not yet implemented in this build)." % display_name(sc)


## `vals`: every value an item gave the status (sc_start2 / sc_start4), getstatus(SC_X, n).
static func apply(buffs: Dictionary, sc: String, value: int, seconds: float, vals: Array = []) -> void:
	buffs[sc] = {"until": clock() + seconds, "value": value, "total": seconds}
	if not vals.is_empty():
		buffs[sc]["vals"] = vals
	if sc in ENDOWS:
		for e in ENDOWS:
			if e != sc:
				buffs.erase(e)


## A status's nth value (1 = its level / main value), 0 when it's off.
static func val(buffs: Dictionary, sc: String, n := 1) -> int:
	if not has(buffs, sc):
		return 0
	var b: Dictionary = buffs[sc]
	var vals: Array = b.get("vals", [b.get("value", 0)])
	var v = vals[n - 1] if n >= 1 and n <= vals.size() else (b.value if n == 1 else 0)
	return int(v) if (v is int or v is float) else 0


static func value(buffs: Dictionary, sc: String) -> int:
	var b = buffs.get(sc)
	return int(b.value) if b != null and float(b.until) > clock() else 0


static func has(buffs: Dictionary, sc: String) -> bool:
	var b = buffs.get(sc)
	return b != null and float(b.until) > clock()


## Drop expired buffs; returns the names that just ended.
static func expire(buffs: Dictionary) -> Array:
	var ended: Array = []
	for sc in buffs.keys():
		if float(buffs[sc].until) <= clock():
			ended.append(sc)
			buffs.erase(sc)
	return ended


## Flat stat changes from buffs, merged into a unit's stat calculation.
## Attack speed from statuses as rAthena pre-renewal counts it (status_calc_aspd_rate), owner 2026-11-29: "make
## skill hastes not stack, like original RO": of the skill hastes only the STRONGEST counts (Two-Hand Quicken,
## One-Hand Quicken, Spear Quicken, Adrenaline Rush, Full Adrenaline Rush, Comfort of the Stars, Impressive Riff:
## the Riff not with a bow or a gun); then Frenzy OR Madness Canceller; then the strongest speed potion. Slowing
## statuses (Mental Strength, Defender...) still add up. They were all added together before.
const ASPD_HASTES := ["SC_TWOHANDQUICKEN", "SC_ADRENALINE", "SC_ONEHAND", "SC_SPEARQUICKEN", "SC_ADRENALINE2", "SC_STAR_COMFORT",
	"SC_ASSNCROS", "SC_MERC_QUICKEN", "SC_GATLINGFEVER", "SC_FLEET"]
const ASPD_FRENZY := ["SC_BERSERK", "SC_MADNESSCANCEL"]
const ASPD_POTIONS := {"SC_ASPDPOTION0": 10, "SC_ASPDPOTION1": 15, "SC_ASPDPOTION2": 20}
const ASPD_NO_RIFF := ["Bow", "Revolver", "Rifle", "Gatling", "Shotgun", "Grenade"]


static func modifiers(buffs: Dictionary, wtype := "") -> Dictionary:
	var m := {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0, "aspd_rate": 0, "speed_rate": 0,
		"hit": 0, "crit": 0.0, "short_atk_rate": 0, "long_atk_rate": 0, "cast_rate": 0, "block_rate": 0,
		"str_pct": 0, "agi_pct": 0, "vit_pct": 0, "int_pct": 0, "dex_pct": 0, "luk_pct": 0, "max_hp_rate": 0, "max_sp_rate": 0,
		"atk": 0, "atk_rate": 0, "def_rate": 0, "mdef": 0, "flee": 0, "element": "", "exp_rate": 0,
		"job_exp_rate": 0, "drop_rate": 0, "matk_rate": 0, "damage_taken_rate": 0, "sp_regen_mult": 1}
	var bl := value(buffs, "SC_BLESSING")
	m.str += bl
	m.int += bl
	m.dex += bl
	var ia := value(buffs, "SC_INCREASEAGI")
	if has(buffs, "SC_INCREASEAGI"):
		m.agi += ia + 2
		m.speed_rate += 25
	if has(buffs, "SC_DECREASEAGI"):
		m.agi -= value(buffs, "SC_DECREASEAGI") + 2
		m.speed_rate -= 25
	if has(buffs, "SC_CURSE"):            # Curse: LUK 0, ATK -25%, slow
		m.luk_pct -= 100
		m.atk_rate -= 25
		m.speed_rate -= 10
	if has(buffs, "SC_BLIND"):            # Blind: HIT / FLEE -25% (~ as flat points)
		m.hit -= 25
		m.flee -= 25
	if has(buffs, "SC_PROVOKE"):          # Provoke from a monster: DEF down, ATK up
		m.def_rate -= 5 + 5 * value(buffs, "SC_PROVOKE")
		m.atk_rate += 2 + 3 * value(buffs, "SC_PROVOKE")
	if has(buffs, "SC_POISON"):           # Poison: DEF -25%
		m.def_rate -= 25
	var potion := 0
	for pk in ASPD_POTIONS:
		if has(buffs, pk):
			potion = maxi(potion, int(ASPD_POTIONS[pk]))
	var haste := 30 if has(buffs, "SC_TWOHANDQUICKEN") or has(buffs, "SC_ADRENALINE") else 0
	var frenzy := 0
	m.exp_rate += value(buffs, "SC_EXPBOOST")
	m.job_exp_rate += value(buffs, "SC_JEXPBOOST")
	m.drop_rate += value(buffs, "SC_ITEMBOOST")
	m.def_rate += value(buffs, "SC_ANGELUS") * 5
	if has(buffs, "SC_GLORIA"):
		m.luk += 30
	if has(buffs, "SC_MAGNIFICAT"):
		m.sp_regen_mult = 2
	m.atk += value(buffs, "SC_IMPOSITIO") * 5
	m.atk_rate += value(buffs, "SC_OVERTHRUST") * 5
	m.mdef += value(buffs, "SC_ENDURE")
	if has(buffs, "SC_WINDWALK"):
		m.speed_rate += 2 * value(buffs, "SC_WINDWALK")
		m.flee += (value(buffs, "SC_WINDWALK") + 1) / 2      # (rAthena: (level + 1) / 2)
	if has(buffs, "SC_ASSUMPTIO"):
		m.damage_taken_rate -= 50
	m.matk_rate += value(buffs, "SC_MAGICPOWER") * 5
	if has(buffs, "SC_SEVENWIND"):      # Mild Wind: the kicks' element by level
		m.element = ["Earth", "Wind", "Water", "Fire", "Ghost", "Dark", "Holy"][clampi(value(buffs, "SC_SEVENWIND") - 1, 0, 6)]
	for pair in [["SC_ASPERSIO", "Holy"], ["SC_ENCPOISON", "Poison"], ["SC_FIREWEAPON", "Fire"],
			["SC_WATERWEAPON", "Water"], ["SC_WINDWEAPON", "Wind"], ["SC_EARTHWEAPON", "Earth"]]:
		if has(buffs, pair[0]):
			m.element = pair[1]
	if has(buffs, "SC_ENCHANTARMS"):        # Elemental Converters (ITEM_ENCHANTARMS Lv 2-5...)
		m.element = ENCHANT_ELEMENTS[clampi(value(buffs, "SC_ENCHANTARMS") - 1, 0, ENCHANT_ELEMENTS.size() - 1)]
	for s in ["str", "agi", "vit", "int", "dex", "luk"]:
		m[s] += value(buffs, "SC_%sFOOD" % s.to_upper())
	# data-driven statuses
	var mt := mod_table()
	for sc in buffs:
		if DEFS.has(sc) or not mt.has(sc) or not has(buffs, sc):
			continue
		var lv := value(buffs, sc)
		var mods: Dictionary = mt[sc].get("mods", {})
		for k in mods:
			var x := _mod_value(String(mods[k]), lv, buffs[sc].get("vals", []))
			if k == "aspd_rate" and x > 0.0:
				if ASPD_HASTES.has(sc):
					if not (sc == "SC_ASSNCROS" and ASPD_NO_RIFF.has(wtype)):
						haste = maxi(haste, int(x))
					continue
				if ASPD_FRENZY.has(sc):
					frenzy = maxi(frenzy, int(x))
					continue
				if sc == "SC_ASPDPOTION3":
					potion = maxi(potion, int(x))
					continue
			if k == "all":
				for s in ["str", "agi", "vit", "int", "dex", "luk"]:
					m[s] += int(x)
			else:
				m[k] = (m.get(k, 0) + x) if m.get(k, 0) is float or x != int(x) else int(m.get(k, 0)) + int(x)
	m.aspd_rate += haste + frenzy + potion
	return m
