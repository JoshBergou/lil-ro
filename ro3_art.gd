## RO3 Genesis portraits and icons (owner 2026-10-26: "import all those arts to pertinent RO Remake
## mechanics"): monster faces for the Game Database and the pet window, class icons beside job
## names. They're Gravity's art, personal-use placeholders in the git-ignored ro3_import/
## (never ship it); the owner's own art always wins:
##   assets/ui/portraits/monsters/<MOB_ID>.png, assets/ui/icons/jobs/<Job>.png
## Tables (from ~/Projects/ro3-cutins/tools/remake_portraits.py and remake_icons.py):
##   ro3_import/portraits/monsters.json {MOB_ID: file}, ro3_import/icons/jobs.json {Job: {icon, small}}
## Pictures load straight from the PNG when Godot hasn't imported them, so a fresh extract works
## without an --import run.

const MON_TABLE := "res://ro3_import/portraits/monsters.json"
const MON := "res://ro3_import/portraits/monsters/%s.png"
const OWN_MON := "res://assets/ui/portraits/monsters/%s.png"
const JOB_TABLE := "res://ro3_import/icons/jobs.json"
const JOB := "res://ro3_import/icons/jobs/%s.png"
const OWN_JOB := "res://assets/ui/icons/jobs/%s.png"

static var _mon := {}
static var _job := {}
static var _tex := {}


static func _table(path: String, into: Dictionary) -> Dictionary:
	if into.is_empty():
		if FileAccess.file_exists(path):
			var d = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary:
				into.merge(d)
		if into.is_empty():
			into[""] = null                 # read once even when missing
	return into


## A picture by res:// path: the imported resource, else the PNG itself; null when neither exists.
static func texture(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img and not img.is_empty():
			t = ImageTexture.create_from_image(img)
	_tex[path] = t
	return t


## A monster's face: the owner's, else RO3's, else its base monster's (a cosmic echo, an event copy: the
## monster it looks as), else a picture of its model taken in the game (owner 2026-11-29: "give an image to
## all monsters missing pictures on ALT D database, just screenshot them if needed": test `mobshots`, into
## the git-ignored ro3_import/portraits/shots/, as the models and sprites it shows are Gravity's / RO3's).
const SHOT := "res://ro3_import/portraits/shots/%s.png"


static func monster(mob_id: String, depth := 0) -> Texture2D:
	var own := texture(OWN_MON % mob_id)
	if own:
		return own
	var f = _table(MON_TABLE, _mon).get(mob_id)
	if f is String:
		return texture(MON % f)
	if depth < 3:
		var d: Dictionary = GameDB.monster(mob_id) if GameDB.monsters.has(mob_id) else {}
		for k in ["look_as", "echo_of"]:
			var base := String(d.get(k, ""))
			if base != "" and base != mob_id:
				var t := monster(base, depth + 1)
				if t:
					return t
	return texture(SHOT % mob_id) if depth == 0 else null


## Whether the monster has a face without a picture of its own taken (tests: which to take).
static func has_art(mob_id: String) -> bool:
	return texture(OWN_MON % mob_id) != null or _table(MON_TABLE, _mon).get(mob_id) is String \
		or ["look_as", "echo_of"].any(func(k): return String((GameDB.monster(mob_id) as Dictionary).get(k, "")) not in ["", mob_id] and monster(String((GameDB.monster(mob_id) as Dictionary).get(k, "")), 1) != null)


## A class icon: the owner's, else RO3's ("small" is RO3's compact variant for lists).
static func job(job_name: String, small := false) -> Texture2D:
	var own := texture(OWN_JOB % job_name)
	if own:
		return own
	var e = _table(JOB_TABLE, _job).get(job_name)
	if not (e is Dictionary):
		return null
	return texture(JOB % String(e.get("small" if small else "icon", e.get("icon", ""))))
