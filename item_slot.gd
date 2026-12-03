class_name ItemSlot
extends PanelContainer
## An icon slot that can be dragged and dropped (inventory, storage, equipment, hotbar).
##
## payload = {"kind": "item", "source": "inventory"|"storage"|"equip"|"hotbar"|"cosmos",
##            "id", "uid", "index", "slot", "amount"}  or  {"kind": "skill", "id"}  or {}
## Owners set `accept` (Callable(data) -> bool) and `on_drop` (Callable(data)) to receive drops.

signal activated(payload: Dictionary)
signal right_clicked(payload: Dictionary)
signal drag_failed(payload: Dictionary)   ## dropped outside any UI (e.g. onto the world)

static var dragging_from: ItemSlot = null
static var drag_payload := {}      ## what is being dragged: dropped on the world even if its cell is redrawn mid-drag
static var drag_source_id := 0

var payload: Dictionary = {}
var accept: Callable
var on_drop: Callable
var placeholder := ""        ## text shown when empty (e.g. slot name or hotkey)
var draggable := true
var _icon: TextureRect
var _amount: Label
var _corner: Label
var _hint: Label
var _style: StyleBoxFlat
var _cool: CoolShade


## A skill's wait shown on its icon (owner 2026-11-29: "show a visual cooldown on skills when applicable, like
## showing the timer on the skill bar"): a dark sweep that opens clockwise as the wait runs out, and the seconds
## left in the middle (one decimal under 10 s).
func set_cooldown(left: float, total: float) -> void:
	var on := left > 0.05 and total > 0.0
	_cool.visible = on
	if on:
		_cool.frac = clampf(left / total, 0.0, 1.0)
		_cool.text = ("%.1f" % left) if left < 10.0 else str(ceili(left))
		_cool.queue_redraw()


class CoolShade extends Control:
	var frac := 0.0
	var text := ""

	func _draw() -> void:
		var c := size * 0.5
		var r := size.length() * 0.5
		var pts := PackedVector2Array([c])
		var n := 32
		var start := -PI / 2.0 + TAU * (1.0 - frac)
		for i in n + 1:
			var a := start + TAU * frac * float(i) / n
			var p := c + Vector2(cos(a), sin(a)) * r
			pts.append(Vector2(clampf(p.x, 0.0, size.x), clampf(p.y, 0.0, size.y)))
		if frac > 0.001:
			draw_colored_polygon(pts, Color(0.0, 0.0, 0.05, 0.62))
		var font := get_theme_default_font()
		var fs := int(size.y * 0.34)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2(c.x - w * 0.5, c.y + fs * 0.36)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.9))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.95, 0.8))


func _init(size_px := 44) -> void:
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_style = StyleBoxFlat.new()
	_style.bg_color = UITheme.SLOT_BG          # an inset in the skin's own tone (Celestial: dark glass)
	_style.border_color = UITheme.SLOT_BORDER
	_style.set_border_width_all(1)
	_style.set_corner_radius_all(maxi(3, UITheme.RADIUS - 3))
	_style.anti_aliasing = true
	add_theme_stylebox_override("panel", _style)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 10)
	_hint.add_theme_color_override("font_color", Color(0.45, 0.5, 0.6))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint)
	_icon = TextureRect.new()
	_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_icon)
	_amount = _small_label(root, Control.PRESET_BOTTOM_RIGHT)
	_corner = _small_label(root, Control.PRESET_TOP_LEFT)
	_cool = CoolShade.new()
	_cool.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cool.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cool.visible = false
	root.add_child(_cool)


func _small_label(parent: Control, preset: int) -> Label:
	var l := Label.new()
	l.set_anchors_preset(preset)
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_BOTTOM_RIGHT else Control.GROW_DIRECTION_END
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_BOTTOM_RIGHT else Control.GROW_DIRECTION_END
	parent.add_child(l)
	return l


func set_payload(p: Dictionary, amount_text := "", corner_text := "") -> void:
	payload = p
	_hint.text = placeholder if p.is_empty() else ""
	_amount.text = amount_text
	_corner.text = corner_text
	_icon.texture = null
	_rarity = 0
	if p.get("kind", "") == "item":
		_icon.texture = GameDB.icon(String(p.id))
		_rarity = RandOpts.count(PlayerData.entry(int(p.get("uid", 0))) if int(p.get("uid", 0)) != 0 else p.get("entry", {}))
	elif p.get("kind", "") == "skill":
		_icon.texture = SkillIcons.icon(String(p.id))
	tooltip_text = " " if not p.is_empty() else ""
	set_highlight(false)


## Enchanted gear (RandOpts) keeps a border in its rarity colour.
var _rarity := 0


func set_highlight(on: bool) -> void:
	_style.border_color = UITheme.GOLD if on else (RandOpts.color(_rarity) if _rarity > 0 else UITheme.SLOT_BORDER)
	_style.set_border_width_all(2 if on or _rarity > 0 else 1)


func _make_custom_tooltip(_for_text: String) -> Object:
	if payload.is_empty():
		return null
	var panel := PanelContainer.new()
	var box := VBoxContainer.new()
	panel.add_child(box)
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.custom_minimum_size = Vector2(260, 0)
	l.add_theme_color_override("default_color", UITheme.TEXT)
	box.add_child(l)
	if payload.kind == "item":
		var id := String(payload.id)
		var refine := int(payload.get("refine", 0))
		var e := PlayerData.entry(int(payload.get("uid", 0)))
		if e.is_empty():
			e = payload.get("entry", {"id": id, "refine": refine})
		l.text = "[b]%s[/b]\n%s" % [PlayerData.full_name(e), GameDB.describe(id, refine)]
		for u in Array(e.get("cards", [])) + GameDB.stones(e):
			l.text += "\n[color=#c9a8ff]%s:[/color] %s" % [GameDB.item_name(String(u)), GameDB.bonus_summary(String(u))]
		l.text += RandOpts.describe(e)
		if GameDB.is_equip(id):
			box.add_child(ItemInfoWindow.slot_row(e))
	else:
		l.text = "[b]%s[/b]\n%s" % [GameDB.skill(String(payload.id)).get("name", payload.id), SkillEngine.describe(String(payload.id))]
	return panel


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and event.double_click and not payload.is_empty():
			activated.emit(payload)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and not payload.is_empty():
			# RO: Alt + right-click sends the whole stack across (inventory <-> storage)
			if event.alt_pressed and String(payload.get("kind", "")) == "item" and (Game.main.ui.trade.quick_move(payload) or Game.main.ui.storage.quick_move(payload)):
				accept_event()
				return
			# RO: right-click an item = its information (windows can add their own handling)
			if String(payload.get("kind", "")) == "item" and right_clicked.get_connections().is_empty():
				Game.main.ui.item_info.show_item(String(payload.id), int(payload.get("refine", 0)), PlayerData.entry(int(payload.get("uid", 0))) if payload.has("uid") else {})
			right_clicked.emit(payload)
			accept_event()


func _get_drag_data(_at: Vector2) -> Variant:
	if payload.is_empty() or not draggable:
		return null
	dragging_from = self
	drag_payload = payload
	drag_source_id = get_instance_id()
	var preview := TextureRect.new()
	preview.texture = _icon.texture
	preview.size = Vector2(40, 40)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.modulate = Color(1, 1, 1, 0.85)
	set_drag_preview(preview)
	return payload


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return typeof(data) == TYPE_DICTIONARY and accept.is_valid() and accept.call(data)


func _drop_data(_at: Vector2, data: Variant) -> void:
	if on_drop.is_valid():
		on_drop.call(data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and dragging_from == self:
		dragging_from = null
		drag_payload = {}
		if released_on_world(get_viewport()):
			drag_failed.emit(payload)


## A drag let go of over the world, not over a window, a HUD panel or another cell (owner
## 2026-10-24: "every item shall be droppable by player": labels and balloons floating over the
## world don't stop a drop).
static func released_on_world(vp: Viewport) -> bool:
	if vp.gui_is_drag_successful():
		return false
	var h: Node = vp.gui_get_hovered_control()
	while h is Control:
		if h is PanelContainer or h is ItemSlot or h is LineEdit or h is BaseButton:
			return false
		h = h.get_parent()
	return true
