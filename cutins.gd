class_name Cutins
## Which cut-in portrait an NPC shows while it talks (owner 2026-10-22: "add all pertinent cut in
## arts to the game"), from tools/import_cutins.py:
##   1. the cut-in its rAthena script shows (data/cutins.json, by map, name and cell, else by map
##      and name; the client's illustration in ro_import/illust, or the owner's own art in
##      assets/ui/illust), at the script's corner;
##   2. else the owner's painted portrait of that NPC: assets/ui/illust/npc/<its name>.png
##      ("Starlight Provisioner" -> starlight_provisioner.png), at the bottom right like RO's;
##   3. else, an NPC wearing an RO3 model: RO3's portrait of that character (ro3_import/cutins,
##      personal use), as a head beside the dialog box;
##   4. else the owner's painted portrait of the model or outfit it wears
##      (assets/ui/illust/npc/<look_key>.png: job_knight_m.png, npc_guard_f.png, npc_merchant.png);
##   5. else its own head and shoulders, filmed live beside the box (NpcBust; owner 2026-11-12:
##      "I also want all npcs to have cut in arts"), so no NPC talks without a face.
## A new painted portrait only needs its file dropped in that folder.
## Scripts that pick their own art (Halloween Town) call DialogBox.portrait() and override it.
##
## Owner 2026-11-13: "all npcs shall have live cut ins instead of static cut in arts (keep the
## generated ones for later use tho)": every NPC that can be filmed talks with its live bust
## (for_npc); the art above stays in the game and static_for_npc still picks it, for NPCs that
## can't be filmed (no model) and for later use. LIVE = false brings the art back first.

const TABLE := "res://data/cutins.json"
const CLIENT := "res://ro_import/illust/%s.webp"
const OWN := "res://assets/ui/illust/%s.png"
const RO3 := "res://ro3_import/cutins/%s.png"
const OWN_NPC := "res://assets/ui/illust/npc/%s.png"

const LIVE := true

static var _npcs := {}


static func table() -> Dictionary:
	if _npcs.is_empty() and FileAccess.file_exists(TABLE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		_npcs = (d.get("npcs", {}) if d is Dictionary else {})
		if _npcs.is_empty():
			_npcs = {"": null}            # read once even when empty
	return _npcs


static func illust(name: String) -> Texture2D:
	for p in [OWN % name, CLIENT % name]:
		if ResourceLoader.exists(p):
			return load(p)
	return null


## NPCs our own scripts place (the town service Kafras, Prontera's Kafra Staff...) carry no
## rAthena spot (owner 2026-10-23: "some cut in's are not working, like kafras"): the entry for
## their map and name; a Kafra, the Kafra art that map's own Kafra shows (else Prontera's).
static func _by_map(npc: Npc) -> Variant:
	var map_id := Game.current_map_id
	var e = table().get("%s|%s" % [map_id, npc.display_name], null)
	if e is Array or npc.kind != "kafra":
		return e
	for k in table():
		if String(k).begins_with(map_id + "|Kafra") and table()[k] is Array and String(table()[k][0]).begins_with("kafra"):
			return table()[k]
	return ["kafra_01", 2] if illust("kafra_01") else null


## {"tex", "at": RO position 0 left / 1 middle / 2 right, "beside": a head next to the box,
## "live": the NPC filmed}; {} = none.
static func for_npc(npc: Npc) -> Dictionary:
	if LIVE and NpcBust.can_show(npc):
		return {"tex": null, "live": npc, "at": 0, "beside": true, "name": "live"}
	return static_for_npc(npc)


## The art an NPC would show (tiers 1-4 above), else its live bust; {} = none.
static func static_for_npc(npc: Npc) -> Dictionary:
	var at := String(npc.get_meta("npc_at", ""))
	var e = table().get(at, table().get(at.get_slice("@", 0) if at != "" else String(npc.params.get("npc_key", ""))))
	if not (e is Array):
		e = _by_map(npc)
	if e is Array and (e as Array).size() >= 2:
		var tex := illust(String(e[0]))
		if tex:
			return {"tex": tex, "at": int(e[1]), "beside": false, "name": String(e[0])}
	var own := _painted(slug(npc.display_name))
	if not own.is_empty():
		return own
	if npc.model_path.contains("ro3_import/npcs/"):
		var p := RO3 % npc.model_path.get_file().get_basename()
		if ResourceLoader.exists(p):
			return {"tex": load(p), "at": 0, "beside": true, "name": p.get_file().get_basename()}
	own = _painted(look_key(npc))
	if not own.is_empty():
		return own
	if NpcBust.can_show(npc):
		return {"tex": null, "live": npc, "at": 0, "beside": true, "name": "live"}
	return {}


static func _painted(key: String) -> Dictionary:
	if key != "" and ResourceLoader.exists(OWN_NPC % key):
		return {"tex": load(OWN_NPC % key), "at": 2, "beside": false, "name": key}
	return {}


## A name as a file name: "Starlight Provisioner" -> "starlight_provisioner".
static func slug(name: String) -> String:
	var out := ""
	for ch in name.to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	return out.trim_prefix("_").trim_suffix("_")


## What an NPC wears, as a file name: its outfit ("job_knight_m", "npc_guard_f") or its model's
## file ("npc_merchant", "model_npc_1man1high").
static func look_key(npc: Npc) -> String:
	if npc.look.has("job"):
		var job := slug(String(npc.look.job))
		return ("%s_%s" if job.begins_with("npc_") else "job_%s_%s") % [job, String(npc.look.get("gender", "M")).to_lower()]
	return slug(npc.model_path.get_file().get_basename())
