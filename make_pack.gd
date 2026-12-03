extends SceneTree
## tools/make_patch.sh helper: pack the given res:// files / folders (with their imported data,
## so models and textures work) into a .pck the Patcher loads.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := ProjectSettings.globalize_path("res://").path_join("..").path_join(args[0]).simplify_path()
	var pk := PCKPacker.new()
	pk.pck_start(out)
	var n := 0
	for p in args.slice(1):
		n += _add(pk, p)
	pk.flush()
	print("[pack] %d files -> %s" % [n, out])
	quit()


func _add(pk: PCKPacker, path: String) -> int:
	var n := 0
	if DirAccess.dir_exists_absolute(path):
		var da := DirAccess.open(path)
		for f in da.get_files():
			n += _add(pk, path.path_join(f))
		for d in da.get_directories():
			n += _add(pk, path.path_join(d))
		return n
	if not FileAccess.file_exists(path):
		return 0
	pk.add_file(path, path)
	n += 1
	if path.ends_with(".import"):     # include the imported data it points to
		var cfg := ConfigFile.new()
		if cfg.load(path) == OK:
			for k in ["path", "path.s3tc", "path.etc2", "path.bptc", "path.astc"]:
				var ip: String = cfg.get_value("remap", k, "")
				if ip != "" and FileAccess.file_exists(ip):
					pk.add_file(ip, ip)
					n += 1
			for d in cfg.get_value("deps", "dest_files", []):
				if FileAccess.file_exists(d):
					pk.add_file(d, d)
					n += 1
	return n
