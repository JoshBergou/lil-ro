class_name PatcherWindow
extends Control
## Boot screen like RO's patcher: lists what the Patcher applied (patches, mods, test data),
## then continues to the login. Errors keep the window open until "Start" is pressed.

signal start

var _bar: ProgressBar
var _t := 0.0
var _list: RichTextLabel
var _thread: Thread
var _syncing := false
var _sync_out: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.1, 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 420)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position -= panel.custom_minimum_size / 2
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var title := Label.new()
	title.text = "Ragnarok New Dimensions · Patcher"
	title.add_theme_font_size_override("font_size", 22)
	v.add_child(title)
	var list := RichTextLabel.new()
	list.custom_minimum_size = Vector2(0, 280)
	list.bbcode_enabled = true
	list.scroll_following = true
	v.add_child(list)
	var lines: Array = []
	if Patcher.applied.is_empty() and Patcher.errors.is_empty():
		lines.append("[color=#9aa]No patches found. The game is up to date.[/color]")
	for a in Patcher.applied:
		var col := "#8f8" if a.kind != "skipped" else "#999"
		lines.append("[color=%s]%s[/color]  %s  [color=#aab]%s[/color]" % [col, a.name, {"pack": "resource pack", "folder": "patch folder",
			"skipped": "skipped"}[a.kind], a.note])
		if String(a.get("description", "")) != "":
			lines.append("      [color=#99a]%s[/color]" % a.description)
	for e in Patcher.errors:
		lines.append("[color=#f88]ERROR %s[/color]" % e)
	list.text = "\n".join(lines)
	_list = list
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 14)
	v.add_child(_bar)
	var h := HBoxContainer.new()
	var info := Label.new()
	info.text = Patcher.summary() + "  ·  log: user://patch_log.txt"
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	var b := Button.new()
	b.text = "Start"
	b.pressed.connect(_go)
	h.add_child(b)
	v.add_child(h)
	b.grab_focus()
	_start_asset_sync()


## Development builds: new / edited owner 3D files (Ragnarok New Dimensions/assets/3D) are
## processed into the game here (tools/sync_owner_assets.py), then the game restarts on them.
func _start_asset_sync() -> void:
	if OS.has_feature("template") or "--no-patches" in OS.get_cmdline_user_args() or "--no-asset-sync" in OS.get_cmdline_user_args():
		return
	var tool := ProjectSettings.globalize_path("res://").path_join("../tools/sync_owner_assets.py").simplify_path()
	if not FileAccess.file_exists(tool):
		return
	var out: Array = []
	OS.execute("python3", [tool, "--check"], out, true)
	var n := int(String(out[0] if out.size() else "").get_slice("changes:", 1).strip_edges()) if out.size() and String(out[0]).contains("changes:") else 0
	if n <= 0:
		_list.append_text("\n[color=#9aa]3D assets: up to date.[/color]")
		return
	_syncing = true
	_list.append_text("\n[color=#fd8]Updating %d 3D asset%s from the owner's folders (Blender processing, a few minutes)...[/color]" % [n, "" if n == 1 else "s"])
	_thread = Thread.new()
	_thread.start(func():
		var o: Array = []
		OS.execute("python3", [tool], o, true)
		_sync_out = o
		_sync_done.call_deferred())


func _sync_done() -> void:
	_thread.wait_to_finish()
	for line in String(_sync_out[0] if _sync_out.size() else "").split("\n"):
		if line.strip_edges() != "":
			_list.append_text("\n[color=#aab]%s[/color]" % line.replace("[", "[lb]"))
	_list.append_text("\n[color=#8f8]Assets updated. Restarting with the new files...[/color]")
	await get_tree().create_timer(1.5).timeout
	OS.create_process(OS.get_executable_path(), ["--path", ProjectSettings.globalize_path("res://")] +
		(["--"] + Array(OS.get_cmdline_user_args()) if OS.get_cmdline_user_args().size() else []))
	get_tree().quit()


func _process(delta: float) -> void:
	_t += delta
	if _syncing:
		_bar.value = fmod(_t * 0.25, 1.0)
		return
	_bar.value = minf(1.0, _t / 0.8)
	if _t > 1.3 and Patcher.errors.is_empty():
		_go()


func _go() -> void:
	set_process(false)
	start.emit()
	queue_free()
