extends Node
## `godot --path game -- --worldshots prontera:156:191 geffen ...`: loads each map (optionally
## at a cell) and saves screenshots from the player camera and an overview angle into
## game/captures/world/. Used to review the generated world.

func _ready() -> void:
	if "--notoon" in OS.get_cmdline_user_args():
		Settings.values["toon"] = false
		Game.main.player.refresh_look()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures/world"))
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--shading="):    # owner model shading for comparisons: toon | detail | pbr
			Toon.owner_shading = a.substr(10)
	var i := args.find("--worldshots")
	var specs: Array = []
	for a in args.slice(i + 1):
		if a.begins_with("--"):
			break
		specs.append(a)
	var p: Player = Game.main.player
	if "--cards" in args:
		for c in ["Poring_Card", "Fabre_Card", "Lunatic_Card", "Wolf_Card", "Hornet_Card", "Skeleton_Card", "Orc_Warrior_Card", "Pecopeco_Card", "Mandragora_Card", "Deviruchi_Card", "Spore_Card", "Chonchon_Card"]:
			PlayerData.add_item(c, 1, false)
			GameDB.icon(c)
		await get_tree().create_timer(6.0).timeout
		Game.main.ui.inventory.open()
		await get_tree().create_timer(1.0).timeout
		await _shot("cards")
	if "--warptest" in args:       # walk into the Training Grounds portal and report the landing
		Game.change_map("new_1-1", "cell:138,112")
		await get_tree().create_timer(0.5).timeout
		while Game.main._loading:
			await get_tree().process_frame
		await get_tree().create_timer(1.5).timeout
		var pw: Player = Game.main.player
		var wmap := Game.main.map as WorldMap
		for wq in wmap.get_children():
			if wq is Warp:
				print("[warptest] warp at %s -> %s %s armed=%s extent=%s player at %s" % [wq.global_position, wq.target_map, wq.target_spawn, wq._armed, wq.extent, pw.global_position])
		pw.walk_to(wmap.cell_center(Vector2i(148, 112)))
		var t := 0.0
		while Game.current_map_id == "new_1-1" and t < 8.0:
			await get_tree().create_timer(0.2).timeout
			t += 0.2
		while Game.main._loading:
			await get_tree().process_frame
		await get_tree().create_timer(1.5).timeout
		var w2 := Game.main.map as WorldMap
		var c := w2.cell_at(pw.global_position)
		print("[warptest] landed on %s cell %d,%d walkable=%s on_floor=%s" % [Game.current_map_id, c.x, c.y, w2.is_walkable(c), pw.is_on_floor()])
		await _shot("warptest")
		get_tree().quit()
		return
	if "--animprobe" in args:      # walk / idle on an imported map, log animation and floor flips
		for mp in ["prontera:156:150", "prt_fild08:175:320"]:
			var mpp: PackedStringArray = String(mp).split(":")
			Game.change_map(mpp[0], "cell:%s,%s" % [mpp[1], mpp[2]])
			await get_tree().create_timer(0.5).timeout
			while Game.main._loading:
				await get_tree().process_frame
			await get_tree().create_timer(1.5).timeout
			var pl: Player = Game.main.player
			for phase in ["idle", "walk", "run"]:
				if phase != "idle":
					Input.action_press("move_forward")
				if phase == "run":
					Input.action_press("dash")
				var last := ""
				var flips := 0
				var floor_flips := 0
				var last_floor := pl.is_on_floor()
				var seq: Array = []
				for f in 180:
					await get_tree().physics_frame
					var cur := String(pl.visual.anim.current_animation)
					if cur != last:
						flips += 1
						if seq.size() < 12:
							seq.append(cur)
						last = cur
					if pl.is_on_floor() != last_floor:
						floor_flips += 1
						last_floor = pl.is_on_floor()
				print("[probe] %s %s: %d anim switches %s, %d floor flips, speed_scale %.2f, clip len %.2f" % [mpp[0], phase, flips, seq, floor_flips, pl.visual.anim.speed_scale, pl.visual.anim.get_animation(pl.visual.anim.current_animation).length if pl.visual.anim.current_animation != "" else -1.0])
				Input.action_release("move_forward")
				Input.action_release("dash")
			# jump + double jump: which clips play while airborne
			PlayerData.skills["NV_DOUBLEJUMP"] = 3
			var jseq: Array = []
			var ev := InputEventKey.new()
			ev.keycode = KEY_SPACE
			ev.physical_keycode = KEY_SPACE
			ev.pressed = true
			pl._unhandled_input(ev)
			for f in 90:
				await get_tree().physics_frame
				if f == 12:
					pl._unhandled_input(ev)
				var c := String(pl.visual.anim.current_animation)
				if jseq.is_empty() or jseq[-1] != c:
					jseq.append(c)
			print("[probe] %s jump sequence: %s" % [mpp[0], jseq])
		get_tree().quit()
		return
	if "--deathtest" in args:      # kill a monster in front of the camera, shoot the melt and vanish
		Game.change_map("prt_fild08", "cell:175,340")
		await get_tree().create_timer(0.5).timeout
		while Game.main._loading:
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout
		var pl: Player = Game.main.player
		for c in Game.main.map.get_children():
			if c is Monster:
				c.queue_free()
		var m: Monster = Game.main.map.spawn_monster_at("PORING", pl.global_position + Vector3(0, 0, 2.2), false)
		m.mode = 0
		pl.set_camera_yaw(0.0)
		pl._pitch = -25.0
		pl._zoom = 5.0
		pl._apply_camera()
		await get_tree().create_timer(1.0).timeout
		await _shot("death_0_alive")
		m.take_hit(9999, false, pl, false, 1)
		var t0 := Time.get_ticks_msec()
		for t in [0.5, 1.4, 2.0, 2.3, 3.2, 4.2]:
			while Time.get_ticks_msec() - t0 < int(t * 1000.0):
				await get_tree().process_frame
			print("[death] t=%.1f %s" % [t, ("visible, squash %.2f" % (m._model.scale.y / Monster.VISUAL_SCALE)) if is_instance_valid(m) and m.visible else "gone"])
			await _shot("death_%.1f" % t)
		get_tree().quit()
		return
	if "--compound" in args:       # card + enchant gear picker
		for c in ["Hydra_Card", "Hydra_Card", "Andre_Card", "Andre_Card", "Enchant_STR_2", "Knife", "Cotton_Shirt_"]:
			PlayerData.add_item(c, 1, false)
		await get_tree().create_timer(6.0).timeout
		Game.main.ui.inventory.open_tab("etc")
		Game.main.ui.compound.ask("Andre_Card")
		await get_tree().create_timer(0.6).timeout
		await _shot("compound_card")
		Game.main.ui.compound._confirm()
		Game.main.ui.compound.ask("Enchant_STR_2")
		await get_tree().create_timer(0.6).timeout
		await _shot("compound_enchant")
		Game.main.ui.compound._confirm()
		for c2 in ["Hydra_Card", "Hydra_Card"]:
			Game.main.ui.compound.ask(c2)
			Game.main.ui.compound._confirm()
		var kn := {}
		for e in PlayerData.inventory:
			if String(e.id) == "Knife" and not Array(e.get("cards", [])).is_empty():
				kn = e
		Game.main.ui.compound.close()
		Game.main.ui.item_info.show_item("Knife", 0, kn)
		await get_tree().create_timer(0.6).timeout
		await _shot("compound_info")
		for e in PlayerData.inventory:
			if GameDB.is_equip(String(e.id)):
				print("[compound] ", PlayerData.full_name(e))
		print("[compound] str bonus ", PlayerData._equip_bonus())
		get_tree().quit()
		return
	if "--dump" in args:
		await get_tree().create_timer(1.0).timeout
		var f: Label = Game.main.ui.hud._fps
		print("[dump] fps ", f.visible, " '", f.text, "' rect ", f.get_global_rect(), " vp ", f.get_viewport_rect())
		for mi in p.visual.find_children("*", "MeshInstance3D", true, false):
			var aabb: AABB = mi.get_aabb()
			print("[dump] ", mi.get_path(), " ", mi.mesh.resource_name, " surfaces=", mi.mesh.get_surface_count(), " aabb=", aabb, " mat0=", mi.mesh.surface_get_material(0).resource_name if mi.mesh.surface_get_material(0) else "")
	for a in args:
		if a.begins_with("--massing="):
			await _massing_lineup(a.substr(10).split(","))
			get_tree().quit()
			return
	for spec in specs:
		var parts := String(spec).split(":")
		var map_id := parts[0]
		var cell := "go" if parts.size() < 3 else "cell:%s,%s" % [parts[1], parts[2]]
		var yaw := float(parts[3]) if parts.size() > 3 else 0.0
		Game.change_map(map_id, cell)
		await get_tree().create_timer(0.5).timeout
		while Game.main._loading:
			await get_tree().process_frame
		await get_tree().create_timer(2.0).timeout
		Game.set_phase(0.3)
		for a in args:
			if a.begins_with("--gdbg="):    # ground debug view: 1 texture only, 2 tile colours only
				RenderingServer.global_shader_parameter_set("dbg_mode", int(a.substr(7)))
			if a.begins_with("--rolm="):    # imported maps: lightmaps on / off
				RoMapScene.set_lightmaps(a.substr(7) == "1")
		for a in args:
			if a.begins_with("--phase="):
				Game.set_phase(float(a.substr(8)))
				await get_tree().create_timer(1.0).timeout
		for a in args:
			if a.begins_with("--player="):   # job:gender:hair:dye[:weapon] for the player's own look
				var pp := a.substr(9).split(":")
				var peq := {}
				if pp.size() > 4 and pp[4] != "":
					peq["weapon"] = pp[4]
				p.visual.apply({"job": pp[0], "gender": pp[1], "hair_style": int(pp[2]) if pp[2].is_valid_int() else pp[2],
					"hair_color": int(pp[3]), "equipment": peq})
		for a in args:
			if a.begins_with("--lineup="):
				var ids: PackedStringArray = a.substr(9).split(",")
				var fwd := Vector3(sin(deg_to_rad(yaw + 180.0)), 0, cos(deg_to_rad(yaw + 180.0)))
				var side := Vector3(fwd.z, 0, -fwd.x)
				for k in ids.size():
					var at: Vector3 = p.global_position + fwd * (3.0 + (k / 6) * 2.6) + side * ((k % 6) - 2.5) * 1.9
					var m: Monster = Game.main.map.spawn_monster_at(ids[k], at, false)
					m.mode = 0
					m.show_hover()
				await get_tree().create_timer(0.8).timeout
		for a in args:
			if a.begins_with("--chars="):
				await _char_lineup(a.substr(8).split(","), yaw, "--quickchars" in args)
				get_tree().quit()
				return
		for a in args:
			if a.begins_with("--navi="):     # guidance arrows + the Navigation window
				NavGuide.command(a.substr(7).replace("_", " "))
				Game.main.ui.navigation.open()
				if "--navtab" in args:
					Game.main.ui.navigation._tabs.current_tab = 1
		p.set_camera_yaw(yaw)
		p._pitch = -22.0
		p._zoom = 12.0 if not "--near" in args else 7.0
		p._apply_camera()
		for a in args:
			if a.begins_with("--cover="):    # key art: no UI / player, wide low camera  --cover=x,y,height,tx,ty
				var cv := a.substr(8).split(",")
				Game.main.ui.visible = false
				p.visual.visible = false
				for lb in Game.main.map.find_children("*", "Label3D", true, false):
					(lb as Label3D).visible = false
				var wm2: WorldMap = Game.main.map
				var cam2 := Camera3D.new()
				wm2.add_child(cam2)
				cam2.fov = 58.0
				cam2.global_position = wm2.cell_center(Vector2i(int(cv[0]), int(cv[1]))) + Vector3(0, float(cv[2]), 0)
				cam2.look_at(wm2.cell_center(Vector2i(int(cv[3]), int(cv[4]))) + Vector3(0, 6.0, 0))
				cam2.make_current()
				await get_tree().create_timer(1.5).timeout
				await _shot("cover")
				get_tree().quit()
				return
		if "--levelup" in args:        # the RO level-up effects, mid-animation
			StrEffect.play("angel", p, "levelup.wav")
			await get_tree().create_timer(0.7).timeout
			await _shot("levelup_base")
			StrEffect.play("joblvup", p, "st_job_level_up.wav")
			await get_tree().create_timer(0.7).timeout
			await _shot("levelup_job")
			get_tree().quit()
			return
		if "--mount" in args:          # riding the mount, seen from the side
			p.toggle_mount()
			p.visual.rotation.y = PI * 0.5
			p._mount.rotation.y = PI * 0.5
			p._place_rider()
			await get_tree().create_timer(0.6).timeout
		if "--rocam" in args:          # the double right-click RO camera
			p.reset_camera()
			await get_tree().create_timer(0.5).timeout
		await get_tree().create_timer(1.2).timeout
		await _shot("%s_a" % map_id)
		print("[fps] %s %d fps, %d draw calls, %d objects" % [map_id, Engine.get_frames_per_second(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
		if "--walk" in args:
			# walk down the street, shooting the default play camera every few steps
			p._pitch = -18.0
			p._zoom = 9.0
			for k in 6:
				var fwd := -p.camera.global_transform.basis.z
				fwd.y = 0
				var target := p.global_position + fwd.normalized() * 3.0
				var t := 0.0
				while t < 0.6:
					var d := (target - p.global_position)
					d.y = 0
					p.global_position += d.normalized() * minf(4.5 * get_process_delta_time(), d.length())
					t += get_process_delta_time()
					await get_tree().process_frame
				await _shot("%s_walk%d" % [map_id, k])
		if "--gpuperf" in args:
			await _gpu_perf()
		if "--cpuprobe" in args:
			await _cpu_probe()
		if "--god" in args:            # perf probes stay on the map: the test character can't die
			var keep := func() -> void:
				PlayerData.hp = PlayerData.max_hp()
			get_tree().process_frame.connect(keep)
		if "--stutter" in args:
			await _stutter()
		if "--census" in args:
			var census: Dictionary = {}
			for c in Game.main.find_children("*", "GeometryInstance3D", true, false):
				if not c.is_visible_in_tree():
					continue
				var mat: Material = c.material_override
				var key := c.get_class() + ":" + (String(mat.shader.resource_path).get_file() if mat is ShaderMaterial and mat.shader else (mat.get_class() if mat else "surface"))
				var surf := 1
				if c is MeshInstance3D and c.mesh:
					surf = c.mesh.get_surface_count()
				census[key] = int(census.get(key, 0)) + surf
			for k in census:
				print("[census] ", k, " ", census[k])
		if "--perf" in args:
			var e: Environment = Game.main.map.env
			var steps := ["ssil", "ssao", "glow", "grass", "shadows", "post", "foliage", "massing", "props", "terrain"]
			if "--perf2" in args:
				steps = ["msaa", "scale"]
			for step in steps:
				match step:
					"msaa":
						get_viewport().msaa_3d = Viewport.MSAA_DISABLED
					"scale":
						get_viewport().scaling_3d_scale = 0.7
					"post":
						Settings.values["toon"] = false
					"foliage", "massing", "props", "terrain":
						for c in Game.main.map.find_children("*", "GeometryInstance3D", true, false):
							var mat: Material = c.material_override
							var sh := String(mat.shader.resource_path) if mat is ShaderMaterial and mat.shader else ""
							if step == "foliage" and sh.ends_with("world_foliage.gdshader"): c.visible = false
							if step == "massing" and sh.ends_with("world_arch.gdshader"): c.visible = false
							if step == "props" and c is MultiMeshInstance3D and mat == null: c.visible = false
							if step == "props" and c is MeshInstance3D and sh == "" and not c.get_parent() is CharacterBody3D: c.visible = false
							if step == "terrain" and sh.ends_with("terrain.gdshader"): c.visible = false
					"ssil": e.ssil_enabled = false
					"ssao": e.ssao_enabled = false
					"glow": e.glow_enabled = false
					"grass":
						for c in Game.main.map.get_children():
							if c is MultiMeshInstance3D: c.visible = false
					"shadows": Game.main.map.sun.shadow_enabled = false
				await get_tree().create_timer(1.5).timeout
				print("[perf] without %s: %d fps" % [step, Engine.get_frames_per_second()])
		for a in args:
			if a.begins_with("--fx="):
				var fwd := Vector3(sin(deg_to_rad(yaw + 180.0)), 0, cos(deg_to_rad(yaw + 180.0)))
				var dummy: Monster = Game.main.map.spawn_monster_at("ORK_WARRIOR", p.global_position + fwd * 3.5, false)
				dummy.mode = 0
				p._zoom = 9.0
				p._pitch = -20.0
				p._apply_camera()
				await get_tree().create_timer(0.6).timeout
				for sid in a.substr(5).split(","):
					p._face_now(dummy.global_position)
					SkillFx.play(sid, p, dummy, dummy.global_position, 10)
					var fa := SkillFx.anim_for(sid)
					if p.visual.anim.has_animation(fa):
						p.visual.replay(fa, 1.0)
					await get_tree().create_timer(0.42).timeout
					await _shot("fx_%s" % sid)
					await get_tree().create_timer(1.6).timeout
		if "--closeup" in args:
			p.set_camera_yaw(yaw + 180.0)
			p.visual.rotation.y = deg_to_rad(yaw + 180.0)
			p._pitch = -6.0
			p._zoom = 3.6
			p._apply_camera()
			await get_tree().create_timer(1.0).timeout
			await _shot("%s_close" % map_id)
			p.set_camera_yaw(yaw)
		p._pitch = -55.0
		p._zoom = 22.0
		p._apply_camera()
		await get_tree().create_timer(1.2).timeout
		await _shot("%s_b" % map_id)
		if "--portrait" in args:
			var pc := Camera3D.new()
			get_tree().root.add_child(pc)
			pc.fov = 30.0
			var fwd := p.visual.global_transform.basis.z.normalized()
			for k in 2:
				var head := p.global_position + Vector3(0, 1.5 if k == 0 else 1.0, 0)
				pc.global_position = head + fwd * (1.0 if k == 0 else 3.2) + Vector3(0.15, 0.05, 0)
				pc.look_at(head)
				pc.make_current()
				await get_tree().create_timer(0.8).timeout
				await _shot("%s_portrait%d" % [map_id, k])
			pc.queue_free()
			p.camera.make_current()
		if "--aerial" in args:
			# free camera above the player: wide views of the architecture
			var cam := Camera3D.new()
			get_tree().root.add_child(cam)
			cam.fov = 50.0
			var target := p.global_position
			for k in 2:
				var a := deg_to_rad(yaw + 35.0 + k * 150.0)
				cam.global_position = target + Vector3(sin(a), 0.0, cos(a)) * 38.0 + Vector3(0, 30.0, 0)
				cam.look_at(target + Vector3(0, 2.0, 0))
				cam.make_current()
				await get_tree().create_timer(0.8).timeout
				await _shot("%s_air%d" % [map_id, k])
			cam.queue_free()
			p.camera.make_current()
		if "--night" in args:
			Game.set_phase(0.8)
			await get_tree().create_timer(0.6).timeout
			await _shot("%s_night" % map_id)
	get_tree().quit()


## `--chars=job:gender:hair:colour[:weapon],...` (after a map spec): stands the characters in a
## row on the map and shoots the row from the front and back, then each one full-body and a
## face close-up (captures/world/chars_*.png).
func _char_lineup(specs: Array, yaw: float, quick: bool) -> void:
	var p: Player = Game.main.player
	p.visual.visible = false
	var fwd := Vector3(sin(deg_to_rad(yaw + 180.0)), 0, cos(deg_to_rad(yaw + 180.0)))
	var side := Vector3(fwd.z, 0, -fwd.x)
	var base := p.global_position + fwd * 2.0
	var vis: Array = []
	for k in specs.size():
		var parts := String(specs[k]).split(":")
		var cv: Node3D
		if parts[0].begins_with("npc_"):
			cv = load(AssetPaths.character(parts[0])).instantiate()
			Game.main.map.add_child(cv)
			Toon.apply(cv)
			var ap: AnimationPlayer = cv.find_child("AnimationPlayer", true, false)
			ap.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
			ap.play("Idle")
		else:
			cv = CharacterVisual.new()
			Game.main.map.add_child(cv)
			var eq := {}
			if parts.size() > 4 and parts[4] != "":
				eq["weapon"] = parts[4]
			if parts.size() > 5 and parts[5] != "":     # costume ids, "+"-separated
				for cid in parts[5].split("+"):
					for s in GameDB.equip_slots(cid):
						eq[s] = cid
			cv.apply({"job": parts[0], "gender": parts[1] if parts.size() > 1 else "M", "hair_style": parts[2] if parts.size() > 2 else "short",
				"hair_color": int(parts[3]) if parts.size() > 3 else 0, "equipment": eq})
		cv.global_position = base + side * (k - (specs.size() - 1) * 0.5) * 0.95 * Game.CHAR_SCALE
		cv.rotation.y = deg_to_rad(yaw + 180.0)
		vis.append(cv)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--anim="):
			for cv in vis:
				if cv is CharacterVisual:
					(cv as CharacterVisual).play(a.substr(7))
	var cam := Camera3D.new()
	Game.main.map.add_child(cam)
	cam.fov = 30.0
	await get_tree().create_timer(1.0).timeout
	if vis[0] is CharacterVisual:
		var cv0: CharacterVisual = vis[0]
		for mi in cv0.body.find_children("*", "MeshInstance3D", true, false):
			print("[legs] ", mi.name, " ", (mi as GeometryInstance3D).get_instance_shader_parameter("leg_kl"), " motion ", (mi as GeometryInstance3D).get_instance_shader_parameter("motion"))
	var w := maxf(specs.size() * 0.95 * Game.CHAR_SCALE, 2.0)
	for k in 2:
		var dir := fwd if k == 0 else -fwd
		var c := base + Vector3(0, 0.95, 0) * Game.CHAR_SCALE
		cam.global_position = c + dir * (w / (2.0 * tan(deg_to_rad(15.0))) * 1.12 + 0.6) + side * 0.6 + Vector3(0, 0.25, 0)
		cam.look_at(c)
		cam.make_current()
		await get_tree().create_timer(0.5).timeout
		await _shot("chars_line%s" % ("" if k == 0 else "_back"))
	if "--charperf" in OS.get_cmdline_user_args():
		await _char_perf(vis, cam, base, fwd, side)
		return
	if quick:
		return
	for k in vis.size():
		var cv: Node3D = vis[k]
		var c := cv.global_position
		var d3 := (fwd + side * 0.45).normalized()
		cam.fov = 28.0
		cam.global_position = c + (d3 * 4.2 + Vector3(0, 1.15, 0)) * Game.CHAR_SCALE
		cam.look_at(c + Vector3(0, 0.9, 0) * Game.CHAR_SCALE)
		await get_tree().create_timer(0.3).timeout
		await _shot("chars_%d_body" % k)
		cam.global_position = c + (-d3 * 4.2 + Vector3(0, 1.2, 0)) * Game.CHAR_SCALE
		cam.look_at(c + Vector3(0, 0.9, 0) * Game.CHAR_SCALE)
		await get_tree().create_timer(0.3).timeout
		await _shot("chars_%d_back" % k)
		var dface := (fwd + side * 0.3).normalized()
		cam.global_position = c + (dface * 1.25 + Vector3(0, 1.6, 0)) * Game.CHAR_SCALE
		cam.look_at(c + Vector3(0, 1.55, 0) * Game.CHAR_SCALE)
		await get_tree().create_timer(0.3).timeout
		await _shot("chars_%d_face" % k)


func _char_perf(vis: Array, cam: Camera3D, base: Vector3, fwd: Vector3, side: Vector3) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var meshes: Array = []
	for cv in vis:
		meshes.append_array(cv.find_children("*", "MeshInstance3D", true, false))
	var tris := 0
	for mi in meshes:
		for si in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			tris += (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] else arr[Mesh.ARRAY_VERTEX].size()) / 3
	print("[gpu] %d characters, %d meshes, %d tris (LOD0)" % [vis.size(), meshes.size(), tris])
	for view in ["line", "close"]:
		if view == "close":
			cam.global_position = base + fwd * 3.2 + Vector3(0, 1.1, 0)
			cam.look_at(base + Vector3(0, 0.9, 0))
		await _measure(view + ": all")
		for mi in meshes:
			mi.visible = false
		await _measure(view + ": no characters")
		for mi in meshes:
			mi.visible = true
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		await _measure(view + ": no char shadows")
		var saved := {}
		for mi in meshes:
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.get_surface_override_material(si)
				if m and m.next_pass:
					saved[m] = m.next_pass
					m.next_pass = null
		await _measure(view + ": no shadows/outline")
		for m in saved:
			m.next_pass = saved[m]
		for mi in meshes:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://captures/world/%s.png" % n))
	print("[shot] ", n)


## `--massing=key,key` (model keys from _looks.json, or "map:<id>" for every massing model of a
## map): builds each mesh alone on a grey floor and shoots it from two sides.
func _massing_lineup(keys: Array) -> void:
	await get_tree().create_timer(1.0).timeout
	var map: Node = Game.main.map
	if map:
		map.visible = false
	var root := Node3D.new()
	get_tree().root.add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.72, 0.78, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.88, 0.85)
	e.ambient_light_energy = 0.5
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var style := Massing.style_for(MapThemes.get_theme(args_region(), "city"))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/world_arch.gdshader")
	mat.set_shader_parameter("layers", WorldTextures.array("arch"))
	mat.set_shader_parameter("layer_scale", WorldTextures.scales("arch"))
	var list: Array = []
	for k in keys:
		if String(k).begins_with("map:"):
			var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % String(k).substr(4)))
			var seen := {}
			for o in d.objects:
				if WorldProps.use_massing(o) and not seen.has(o[12]):
					seen[o[12]] = true
					list.append(o[12])
		else:
			list.append(k)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 45.0
	var idx := 0
	for key in list:
		var mesh := Massing.mesh_for(String(key), 0, style, 3)
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		root.add_child(mi)
		var floor := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(60, 60)
		floor.mesh = pm
		root.add_child(floor)
		var aabb := mesh.get_aabb()
		var r := maxf(aabb.size.length(), 4.0)
		for side in 2:
			var a := deg_to_rad(35.0 + side * 180.0)
			cam.position = aabb.get_center() + Vector3(sin(a), 0.55, cos(a)) * r * 1.1
			cam.look_at(aabb.get_center())
			cam.make_current()
			await get_tree().create_timer(0.25).timeout
			await _shot("mass_%02d_%d" % [idx, side])
		print("[massing] %02d %s aabb=%s tris=%d" % [idx, key, aabb.size, mesh.surface_get_array_len(0) / 3])
		mi.queue_free()
		floor.queue_free()
		idx += 1


func args_region() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--region="):
			return a.substr(9)
	return "prontera"


## Frame-time spikes over 20 s of play (vsync off): the worst frames and how many pass 33 / 50 ms.
func _stutter() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 30:
		await get_tree().process_frame
	var ds: Array = []
	var added := {}
	var on_add := func(n: Node) -> void:
		var k := n.get_class() + ((":" + String(n.get_script().resource_path).get_file()) if n.get_script() else "")
		added[k] = int(added.get(k, 0)) + 1
	get_tree().node_added.connect(on_add)
	var last := Time.get_ticks_usec()
	var t_end := last + 20000000
	while Time.get_ticks_usec() < t_end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		ds.append(ms)
		if ms > 60.0:
			var ks := added.keys()
			ks.sort_custom(func(a, b): return added[a] > added[b])
			print("[stutter] %.0f ms at %.1f s, nodes added: %s" % [ms, (t_end - now) / -1e6 + 20.0, ks.slice(0, 6).map(func(k): return "%s x%d" % [k, added[k]])])
		added.clear()
		last = now
	get_tree().node_added.disconnect(on_add)
	var srt := ds.duplicate()
	srt.sort()
	print("[stutter] %d frames: median %.1f ms, p99 %.1f, worst %s, >33 ms %d, >50 ms %d" % [ds.size(), srt[srt.size() / 2], srt[int(srt.size() * 0.99)],
		srt.slice(srt.size() - 5).map(func(x): return "%.0f" % x), ds.filter(func(x): return x > 33.0).size(), ds.filter(func(x): return x > 50.0).size()])


## CPU-side frame cost (vsync off): the whole frame and the process step, with one system off
## at a time (animation mixers, particles, monsters, fake players, labels, physics).
func _cpu_probe() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var root := get_tree().root
	var counts := {}
	for n in root.find_children("*", "", true, false):
		counts[n.get_class()] = int(counts.get(n.get_class(), 0)) + 1
	var top := counts.keys()
	top.sort_custom(func(a, b): return counts[a] > counts[b])
	print("[cpu] node classes: ", top.slice(0, 14).map(func(k): return "%s %d" % [k, counts[k]]))
	print("[cpu] monsters %d, mixers active %d, cpu particles %d emitting, label3d %d, tweens %d" % [
		get_tree().get_nodes_in_group("monsters").size(),
		root.find_children("*", "AnimationMixer", true, false).filter(func(a): return a.active).size(),
		root.find_children("*", "CPUParticles3D", true, false).filter(func(a): return a.emitting).size(),
		root.find_children("*", "Label3D", true, false).size(), get_tree().get_processed_tweens().size()])
	var probe := func(label: String) -> void:
		for i in 15:
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		var pr := 0.0
		var ph := 0.0
		for i in 60:
			await get_tree().process_frame
			pr += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		print("[cpu] %-34s frame %6.2f ms  process %6.2f  physics %5.2f" % [label, (Time.get_ticks_usec() - t0) / 60000.0, pr / 60.0, ph / 60.0])
	await probe.call("baseline")
	var mixers := root.find_children("*", "AnimationMixer", true, false).filter(func(a): return a.active)
	for a in mixers:
		a.active = false
	await probe.call("animation mixers off")
	for a in mixers:
		a.active = true
	var parts := root.find_children("*", "CPUParticles3D", true, false)
	for pp in parts:
		pp.set_process_internal(false)
	await probe.call("cpu particles frozen")
	for pp in parts:
		pp.set_process_internal(true)
	var mons := get_tree().get_nodes_in_group("monsters")
	for m in mons:
		m.process_mode = Node.PROCESS_MODE_DISABLED
	await probe.call("monsters disabled")
	for m in mons:
		m.visible = false
	await probe.call("monsters disabled + hidden")
	for m in mons:
		m.visible = true
		m.process_mode = Node.PROCESS_MODE_INHERIT
	var bots := root.find_children("*", "PopBot", true, false)
	for b in get_tree().get_nodes_in_group("pop_bots") + bots:
		b.process_mode = Node.PROCESS_MODE_DISABLED
		b.visible = false
	await probe.call("fake players off")
	for b in get_tree().get_nodes_in_group("pop_bots") + bots:
		b.process_mode = Node.PROCESS_MODE_INHERIT
		b.visible = true
	Game.main.ui.visible = false
	await probe.call("ui hidden")
	Game.main.ui.visible = true
	Game.main.map.visible = false
	await probe.call("map hidden")
	Game.main.map.visible = true
	await probe.call("baseline again")


## Measures GPU / CPU frame time (ms) with vsync off, then each feature switched off alone.
func _gpu_perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var map: WorldMap = Game.main.map
	var groups := {
		"ssao": [func(): map.env.ssao_enabled = false, func(): map.env.ssao_enabled = bool(Settings.get_value("ssao"))],
		"glow": [func(): map.env.glow_enabled = false, func(): map.env.glow_enabled = true],
		"shadows": [func(): map.sun.shadow_enabled = false, func(): map.sun.shadow_enabled = true],
		"fog": [func(): map.env.fog_enabled = false, func(): map.env.fog_enabled = true],
		"post": [func(): PostFX.material().set_shader_parameter("enabled", 0.0); Settings.values["toon"] = false, func(): Settings.values["toon"] = true],
	}
	for kind in ["terrain", "world_arch", "world_foliage", "grass", "particles", "fx_glow", "props", "characters", "sky"]:
		groups[kind] = [func(): _vis(kind, false), func(): _vis(kind, true)]
	for v in get_tree().root.find_children("*", "SubViewport", true, false):
		var sv := v as SubViewport
		print("[gpu] subviewport %s size %s update %d own_world %s in %s" % [sv.name, sv.size, sv.render_target_update_mode, sv.own_world_3d, sv.get_parent().get_path()])
	print("[gpu] mixers: %d animation players/trees active" % get_tree().root.find_children("*", "AnimationMixer", true, false).filter(func(a): return a.active).size())
	await _measure("baseline")
	var pl: Player = Game.main.player
	var z0: float = pl._zoom
	var p0: float = pl._pitch
	pl._zoom = 22.0
	pl._pitch = -28.0
	pl._apply_camera()
	await _measure("zoomed out")
	pl.set_camera_yaw(150.0)
	pl._apply_camera()
	await _measure("zoomed out, turned")
	pl._zoom = z0
	pl._pitch = p0
	pl._apply_camera()
	if "--quick" in OS.get_cmdline_user_args():
		return
	print("[gpu] vsync mode ", DisplayServer.window_get_vsync_mode(), " max_fps ", Engine.max_fps, " low_proc ", OS.low_processor_usage_mode, " screen refresh ", DisplayServer.screen_get_refresh_rate(), " win ", DisplayServer.window_get_size(), " focused ", DisplayServer.window_is_focused())
	map.visible = false
	Game.main.ui.visible = false
	await _measure("map + ui hidden")
	map.env.background_mode = Environment.BG_COLOR
	await _measure("hidden, no sky")
	Settings.values["toon"] = false
	await _measure("hidden, no sky/post")
	map.env.glow_enabled = false
	map.env.fog_enabled = false
	await _measure("hidden, no sky/post/glow/fog")
	map.sun.shadow_enabled = false
	map.moon.shadow_enabled = false
	await _measure("+ no shadows")
	Game.main.player.visible = false
	await _measure("+ no player")
	map.visible = true
	await _measure("map back (no sky/post/glow/fog/shadows)")
	Settings.values["toon"] = true
	map.env.background_mode = Environment.BG_SKY
	map.env.glow_enabled = true
	map.sun.shadow_enabled = true
	Game.main.player.visible = true
	Game.main.ui.visible = true
	# script cost: switch processing off per script and watch TIME_PROCESS
	var by_script: Dictionary = {}
	for n in get_tree().root.find_children("*", "", true, false):
		if n.is_processing() and n.get_script():
			var sp := String(n.get_script().resource_path).get_file()
			if not by_script.has(sp):
				by_script[sp] = []
			by_script[sp].append(n)
	for sp in by_script:
		var list: Array = by_script[sp]
		if sp == "world_shots.gd":
			continue
		for n in list:
			n.set_process(false)
		for i in 15:
			await get_tree().process_frame
		var acc := 0.0
		for i in 30:
			await get_tree().process_frame
			acc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		print("[script] %-28s x%-4d process without: %.2f ms" % [sp, list.size(), acc / 30.0])
		for n in list:
			if is_instance_valid(n):
				n.set_process(true)
	for k in groups:
		groups[k][0].call()
		await _measure("without " + k)
		groups[k][1].call()
	get_viewport().scaling_3d_scale = 0.75
	await _measure("render scale 0.75")
	get_viewport().scaling_3d_scale = 1.0


func _measure(label: String) -> void:
	var vp := get_viewport().get_viewport_rid()
	for i in 20:
		await get_tree().process_frame
	var g := 0.0
	var c := 0.0
	var t0 := Time.get_ticks_usec()
	var n := 90
	for i in n:
		await get_tree().process_frame
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		c += RenderingServer.viewport_get_measured_render_time_cpu(vp)
	var frame := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("[gpu]    process %.2f ms  physics %.2f ms  nav %.2f  objects %d  nodes %d" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	print("[gpu] %-24s gpu %.2f ms  render-cpu %.2f ms  frame %.2f ms (%d fps)  draws %d" % [label, g / n, c / n, frame, int(1000.0 / frame),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


var _hidden: Array = []


func _vis(kind: String, on: bool) -> void:
	if on:
		for n in _hidden:
			if is_instance_valid(n):
				n.visible = true
		_hidden.clear()
		return
	for c in Game.main.find_children("*", "GeometryInstance3D", true, false):
		if not c.is_visible_in_tree():
			continue
		var mat: Material = c.material_override
		var sh := String(mat.shader.resource_path).get_file() if mat is ShaderMaterial and mat.shader else ""
		var hit := false
		match kind:
			"terrain": hit = sh == "terrain.gdshader"
			"world_arch": hit = sh == "world_arch.gdshader"
			"world_foliage": hit = sh == "world_foliage.gdshader"
			"grass": hit = sh == "grass.gdshader"
			"particles": hit = c is GPUParticles3D or c is CPUParticles3D
			"fx_glow": hit = sh == "fx_glow.gdshader"
			"props": hit = c is MultiMeshInstance3D and sh == "" or (c is MeshInstance3D and sh in ["", "architecture.gdshader", "foliage.gdshader"] and c.get_parent() is Node3D and String(c.get_parent().name).begins_with("props"))
			"characters": hit = c.get_parent() is Skeleton3D or (c is MeshInstance3D and c.get_parent() and c.get_parent().get_parent() is Skeleton3D)
		if hit:
			c.visible = false
			_hidden.append(c)
	if kind == "sky":
		Game.main.map.env.background_mode = Environment.BG_COLOR
