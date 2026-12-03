extends Node
## `godot --path game -- --from-patcher --logintime`: how long the login screen, the character
## select and entering the world take, with their frame times (owner 2026-10-23: "fix the login /
## character selection, it's lagged and taking too long"). Logs in with the default account, as
## the autotest does. Prints [logintime] lines, then quits.

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	print("[logintime] login screen up %d ms after start" % Time.get_ticks_msec())
	await _frames("login screen", 3.0)
	var t0 := Time.get_ticks_msec()
	var err := Account.login_for_tests()          # (never the player's account)
	print("[logintime] password check %d ms %s" % [Time.get_ticks_msec() - t0, err])
	t0 = Time.get_ticks_msec()
	Game.main.show_char_select()
	var built := Time.get_ticks_msec() - t0
	await get_tree().process_frame
	await get_tree().process_frame
	print("[logintime] character select built in %d ms, on screen after %d ms" % [built, Time.get_ticks_msec() - t0])
	var cs = Game.main._screen.get_child(0) if Game.main._screen and Game.main._screen.get_child_count() > 0 else null
	while cs != null and is_instance_valid(cs) and not (cs.get("_loading") as Array).is_empty():
		await get_tree().process_frame
	print("[logintime] every character on its stage after %d ms" % (Time.get_ticks_msec() - t0))
	await _frames("character select", 4.0)
	var slot := -1
	var chars := Account.characters()
	for i in chars.size():
		if chars[i] != null:
			slot = i
			break
	if slot >= 0:
		t0 = Time.get_ticks_msec()
		await Game.main.enter_world(slot)
		print("[logintime] entering the world took %d ms" % (Time.get_ticks_msec() - t0))
		await _frames("world", 3.0)
	get_tree().quit()


func _frames(label: String, secs: float) -> void:
	var vp := get_viewport().get_viewport_rid()
	var ds: Array = []
	var gpu := 0.0
	var last := Time.get_ticks_usec()
	var t_end := last + int(secs * 1e6)
	while Time.get_ticks_usec() < t_end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ds.append((now - last) / 1000.0)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		last = now
	var srt := ds.duplicate()
	srt.sort()
	print("[logintime] %-18s %d frames: median %.1f ms (%d fps), p95 %.1f, worst %.0f, >33 ms %d, gpu %.1f ms" % [label, ds.size(),
		srt[srt.size() / 2], int(1000.0 / maxf(srt[srt.size() / 2], 0.1)), srt[int(srt.size() * 0.95)], srt[-1],
		ds.filter(func(x): return x > 33.0).size(), gpu / maxf(ds.size(), 1)])
