class_name VisualDB
## Registry of the owner's processed assets (data/visuals/**.tres). Game code asks here first
## and falls back to placeholders when nothing is registered yet.

static var _loaded := false
static var outfits: Dictionary = {}     ## "Job|G" -> OutfitVisual
static var _by_model: Dictionary = {}   ## "model folder|G" (underscores dropped) -> complete OutfitVisual
static var faces: Dictionary = {}       ## id -> FaceVisual
static var hair: Dictionary = {}        ## "style|G" -> HairVisual
static var equipment: Dictionary = {}   ## item_id -> EquipVisual
static var by_aegis: Dictionary = {}    ## aegis name -> EquipVisual
static var monsters: Dictionary = {}    ## mob_id -> MonsterVisual
static var mob_by_aegis: Dictionary = {}
static var anim_sets: Dictionary = {}   ## id -> AnimSet
static var dyes: DyePalette


static func load_all(force := false) -> void:
	if _loaded and not force:
		return
	_loaded = true
	for d in [outfits, _by_model, faces, hair, equipment, by_aegis, monsters, mob_by_aegis, anim_sets]:
		d.clear()
	for path in _files("res://data/visuals"):
		var r = load(path)
		if r is OutfitVisual:
			outfits["%s|%s" % [r.job, r.gender]] = r
			if r.complete:
				_by_model["%s|%s" % [String(r.scene).get_base_dir().get_file().replace("_", ""), r.gender]] = r
		elif r is FaceVisual:
			faces[r.id] = r
		elif r is HairVisual:
			hair["%d|%s" % [r.style, r.gender]] = r
		elif r is EquipVisual:
			equipment[r.item_id] = r
			if r.aegis != "":
				by_aegis[r.aegis] = r
		elif r is MonsterVisual:
			monsters[r.mob_id] = r
			if r.aegis != "":
				mob_by_aegis[r.aegis] = r
		elif r is AnimSet:
			anim_sets[r.id] = r
	if ResourceLoader.exists("res://data/visuals/hair_dyes.tres"):
		dyes = load("res://data/visuals/hair_dyes.tres")


static func outfit(job: String, gender: String) -> OutfitVisual:
	load_all()
	var o: OutfitVisual = outfits.get("%s|%s" % [job, gender])
	if o == null and job.ends_with("_High"):
		o = outfits.get("%s|%s" % [job.trim_suffix("_High"), gender])
	if o == null and not job.begins_with("NPC_") and JobMeta.JOBS.has(job):
		# a class without its own model wears the one JobMeta names for it (Baby Knight: the
		# Knight's, Super Baby: the Super Novice's)
		o = _by_model.get("%s|%s" % [String(JobMeta.info(job).get("model", "")).replace("_", ""), gender])
	return o


static func face_for(gender: String, id := "") -> FaceVisual:
	load_all()
	if id != "" and faces.has(id):
		return faces[id]
	for f in faces.values():
		if f.gender == gender:
			return f
	return null


## Hairstyles out of the game (owner 2026-11-16: "remove the completely glitched hairstyles from the
## game and leave the stable ones, I'll add more later"): the VRoid strip styles 1-10 (dark blotches
## from behind, light dyes turning flat grey, see-through card ends) and the mesh styles 12 (dark
## smudges), 13 (a hole showing the scalp at the back) and 14 (black shards). Their files stay; a
## look still naming one wears the kept style here (11). A style comes back by leaving this list.
## Owner 2026-11-18: style 15 (the mostly female cut) out too; 11 stays (Kai's and Korenai's), and the
## owner's new ones come in: 16-18 for men, 19-22 for women (mesh_hair.py --gender).
## (16, 17 and 21 held back on import: the Meshy display head cut wrong, a grey cap left at the back
## of 16 and 17, holes through 21; mesh_hair.py again with other stand flags brings them in)
## Owner 2026-11-28 ("add one more male hairstyle, or fix one of the disabled ones"): 16 is back, imported
## again with the rebuilt import. 17 stays out: its source is loose strands that reduce to shards.
const RETIRED_HAIR := {1: 11, 2: 11, 3: 11, 4: 11, 5: 11, 6: 11, 7: 11, 8: 11, 9: 11, 10: 11, 12: 11, 13: 11, 14: 11, 15: 11,
	17: 11, 21: 19}


## A style taken from ONE gender (owner 2026-11-29: "remove the female hairstyle that the males also have, and swap
## it for a new original female one"): the women's 11 (the otaku hair, the men keep it) is now 25, made through
## Meshy. A character saved with the old number wears the new style.
const RETIRED_HAIR_FOR := {"F": {11: 25}}


## Every hairstyle has a NAME that says what it looks like (owner 2026-11-29: "Instead of giving those numbers, give
## all hairstyles names that describe their look"): shown wherever a hairstyle is named (new character, Stylist,
## @hairstyle), and used when talking about them. A new style gets its name here.
const HAIR_NAMES := {
	11: "Spiky Layers",          # men: short leaf-shaped spikes in layers (the "otaku hair")
	16: "Tousled Fluff",         # men: full, fluffy, tousled locks with a fringe
	18: "Curtain Bob",           # men: a sleek centre-parted bob, long curtains at the face
	23: "Side-Swept Spikes",     # men: short, brushed back and to one side
	19: "Tomboy Ponytail",       # women: short and spiky with a small high tail
	20: "Wild Ponytail",         # women: a long, loose high ponytail of thin strands
	22: "Rapunzel Braid",        # women: wild layers on top, one long thick braid with a knot
	24: "Sleek Ponytail",        # women: straight fringe, two side locks, a long smooth high tail
	25: "Wavy Mane",             # women: very long waves, deep side part, sweeping fringe
}


## The hairstyle a character gets when none is chosen: a new character's first pick, NPCs, mercenaries, placeholder
## and retired style numbers (owner 2026-11-30: "the tomboy ponytail shall be the new default female hairstyle").
const DEFAULT_HAIR := {"M": 11, "F": 19}


## The style a saved number is worn as: retired numbers go to the gender's default (a woman's own old 11, the otaku
## hair, stays the Wavy Mane that replaced it: RETIRED_HAIR_FOR).
static func resolve_hair(style: int, gender: String) -> int:
	var st := style
	if RETIRED_HAIR.has(st):
		st = int(RETIRED_HAIR[st])
		if st == 11 and style != 11:
			st = int(DEFAULT_HAIR.get(gender, 11))
	return int((RETIRED_HAIR_FOR.get(gender, {}) as Dictionary).get(st, st))


static func hair_name(style: int, gender := "") -> String:
	var st := resolve_hair(style, gender)
	return String(HAIR_NAMES.get(st, "Hairstyle %d" % st))


static func retired(style: int, gender := "") -> bool:
	return RETIRED_HAIR.has(style) or (RETIRED_HAIR_FOR.get(gender, {}) as Dictionary).has(style)


static func hair_for(style: int, gender: String) -> HairVisual:
	load_all()
	# (the old numbers first, THEN the gender's own: a woman saved with an old style lands on 11 and must go on to
	# 25. The other way round she had no hair at all and showed her head's painted crown: owner 2026-11-29, "WHY
	# ... ARE YOU USING THOSE UGLY ASS CAPS AGAIN?")
	return hair.get("%d|%s" % [resolve_hair(style, gender), gender])


static func dye_color(index: int) -> Color:
	load_all()
	if dyes and index >= 0 and index < dyes.colors.size():
		return dyes.colors[index]
	return PlayerData.HAIR_COLORS[clampi(index, 0, PlayerData.HAIR_COLORS.size() - 1)]


static func monster_for(aegis: String) -> MonsterVisual:
	load_all()
	var v: MonsterVisual = mob_by_aegis.get(aegis)
	if v == null and aegis.ends_with("_"):
		# variants (FABRE_ / PORING_ ... in the Training Grounds) look like their base monster
		v = mob_by_aegis.get(aegis.rstrip("_"))
	return v


static func _files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	var da := DirAccess.open(dir)
	if da == null:
		return out
	for f in da.get_files():
		var f2 := f.trim_suffix(".remap")
		if f2.ends_with(".tres") or f2.ends_with(".res"):
			out.append(dir + "/" + f2)
	for sub in da.get_directories():
		out.append_array(_files(dir + "/" + sub))
	return out
