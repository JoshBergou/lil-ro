class_name Hud
extends Control
## Always-on HUD: basic info (Alt+V), party, buffs, cast bar, hotbar (1-9 skills,
## Q/E quick slots, Shift+1-9 items & gear), minimap, chat and item popups.

var minimap: Minimap
var menu_bar: WindowMenuBar
var _cosmos_button: Button
var _mail_button: Button              ## new RODEX mail: an envelope by the minimap with the unread count
var _mail_seen := -1
var chat: ChatBox
var popups: ItemPopup
var _info: PanelContainer
var _name_label: Label
var _levels: Label
var _hp_bar: ProgressBar
var _sp_bar: ProgressBar
var _base_bar: ProgressBar
var _job_bar: ProgressBar
var _footer: Label
var _party: VBoxContainer
var _quest_panel: PanelContainer
var _hotbar_row: HBoxContainer
var _quest_label: Label
var _buffs: Control
const BUFF_CELL := 36.0
## The weight limit among the buffs: shown from this share of it on (RO's rules: at 50% HP and SP stop coming
## back on their own, at 90% no attack and no skill, past the limit not a step)
const WEIGHT_NOTE := 0.5
const WEIGHT_CELL := "_WEIGHT"
const WEIGHT_NAMES := ["Weight 50% or more", "Weight 90% or more", "Overweight"]
const WEIGHT_NOTES := ["HP and SP no longer recover on their own.",
	"No attacks and no skills. HP and SP no longer recover on their own.",
	"You cannot move, attack or use skills until you carry less."]
var _cast_bar: ProgressBar
var _slots: Array[ItemSlot] = []
var _quick: Dictionary = {}
var _tab_label: Label
var _pinned_tab := 0
var _shown_tab := -1


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_info()
	_build_party_and_buffs()
	_build_quest_tracker()
	_build_hotbar()
	_build_cast_bar()
	minimap = Minimap.new()
	add_child(minimap)
	_build_cosmos_widget()
	_build_mail_widget()
	menu_bar = WindowMenuBar.new()
	add_child(menu_bar)
	chat = ChatBox.new()
	add_child(chat)
	popups = ItemPopup.new()
	add_child(popups)
	_build_fps()


func _ready() -> void:
	PlayerData.changed.connect(refresh)
	PlayerData.inventory_changed.connect(refresh)
	Account.tokens_changed.connect(func(_b): refresh())
	refresh()
	minimap.resized_panel.connect(_place_corner_widgets)
	_register_movable("info", _info, "Character info")
	_register_movable("quest", _quest_panel, "Quest tracker")
	_register_movable("party", _party, "Party")
	_register_movable("hotbar", _hotbar_row, "Hotbar")
	_register_movable("chat", chat, "Chat")
	_register_movable("minimap", minimap, "Minimap")
	_register_movable("menu", menu_bar, "Window menu")
	_register_movable("cast", _cast_bar, "Cast bar")
	apply_layout.call_deferred()


func toggle_info() -> void:
	_info.visible = not _info.visible


## Small round Cosmos Shop button tucked against the minimap's left edge.
func _build_cosmos_widget() -> void:
	_cosmos_button = Button.new()
	_cosmos_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_cosmos_button.icon = load("res://assets/icons/cosmos_token.png")
	_cosmos_button.expand_icon = true
	_cosmos_button.custom_minimum_size = Vector2(38, 38)
	_cosmos_button.size = Vector2(38, 38)
	_cosmos_button.focus_mode = Control.FOCUS_NONE
	_cosmos_button.tooltip_text = "Cosmos Shop"
	_cosmos_button.pressed.connect(func():
		if Game.main and Game.main.ui:
			Game.main.ui.cosmos.toggle())
	add_child(_cosmos_button)
	_place_corner_widgets()


## New mail (owner 2026-11-17: "new RODEX mail shall leave a notification as well"): an envelope under the
## Cosmos button while letters are unread, with their count; it bounces and chimes when one arrives and
## opens the mailbox (Alt+M).
func _build_mail_widget() -> void:
	_mail_button = Button.new()
	_mail_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_mail_button.text = "✉"
	_mail_button.add_theme_font_size_override("font_size", 20)
	_mail_button.custom_minimum_size = Vector2(38, 38)
	_mail_button.size = Vector2(38, 38)
	_mail_button.focus_mode = Control.FOCUS_NONE
	_mail_button.tooltip_text = "Mail (Alt+M)"
	_mail_button.pivot_offset = Vector2(19, 19)
	_mail_button.visible = false
	var badge := Label.new()
	badge.name = "count"
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override("font_color", Color.WHITE)
	badge.add_theme_color_override("font_outline_color", Color(0.6, 0.05, 0.05))
	badge.add_theme_constant_override("outline_size", 5)
	badge.position = Vector2(24, -4)
	_mail_button.add_child(badge)
	_mail_button.pressed.connect(func():
		if Game.main and Game.main.ui:
			Game.main.ui.mail.open())
	add_child(_mail_button)
	_place_corner_widgets()


func _update_mail() -> void:
	if _mail_button == null:
		return
	var n := Mail.unread()
	_mail_button.visible = n > 0
	(_mail_button.get_node("count") as Label).text = str(n) if n > 1 else ""
	if _mail_seen >= 0 and n > _mail_seen:
		# a new letter: a bounce and a chime
		var tw := create_tween()
		_mail_button.scale = Vector2.ONE
		for k in 3:
			tw.tween_property(_mail_button, "scale", Vector2.ONE * 1.35, 0.12)
			tw.tween_property(_mail_button, "scale", Vector2.ONE, 0.14)
		Sound.play("coin", 0.0)
	_mail_seen = n


## Keep the Cosmos button and buff list hugging the minimap, whatever its size.
func _place_corner_widgets() -> void:
	var w: float = minimap.panel_size().x if minimap.visible else 0.0
	var h: float = minimap.panel_size().y if minimap.visible else 0.0
	# Follow the minimap wherever it is (it can be moved in layout mode).
	var mp := minimap.position
	_cosmos_button.position = Vector2(mp.x - 6 - 38, mp.y)
	if _mail_button:
		_mail_button.position = Vector2(mp.x - 6 - 38, mp.y + 44)
	var bw := maxf(w, 4.0 * BUFF_CELL)
	_buffs.position = Vector2(mp.x + w - bw, mp.y + h + 8)
	_buffs.size.x = bw


# ------------------------------------------------------------------ layout editing (drag & drop HUD)

var _movable := {}
var layout_editing := false


func _register_movable(key: String, c: Control, label: String) -> void:
	_movable[key] = c
	c.set_meta("layout_label", label)
	c.set_meta("layout_default", c.position)


func apply_layout() -> void:
	var lay: Dictionary = Settings.get_value("hud_layout")
	for k in _movable:
		var c: Control = _movable[k]
		if lay.has(k):
			c.position = Vector2(float(lay[k][0]), float(lay[k][1]))
			c.set_meta("layout_custom", true)
	_place_corner_widgets()


func reset_layout() -> void:
	Settings.set_value("hud_layout", {})
	for k in _movable:
		var c: Control = _movable[k]
		c.position = c.get_meta("layout_default")
		c.remove_meta("layout_custom")
	menu_bar._center()
	minimap._apply_size()
	_place_corner_widgets()


## Show drag handles on every HUD element; drag to move, positions are saved.
func set_layout_editing(on: bool) -> void:
	layout_editing = on
	for k in _movable:
		var c: Control = _movable[k]
		var old := c.get_node_or_null("LayoutHandle")
		if old:
			old.queue_free()
		if not on:
			continue
		var h := Panel.new()
		h.name = "LayoutHandle"
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.mouse_filter = Control.MOUSE_FILTER_STOP
		h.mouse_default_cursor_shape = Control.CURSOR_MOVE
		var st := StyleBoxFlat.new()
		st.bg_color = Color(UITheme.ACCENT, 0.22)
		st.border_color = UITheme.ACCENT.lightened(0.3)
		st.set_border_width_all(2)
		st.set_corner_radius_all(4)
		h.add_theme_stylebox_override("panel", st)
		var l := Label.new()
		l.text = "⤧ " + String(c.get_meta("layout_label"))
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		l.add_theme_constant_override("outline_size", 4)
		l.position = Vector2(6, 2)
		h.add_child(l)
		h.gui_input.connect(func(e):
			if e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				c.position += e.relative
				c.set_meta("layout_custom", true)
				if c == minimap:
					_place_corner_widgets()
			elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
				var lay: Dictionary = (Settings.get_value("hud_layout") as Dictionary).duplicate()
				lay[k] = [c.position.x, c.position.y]
				Settings.set_value("hud_layout", lay))
		c.add_child(h)


# ------------------------------------------------------------------ basic info

func _build_info() -> void:
	_info = PanelContainer.new()
	_info.position = Vector2(10, 10)
	_info.custom_minimum_size = Vector2(250, 0)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	_info.add_child(v)
	_name_label = GameWindow.label("")
	_name_label.add_theme_font_size_override("font_size", 16)
	v.add_child(_name_label)
	_levels = GameWindow.label("", true)
	v.add_child(_levels)
	_hp_bar = _bar(v, Color(0.35, 0.8, 0.35))
	_sp_bar = _bar(v, Color(0.35, 0.55, 0.95))
	_base_bar = _bar(v, Color(0.95, 0.75, 0.3), 9)
	_job_bar = _bar(v, Color(0.8, 0.55, 0.95), 9)
	_footer = GameWindow.label("", true)
	v.add_child(_footer)


func _bar(parent: Control, color: Color, height := 16) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_stylebox_override("fill", UITheme.bar_fill(color))
	b.show_percentage = false
	parent.add_child(b)
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_font_size_override("font_size", 12 if height > 10 else 1)
	l.name = "Text"
	b.add_child(l)
	return b


func _set_bar(bar: ProgressBar, value: float, max_value: float, text: String) -> void:
	bar.max_value = maxf(1.0, max_value)
	bar.value = value
	(bar.get_node("Text") as Label).text = text


func refresh() -> void:
	var pd := PlayerData
	_update_mail()
	_name_label.text = pd.char_name
	_levels.text = tr("%s   Base Lv. %d   Job Lv. %d") % [JobMeta.display(pd.job), pd.base_level, pd.job_level]
	_set_bar(_hp_bar, pd.hp, pd.max_hp(), "HP  %d / %d" % [pd.hp, pd.max_hp()])
	_set_bar(_sp_bar, pd.sp, pd.max_sp(), "SP  %d / %d" % [pd.sp, pd.max_sp()])
	_set_bar(_base_bar, pd.base_exp_ratio() * 100.0, 100.0, "")
	_set_bar(_job_bar, pd.job_exp_ratio() * 100.0, 100.0, "")
	_footer.text = tr("Base %.1f%%  Job %.1f%%\nWeight %d / %d    Zeny %s\nCosmos %d ✦%s") % [
		pd.base_exp_ratio() * 100.0, pd.job_exp_ratio() * 100.0, pd.weight() / 10, pd.max_weight() / 10,
		commas(pd.zeny), Account.tokens(),
		("    Points: %d stat / %d skill" % [pd.status_points, pd.skill_points]) if pd.status_points + pd.skill_points > 0 else ""]
	_refresh_hotbar()


# ------------------------------------------------------------------ FPS counter

var _fps: Label


func _build_fps() -> void:
	_fps = Label.new()
	_fps.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_fps.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_fps.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps.position = Vector2(-110, -26)
	_fps.custom_minimum_size = Vector2(100, 18)
	_fps.add_theme_font_size_override("font_size", 13)
	_fps.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_fps.add_theme_constant_override("outline_size", 4)
	_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fps)


func _update_fps() -> void:
	_fps.visible = bool(Settings.get_value("show_fps"))
	if not _fps.visible:
		return
	var f := int(Engine.get_frames_per_second())
	_fps.text = "%d FPS" % f
	_fps.add_theme_color_override("font_color", Color(0.55, 1.0, 0.55) if f >= 55 else (Color(1.0, 0.85, 0.4) if f >= 30 else Color(1.0, 0.45, 0.4)))


# ------------------------------------------------------------------ quest tracker

func _build_quest_tracker() -> void:
	_quest_panel = PanelContainer.new()
	_quest_panel.position = Vector2(10, 200)
	_quest_panel.custom_minimum_size = Vector2(250, 0)
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.14, 0.55)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(8)
	style.border_color = Color(0.95, 0.8, 0.45, 0.6)
	style.border_width_left = 3
	_quest_panel.add_theme_stylebox_override("panel", style)
	_quest_label = Label.new()
	_quest_label.add_theme_font_size_override("font_size", 13)
	_quest_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	_quest_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_quest_label.add_theme_constant_override("outline_size", 3)
	_quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_quest_label.custom_minimum_size = Vector2(234, 0)
	# owner 2026-10-22: the tracker links to the objective and the quest log (Alt+U)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_quest_panel.add_child(box)
	box.add_child(_quest_label)
	quest_links = RichTextLabel.new()
	quest_links.bbcode_enabled = true
	quest_links.fit_content = true
	quest_links.scroll_active = false
	quest_links.custom_minimum_size = Vector2(234, 0)
	quest_links.add_theme_font_size_override("normal_font_size", 12)
	quest_links.mouse_filter = Control.MOUSE_FILTER_STOP
	quest_links.text = "[color=#8fd0ff][url=guide]▸ Guide me[/url][/color]   [color=#8fd0ff][url=log]Quest log (Alt+U)[/url][/color]"
	quest_links.meta_clicked.connect(_on_quest_link)
	box.add_child(quest_links)
	add_child(_quest_panel)


var quest_links: RichTextLabel


func _on_quest_link(meta) -> void:
	if String(meta) == "guide":
		NavGuide.guide({"kind": "quest", "label": "Quest objective"})
	elif Game.main and Game.main.ui and Game.main.ui.quests:
		Game.main.ui.quests.open()


func _refresh_quest() -> void:
	var t := Quests.objective_text()
	_quest_panel.visible = t != "" or layout_editing
	if not _quest_panel.has_meta("layout_custom"):
		_quest_panel.position.y = _info.position.y + _info.size.y + 8.0
	if t != _quest_label.text:
		_quest_label.text = t
	if not _party.has_meta("layout_custom"):
		_party.position.y = _quest_panel.position.y + (_quest_panel.size.y + 10.0 if _quest_panel.visible else 0.0)


# ------------------------------------------------------------------ party + buffs

func _build_party_and_buffs() -> void:
	_party = VBoxContainer.new()
	_party.position = Vector2(14, 250)
	_party.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_party)
	_buffs = Control.new()
	_buffs.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_buffs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_buffs)


var _shown_hpsp := Vector4i(-1, -1, -1, -1)


func _process(_delta: float) -> void:
	# HP / SP always live: redraw the bars the frame any value changes (some writes skip signals)
	var pd := PlayerData
	var cur := Vector4i(pd.hp, pd.max_hp(), pd.sp, pd.max_sp())
	if cur != _shown_hpsp:
		_shown_hpsp = cur
		_set_bar(_hp_bar, pd.hp, pd.max_hp(), "HP  %d / %d" % [pd.hp, pd.max_hp()])
		_set_bar(_sp_bar, pd.sp, pd.max_sp(), "SP  %d / %d" % [pd.sp, pd.max_sp()])
	var tab := 1 if Input.is_key_pressed(KEY_TAB) else _pinned_tab
	if tab != _shown_tab:
		_shown_tab = tab
		_refresh_hotbar()
	var pl: Player = Game.main.player if Game.main else null
	if pl != null and is_instance_valid(pl):
		for s_ in _slots:
			var kind_ := String(s_.payload.get("kind", ""))
			if kind_ == "skill":
				var w: Array = pl.skill_wait(String(s_.payload.id))
				s_.set_cooldown(float(w[0]), float(w[1]))
			elif kind_ == "item":
				var wi: Array = pl.item_wait(String(s_.payload.id))
				s_.set_cooldown(float(wi[0]), float(wi[1]))
			else:
				s_.set_cooldown(0.0, 0.0)
		for qk in _quick:              # Q and E
			var q_: ItemSlot = _quick[qk]
			if String(q_.payload.get("kind", "")) == "item":
				var wq: Array = pl.item_wait(String(q_.payload.id))
				q_.set_cooldown(float(wq[0]), float(wq[1]))
			else:
				q_.set_cooldown(0.0, 0.0)
	if Engine.get_process_frames() % 15 == 0:
		_refresh_party()
		_refresh_buffs()
		_refresh_quest()
		_update_fps()


func _refresh_party() -> void:
	for c in _party.get_children():
		c.queue_free()
	if Game.main == null:
		return
	for m in Game.main.mercenaries:
		var l := Label.new()
		l.text = "%s  %d%%" % [m.display_name, int(100.0 * maxi(0, m.hp) / maxf(1.0, m.max_hp))] if m.is_alive() else "%s  (fainted)" % m.display_name
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", Color(0.8, 1.0, 0.85))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 3)
		_party.add_child(l)


## Active buffs, renewal client style: one column down the right edge under the minimap (a
## second column to its left when it fills), each icon darkened by a clock sweep as it runs
## out, the time left under it; hover for name, effect and time.
func _refresh_buffs() -> void:
	var active: Array = []
	# the weight limit, first in the column (owner 2026-11-25: "make the weight limit appear visually like the
	# buffs on the corner of the screen"): from 50% of it on, redder at 90% and past the limit
	var heavy := PlayerData.weight_ratio()
	if heavy >= WEIGHT_NOTE:
		active.append(WEIGHT_CELL)
	for sc in PlayerData.buffs:
		var left := int(float(PlayerData.buffs[sc].until) - Buffs.clock())
		if left > 0:
			active.append(sc)
	var cells := _buffs.get_children()
	while cells.size() > active.size():
		var c: Node = cells.pop_back()
		_buffs.remove_child(c)
		c.queue_free()
	var per_col := maxi(1, int((get_viewport().get_visible_rect().size.y - _buffs.global_position.y - 120.0) / (BUFF_CELL * 1.3)))
	for i in active.size():
		var sc: String = active[i]
		if sc == WEIGHT_CELL:
			var wc: Control = cells[i] if i < cells.size() else _buff_cell()
			if wc.get_parent() == null:
				_buffs.add_child(wc)
			if wc.get_meta("sc", "") != sc:
				wc.set_meta("sc", sc)
				(wc.get_child(0) as TextureRect).texture = load("res://assets/icons/status_weight.png")
			(wc.get_child(1) as Label).text = "%d%%" % int(heavy * 100.0)
			(wc.get_child(2) as Control).set_meta("frac", 0.0)
			(wc.get_child(2) as Control).queue_redraw()
			var tier := 2 if PlayerData.overweight() else (1 if heavy >= 0.9 else 0)
			wc.set_meta("tier", tier)
			wc.tooltip_text = "%s\n%s\n%s" % [tr(WEIGHT_NAMES[tier]), tr(WEIGHT_NOTES[tier]),
				tr("Carrying %d of %d.") % [PlayerData.weight() / 10, PlayerData.max_weight() / 10]]
			wc.modulate = [Color.WHITE, Color(1, 0.72, 0.72), Color(1, 0.45, 0.45)][tier]
			wc.position = Vector2(_buffs.size.x - BUFF_CELL * (i / per_col + 1), BUFF_CELL * 1.3 * (i % per_col))
			continue
		var b: Dictionary = PlayerData.buffs[sc]
		var left := int(float(b.until) - Buffs.clock())
		var cell: Control
		if i < cells.size():
			cell = cells[i]
		else:
			cell = _buff_cell()
			_buffs.add_child(cell)
		var icon: TextureRect = cell.get_child(0)
		var t: Label = cell.get_child(1)
		if cell.get_meta("sc", "") != sc:
			cell.set_meta("sc", sc)
			icon.texture = Buffs.icon(sc)
		cell.tooltip_text = "%s\n%s\n%s left" % [Buffs.display_name(sc), Buffs.effect_text(sc, int(b.value)), _left_text(left)]
		t.text = _left_text(left)
		var sweep: Control = cell.get_child(2)
		var total := float(b.get("total", 0.0))
		sweep.set_meta("frac", clampf(1.0 - (float(b.until) - Buffs.clock()) / total, 0.0, 1.0) if total > 0.0 else 0.0)
		sweep.queue_redraw()
		cell.modulate = Color(1, 0.75, 0.75) if Buffs.DEFS.get(sc, {}).get("debuff", false) else Color.WHITE
		cell.position = Vector2(_buffs.size.x - BUFF_CELL * (i / per_col + 1), BUFF_CELL * 1.3 * (i % per_col))


func _buff_cell() -> Control:
	var cell := Control.new()
	cell.custom_minimum_size = Vector2(BUFF_CELL - 4, BUFF_CELL)
	cell.size = Vector2(BUFF_CELL - 4, BUFF_CELL + 8)
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	var icon := TextureRect.new()
	icon.size = Vector2(BUFF_CELL - 4, BUFF_CELL - 4)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(icon)
	var t := Label.new()
	t.position = Vector2(-4, BUFF_CELL - 8)
	t.size = Vector2(BUFF_CELL + 4, 12)
	t.add_theme_font_size_override("font_size", 10)
	t.add_theme_color_override("font_color", Color.WHITE)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	t.add_theme_constant_override("outline_size", 3)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(t)
	# elapsed share of the buff: a dark clock sweep over the icon (renewal client)
	var sweep := Control.new()
	sweep.size = icon.size
	sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sweep.draw.connect(func():
		var f: float = sweep.get_meta("frac", 0.0)
		if f <= 0.001:
			return
		var c := sweep.size / 2.0
		var pts := PackedVector2Array([c])
		var steps := maxi(2, int(f * 32.0))
		for k in steps + 1:
			var a := -PI / 2.0 + TAU * f * k / steps
			pts.append(c + Vector2(cos(a), sin(a)) * sweep.size.x * 0.5)
		sweep.draw_colored_polygon(pts, Color(0, 0, 0, 0.55)))
	cell.add_child(sweep)
	return cell


func _left_text(left: int) -> String:
	if left >= 3600:
		return "%dh" % (left / 3600)
	return ("%dm" % (left / 60)) if left >= 60 else "%ds" % left


# ------------------------------------------------------------------ cast bar

func _build_cast_bar() -> void:
	_cast_bar = ProgressBar.new()
	_cast_bar.set_anchors_preset(Control.PRESET_CENTER)
	_cast_bar.position = Vector2(-110, 70)
	_cast_bar.custom_minimum_size = Vector2(220, 14)
	_cast_bar.add_theme_stylebox_override("fill", UITheme.bar_fill(Color(0.4, 0.75, 1.0)))
	_cast_bar.show_percentage = false
	_cast_bar.max_value = 1.0
	_cast_bar.visible = false
	add_child(_cast_bar)


func connect_player(p: Player) -> void:
	p.cast_progress.connect(func(_n, ratio):
		_cast_bar.visible = ratio >= 0.0
		_cast_bar.value = clampf(ratio, 0.0, 1.0))


# ------------------------------------------------------------------ hotbar

func _build_hotbar() -> void:
	var row := HBoxContainer.new()
	_hotbar_row = row
	row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	row.position = Vector2(-310, -62)
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var tab_box := VBoxContainer.new()
	tab_box.add_theme_constant_override("separation", 2)
	_tab_label = Label.new()
	_tab_label.add_theme_font_size_override("font_size", 10)
	_tab_label.add_theme_color_override("font_color", Color.WHITE)
	_tab_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_tab_label.add_theme_constant_override("outline_size", 4)
	_tab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tab_box.add_child(_tab_label)
	var swap := GameWindow.button("⇄", func():
		_pinned_tab = 1 - _pinned_tab
		_shown_tab = -1)
	swap.tooltip_text = "Switch hotbar tab (or hold Shift)"
	swap.add_theme_font_size_override("font_size", 11)
	swap.focus_mode = Control.FOCUS_NONE
	tab_box.add_child(swap)
	row.add_child(tab_box)
	for i in 9:
		var s := ItemSlot.new(48)
		s.accept = func(d): return _accepts(maxi(_shown_tab, 0), d)
		s.on_drop = func(d): _drop_on(maxi(_shown_tab, 0), i, d)
		s.activated.connect(func(_p): _activate(i))
		s.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not e.double_click:
				_activate(i))
		s.right_clicked.connect(func(_p): _clear(maxi(_shown_tab, 0), i))
		s.drag_failed.connect(func(_p): _clear(maxi(_shown_tab, 0), i))
		row.add_child(s)
		_slots.append(s)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(10, 0)
	row.add_child(spacer)
	for k in ["q", "e"]:
		var s := ItemSlot.new(48)
		s.accept = func(d): return d.get("kind") == "item" and _hotkeyable(String(d.id))
		s.on_drop = func(d):
			PlayerData.quick_slots[k] = String(d.id)
			_refresh_hotbar()
		s.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and PlayerData.quick_slots[k] != "":
				Game.main.player.use_hotkey_item(PlayerData.quick_slots[k]))
		s.right_clicked.connect(func(_p):
			PlayerData.quick_slots[k] = ""
			_refresh_hotbar())
		s.drag_failed.connect(func(_p):
			PlayerData.quick_slots[k] = ""
			_refresh_hotbar())
		row.add_child(s)
		_quick[k] = s


func _hotkeyable(id: String) -> bool:
	if not GameDB.is_hotkeyable(id):
		Game.message("Only consumables, gear and ammunition can go on hotkeys.", Game.COLOR_WARN)
		return false
	return true


## Both bars (1-9 and Shift+1-9) take skills and items alike: consumables, gear.
func _accepts(_tab: int, d: Dictionary) -> bool:
	if d.get("kind") == "skill":
		return true
	return d.get("kind") == "item" and d.get("source") in ["inventory", "equip", "hotbar"] and _hotkeyable(String(d.id))


func _hotbar_of(tab: int) -> Array:
	return PlayerData.skill_bar if tab == 0 else PlayerData.item_bar


func _drop_on(tab: int, i: int, d: Dictionary) -> void:
	if d.get("kind") == "skill":
		bind_skill(i, String(d.id), tab)
		return
	var bar := _hotbar_of(tab)
	var old := bar.find(String(d.id))
	if old >= 0:
		bar[old] = bar[i] if d.get("source") == "hotbar" else ""
	bar[i] = String(d.id)
	_refresh_hotbar()


func bind_skill(i: int, id: String, tab := 0) -> void:
	var bar := _hotbar_of(tab)
	var old := bar.find(id)
	if old >= 0:
		bar[old] = ""
	bar[i] = id
	Game.message("%s bound to key %s%d." % [GameDB.skill(id).get("name", id), "" if tab == 0 else "Tab+", i + 1])
	_refresh_hotbar()


func _clear(tab: int, i: int) -> void:
	_hotbar_of(tab)[i] = ""
	_refresh_hotbar()


func _activate(i: int) -> void:
	if Game.main and Game.main.player and not Game.main.ui.is_blocking():
		Game.main.player.activate_slot(maxi(_shown_tab, 0), i)


func _refresh_hotbar() -> void:
	if _slots.is_empty():
		return
	var tab := maxi(_shown_tab, 0)
	_tab_label.text = "Bar 1\n1-9" if tab == 0 else "Bar 2\nTab+1-9"
	for i in _slots.size():
		var s := _slots[i]
		var key := str(i + 1) if tab == 0 else "T%d" % (i + 1)
		s.placeholder = key
		var id: String = _hotbar_of(tab)[i]
		if id == "":
			s.set_payload({}, "", "")
		elif GameDB.skills.has(id):
			s.set_payload({"kind": "skill", "id": id, "source": "hotbar"}, "", key)
		else:
			var tag := "E" if PlayerData.is_equipped(id) else str(PlayerData.count(id))
			s.set_payload({"kind": "item", "id": id, "source": "hotbar"}, tag, key)
	for k in _quick:
		var id: String = PlayerData.quick_slots.get(k, "")
		_quick[k].placeholder = k.to_upper()
		var tag := "E" if PlayerData.is_equipped(id) else str(PlayerData.count(id))
		_quick[k].set_payload({} if id == "" else {"kind": "item", "id": id, "source": "hotbar"}, tag if id != "" else "", k.to_upper() if id != "" else "")


static func commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
