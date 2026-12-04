class_name RandOpts
## Enchanted gear (owner 2026-10-21: "drops items with light beams representing enchantment rarity,
## like the effects from the ARPG mod"): equipment can carry up to four random options (rAthena's
## random option ids, VAR_*), each read as an ordinary gear script line while worn. Their count is
## the rarity, shown by a light pillar over the drop in rAthena's colours (clif.cpp
## rndopt_drop_pillar: 1 option blue, 2 yellow, 3+ purple) plus an orange one for four.
## Entries keep them as "opts": [[option, value], ...] next to "cards" / "enchant".
##
## Rolls are ours (the ARPG mod draws them from chests; here they come on the gear itself): one
## option from each group, values growing with the tier (monster level, MVPs one tier up).

const MAX_OPTS := 4
const TIERS := 5

## option: [group, client text, gear script with %d, tier-1 range, tier-5 range]
const OPTS := {
	"VAR_STRAMOUNT": ["stat", "STR +%d", "bonus bStr,%d;", [1, 2], [3, 5]],
	"VAR_AGIAMOUNT": ["stat", "AGI +%d", "bonus bAgi,%d;", [1, 2], [3, 5]],
	"VAR_VITAMOUNT": ["stat", "VIT +%d", "bonus bVit,%d;", [1, 2], [3, 5]],
	"VAR_INTAMOUNT": ["stat", "INT +%d", "bonus bInt,%d;", [1, 2], [3, 5]],
	"VAR_DEXAMOUNT": ["stat", "DEX +%d", "bonus bDex,%d;", [1, 2], [3, 5]],
	"VAR_LUKAMOUNT": ["stat", "LUK +%d", "bonus bLuk,%d;", [1, 2], [3, 5]],
	"VAR_ATTPOWER": ["offense", "ATK +%d", "bonus bAtk,%d;", [4, 8], [15, 30]],
	"VAR_ATKPERCENT": ["offense", "ATK +%d%%", "bonus bAtkRate,%d;", [1, 2], [3, 6]],
	"VAR_MAGICATKPERCENT": ["offense", "MATK +%d%%", "bonus bMatkRate,%d;", [1, 2], [3, 6]],
	"RANGE_ATTACK_DAMAGE_TARGET": ["offense", "Long-range damage +%d%%", "bonus bLongAtkRate,%d;", [1, 3], [4, 8]],
	"VAR_CRITICALSUCCESSVALUE": ["offense", "Critical +%d", "bonus bCritical,%d;", [1, 3], [4, 8]],
	"VAR_MAXHPAMOUNT": ["defense", "MaxHP +%d", "bonus bMaxHP,%d;", [50, 150], [300, 600]],
	"VAR_MAXHPPERCENT": ["defense", "MaxHP +%d%%", "bonus bMaxHPrate,%d;", [1, 2], [3, 6]],
	"VAR_MAXSPAMOUNT": ["defense", "MaxSP +%d", "bonus bMaxSP,%d;", [20, 50], [80, 150]],
	"VAR_MAXSPPERCENT": ["defense", "MaxSP +%d%%", "bonus bMaxSPrate,%d;", [1, 2], [3, 5]],
	"VAR_ITEMDEFPOWER": ["defense", "DEF +%d", "bonus bDef,%d;", [1, 2], [3, 6]],
	"VAR_MDEFPOWER": ["defense", "MDEF +%d", "bonus bMdef,%d;", [1, 2], [3, 6]],
	"VAR_AVOIDSUCCESSVALUE": ["defense", "FLEE +%d", "bonus bFlee,%d;", [2, 5], [8, 15]],
	"VAR_HITSUCCESSVALUE": ["utility", "HIT +%d", "bonus bHit,%d;", [2, 5], [8, 15]],
	"VAR_PLUSASPDPERCENT": ["utility", "ASPD +%d%%", "bonus bAspdRate,%d;", [1, 2], [3, 5]],
	"VAR_PLUSAVOIDSUCCESSVALUE": ["utility", "Perfect Dodge +%d", "bonus bFlee2,%d;", [1, 2], [3, 5]],
	"DEC_SPELL_CAST_TIME": ["utility", "Cast time -%d%%", "bonus bCastrate,-%d;", [2, 4], [6, 10]],
	"DEC_SPELL_DELAY_TIME": ["utility", "After-cast delay -%d%%", "bonus bDelayRate,-%d;", [2, 4], [6, 10]],
	"VAR_HPACCELERATION": ["utility", "HP recovery +%d%%", "bonus bHPrecovRate,%d;", [5, 10], [15, 30]],
	"VAR_SPACCELERATION": ["utility", "SP recovery +%d%%", "bonus bSPrecovRate,%d;", [5, 10], [15, 30]],
}
const GROUPS := ["stat", "offense", "defense", "utility"]

## rarity by option count: name, pillar / text colour
const RARITY := [
	["", Color(1, 1, 1)],
	["Enchanted", Color(0.35, 0.62, 1.0)],
	["Rare", Color(1.0, 0.86, 0.25)],
	["Epic", Color(0.74, 0.38, 1.0)],
	["Legendary", Color(1.0, 0.55, 0.12)],
]

## An equipment drop from a monster: chance of 1..4 options (the rest are plain).
const DROP_ODDS := [0.16, 0.07, 0.025, 0.006]
## Extra enchanted gear per kill (the ARPG mod's chest drop, here the piece itself), from the gear
## monsters of about that level drop.
const BONUS_RATE := 0.02
const BONUS_ODDS := [0.62, 0.26, 0.09, 0.03]

## A cosmic monster's gear (owner 2026-11-17: "cosmic monsters dropped gear shall have better random
## enchantments too"): always enchanted (Rare at least on an MVP's), more options more often, and each
## option rolled in the upper half of the top tier's range, a quarter above it.
const COSMIC_ODDS := [0.45, 0.30, 0.15, 0.06]
const COSMIC_VALUE_X := 1.25

static var _acc_cache := {}
static var _pool := {}          ## level bucket -> equipment ids


static func count(e: Dictionary) -> int:
	return mini(MAX_OPTS, Array(e.get("opts", [])).size())


static func rarity_name(n: int) -> String:
	return String(RARITY[clampi(n, 0, MAX_OPTS)][0])


static func color(n: int) -> Color:
	return RARITY[clampi(n, 0, MAX_OPTS)][1]


static func tier_for(level: int, mvp := false) -> int:
	return clampi(1 + (level - 1) / 20 + (1 if mvp else 0), 1, TIERS)


## How many options a monster's equipment drop gets (MVP gear: at least two).
static func roll_count(mvp := false, odds: Array = DROP_ODDS) -> int:
	var r := randf()
	var n := 0
	var acc := 0.0
	for i in range(odds.size() - 1, -1, -1):
		acc += float(odds[i])
		if r < acc:
			n = i + 1
			break
	return maxi(n, 2) if mvp else n


## `n` options, each from a different group (stat, offense, defense, utility), values by tier.
static func roll(n: int, tier: int, cosmic := false) -> Array:
	var groups := GROUPS.duplicate()
	groups.shuffle()
	var out: Array = []
	var picked := groups.slice(0, clampi(n, 0, MAX_OPTS))
	picked.sort_custom(func(a, b): return GROUPS.find(a) < GROUPS.find(b))     # listed stat, offense, defense, utility
	for g in picked:
		var ids := OPTS.keys().filter(func(k): return OPTS[k][0] == g)
		var id: String = ids[randi() % ids.size()]
		out.append([id, cosmic_value(id) if cosmic else value_for(id, tier)])
	return out


## An option's value on cosmic gear: the top tier's upper half, x COSMIC_VALUE_X.
static func cosmic_value(id: String) -> int:
	var o: Array = OPTS[id]
	var lo := int(o[4][0])
	var hi := int(o[4][1])
	return maxi(1, roundi(randi_range((lo + hi) / 2, maxi((lo + hi) / 2, hi)) * COSMIC_VALUE_X))


static func value_for(id: String, tier: int) -> int:
	var o: Array = OPTS[id]
	var t := float(clampi(tier, 1, TIERS) - 1) / float(TIERS - 1)
	var lo := roundi(lerpf(o[3][0], o[4][0], t))
	var hi := roundi(lerpf(o[3][1], o[4][1], t))
	return randi_range(lo, maxi(lo, hi))


## The extras for a fresh equipment drop ({} when it rolled no option).
static func drop_extra(item_id: String, level: int, mvp := false, odds: Array = DROP_ODDS, cosmic := false) -> Dictionary:
	if not GameDB.is_equip(item_id) or not bool(Settings.get_value("enchanted_loot")):
		return {}
	if cosmic:
		var c := maxi(roll_count(mvp, COSMIC_ODDS), 3 if mvp else 1)
		return {"opts": roll(c, TIERS, true)}
	var n := roll_count(mvp, odds)
	return {"opts": roll(n, tier_for(level, mvp))} if n > 0 else {}


## A random piece of gear that monsters around `level` drop ("" if none), for the bonus roll.
static func bonus_item(level: int) -> String:
	var b := clampi(level / 10, 0, 9)
	if not _pool.has(b):
		var ids := {}
		for m in GameDB.monsters:
			var md: Dictionary = GameDB.monsters[m]
			if absi(int(md.get("level", 1)) - (b * 10 + 5)) > 12:
				continue
			for d in md.get("drops", []):
				var id := String(d.get("item", ""))
				if GameDB.is_equip(id) and int(d.get("rate", 0)) <= 2000:
					ids[id] = true
		_pool[b] = ids.keys()
	var pool: Array = _pool[b]
	return "" if pool.is_empty() else String(pool[randi() % pool.size()])


## The worn script for a gear's options (a GearScript accumulator, cached).
static func acc(opts: Array) -> Dictionary:
	var src := ""
	for o in opts:
		var id := String(o[0])
		if OPTS.has(id):
			src += String(OPTS[id][2]) % int(o[1])
	if not _acc_cache.has(src):
		_acc_cache[src] = GearScript.parse(src)
	return _acc_cache[src]


static func text(o: Array) -> String:
	var id := String(o[0])
	return (String(OPTS[id][1]) % int(o[1])) if OPTS.has(id) else id


## Item-info lines for an entry's options, in its rarity colour.
static func describe(e: Dictionary) -> String:
	var n := count(e)
	if n == 0:
		return ""
	var col := color(n).to_html(false)
	var s := "\n[color=#%s][b]%s[/b][/color]" % [col, rarity_name(n)]
	for o in e.opts:
		s += "\n[color=#%s]◆ %s[/color]" % [col, text(o)]
	return s
