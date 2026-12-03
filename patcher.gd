extends Node
## The patcher (like Ragnarok Online's): runs first at boot, before any game data loads, and
## applies everything found in the patch folders, in name order (0001_..., 0002_..., ...):
##
##   <game folder>/patches/      shipped updates (next to the executable; ~/ro-remake/patches in dev)
##   user://patches/             downloaded updates
##   user://mods/                player mods
##   --patch-dir=<path>          extra folder for testing (several allowed)
##
## What a patch can be:
##   *.pck / *.zip               resource pack (made with tools/make_patch.sh): replaces any game
##                               file (models, textures, scenes, scripts, data) by its res:// path
##   a folder                    loose files mirroring res:// paths (data/shops.json,
##                               data/lighting/prontera.tres ...), packed and loaded the same way;
##                               files named *.merge.json are merged key by key into the table
##                               with the same name (data/db/items.merge.json -> items.json;
##                               a null value removes the key) instead of replacing it;
##                               an optional patch.json: {"name", "version", "description", "enabled"}
##   disabled.txt                (in a patch folder root) names to skip, one per line
## --no-patches skips everything (debugging). The result is in user://patch_log.txt and
## shown by the patcher window at boot.

signal finished

const DIRS := ["patches", "user://patches", "user://mods"]
const CACHE := "user://patch_cache"

var applied: Array = []      ## [{"name", "source", "kind", "files", "note"}]
var errors: Array = []
var _merges: Dictionary = {} ## res:// target path -> Array[Dictionary] (in patch order)
var done := false


const REPAIR_FLAG := "user://repair_pending"


func _init() -> void:
	# autoload _init runs before any other autoload's _ready: packs must be mounted first
	# Settings > General "Repair": the cache goes before anything is mounted from it, then is rebuilt
	if FileAccess.file_exists(REPAIR_FLAG):
		var da := DirAccess.open(CACHE)
		if da:
			for f in da.get_files():
				DirAccess.remove_absolute(ProjectSettings.globalize_path(CACHE).path_join(f))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(REPAIR_FLAG))
	if "--no-patches" in OS.get_cmdline_user_args():
		_log_write()
		done = true
		return
	for d in _dirs():
		_scan(d)
	_log_write()
	done = true


func _dirs() -> Array:
	var out: Array = []
	# automated tests run on the plain game (only explicit --patch-dir folders)
	var testing := "--autotest" in OS.get_cmdline_user_args()
	for d in ([] if testing else DIRS):
		if d.begins_with("user://"):
			out.append(ProjectSettings.globalize_path(d))
		elif OS.has_feature("template"):      # exported game: next to the executable
			out.append(OS.get_executable_path().get_base_dir().path_join(d))
		else:                                  # running from the project: ~/ro-remake/patches
			out.append(ProjectSettings.globalize_path("res://").path_join("..").path_join(d).simplify_path())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--patch-dir="):
			out.append(a.substr(12))
	return out


func _scan(dir: String) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	var skip := PackedStringArray()
	if FileAccess.file_exists(dir.path_join("disabled.txt")):
		for l in FileAccess.get_file_as_string(dir.path_join("disabled.txt")).split("\n"):
			if l.strip_edges() != "":
				skip.append(l.strip_edges())
	var names: Array = []
	for f in da.get_files():
		if f.get_extension().to_lower() in ["pck", "zip"]:
			names.append(f)
	for f in da.get_directories():
		if not f.begins_with("."):
			names.append(f + "/")
	names.sort()
	for n in names:
		var name := String(n).trim_suffix("/")
		if skip.has(name):
			applied.append({"name": name, "source": dir, "kind": "skipped", "files": 0, "note": "disabled"})
			continue
		var path := dir.path_join(name)
		if String(n).ends_with("/"):
			_apply_folder(path, name)
		else:
			_apply_pack(path, name)


func _apply_pack(path: String, name: String) -> void:
	if ProjectSettings.load_resource_pack(path, true):
		applied.append({"name": name, "source": path.get_base_dir(), "kind": "pack", "files": -1, "note": ""})
	else:
		errors.append("%s: could not load the pack" % name)


func _apply_folder(path: String, name: String) -> void:
	var info := {"name": name, "version": "", "description": "", "enabled": true}
	if FileAccess.file_exists(path.path_join("patch.json")):
		var j = JSON.parse_string(FileAccess.get_file_as_string(path.path_join("patch.json")))
		if j is Dictionary:
			info.merge(j, true)
	if not bool(info.enabled):
		applied.append({"name": info.name, "source": path, "kind": "skipped", "files": 0, "note": "disabled in patch.json"})
		return
	var files: Array = []
	_collect(path, "", files)
	var loose: Array = []
	var merges := 0
	for rel in files:
		if rel == "patch.json":
			continue
		if String(rel).ends_with(".merge.json"):
			var target := "res://" + String(rel).trim_suffix(".merge.json") + ".json"
			var d = JSON.parse_string(FileAccess.get_file_as_string(path.path_join(rel)))
			if d is Dictionary:
				if not _merges.has(target):
					_merges[target] = []
				_merges[target].append(d)
				merges += 1
			else:
				errors.append("%s: %s is not a JSON object" % [info.name, rel])
			continue
		loose.append(rel)
	if not loose.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE))
		var zip_path := ProjectSettings.globalize_path(CACHE).path_join(_safe(name) + ".zip")
		var z := ZIPPacker.new()
		if z.open(zip_path) != OK:
			errors.append("%s: cannot write %s" % [info.name, zip_path])
			return
		for rel in loose:
			z.start_file(rel)
			z.write_file(FileAccess.get_file_as_bytes(path.path_join(rel)))
			z.close_file()
		z.close()
		if not ProjectSettings.load_resource_pack(zip_path, true):
			errors.append("%s: could not mount its files" % info.name)
			return
	var note := "%d file%s replaced" % [loose.size(), "" if loose.size() == 1 else "s"]
	if merges:
		note += ", %d table merge%s" % [merges, "" if merges == 1 else "s"]
	if String(info.version) != "":
		note = "v%s · %s" % [info.version, note]
	applied.append({"name": info.name, "source": path, "kind": "folder", "files": loose.size() + merges, "note": note,
		"description": info.description})


func _collect(root: String, rel: String, out: Array) -> void:
	var da := DirAccess.open(root.path_join(rel))
	if da == null:
		return
	for f in da.get_files():
		if not f.begins_with(".") and not f.ends_with(".import"):
			out.append(rel.path_join(f) if rel != "" else f)
	for d in da.get_directories():
		if not d.begins_with("."):
			_collect(root, rel.path_join(d) if rel != "" else d, out)


func _safe(s: String) -> String:
	return s.validate_filename().replace(" ", "_")


## JSON tables go through here so patches can merge into them (GameDB, spawns, shops ...).
func load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return {} if not _merges.has(path) else _merged({}, path)
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary and _merges.has(path):
		return _merged(data, path)
	return data


func _merged(base: Dictionary, path: String) -> Dictionary:
	for m in _merges[path]:
		_deep_merge(base, m)
	return base


static func _deep_merge(base: Dictionary, add: Dictionary) -> void:
	for k in add:
		var v = add[k]
		if v == null:
			base.erase(k)
		elif v is Dictionary and base.get(k) is Dictionary:
			_deep_merge(base[k], v)
		else:
			base[k] = v


func summary() -> String:
	var n := applied.filter(func(a): return a.kind != "skipped").size()
	return "%d patch%s applied%s" % [n, "" if n == 1 else "es", (", %d error%s" % [errors.size(), "" if errors.size() == 1 else "s"]) if errors.size() else ""]


func _log_write() -> void:
	var lines := PackedStringArray(["Patcher %s" % Time.get_datetime_string_from_system(), "folders: " + ", ".join(_dirs())])
	for a in applied:
		lines.append("  [%s] %s  %s" % [a.kind, a.name, a.note])
	for e in errors:
		lines.append("  ERROR " + e)
	lines.append(summary())
	var f := FileAccess.open("user://patch_log.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lines) + "\n")
	print("[patcher] ", summary())
	for e in errors:
		push_warning("[patcher] " + e)
