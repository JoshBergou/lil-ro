class_name Balloons
extends Control
## RO-style title balloons: vending stalls, buying stores and chat rooms show their title in a
## clickable balloon over the owner's head (screen space, like the original client). Any node in
## the "balloon" group with metas balloon_text / balloon_kind ("sell", "buy", "chat") gets one;
## clicking it calls the node's balloon_pressed() (or opens the stall for a vendor NPC).
## NPCs' names too (owner 2026-10-22: "npcs now have a balloon over their head saying their name"):
## kind "name", a see-through dark balloon in RO's NPC blue, out to balloon_range (any distance
## while the mouse is over the NPC); clicking it talks to the NPC.

const RANGE := 42.0
const MARK_RANGE := 48.0  ## quest marks show from farther than names
var _buttons := {}      ## instance id -> Button
var _marks := {}        ## instance id -> QuestMark
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _style(kind: String) -> Dictionary:
	var bg: Color = {"sell": Color(1.0, 0.97, 0.86), "buy": Color(0.88, 0.95, 1.0), "chat": Color(1, 1, 1), "name": Color(0.04, 0.06, 0.1, 0.6)}.get(kind, Color.WHITE)
	var edge: Color = {"sell": Color(0.85, 0.62, 0.2), "buy": Color(0.3, 0.55, 0.9), "chat": Color(0.45, 0.45, 0.55), "name": Color(0.55, 0.75, 1.0, 0.55)}.get(kind, Color.GRAY)
	var out := {}
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg.lightened(0.15) if st == "hover" else (bg.darkened(0.08) if st == "pressed" else bg)
		sb.border_color = edge
		sb.set_border_width_all(1 if kind == "name" else 2)
		sb.set_corner_radius_all(9)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 3
		out[st] = sb
	return out


func _button(n: Node) -> Button:
	var id := n.get_instance_id()
	if _buttons.has(id) and is_instance_valid(_buttons[id]):
		return _buttons[id]
	var kind := String(n.get_meta("balloon_kind", "chat"))
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12 if kind == "name" else 13)
	b.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0) if kind == "name" else Color(0.12, 0.1, 0.08))
	b.add_theme_color_override("font_hover_color", Color(0.92, 0.97, 1.0) if kind == "name" else Color(0.05, 0.05, 0.05))
	var s := _style(kind)
	for st in s:
		b.add_theme_stylebox_override(st, s[st])
	b.pressed.connect(func(): _press(n))
	b.set_meta("kind", kind)
	add_child(b)
	_buttons[id] = b
	return b


func _press(n: Node) -> void:
	if not is_instance_valid(n):
		return
	if n.has_method("balloon_pressed"):
		n.balloon_pressed()
	elif n is Npc:
		NpcScripts.run(n)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var live := {}
	_t += delta
	_quest_marks(cam)
	if cam:
		var player_pos: Vector3 = Game.main.player.global_position if Game.main and Game.main.player else cam.global_position
		for n in get_tree().get_nodes_in_group("balloon"):
			if not (n is Node3D) or not (n as Node3D).is_visible_in_tree():
				continue
			var top: Vector3 = (n as Node3D).global_position + Vector3(0, float(n.get_meta("balloon_height", 2.05)), 0)
			var kind := String(n.get_meta("balloon_kind", "chat"))
			var reach := float(n.get_meta("balloon_range", RANGE)) if kind == "name" else RANGE
			if n is Npc and (n as Npc).hovered():
				reach = 1e6
			if top.distance_to(player_pos) > reach or cam.is_position_behind(top):
				continue
			if _buttons.has(n.get_instance_id()) and is_instance_valid(_buttons[n.get_instance_id()]) \
					and String((_buttons[n.get_instance_id()] as Button).get_meta("kind", "")) != kind:
				(_buttons[n.get_instance_id()] as Button).queue_free()      # a name balloon that became a stall title
				_buttons.erase(n.get_instance_id())
			var b := _button(n)
			var icon: String = {"sell": "🛒 ", "buy": "💰 ", "chat": "💬 "}.get(kind, "")
			b.text = icon + String(n.get_meta("balloon_text", ""))
			b.reset_size()
			b.position = (cam.unproject_position(top) - Vector2(b.size.x / 2.0, b.size.y)).round()
			b.visible = true
			# (behind the character when its owner stands behind it: BodyMask)
			b.material = BodyMask.for_item(Rect2(b.position, b.size), top, n)
			# (tucked behind the character it is no click target: a click there is on the character)
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE if b.material != null else Control.MOUSE_FILTER_STOP
			live[n.get_instance_id()] = true
	for id in _buttons.keys():
		if not live.has(id):
			if not is_instance_id_valid(id):
				(_buttons[id] as Button).queue_free()
				_buttons.erase(id)
			else:
				(_buttons[id] as Button).visible = false


# ------------------------------------------------------------------ quest marks

## RO's quest mark over every NPC that has one for this character (Quests.npc_mark): a gold "!"
## where a quest starts, a gold "?" where a running one goes on, on a "Quest" tag over the name balloon.
func _quest_marks(cam: Camera3D) -> void:
	var live := {}
	if cam and Game.main and Game.main.player and Game.main.map:
		var player_pos: Vector3 = Game.main.player.global_position
		for n in Game.main.map.get_children():
			if not (n is Npc) or not (n as Npc).is_visible_in_tree():
				continue
			var mark := Quests.npc_mark(String((n as Npc).params.get("npc_key", "")))
			if mark == "":
				continue
			var top: Vector3 = (n as Npc).global_position + Vector3(0, float(n.get_meta("balloon_height", 2.05 * Game.CHAR_SCALE)), 0)
			if top.distance_to(player_pos) > MARK_RANGE or cam.is_position_behind(top):
				continue
			var id: int = n.get_instance_id()
			var m: QuestMark = _marks.get(id)
			if m == null or not is_instance_valid(m):
				m = QuestMark.new()
				add_child(m)
				_marks[id] = m
			m.kind = mark
			# over the name balloon when it shows, else right over the head
			var lift := 0.0
			if _buttons.has(id) and is_instance_valid(_buttons[id]) and (_buttons[id] as Button).visible:
				lift = (_buttons[id] as Button).size.y + 2.0
			m.position = (cam.unproject_position(top) - Vector2(m.size.x * 0.5, m.size.y + lift + 2.0)).round()   # (RO's frames bob it)
			m.visible = true
			m.material = BodyMask.for_item(Rect2(m.position, m.size), top, n)
			live[id] = true
	for id in _marks.keys():
		if not live.has(id):
			var m: QuestMark = _marks[id]
			if not is_instance_id_valid(id) or not is_instance_valid(m):
				if is_instance_valid(m):
					m.queue_free()
				_marks.erase(id)
			else:
				m.visible = false


## How many quest marks are on screen, by kind (tests).
func marks_shown() -> Dictionary:
	var out := {"new": 0, "go": 0}
	for id in _marks:
		var m: QuestMark = _marks[id]
		if is_instance_valid(m) and m.visible:
			out[m.kind] = int(out.get(m.kind, 0)) + 1
	return out


## One mark, after RO's own (owner 2026-11-13: "I also want improvements to the quest balloon still,
## take the original RO one's as inspiration"; before: "the quest balloons shall actually say
## Quest, and shall look larger, like the original RO ones", "It shall be easier to read and that ?
## sign looks awful"). RO floats a blocky gold "!" over an NPC with a quest to give and a gold "?"
## over one where a quest goes on, bobbing slowly: here they are, the client's own frames sharpened
## for HD (tools/ro_import/quest_marks.py, ro_import/quest_marks; a plain gold sign when they're
## missing), standing on a small tag in RO's quest-button style that says "Quest", white for a
## quest to take, sky blue for one going on: large, dark and plain, readable from across a square.
class QuestMark extends Control:
	const ICON_H := 64.0           ## the mark's height on screen (RO's are about 36 px at 1x on a 1024 x 768 screen)
	## RO's own balloon (the client's emotion sprite, tools/ro_import/quest_marks.py): on-screen pixels to
	## a pixel of its 4x sheet, the same for "!" and "?" so both keep RO's proportions; it carries its
	## own "Quest", so no tag goes under it (owner 2026-11-14: "import the quest npc balloon from
	## original RO")
	const RO_SCALE := 0.42
	const GAP := 3.0
	const TAG_H := 26.0
	const TAG_PAD := 11.0
	const WORD := 18
	const SHEET := "res://ro_import/quest_marks/%s.png"
	## the tag: [top, bottom, border, ink], RO's quest buttons (basic_interface/quest1-3)
	const TAG := {"new": [Color(1.0, 1.0, 1.0), Color(0.86, 0.89, 0.94), Color(0.42, 0.47, 0.58), Color(0.1, 0.14, 0.27)],
		"go": [Color(0.9, 0.95, 1.0), Color(0.68, 0.8, 0.97), Color(0.3, 0.42, 0.66), Color(0.06, 0.13, 0.33)]}
	const GOLD := [Color(1.0, 0.86, 0.2), Color(0.55, 0.33, 0.02)]       ## the sign without the client's art: face, outline
	static var _sheets := {}
	static var _face: Font
	var kind := "new":
		set(v):
			if v != kind:
				kind = v
				_fit()
				queue_redraw()
	var _frame := -1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fit()

	static func face() -> Font:
		if _face == null:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["Verdana", "Tahoma", "Arial", "Helvetica", "sans-serif"])
			sf.font_weight = 700
			sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			sf.allow_system_fallback = true
			_face = sf
		return _face

	## RO's frames for a kind: {"tex", "frames", "cell": Vector2, "delay"}, {} without the client's art.
	static func sheet(k: String) -> Dictionary:
		if not _sheets.has(k):
			var d := {}
			var path := SHEET % k
			if ResourceLoader.exists(path) and FileAccess.file_exists(path.get_basename() + ".json"):
				var j = JSON.parse_string(FileAccess.get_file_as_string(path.get_basename() + ".json"))
				if j is Dictionary:
					d = {"tex": load(path), "frames": int(j.frames), "cell": Vector2(j.cell[0], j.cell[1]), "delay": float(j.delay)}
			_sheets[k] = d
		return _sheets[k]

	func _icon_w() -> float:
		var sh := sheet(kind)
		return ICON_H * (sh.cell.x / sh.cell.y) if not sh.is_empty() else ICON_H * 0.6

	func _ro() -> bool:
		return not sheet(kind).is_empty()

	func _fit() -> void:
		if _ro():
			var cell: Vector2 = sheet(kind).cell
			size = (cell * RO_SCALE).ceil()
		else:
			var tag_w := face().get_string_size("Quest", HORIZONTAL_ALIGNMENT_LEFT, -1, WORD).x + TAG_PAD * 2.0
			size = Vector2(ceilf(maxf(tag_w, _icon_w())), ICON_H + GAP + TAG_H)
		pivot_offset = Vector2(size.x * 0.5, size.y)

	func _process(_d: float) -> void:
		var sh := sheet(kind)
		var f := int(Time.get_ticks_msec() / 1000.0 / float(sh.get("delay", 0.1))) % int(sh.get("frames", 1))
		if f != _frame:
			_frame = f
			queue_redraw()

	func _draw() -> void:
		var cx := size.x * 0.5
		var sh := sheet(kind)
		var iw := _icon_w()
		if not sh.is_empty():
			# RO's balloon as the client plays it: pops in, the red "!" or "?", then "Quest", fading
			var cell: Vector2 = sh.cell
			draw_texture_rect_region(sh.tex, Rect2(Vector2.ZERO, size), Rect2(Vector2(cell.x * maxi(_frame, 0), 0.0), cell))
			return
		else:
			var g := "!" if kind == "new" else "?"
			var gs := 44
			var gw := face().get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, gs).x
			var at := Vector2(cx - gw * 0.5, ICON_H - 6.0)
			draw_string_outline(face(), at, g, HORIZONTAL_ALIGNMENT_LEFT, -1, gs, 6, GOLD[1])
			draw_string(face(), at, g, HORIZONTAL_ALIGNMENT_LEFT, -1, gs, GOLD[0])
		# the tag: a rounded button, light at its top, a thin dark rim, a soft shadow under it
		var c: Array = TAG[kind]
		var tw := size.x
		var r := Rect2(0.0, ICON_H + GAP, tw, TAG_H)
		var shadow := StyleBoxFlat.new()
		shadow.bg_color = Color(0, 0, 0, 0.28)
		shadow.set_corner_radius_all(int(TAG_H * 0.5))
		draw_style_box(shadow, Rect2(r.position + Vector2(0, 2), r.size))
		var body := StyleBoxFlat.new()
		body.bg_color = c[1]
		body.border_color = c[2]
		body.set_border_width_all(2)
		body.set_corner_radius_all(int(TAG_H * 0.5))
		draw_style_box(body, r)
		var hi := StyleBoxFlat.new()          # the button's light upper half
		hi.bg_color = c[0]
		hi.set_corner_radius_all(int(TAG_H * 0.5) - 2)
		hi.corner_radius_bottom_left = 3
		hi.corner_radius_bottom_right = 3
		draw_style_box(hi, Rect2(r.position + Vector2(2, 2), Vector2(tw - 4.0, TAG_H * 0.5 - 1.0)))
		var font := face()
		var w := font.get_string_size("Quest", HORIZONTAL_ALIGNMENT_LEFT, -1, WORD).x
		var base := r.position.y + (TAG_H + font.get_ascent(WORD) - font.get_descent(WORD)) * 0.5
		draw_string(font, Vector2(cx - w * 0.5, base), "Quest", HORIZONTAL_ALIGNMENT_LEFT, -1, WORD, c[3])
