class_name SaveBackup
## Settings > Save data (after Ragnarok Offline's): back up and restore the game's own data as
## one .zip. Two parts, restored separately:
##   accounts   characters & accounts (user://accounts, the "remember me" login)
##   settings   settings & installed mods (user://settings.json, user://mods, user://patches)
## A restore first saves everything it replaces to user://backups/before-restore-<time>.zip.
## Caches (patch_cache, shader caches) and logs are never included: the game rebuilds them.

const PARTS := {"accounts": ["accounts", "login.json"], "settings": ["settings.json", "mods", "patches"]}
const PART_NAMES := {"accounts": "Characters & accounts", "settings": "Settings & installed mods"}
const MANIFEST := "ro-remake-backup.json"
const AUTO_DIR := "user://backups"


## Writes `parts` of `root` into the zip at `zip_path`: "" or what went wrong.
static func make(zip_path: String, parts: Array, root := "user://") -> String:
	var files: Array = []
	for part in parts:
		for top in PARTS.get(part, []):
			_collect(root, String(top), files)
	var z := ZIPPacker.new()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(zip_path).get_base_dir())
	if z.open(ProjectSettings.globalize_path(zip_path)) != OK:
		return "Can't write %s." % zip_path
	z.start_file(MANIFEST)
	z.write_file(JSON.stringify({"game": "RO Remake", "version": 1, "made": Time.get_datetime_string_from_system(),
		"parts": parts, "files": files.size()}, "  ").to_utf8_buffer())
	z.close_file()
	for rel in files:
		z.start_file(rel)
		z.write_file(FileAccess.get_file_as_bytes(root.path_join(rel)))
		z.close_file()
	z.close()
	return ""


## The parts a backup holds (empty when it isn't one of ours).
static func parts_in(zip_path: String) -> Array:
	var r := ZIPReader.new()
	if r.open(ProjectSettings.globalize_path(zip_path)) != OK:
		return []
	var out: Array = []
	if r.file_exists(MANIFEST):
		var m = JSON.parse_string(r.read_file(MANIFEST).get_string_from_utf8())
		if m is Dictionary:
			out = (m.get("parts", []) as Array).filter(func(p): return PARTS.has(String(p)))
	r.close()
	return out


## Replaces `parts` of `root` with the backup's. What's there now is saved first; returns
## [error, path of that safety copy].
static func restore(zip_path: String, parts: Array, root := "user://") -> Array:
	var have := parts_in(zip_path)
	var todo: Array = parts.filter(func(p): return have.has(p))
	if todo.is_empty():
		return ["That file isn't a backup with those parts.", ""]
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var safety := root.path_join("backups/before-restore-%s.zip" % stamp)
	var err := make(safety, todo, root)
	if err != "":
		return ["Couldn't save the current data first (%s); nothing was restored." % err, ""]
	var r := ZIPReader.new()
	if r.open(ProjectSettings.globalize_path(zip_path)) != OK:
		return ["Can't read %s." % zip_path, safety]
	for part in todo:
		for top in PARTS[part]:
			_remove(root.path_join(String(top)))
	for rel in r.get_files():
		var top := String(rel).split("/")[0]
		if rel == MANIFEST or String(rel).ends_with("/") or ".." in String(rel):
			continue
		var owner := ""
		for part in todo:
			if (PARTS[part] as Array).has(top):
				owner = part
		if owner == "":
			continue
		var dest := root.path_join(rel)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dest).get_base_dir())
		var f := FileAccess.open(dest, FileAccess.WRITE)
		if f:
			f.store_buffer(r.read_file(rel))
			f.close()
	r.close()
	return ["", safety]


## Saves the game in progress, then restarts so everything restored is read fresh.
static func restart_game(tree: SceneTree) -> void:
	Settings.frozen = true
	Account.frozen = true
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	tree.quit()


static func _collect(root: String, rel: String, out: Array) -> void:
	var path := root.path_join(rel)
	if FileAccess.file_exists(path):
		out.append(rel)
		return
	var da := DirAccess.open(path)
	if da == null:
		return
	for f in da.get_files():
		out.append(rel.path_join(f))
	for d in da.get_directories():
		_collect(root, rel.path_join(d), out)


static func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return
	var da := DirAccess.open(path)
	if da == null:
		return
	for f in da.get_files():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(f)))
	for d in da.get_directories():
		_remove(path.path_join(d))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
