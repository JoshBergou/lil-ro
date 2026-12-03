class_name ModList
## Settings > Mods: the mods and patches the patcher loads at boot (autoload/patcher.gd), with
## their state. Yours (user://mods, user://patches) can be switched on and off (the folder's
## disabled.txt) and added; the game's own patches are listed for reference. Changes apply when
## the game restarts, as the patcher runs before any game data loads.

const USER_DIRS := ["user://mods", "user://patches"]


## [{name, dir, kind ("folder" | "pack"), version, description, enabled, own, note}] in load order.
static func installed() -> Array:
	var out: Array = []
	for d in Patcher._dirs():
		var own := false
		for u in USER_DIRS:
			own = own or String(d).simplify_path() == ProjectSettings.globalize_path(u).simplify_path()
		var da := DirAccess.open(d)
		if da == null:
			continue
		var skip := _disabled(d)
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
			var info := {"name": name, "dir": d, "kind": "folder" if String(n).ends_with("/") else "pack", "version": "",
				"description": "", "enabled": not skip.has(name), "own": own, "note": ""}
			var pj := String(d).path_join(name).path_join("patch.json")
			if info.kind == "folder" and FileAccess.file_exists(pj):
				var j = JSON.parse_string(FileAccess.get_file_as_string(pj))
				if j is Dictionary:
					info.version = String(j.get("version", ""))
					info.description = String(j.get("description", ""))
					if not bool(j.get("enabled", true)):
						info.note = "off in its patch.json"
			for a in Patcher.applied:
				if String(a.name) == name and String(a.kind) != "skipped":
					info.note = "loaded" if info.note == "" else info.note
			out.append(info)
	return out


static func _disabled(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	var p := dir.path_join("disabled.txt")
	if FileAccess.file_exists(p):
		for l in FileAccess.get_file_as_string(p).split("\n"):
			if l.strip_edges() != "":
				out.append(l.strip_edges())
	return out


## Switches one of your mods on or off (from the next start).
static func set_enabled(dir: String, name: String, on: bool) -> void:
	var skip := _disabled(dir)
	var i := skip.find(name)
	if on and i >= 0:
		skip.remove_at(i)
	elif not on and i < 0:
		skip.append(name)
	var f := FileAccess.open(dir.path_join("disabled.txt"), FileAccess.WRITE)
	if f:
		f.store_string("\n".join(skip) + ("\n" if not skip.is_empty() else ""))
		f.close()


## Copies a mod (a folder, or a .zip / .pck) into user://mods: "" or what went wrong.
static func add(path: String, into := "user://mods") -> String:
	var dest_dir := ProjectSettings.globalize_path(into)
	DirAccess.make_dir_recursive_absolute(dest_dir)
	var name := path.trim_suffix("/").get_file()
	if name == "":
		return "Pick a mod folder or a .zip / .pck file."
	if DirAccess.dir_exists_absolute(path):
		if DirAccess.dir_exists_absolute(dest_dir.path_join(name)):
			return "A mod named %s is already installed." % name
		return "" if _copy_tree(path, dest_dir.path_join(name)) else "Couldn't copy %s." % name
	if FileAccess.file_exists(path) and path.get_extension().to_lower() in ["zip", "pck"]:
		if FileAccess.file_exists(dest_dir.path_join(name)):
			return "A mod named %s is already installed." % name
		return "" if DirAccess.copy_absolute(path, dest_dir.path_join(name)) == OK else "Couldn't copy %s." % name
	return "Pick a mod folder or a .zip / .pck file."


static func _copy_tree(from: String, to: String) -> bool:
	DirAccess.make_dir_recursive_absolute(to)
	var da := DirAccess.open(from)
	if da == null:
		return false
	for f in da.get_files():
		if DirAccess.copy_absolute(from.path_join(f), to.path_join(f)) != OK:
			return false
	for d in da.get_directories():
		if not d.begins_with(".") and not _copy_tree(from.path_join(d), to.path_join(d)):
			return false
	return true
