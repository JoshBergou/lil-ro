class_name WindowMenuBar
extends PanelContainer
## Alt+V: icon shortcuts to every window (like the original client's menu panel).
## Every entry opens its window (party, guild, pet, friends, quests included).
## Owner 2026-11-11: an icon's name shows the moment the mouse is over it (the engine's own
## tooltips wait half a second), and the Bank stands where the patch notes were (those are in
## Settings > Tools and on the login screen).

const ICON_SVG := {
	"worldmap": "<path d='M4,8 L11,5 L21,8 L28,5 V24 L21,27 L11,24 L4,27 Z' fill='{c}'/><path d='M11,5 V24 M21,8 V27' stroke='{d}' stroke-width='1.6'/>",     # (the announcements' map glyph)
	"navi": "<circle cx='16' cy='16' r='11' fill='{c}' stroke='{d}' stroke-width='1.6'/><path d='M16,7 L20,17 L16,15 L12,17 Z' fill='{d}'/><path d='M16,25 L12,15 L16,17 L20,15 Z' fill='{d}' opacity='0.45'/>",
	"inventory": "<path d='M8,10 H24 L26,28 H6 Z' fill='{c}' stroke='{d}' stroke-width='1.6' stroke-linejoin='round'/><path d='M12,10 Q12,4 16,4 Q20,4 20,10' fill='none' stroke='{d}' stroke-width='1.8'/><rect x='13' y='15' width='6' height='4' rx='1' fill='{d}'/>",
	"equipment": "<path d='M16,3 L27,7 V15 Q27,24 16,29 Q5,24 5,15 V7 Z' fill='{c}' stroke='{d}' stroke-width='1.6' stroke-linejoin='round'/><path d='M16,8 V24 M10,14 H22' stroke='{d}' stroke-width='2'/>",
	"status": "<circle cx='16' cy='10' r='5.5' fill='{c}' stroke='{d}' stroke-width='1.6'/><path d='M6,28 Q6,17 16,17 Q26,17 26,28 Z' fill='{c}' stroke='{d}' stroke-width='1.6' stroke-linejoin='round'/>",
	"skills": "<path d='M16,3 L19.5,12 L29,12.5 L21.5,18.5 L24,28 L16,22.5 L8,28 L10.5,18.5 L3,12.5 L12.5,12 Z' fill='{c}' stroke='{d}' stroke-width='1.6' stroke-linejoin='round'/>",
	"mercs": "<circle cx='11' cy='11' r='4.5' fill='{c}' stroke='{d}' stroke-width='1.4'/><circle cx='21' cy='11' r='4.5' fill='{c}' stroke='{d}' stroke-width='1.4'/><path d='M3,27 Q3,18 11,18 Q19,18 19,27 Z M13,27 Q13,18 21,18 Q29,18 29,27 Z' fill='{c}' stroke='{d}' stroke-width='1.4' stroke-linejoin='round'/>",
	"cosmos": "<circle cx='16' cy='16' r='12' fill='{c}' stroke='{d}' stroke-width='1.8'/><path d='M16,8 L18.2,13.6 L24,14 L19.5,17.6 L21,23.5 L16,20.2 L11,23.5 L12.5,17.6 L8,14 L13.8,13.6 Z' fill='{d}'/>",
	"settings": "<circle cx='16' cy='16' r='5' fill='none' stroke='{d}' stroke-width='2.4'/><path d='M16,3 V8 M16,24 V29 M3,16 H8 M24,16 H29 M6.8,6.8 L10.3,10.3 M21.7,21.7 L25.2,25.2 M6.8,25.2 L10.3,21.7 M21.7,10.3 L25.2,6.8' stroke='{c}' stroke-width='4' stroke-linecap='round'/><circle cx='16' cy='16' r='8.5' fill='none' stroke='{c}' stroke-width='3'/>",
	"map": "<path d='M4,8 L11,5 L21,8 L28,5 V24 L21,27 L11,24 L4,27 Z' fill='{c}' stroke='{d}' stroke-width='1.6' stroke-linejoin='round'/><path d='M11,5 V24 M21,8 V27' stroke='{d}' stroke-width='1.4'/>",
	"info": "<rect x='5' y='5' width='22' height='22' rx='4' fill='{c}' stroke='{d}' stroke-width='1.6'/><path d='M10,12 H22 M10,17 H22 M10,22 H17' stroke='{d}' stroke-width='2' stroke-linecap='round'/>",
	"party": "<path d='M6,4 L9,4 L24,19 L22,21 Z' fill='{c}' stroke='{d}' stroke-width='1.3' stroke-linejoin='round'/><path d='M26,4 L23,4 L8,19 L10,21 Z' fill='{c}' stroke='{d}' stroke-width='1.3' stroke-linejoin='round'/><path d='M19,22 L25,16 M7,16 L13,22' stroke='{d}' stroke-width='2.6' stroke-linecap='round'/><path d='M22,22 L26,26 M10,22 L6,26' stroke='{d}' stroke-width='2.4' stroke-linecap='round'/><circle cx='27' cy='27' r='1.8' fill='{d}'/><circle cx='5' cy='27' r='1.8' fill='{d}'/>",
	"guild": "<path d='M8,4 V29' stroke='{d}' stroke-width='2.2'/><path d='M9,5 H26 L22,11 L26,17 H9 Z' fill='{c}' stroke='{d}' stroke-width='1.6' stroke-linejoin='round'/>",
	"friends": "<path d='M16,27 L5,16 Q2,12 5,8 Q9,4 13,7 L16,10 L19,7 Q23,4 27,8 Q30,12 27,16 Z' fill='{c}' stroke='{d}' stroke-width='1.6' stroke-linejoin='round'/>",
	"pet": "<circle cx='16' cy='19' r='6.5' fill='{c}' stroke='{d}' stroke-width='1.6'/><circle cx='7.5' cy='12' r='3' fill='{c}' stroke='{d}' stroke-width='1.4'/><circle cx='13' cy='6.5' r='3' fill='{c}' stroke='{d}' stroke-width='1.4'/><circle cx='19' cy='6.5' r='3' fill='{c}' stroke='{d}' stroke-width='1.4'/><circle cx='24.5' cy='12' r='3' fill='{c}' stroke='{d}' stroke-width='1.4'/>",
	"chat": "<path d='M5,6 H27 V21 H14 L8,27 V21 H5 Z' fill='{c}' stroke='{d}' stroke-width='1.6' stroke-linejoin='round'/><circle cx='11' cy='13.5' r='1.6' fill='{d}'/><circle cx='16' cy='13.5' r='1.6' fill='{d}'/><circle cx='21' cy='13.5' r='1.6' fill='{d}'/>",
	"bank": "<path d='M4,12 L16,4 L28,12 Z' fill='{c}' stroke='{d}' stroke-width='1.6' stroke-linejoin='round'/><path d='M8,15.5 V22.5 M13.4,15.5 V22.5 M18.6,15.5 V22.5 M24,15.5 V22.5' stroke='{d}' stroke-width='2.6' stroke-linecap='round'/><rect x='4' y='24.5' width='24' height='3.6' rx='1.2' fill='{c}' stroke='{d}' stroke-width='1.4'/><circle cx='16' cy='9.2' r='1.5' fill='{d}'/>",
	"mail": "<rect x='4' y='8' width='24' height='17' rx='2' fill='{c}' stroke='{d}' stroke-width='1.6'/><path d='M5,10 L16,18 L27,10' fill='none' stroke='{d}' stroke-width='1.8' stroke-linejoin='round'/>",
	"quest": "<path d='M7,5 H23 Q26,5 26,8 V27 H10 Q7,27 7,24 Z' fill='{c}' stroke='{d}' stroke-width='1.6'/><path d='M12,11 H21 M12,16 H21 M12,21 H18' stroke='{d}' stroke-width='1.8' stroke-linecap='round'/>",
}
const ENTRIES := [
	["inventory", "Inventory (Alt+E)"], ["equipment", "Equipment (Alt+Q)"], ["status", "Status (Alt+A)"],
	["skills", "Skills (Alt+S)"], ["mercs", "Mercenaries (Alt+R)"], ["navi", "Navigation (Alt+N)"], ["worldmap", "World Map (Ctrl+`)"], ["cosmos", "Cosmos Shop"],
	["map", "Minimap on / off (Ctrl+Tab: sizes)"], ["info", "Character info"], ["settings", "Settings"],
	["party", "Party (Alt+Z)"], ["guild", "Guild (Alt+G)"], ["pet", "Pet (Alt+J)"], ["friends", "Friends (Alt+H)"], ["quest", "Quests (Alt+U)"],
	["chat", "Chat room (Alt+C)"], ["bank", "Bank"], ["mail", "Mail (Alt+M)"],
]
const DISABLED := []


func _init() -> void:
	# centred at the bottom whatever its width (owner 2026-11-17: "centralize alt v"): anchored to
	# the bottom middle, growing both ways from it
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = 0.0
	offset_right = 0.0
	offset_top = -78.0
	offset_bottom = -78.0
	visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	for e in ENTRIES:
		var b := Button.new()
		var off: bool = DISABLED.has(e[0])
		if e[0] == "info":     # character info (the HP / SP panel): written out, like the client's
			b.text = "HP\nSP"
			b.add_theme_font_size_override("font_size", 12)
			b.add_theme_constant_override("line_spacing", -3)
			b.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
		else:
			b.icon = _icon(e[0], off)
		var nm: String = e[1] + (" — not available in single-player" if off else "")
		b.set_meta("name", nm)
		b.mouse_entered.connect(func(): _show_name(b, nm))
		b.mouse_exited.connect(func(): _hide_name(b))
		b.custom_minimum_size = Vector2(44, 44)
		b.expand_icon = true
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = off
		b.pressed.connect(func(): _open(e[0]))
		row.add_child(b)


func toggle() -> void:
	visible = not visible
	_center()
	if not visible and _tip:
		_tip.visible = false


## Bottom middle of the screen, unless the HUD layout editor has placed it (Settings > Interface).
func _center() -> void:
	if has_meta("layout_custom") or get_parent() == null:
		return
	var area: Vector2 = get_parent_area_size()
	position = Vector2(roundf((area.x - size.x) * 0.5), area.y - 78.0 - size.y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_VISIBILITY_CHANGED:
		_center()


var _tip: PanelContainer
var _tip_text: Label
var _tip_for: Control


## The icon's name, at once, just over it.
func _show_name(b: Control, text: String) -> void:
	if _tip == null:
		_tip = PanelContainer.new()
		_tip.top_level = true
		_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip.z_index = 20
		_tip_text = Label.new()
		_tip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip.add_child(_tip_text)
		add_child(_tip)
	_tip_for = b
	_tip_text.text = text
	_tip.visible = true
	_tip.reset_size()
	var r := b.get_global_rect()
	var vp := get_viewport_rect().size
	var sz := _tip.get_combined_minimum_size()
	_tip.global_position = Vector2(clampf(r.position.x + r.size.x * 0.5 - sz.x * 0.5, 2.0, maxf(2.0, vp.x - sz.x - 2.0)), maxf(2.0, r.position.y - sz.y - 4.0))


func _hide_name(b: Control) -> void:
	if _tip and _tip_for == b:
		_tip.visible = false


## The name showing now ("" when none): tests.
func shown_name() -> String:
	return _tip_text.text if _tip and _tip.visible else ""


func _icon(key: String, off: bool) -> Texture2D:
	var c := Color(0.55, 0.62, 0.72) if off else Color(0.95, 0.8, 0.45)
	var d := Color(0.35, 0.38, 0.45) if off else Color(0.25, 0.22, 0.4)
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='32' height='32' viewBox='0 0 32 32'>%s</svg>" % String(ICON_SVG[key]).replace("{c}", "#" + c.to_html(false)).replace("{d}", "#" + d.to_html(false))
	var img := Image.new()
	img.load_svg_from_string(svg, 1.5)
	return ImageTexture.create_from_image(img)


func _open(key: String) -> void:
	var ui: UIRoot = Game.main.ui
	match key:
		"inventory": ui.inventory.toggle()
		"equipment": ui.equipment.toggle()
		"status": ui.status.toggle()
		"skills": ui.skills.toggle()
		"mercs": ui.mercs.toggle()
		"navi": ui.navigation.toggle()
		"worldmap": ui.worldmap.toggle()
		"cosmos":
			if ui.cosmos.visible:
				ui.cosmos.close()
			else:
				ui.cosmos.open()
		"map": ui.hud.minimap.toggle_shown()
		"info": ui.hud.toggle_info()
		"settings": ui.settings.open()
		"party": ui.party_window.toggle()
		"guild": ui.guild_window.toggle()
		"pet": ui.pet_window.toggle()
		"friends": ui.friends.toggle()
		"quest": ui.quests.toggle()
		"chat": ui.toggle_chat_room()
		"bank": ui.bank.toggle()
		"mail": ui.mail.toggle()
