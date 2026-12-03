class_name DialogBox
extends GameWindow
## NPC conversation window. Usage from an NPC script:
##   await ui.dialog.say("Name", "Line of text")
##   var choice := await ui.dialog.menu(["Option A", "Option B"])   # -1 = cancelled
##   ui.dialog.finish()

signal _advanced(value: int)

var _text: RichTextLabel
var _buttons: VBoxContainer
var _scroll: ScrollContainer
const MENU_ROWS := 12          ## choices shown at once; more scroll
var _speaker := ""


func _init() -> void:
	super("", Vector2(460, 210), true)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.custom_minimum_size = Vector2(440, 90)
	_text.scroll_active = false
	body.add_child(_text)
	# the choices scroll once there are more than MENU_ROWS (owner 2026-12-01, the Warper's and the Kafra's places:
	# "instead of multiple pages of the locations, just use a simple scrollable window")
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 4)
	_buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_buttons)
	closed.connect(func(): _advanced.emit(-1))
	_text.meta_clicked.connect(_on_meta)


## RO's NAVI links in NPC text: [url=nav:map,x,y]place[/url] starts the navigation there.
func _on_meta(meta) -> void:
	var m := String(meta)
	if not m.begins_with("nav:"):
		return
	var p := m.substr(4).split(",")
	if p.size() >= 3:
		NavGuide.guide({"kind": "cell", "map": p[0], "cell": [int(p[1]), int(p[2])], "label": _link_label.get(m, p[0])})


var _link_label := {}


static func nav_link(text: String, map_id: String, x: int, y: int) -> String:
	return "[color=#8fd0ff][url=nav:%s,%d,%d]%s[/url][/color]" % [map_id, x, y, text]


# ------------------------------------------------------------------ cut-in portraits

## RO's cut-in: an NPC's illustration beside the conversation, at the bottom-left, bottom-middle
## or bottom-right of the screen (RO's positions 0 / 1 / 2), or a head right beside the dialog box
## (RO3's portraits); null hides it. It goes when the conversation ends.
var _cutin: TextureRect
var _cutin_at := 0
var _cutin_beside := false
## The portrait of the NPC being talked to (Cutins.for_npc, set by NpcScripts.run): it shows with
## the conversation's first line, so an NPC that only opens a window shows none.
var npc_portrait := {}
var _painted_mat: ShaderMaterial
var _shine_tw: Tween


func portrait(tex: Texture2D, right := false) -> void:
	npc_portrait = {}
	_portrait(tex, 2 if right else 0, false)


## A script's speaker filmed live beside the box (owner 2026-11-13: "all npcs shall have live cut
## ins"); false when it can't be filmed (the script then shows its art).
func portrait_live(npc: Npc) -> bool:
	if npc == null or not is_instance_valid(npc) or not Cutins.LIVE or not NpcBust.can_show(npc):
		return false
	npc_portrait = {}
	_portrait(null, 0, true, npc)
	return true


## `live`: an NPC with no painted cut-in: its own head and shoulders, filmed while it talks (NpcBust).
func _portrait(tex: Texture2D, at: int, beside: bool, live: Npc = null) -> void:
	if NpcBust.inst:
		NpcBust.inst.release()
	if live != null and not scripted and is_instance_valid(live) and NpcBust.inst:
		tex = NpcBust.inst.show_npc(live)
		if tex == null:              # it can't be filmed after all: its painted art, if it has any
			var art := Cutins.static_for_npc(live)
			live = null
			if not art.is_empty() and art.get("tex") != null:
				tex = art.tex
				at = int(art.at)
				beside = bool(art.beside)
	else:
		live = null
	if tex == null or scripted:
		if _cutin:
			_cutin.visible = false
		return
	if _cutin == null:
		_cutin = TextureRect.new()
		_cutin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cutin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_cutin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		get_parent().add_child(_cutin)
		get_parent().move_child(_cutin, get_index())        # under the dialog window
		item_rect_changed.connect(_place_cutin)            # a head follows the box when it's dragged
	_cutin.texture = tex
	if live:
		_cutin.material = NpcBust.fade_material()
	else:
		if _painted_mat == null:            # a painted cut-in: the same shine, no fade at its bottom
			_painted_mat = NpcBust.fade_material().duplicate() as ShaderMaterial
			_painted_mat.set_shader_parameter("fade_bottom", 0.0)
			_painted_mat.set_shader_parameter("show", 1.0)
			_painted_mat.set_shader_parameter("lift", 0.06)
		_cutin.material = _painted_mat
	# the talk opens: a band of light sweeps across the portrait once
	var sm := _cutin.material as ShaderMaterial
	sm.set_shader_parameter("shine", 0.0)
	if _shine_tw and _shine_tw.is_valid():
		_shine_tw.kill()
	if live and NpcBust.inst.measuring():
		# (a first-time NPC's portrait fades in once its head is measured: the sweep waits for it, or
		# it ran unseen under the hidden picture)
		sm.set_shader_parameter("shine", 0.0)
		var cb := _sweep.bind(sm, 0.05)
		if not NpcBust.inst.faded_in.is_connected(cb):
			NpcBust.inst.faded_in.connect(cb, CONNECT_ONE_SHOT)
	else:
		_sweep(sm, 0.12)
	_cutin_at = at
	_cutin_beside = beside
	_cutin.visible = true
	_place_cutin()


## A band of light sweeps across the portrait once.
func _sweep(sm: ShaderMaterial, after: float) -> void:
	if _shine_tw and _shine_tw.is_valid():
		_shine_tw.kill()
	_shine_tw = create_tween()
	_shine_tw.tween_interval(after)
	_shine_tw.tween_method(func(v: float): sm.set_shader_parameter("shine", v), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _place_cutin() -> void:
	if _cutin == null or not _cutin.visible or _cutin.texture == null:
		return
	var vp := get_viewport_rect().size
	var tex := _cutin.texture
	var h := minf(vp.y * (0.4 if _cutin.material == NpcBust.fade_material() else 0.5), float(tex.get_height()))
	var w := h * tex.get_width() / float(tex.get_height())
	_cutin.size = Vector2(w, h)
	if _cutin_beside:
		# left of the box, bottoms level; right of it when the box is against the left edge
		var x := position.x - w - 6.0
		if x < 8.0:
			x = position.x + size.x + 6.0
		_cutin.position = Vector2(x, maxf(position.y + size.y - h, 8.0))
	else:
		var x := 12.0 if _cutin_at == 0 else (vp.x - w - 12.0 if _cutin_at == 2 else (vp.x - w) / 2.0)
		_cutin.position = Vector2(x, vp.y - h - 70.0)


func is_active() -> bool:
	return visible


## Tests: conversations run without clicks. Lines return at once (and are logged), menus take
## the queued answers (an option's index, or text it contains; first option when empty).
var scripted := false
var answers: Array = []
var said: Array = []


func say(speaker: String, text: String) -> int:
	speaker = I18n.text(speaker)       # (the game in other languages: I18n)
	text = I18n.text(text)
	if scripted:
		said.append("%s: %s" % [speaker, text])
		await get_tree().process_frame
		return 0
	_show(speaker)
	_text.text = text
	for m in RegEx.create_from_string("\\[url=(nav:[^\\]]+)\\]([^\\[]*)\\[/url\\]").search_all(text):
		_link_label[m.get_string(1)] = m.get_string(2)
	_set_buttons(["Next"])
	return await _advanced


## A line shown over the choices that follow, without waiting for Next (the Warper's note on greyed places).
func note(speaker: String, text: String) -> void:
	speaker = I18n.text(speaker)
	text = I18n.text(text)
	if scripted:
		said.append("%s: %s" % [speaker, text])
		return
	_show(speaker)
	_text.text = text


## `off`: the indices of choices shown greyed out, that can't be picked (owner 2026-11-30, the Warper: "instead
## of saying ''locked'' make the locked maps grey and unclickable").
func menu(options: Array, off: Array = []) -> int:
	options = options.map(func(o): return I18n.text(String(o)) if o is String else o)
	if scripted:
		await get_tree().process_frame
		var a = answers.pop_front() if not answers.is_empty() else 0
		if a is String:
			for i in options.size():      # an exact label first ("Endless Tower" is not "Cosmic Endless Tower")
				if String(options[i]) == String(a):
					return i
			for i in options.size():
				if String(options[i]).contains(a):
					return i
			return 0
		return int(a)
	_show(_speaker)
	_set_buttons(options, off)
	return await _advanced


func finish() -> void:
	portrait(null)
	if visible:
		_kept = position      # the next conversation opens where the player left this one
	visible = false
	_text.text = ""


func _show(speaker: String) -> void:
	_speaker = speaker
	set_title(speaker)
	if not npc_portrait.is_empty() and (_cutin == null or not _cutin.visible):
		_portrait(npc_portrait.get("tex"), int(npc_portrait.at), bool(npc_portrait.beside), npc_portrait.get("live"))
	if visible:
		_kept = position          # wherever the player dragged it
	if not visible:
		open()
	_center.call_deferred()


var _kept := Vector2.INF
var _was_open := false


## NPC conversations open in the middle of the screen the first time; once the player moves the
## window it stays there for every line and every later conversation.
func _center() -> void:
	var vp := get_viewport_rect().size
	if _kept != Vector2.INF:
		position = _kept.clamp(Vector2.ZERO, (vp - size).max(Vector2.ZERO))
	elif not _was_open:
		position = ((vp - size) / 2.0).round()
	_was_open = true
	_kept = position
	_place_cutin()


const CANCEL_WORDS := ["cancel", "no", "leave", "close", "exit", "never mind", "nevermind", "not now", "goodbye", "bye", "nothing", "back"]

var _selected := 0


## A choice's text without its markup, and its colour (null: none): BBCode [color=#ff5533]...[/color] (and any other
## [tag]) as the mods write them, and RO's own ^RRGGBB codes (^000000 back to plain). A Button shows text only, so the
## tags were printed as they were.
static func label_colour(t: String) -> Array:
	var col = null
	var m := RegEx.create_from_string("\\[color=#?([0-9A-Fa-f]{6})\\]").search(t)
	if m != null:
		col = Color.html(m.get_string(1))
	else:
		var r := RegEx.create_from_string("\\^([0-9A-Fa-f]{6})").search(t)
		if r != null and r.get_string(1) != "000000":
			col = Color.html(r.get_string(1))
	var plain := RegEx.create_from_string("\\[/?[a-zA-Z_]+(=[^\\]]*)?\\]").sub(t, "", true)
	plain = RegEx.create_from_string("\\^[0-9A-Fa-f]{6}").sub(plain, "", true)
	return [plain, col]


func _set_buttons(labels: Array, off: Array = []) -> void:
	for c in _buttons.get_children():
		_buttons.remove_child(c)
		c.queue_free()
	_selected = 0
	for i in labels.size():
		var b := Button.new()
		var lc := label_colour(String(labels[i]))
		b.text = String(lc[0])
		if lc[1] != null:            # a coloured choice shows in its colour (owner 2026-11-29: "fix these colored texts")
			for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
				b.add_theme_color_override(st, lc[1] if st == "font_color" else (lc[1] as Color).lightened(0.25))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT if labels.size() > 1 else HORIZONTAL_ALIGNMENT_CENTER
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = labels.size() > 1
		b.pressed.connect(func(): _advanced.emit(i))
		b.mouse_entered.connect(func(): _highlight(i))
		if off.has(i):
			b.disabled = true
			b.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.52))
			b.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
		_buttons.add_child(b)
	# as tall as the choices, up to MENU_ROWS of them; the rest scroll
	var h := 0.0
	for k in mini(labels.size(), MENU_ROWS):
		h += (_buttons.get_child(k) as Control).get_combined_minimum_size().y + (4.0 if k > 0 else 0.0)
	_scroll.custom_minimum_size.y = h
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if labels.size() > MENU_ROWS else ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_vertical = 0
	_highlight(_next_open(-1, 1))
	size = Vector2.ZERO
	_center.call_deferred()


func _highlight(i: int) -> void:
	if i >= 0 and i < _buttons.get_child_count() and (_buttons.get_child(i) as Button).disabled:
		return
	_selected = i
	for j in _buttons.get_child_count():
		var b: Button = _buttons.get_child(j)
		if b.toggle_mode:
			b.set_pressed_no_signal(j == i)
	if i >= 0 and i < _buttons.get_child_count() and _scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		_scroll.ensure_control_visible.call_deferred(_buttons.get_child(i))     # (Up / Down walk the list)


## Index of the option that means "no / cancel", or -1 to simply close the dialog.
func _cancel_index() -> int:
	for j in _buttons.get_child_count():
		var t := (_buttons.get_child(j) as Button).text.to_lower().strip_edges()
		for w in CANCEL_WORDS:
			if t == w or t.begins_with(w + " ") or t.begins_with(w + ".") or t.begins_with(w + ","):
				return j
	return -1


## Enter / keypad Enter = OK / Yes / the highlighted option. Esc = Cancel / No.
## Up / Down (or W / S) move the highlight in menus.
func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.pressed or event.echo:
		return
	var n := _buttons.get_child_count()
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			get_viewport().set_input_as_handled()
			if n > 0 and not (_buttons.get_child(clampi(_selected, 0, n - 1)) as Button).disabled:
				_advanced.emit(clampi(_selected, 0, n - 1))
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			var c := _cancel_index()
			if n == 1:
				_advanced.emit(0)
			elif c >= 0:
				_advanced.emit(c)
			else:
				close()
		KEY_UP, KEY_W:
			if n > 1:
				get_viewport().set_input_as_handled()
				_highlight(_next_open(_selected, -1))
		KEY_DOWN, KEY_S:
			if n > 1:
				get_viewport().set_input_as_handled()
				_highlight(_next_open(_selected, 1))
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			var k: int = event.keycode - KEY_1
			if k < n and n > 1 and not (_buttons.get_child(k) as Button).disabled:
				get_viewport().set_input_as_handled()
				_advanced.emit(k)


## The next choice from `from` in direction `dir` that can be picked (greyed ones are skipped).
func _next_open(from: int, dir: int) -> int:
	var n := _buttons.get_child_count()
	for k in range(1, n + 1):
		var j := wrapi(from + dir * k, 0, n)
		if not (_buttons.get_child(j) as Button).disabled:
			return j
	return maxi(from, 0)
