class_name Tutorial
extends Control
## The quick tour of the interface and the basics (owner 2026-11-18: "show player a quick tutorial ... with
## intuitive cut ins and cute vibes"; "shall take place when player enters training grounds for the first
## time. And shall be mostly related to interface and basic mechanics"): Shion's cut-in beside a pastel speech
## panel. Once per account (Account "tutorial_done"); Back / Next / Skip, Esc skips.
##
## A guided tour (owner 2026-12-01: "Shion's tutorial shall move around on the screen, showing player visually how
## things work, like opened inventory, making player press X on keyboard to sit, opening all windows she talks
## about"): on each step Shion and her panel glide beside what she talks about, ringed; the windows she talks about
## open (and close again when she moves on, unless they were open before); some steps wait for the player to do it
## (walk, sit, stand up), with Next hidden until they have. The world takes clicks through the tour (to walk).

const CUTIN := "res://assets/ui/illust/npc/shion.png"
const PINK := Color(0.96, 0.56, 0.70)
const CREAM := Color(1.0, 0.97, 0.94)
const INK := Color(0.33, 0.22, 0.24)

const MAP := "new_1-1"      ## the Training Grounds
## t title, x text; ring: a Hud member ("_info") or "win" (the window the step shows); open: a UIRoot window
## (inventory, equipment, status, skills, quests, worldmap) or "hud:<member>" (the Alt+V window menu, hud.menu_bar);
## wait: walk / sit / stand, with its hint and its cheer
const STEPS := [
	{"t": "Welcome to the Training Grounds!", "x": "Hi hi, I'm Shion! Let me show you how things work around here. It only takes a moment, promise!"},
	{"t": "Walking around", "x": "Click the ground to walk there. Go on, try it: click anywhere near you!",
		"wait": "walk", "hint": "Click the ground to walk", "done": "Nice steps!"},
	{"t": "Looking around", "x": "Hold the right mouse button and drag to turn the camera, and roll the wheel to zoom."},
	{"t": "You at a glance", "x": "Your name, levels, HP (green) and SP (blue) live up here. Keep an eye on them in a fight!", "ring": "_info"},
	{"t": "Your bag", "x": "This is your bag: Alt+E opens and closes it. Double-click a potion to drink it, or drag it onto the bar below to use it in a pinch.",
		"open": "inventory", "ring": "win"},
	{"t": "What you wear", "x": "Your equipment, on Alt+Q. Double-click a piece of gear in your bag to put it on, and double-click it here to take it off.",
		"open": "equipment", "ring": "win"},
	{"t": "Growing stronger", "x": "Your stats, on Alt+A. Every base level brings status points: spend them here with the + buttons.",
		"open": "status", "ring": "win"},
	{"t": "Skills", "x": "Your skills, on Alt+S. Job levels bring skill points to learn them. Drag a skill onto the bar to keep it at hand.",
		"open": "skills", "ring": "win"},
	{"t": "The window menu", "x": "Alt+V opens the window menu: a button for every window, from your bag and skills to your party, guild, mail and the Bank. Hover an icon to see its name.",
		"open": "hud:menu_bar", "ring": "win"},
	{"t": "Fighting", "x": "Click a monster to attack it. Whatever sits on this bar goes off with its number key, 1 to 9.", "ring": "_hotbar_row"},
	{"t": "Taking a rest", "x": "Sitting down restores HP and SP faster. Press X to sit down now!",
		"wait": "sit", "hint": "Press X to sit down", "done": "Comfy, right?"},
	{"t": "Back on your feet", "x": "Press X again to stand up.", "wait": "stand", "hint": "Press X to stand up", "done": "Up we go!"},
	{"t": "Where to go next", "x": "Your current quest shows here, and Guide me lays a trail to it. The quest log, Alt+U, keeps every quest and the main story.",
		"open": "quests", "ring": "_quest_panel"},
	{"t": "The minimap", "x": "The minimap shows what's around you: monsters, people and the way out.", "ring": "minimap"},
	{"t": "The world map", "x": "Ctrl+` opens the world map. Click any place there and I'll show you the way!", "open": "worldmap", "ring": "win"},
	{"t": "Talking to others", "x": "Press Enter to chat with other adventurers. News from the world shows up here too.", "ring": "chat"},
	{"t": "You're all set!", "x": "That's the basics! Come and talk to me whenever you're ready for your first lesson. Have fun, adventurer!"},
]
const WALK_DONE := 2.0      ## metres walked that pass the walking step
## her panel starts this far across her cut-in (her bust fills about 15-70% of its width) and this many pixels
## further, a little apart from her (owner 2026-12-01: "make her text windows be a little distant from her, it's on
## top of her"; it started at 72% and covered her shoulder)
const CUT_EDGE := 0.8
const CUT_GAP := 18.0

var ui: UIRoot
var step := 0
var _cutin: TextureRect
var _live := false             ## the cut-in is Shion filmed live (NpcBust), not her painting
var _panel: PanelContainer
var _title: Label
var _text: Label
var _hint: Label
var _dots: Label
var _back: Button
var _next: Button
var _ring: Panel
var _ring_tween: Tween
var _move_tween: Tween
var _slide := 0.0              ## the cut-in's slide in from the left (an offset from beside the panel)
var _hint_tween: Tween
var _dim: ColorRect
var _sparkles: Array = []
var _win: Control              ## the window this step shows (a GameWindow, or the Alt+V menu)
var _we_opened := false        ## ...opened by the tour (closed again when the step ends)
var _waiting := ""             ## what the step waits for the player to do ("" none)
var _walk_from := Vector3.ZERO
var _cheered := false


## The tour on the account's first visit to the Training Grounds; returns it (null: not due).
static func show_if_due(ui_root: UIRoot, map_id: String) -> Tutorial:
	if map_id != MAP or bool(Account.data.get("tutorial_done", false)):
		return null
	if "--autotest" in OS.get_cmdline_user_args():      # (tests open it themselves: section "tutorial")
		return null
	return open(ui_root)


static func open(ui_root: UIRoot) -> Tutorial:
	var t := Tutorial.new()
	t.ui = ui_root
	ui_root.add_child(t)
	return t


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE        # (the world takes clicks through it: the walking step)
	z_index = 90
	_dim = ColorRect.new()
	_dim.color = Color(0.12, 0.06, 0.12, 0.18)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_ring = Panel.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(1, 1, 1, 0.06)
	rs.border_color = PINK
	rs.set_border_width_all(4)
	rs.set_corner_radius_all(14)
	rs.shadow_color = Color(PINK, 0.55)
	rs.shadow_size = 14
	_ring.add_theme_stylebox_override("panel", rs)
	_ring.visible = false
	add_child(_ring)
	_cutin = TextureRect.new()
	# Shion's LIVE cut-in, as every NPC's in dialogs (owner 2026-11-29: "for the shion tutorial introduction, use her
	# live cut in instead, like the other npcs"): her own head and shoulders filmed (NpcBust), the bottom faded; her
	# painted portrait only when she can't be filmed (not on the map, no body)
	var shion := _shion()
	var live: Texture2D = NpcBust.inst.show_npc(shion) if shion != null and NpcBust.inst != null and Cutins.LIVE and NpcBust.can_show(shion) else null
	_live = live != null
	if _live:
		_cutin.texture = live
		_cutin.material = NpcBust.fade_material()
	else:
		_cutin.texture = load(CUTIN) if ResourceLoader.exists(CUTIN) else null
	_cutin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cutin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cutin)
	_panel = PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = CREAM
	ps.border_color = PINK
	ps.set_border_width_all(3)
	ps.set_corner_radius_all(22)
	ps.shadow_color = Color(0.3, 0.1, 0.2, 0.35)
	ps.shadow_size = 10
	ps.content_margin_left = 24
	ps.content_margin_right = 24
	ps.content_margin_top = 16
	ps.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel", ps)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	var tag := Label.new()
	tag.text = "✿ Shion ✿"
	tag.add_theme_color_override("font_color", PINK.darkened(0.15))
	tag.add_theme_font_size_override("font_size", 15)
	box.add_child(tag)
	_title = Label.new()
	_title.add_theme_color_override("font_color", INK)
	_title.add_theme_font_size_override("font_size", 21)
	box.add_child(_title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(420, 0)
	_text.add_theme_color_override("font_color", INK.lightened(0.1))
	_text.add_theme_font_size_override("font_size", 17)
	box.add_child(_text)
	_hint = Label.new()
	_hint.add_theme_color_override("font_color", PINK.darkened(0.25))
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.visible = false
	box.add_child(_hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_dots = Label.new()
	_dots.add_theme_color_override("font_color", PINK)
	_dots.add_theme_font_size_override("font_size", 12)
	_dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_dots)
	var skip := _button(tr("Skip"), Color(0.85, 0.8, 0.82))
	skip.pressed.connect(finish)
	row.add_child(skip)
	_back = _button(tr("Back"), Color(0.98, 0.84, 0.88))
	_back.pressed.connect(func(): _go(step - 1))
	row.add_child(_back)
	_next = _button("", PINK)
	_next.pressed.connect(func(): _go(step + 1))
	row.add_child(_next)
	for i in 5:
		var s := Label.new()
		s.text = "✦" if i % 2 == 0 else "✧"
		s.add_theme_color_override("font_color", Color(1.0, 0.85, 0.92) if i % 2 == 0 else Color(1.0, 0.95, 0.7))
		s.add_theme_font_size_override("font_size", 18 + (i % 3) * 6)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(s)
		_sparkles.append(s)
	get_viewport().size_changed.connect(func(): _place(false))
	_go(0)
	_place(false)
	_place_soon(false)
	# the cut-in springs in from the left (an offset: she stays beside her panel, _process)
	_slide = -_cutin.size.x - _panel.position.x
	_cutin.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "_slide", 0.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cutin, "modulate:a", 1.0, 0.35)
	_panel.scale = Vector2(0.85, 0.85)
	_panel.pivot_offset = _panel.size * 0.5
	create_tween().tween_property(_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in _sparkles.size():
		_twinkle(_sparkles[i], 0.15 * i)


func _button(text: String, col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = col.lightened(0.12 if st == "hover" else 0.0).darkened(0.1 if st == "pressed" else 0.0)
		s.set_corner_radius_all(16)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 6
		s.content_margin_bottom = 6
		b.add_theme_stylebox_override(st, s)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_font_size_override("font_size", 16)
	return b


## Shion on the map the tour opens in, or null.
func _shion() -> Npc:
	var map: Node = Game.main.map if Game.main else null
	if map == null:
		return null
	for n in map.find_children("*", "Npc", true, false):
		if String((n as Npc).display_name) == "Shion":
			return n
	return null


## What the step talks about, on the screen (null: nothing in particular).
func _target() -> Control:
	var ring := String((STEPS[step] as Dictionary).get("ring", ""))
	if ring == "win":
		return _win if _win != null and is_instance_valid(_win) and _win.is_visible_in_tree() else null
	if ring != "" and ui and ui.hud and ring in ui.hud:
		var c := ui.hud.get(ring) as Control
		return c if c != null and c.is_visible_in_tree() else null
	return null


## Her panel beside what the step talks about (the side with more room, level with it), or down at the bottom
## left when it is nothing in particular or fills the screen; her cut-in rides beside the panel (_process).
## `animate`: they glide there.
func _place(animate: bool) -> void:
	if not is_inside_tree():
		return
	var vs := get_viewport_rect().size
	var ch := clampf(vs.y * 0.36, 200.0, 380.0)
	var aspect := float(NpcBust.SIZE.x) / float(NpcBust.SIZE.y) if _live else 852.0 / 691.0
	_cutin.size = Vector2(ch * aspect, ch)
	var ps := _panel.get_combined_minimum_size()
	_panel.size = ps
	var over := _cutin.size.x * CUT_EDGE + CUT_GAP          # from her cut-in's left edge to her panel's
	var group_w := over + ps.x
	var t := _target()
	var pan := Vector2(vs.x * 0.04 + over, vs.y - ps.y - vs.y * 0.12)
	if t != null:
		var r := t.get_global_rect().grow(8.0)
		var right_room := vs.x - r.end.x
		var left_room := r.position.x
		if maxf(right_room, left_room) >= group_w + 24.0:
			var y := clampf(r.get_center().y - ps.y * 0.5, 16.0, vs.y - ps.y - 16.0)
			var cut_x := minf(r.end.x + 12.0, vs.x - group_w - 12.0) if right_room >= group_w + 24.0 \
				else maxf(r.position.x - 12.0 - group_w, 12.0 - _cutin.size.x * 0.2)
			pan = Vector2(cut_x + over, y)
		elif r.position.y - ps.y - 24.0 >= 8.0 or vs.y - r.end.y - ps.y - 24.0 >= 8.0:
			# too wide for her beside it (the Alt+V window menu): above it, or under it
			var above := r.position.y - ps.y - 24.0 >= 8.0
			pan = Vector2(clampf(r.get_center().x - ps.x * 0.5, over + 12.0, vs.x - ps.x - 12.0),
				r.position.y - ps.y - 16.0 if above else r.end.y + 16.0)
		elif maxf(right_room, left_room) >= group_w * 0.75:
			var y2 := clampf(r.get_center().y - ps.y * 0.5, 16.0, vs.y - ps.y - 16.0)
			var cut_x2 := minf(r.end.x + 12.0, vs.x - group_w - 12.0) if right_room >= left_room \
				else maxf(r.position.x - 12.0 - group_w, 12.0 - _cutin.size.x * 0.2)
			pan = Vector2(cut_x2 + over, y2)
	if _move_tween:
		_move_tween.kill()
	if animate:
		_move_tween = create_tween()
		_move_tween.tween_property(_panel, "position", pan, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_panel.position = pan
	_ring_on(t)


## Placed once the panel has its new text laid out (its wrapped height is known a frame or two later: measured at
## once, it was hundreds of pixels tall and she stood far below it).
func _place_soon(animate := true) -> void:
	var at := step
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree() and step == at:
		_place(animate)


func _process(_delta: float) -> void:
	# her cut-in fixed beside the panel she speaks in (owner 2026-12-01: "her cut in shall be fixed beside the text
	# windows she outputs"), bottoms level, bobbing a little
	var vs := get_viewport_rect().size
	var bob := sin(Time.get_ticks_msec() / 1000.0 * TAU / 2.8) * 4.0
	var cy := clampf(_panel.position.y + _panel.size.y - _cutin.size.y, 8.0, maxf(8.0, vs.y - _cutin.size.y))
	_cutin.position = Vector2(_panel.position.x - _cutin.size.x * CUT_EDGE - CUT_GAP + _slide, cy + bob)
	for i in _sparkles.size():
		var s: Label = _sparkles[i]
		s.position = _cutin.position + Vector2(_cutin.size.x * [0.12, 0.85, 0.2, 0.75, 0.5][i], _cutin.size.y * [0.15, 0.1, 0.55, 0.45, 0.02][i])
	var tc = _ring.get_meta("target", null)
	if _ring.visible and tc is Control and is_instance_valid(tc):
		var r := (tc as Control).get_global_rect().grow(8.0)       # (a window may be dragged while she talks)
		_ring.position = r.position
		_ring.size = r.size
	if _waiting != "" and not _cheered and _done(_waiting):
		_cheer()


## Has the player done what the step asked?
func _done(what: String) -> bool:
	var p: Player = Game.main.player if Game.main else null
	if p == null:
		return false
	match what:
		"walk":
			return Vector2(p.global_position.x - _walk_from.x, p.global_position.z - _walk_from.z).length() >= WALK_DONE
		"sit":
			return p.sitting
		"stand":
			return not p.sitting
	return true


## Done: a cheer in the panel, then on to the next step.
func _cheer() -> void:
	_cheered = true
	if _hint_tween:
		_hint_tween.kill()
	_hint.modulate.a = 1.0
	_hint.text = "✿ " + tr(String((STEPS[step] as Dictionary).get("done", "Well done!"))) + " ✿"
	_panel.pivot_offset = _panel.size * 0.5
	var tw := create_tween()
	tw.tween_property(_panel, "scale", Vector2(1.05, 1.05), 0.12)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(0.6)
	var at := step
	tw.tween_callback(func(): if step == at: _go(step + 1))


func _twinkle(s: Label, delay: float) -> void:
	s.modulate.a = 0.0
	s.pivot_offset = Vector2(10, 12)
	var tw := create_tween().set_loops()
	tw.tween_interval(delay + randf() * 0.6)
	tw.tween_property(s, "modulate:a", 1.0, 0.5)
	tw.parallel().tween_property(s, "scale", Vector2(1.25, 1.25), 0.5)
	tw.tween_property(s, "modulate:a", 0.0, 0.7)
	tw.parallel().tween_property(s, "scale", Vector2(0.8, 0.8), 0.7)


## The window a step opens (a UIRoot member, or "hud:<member>"), or null.
func _window(member: String) -> Control:
	if member == "" or ui == null:
		return null
	if member.begins_with("hud:"):
		var m := member.substr(4)
		return ui.hud.get(m) as Control if ui.hud and m in ui.hud else null
	return ui.get(member) as Control if member in ui else null


static func _show_win(w: Control, on: bool) -> void:
	if w is GameWindow:
		if on:
			(w as GameWindow).open()
		else:
			(w as GameWindow).close()
	elif w.has_method("toggle"):
		if w.visible != on:
			w.call("toggle")
	else:
		w.visible = on


## Closes the window the step opened (one the player had open stays).
func _close_win() -> void:
	if _we_opened and _win != null and is_instance_valid(_win) and _win.visible:
		_show_win(_win, false)
	_win = null
	_we_opened = false


func _go(i: int) -> void:
	_close_win()
	if i >= STEPS.size():
		finish()
		return
	step = clampi(i, 0, STEPS.size() - 1)
	var st: Dictionary = STEPS[step]
	_title.text = tr(String(st.t))
	_text.text = tr(String(st.x))
	_dots.text = "".join(range(STEPS.size()).map(func(k): return "♥" if k == step else "♡"))
	_back.visible = step > 0
	_next.text = tr("Let's go!") if step == STEPS.size() - 1 else tr("Next") + " ▸"
	_win = _window(String(st.get("open", "")))
	if _win != null and not _win.visible:
		_show_win(_win, true)
		_we_opened = true
	_waiting = String(st.get("wait", ""))
	_cheered = false
	_next.visible = _waiting == ""
	_hint.visible = _waiting != ""
	if _hint_tween:
		_hint_tween.kill()
	if _waiting != "":
		_hint.text = "✦ " + tr(String(st.get("hint", ""))) + " ✦"
		_hint.modulate.a = 1.0
		_hint_tween = create_tween().set_loops()
		_hint_tween.tween_property(_hint, "modulate:a", 0.45, 0.55).set_trans(Tween.TRANS_SINE)
		_hint_tween.tween_property(_hint, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
		var p: Player = Game.main.player if Game.main else null
		_walk_from = p.global_position if p else Vector3.ZERO
	_dim.visible = _waiting == ""          # (nothing between the player and the world while they try it)
	if is_node_ready():
		_place_soon()
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.97, 0.97)
	create_tween().tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _ring_on(target: Control) -> void:
	if _ring_tween:
		_ring_tween.kill()
	if target == null or not target.is_visible_in_tree():
		_ring.visible = false
		_ring.set_meta("target", null)
		return
	var r := target.get_global_rect().grow(8.0)
	_ring.position = r.position
	_ring.size = r.size
	_ring.set_meta("target", target)
	_ring.visible = true
	_ring.modulate.a = 1.0
	_ring_tween = create_tween().set_loops()
	_ring_tween.tween_property(_ring, "modulate:a", 0.45, 0.6).set_trans(Tween.TRANS_SINE)
	_ring_tween.tween_property(_ring, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)


## Ends the tour for good (Skip, Esc, or the last step).
func finish() -> void:
	_close_win()
	_waiting = ""
	if _live and NpcBust.inst:
		NpcBust.inst.release()
	Account.data["tutorial_done"] = true
	Account.save_account()
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(queue_free)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		finish()
