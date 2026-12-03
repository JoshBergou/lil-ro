class_name UITheme
# Window styles. Several skins (all original palettes), recolored by the accent hue and
# panel opacity from Settings > Interface. Call refresh() after a change.
# Owner 2026-10-23: "revamp the UI design, make it look slick and cohesive to what we have up
# until now": the Celestial skin (the default) matches the login screen's gold crest, the Cosmos
# Shop's gold-rimmed tabs and the NPC name balloons: deep navy glass with soft shadows, gold title
# text over a fine gold rule, gold hover and focus rims, dark inset slots, a clean sans font. Every
# skin shares that finish (slots, tabs, scrollbars, fields, tooltips follow its palette).
# Owner 2026-12-03: added Aurora, a clean light skin in the spirit of Linear / Arc / Raycast 2026:
# off-white panel with a subtle lavender tint, near-invisible borders, very rounded corners, soft
# shadows, and a violet accent. The load_skin() logic was adjusted so a light skin with its own
# "gold" key uses that color as accent (instead of falling back to the default blue).
const SKINS := {
	"Celestial": { "panel": Color(0.055, 0.07, 0.12),  "border": Color(0.3, 0.38, 0.56),  "title": Color(0.08, 0.1, 0.17),
		"text": Color(0.92, 0.94, 1.0),  "dim": Color(0.62, 0.67, 0.8),  "button": Color(0.12, 0.15, 0.24),  "radius": 8,
		"gold": Color(0.96, 0.8, 0.45),  "title_text": Color(0.97, 0.85, 0.55)},
	"Classic": { "panel": Color(0.97, 0.98, 1.0),  "border": Color(0.55, 0.65, 0.82),  "title": Color(0.36, 0.5, 0.78),
		"text": Color(0.13, 0.15, 0.22),  "dim": Color(0.4, 0.44, 0.52),  "button": Color(0.88, 0.92, 1.0),  "radius": 6},
	"Midnight": { "panel": Color(0.1, 0.11, 0.16),  "border": Color(0.32, 0.36, 0.5),  "title": Color(0.2, 0.24, 0.38),
		"text": Color(0.9, 0.92, 0.98),  "dim": Color(0.6, 0.64, 0.74),  "button": Color(0.18, 0.2, 0.28),  "radius": 6},
	"Parchment": { "panel": Color(0.96, 0.9, 0.76),  "border": Color(0.6, 0.45, 0.28),  "title": Color(0.52, 0.34, 0.2),
		"text": Color(0.24, 0.16, 0.1),  "dim": Color(0.48, 0.38, 0.28),  "button": Color(0.9, 0.82, 0.64),  "radius": 3},
	"Royal": { "panel": Color(0.22, 0.08, 0.12),  "border": Color(0.85, 0.68, 0.3),  "title": Color(0.55, 0.12, 0.18),
		"text": Color(0.98, 0.92, 0.82),  "dim": Color(0.82, 0.7, 0.58),  "button": Color(0.34, 0.12, 0.16),  "radius": 4},
	"Forest": { "panel": Color(0.9, 0.96, 0.88),  "border": Color(0.4, 0.6, 0.38),  "title": Color(0.28, 0.5, 0.3),
		"text": Color(0.12, 0.2, 0.12),  "dim": Color(0.36, 0.46, 0.36),  "button": Color(0.8, 0.9, 0.78),  "radius": 8},
	"Glass": { "panel": Color(0.12, 0.16, 0.24),  "border": Color(0.7, 0.85, 1.0),  "title": Color(0.25, 0.45, 0.7),
		"text": Color(0.95, 0.98, 1.0),  "dim": Color(0.7, 0.8, 0.9),  "button": Color(0.2, 0.28, 0.4),  "radius": 10},
	# Aurora: a clean 2026-style light skin. Off-white with a faint lavender tint, near-invisible
	# borders, very rounded corners (14), soft shadows, violet accent. Reads like Linear / Arc.
	"Aurora": { "panel": Color(0.976, 0.965, 0.988),  "border": Color(0.894, 0.878, 0.933),  "title": Color(0.953, 0.937, 0.980),
		"text": Color(0.173, 0.161, 0.220),  "dim": Color(0.514, 0.494, 0.557),  "button": Color(0.996, 0.988, 1.0),  "radius": 14,
		"gold": Color(0.706, 0.557, 0.933),  "title_text": Color(0.459, 0.314, 0.761)},
}
const DEFAULT_SKIN := "Celestial"

# the interface font: a clean system sans (Avenir Next on macOS), the engine's own where none is
const FONT_NAMES := ["Avenir Next", "Avenir", "Helvetica Neue", "Segoe UI", "Noto Sans"]

static var PANEL_BG := Color(0.055, 0.07, 0.12, 0.92)
static var PANEL_BORDER := Color(0.3, 0.38, 0.56)
static var TITLE_BG := Color(0.08, 0.1, 0.17)
static var TITLE_TEXT := Color(0.97, 0.85, 0.55)
static var TEXT := Color(0.92, 0.94, 1.0)
static var TEXT_DIM := Color(0.62, 0.67, 0.8)
static var ACCENT := Color(0.3, 0.45, 0.8)
static var GOLD := Color(0.96, 0.8, 0.45)        ## hover / focus / selection rims
static var BUTTON := Color(0.12, 0.15, 0.24)
static var SLOT_BG := Color(0.08, 0.1, 0.17, 0.92)
static var SLOT_BORDER := Color(0.26, 0.32, 0.48)
static var DARK := true                          ## a dark skin (light text on dark panels)
static var RADIUS := 8
static var _themes: Array = []   ## live Theme resources to update in place
static var _font: Font = null

# Load the palette for the current skin / accent / opacity settings.
static func load_skin() -> void:
	var name := String(Settings.get_value("ui_skin"))
	var sk: Dictionary = SKINS.get(name, SKINS[DEFAULT_SKIN])
	var hue_shift := float(Settings.get_value("ui_accent"))
	var alpha := clampf(float(Settings.get_value("ui_opacity")), 0.3, 1.0)
	TITLE_BG = _shift(sk.title, hue_shift)
	# If the skin defines its own "gold" accent, use it (shifted by the hue slider). Otherwise
	# fall back to the old behaviour: a lighter version of the title bar.
	ACCENT = _shift(sk.gold, hue_shift) if sk.has("gold") else TITLE_BG.lightened(0.1)
	PANEL_BORDER = _shift(sk.border, hue_shift * 0.6)
	PANEL_BG = Color(sk.panel, alpha * (0.72 if name == "Glass" else (0.92 if sk.has("gold") else 0.94)))
	TEXT = sk.text
	TEXT_DIM = sk.dim
	BUTTON = _shift(sk.button, hue_shift * 0.4)
	RADIUS = int(sk.radius)
	DARK = (sk.panel as Color).get_luminance() < 0.4
	GOLD = sk.get("gold", Color(0.95, 0.8, 0.45) if DARK else ACCENT)
	TITLE_TEXT = sk.get("title_text", Color.WHITE)
	# Light skins: derive the slot background from the panel itself (a touch darker) instead of
	# using a fixed blueish tint. Keeps Aurora's lavender-on-lavender look clean.
	SLOT_BG = Color((sk.panel as Color).lightened(0.04), 0.92) if DARK else Color((sk.panel as Color).darkened(0.025), 0.9)
	SLOT_BORDER = PANEL_BORDER.darkened(0.12) if DARK else Color(0.62, 0.7, 0.85)

static func _shift(c: Color, amount: float) -> Color:
	if amount <= 0.001:
		return c
	return Color.from_hsv(fposmod(c.h + amount, 1.0), c.s, c.v, c.a)

static func font() -> Font:
	if _font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(FONT_NAMES)
		sf.font_weight = 500
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		sf.hinting = TextServer.HINTING_LIGHT
		_font = sf
		cjk(TranslationServer.get_locale())
	return _font

# Chinese characters for the interface font (owner 2026-11-16, the game in Japanese, Chinese and
# Korean): its own fonts have kana but no Han characters, and the system's fallback found none, so the
# CJK fonts of each system are named, the language's own first (a Han character is drawn differently in
# Japanese and in Chinese). Called again when the language changes (I18n.apply).
const CJK := {
	"ja": ["Hiragino Sans", "Hiragino Kaku Gothic ProN", "Yu Gothic UI", "Meiryo", "Noto Sans CJK JP"],
	"zh": ["Hiragino Sans GB", "STHeiti", "Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC"],     # (PingFang draws nothing here)
	"ko": ["Apple SD Gothic Neo", "Malgun Gothic", "Noto Sans CJK KR"]
}

static func cjk(lang: String) -> void:
	if _font == null:
		return
	var first := "ja" if lang.begins_with("ja") else ("zh" if lang.begins_with("zh") else ("ko" if lang.begins_with("ko") else "ja"))
	var names: Array = CJK[first].duplicate()
	for k in ["ja", "zh", "ko"]:
		if k != first:
			names.append_array(CJK[k])
	var fb := SystemFont.new()
	fb.font_names = PackedStringArray(names)
	fb.font_weight = 500
	fb.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	fb.hinting = TextServer.HINTING_LIGHT
	_font.fallbacks = [fb]

# Rebuild every live theme in place (all windows restyle instantly).
static func refresh() -> void:
	load_skin()
	var alive: Array = []
	for w in _themes:
		var t = w.get_ref()
		if t is Theme:
			_fill(t)
			alive.append(w)
	_themes = alive

static func make() -> Theme:
	load_skin()
	var t := Theme.new()
	_fill(t)
	_themes.append(weakref(t))
	return t

static func _fill(t: Theme) -> void:
	t.default_font = font()
	t.default_font_size = 15
	# windows: glass panel, soft shadow
	var panel := _box(PANEL_BG, PANEL_BORDER, RADIUS, 1)
	panel.content_margin_left = 10
	panel.content_margin_right = 10
	panel.content_margin_top = 8
	panel.content_margin_bottom = 10
	panel.shadow_color = Color(0, 0, 0, 0.42 if DARK else 0.2)
	panel.shadow_size = 10
	panel.shadow_offset = Vector2(0, 3)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_color("font_color", "Label", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)

	# buttons: a quiet fill, a gold rim on hover, pressed a shade deeper
	var r := maxi(3, RADIUS - 3)
	var btn := _box(BUTTON, PANEL_BORDER.darkened(0.05), r, 1)
	btn.content_margin_left = 12
	btn.content_margin_right = 12
	btn.content_margin_top = 4
	btn.content_margin_bottom = 4
	var btn_hover := _box(BUTTON.lightened(0.08) if DARK else BUTTON.lerp(ACCENT, 0.25), GOLD if DARK else ACCENT, r, 1)
	_copy_margins(btn, btn_hover)
	var btn_press := _box(BUTTON.darkened(0.15) if DARK else BUTTON.lerp(ACCENT, 0.45), GOLD, r, 1)
	_copy_margins(btn, btn_press)
	var btn_dis := _box(BUTTON.darkened(0.1), PANEL_BORDER.darkened(0.3), r, 1)
	_copy_margins(btn, btn_dis)
	for type in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type, btn)
		t.set_stylebox("hover", type, btn_hover)
		t.set_stylebox("pressed", type, btn_press)
		t.set_stylebox("hover_pressed", type, btn_press)
		t.set_stylebox("disabled", type, btn_dis)
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		for c in ["font_color", "font_focus_color"]:
			t.set_color(c, type, TEXT)
		t.set_color("font_hover_color", type, TITLE_TEXT if DARK else TEXT)
		t.set_color("font_pressed_color", type, TITLE_TEXT if DARK else TEXT)
		t.set_color("font_hover_pressed_color", type, TITLE_TEXT if DARK else TEXT)
		t.set_color("font_disabled_color", type, TEXT_DIM)

	# lists
	var list_bg := _box(SLOT_BG, SLOT_BORDER, maxi(3, RADIUS - 4), 1)
	list_bg.content_margin_left = 4
	list_bg.content_margin_right = 4
	t.set_stylebox("panel", "ItemList", list_bg)
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	var sel := _box(Color(GOLD, 0.16) if DARK else BUTTON.lerp(ACCENT, 0.4), GOLD if DARK else ACCENT, 3, 1)
	t.set_stylebox("selected", "ItemList", sel)
	t.set_stylebox("selected_focus", "ItemList", sel)
	t.set_stylebox("hovered", "ItemList", _box(Color(TEXT, 0.06), Color(0, 0, 0, 0), 3, 0))
	for c in ["font_color", "font_hovered_color"]:
		t.set_color(c, "ItemList", TEXT)
	t.set_color("font_selected_color", "ItemList", TITLE_TEXT if DARK else TEXT)

	# tabs: pills, the open one with a gold rim (the Cosmos Shop's)
	var tab_off := _box(Color(BUTTON, 0.7), Color(PANEL_BORDER, 0.5), r, 1)
	tab_off.content_margin_left = 10
	tab_off.content_margin_right = 10
	tab_off.content_margin_top = 3
	tab_off.content_margin_bottom = 3
	var tab_on := _box(BUTTON.lightened(0.06) if DARK else BUTTON, GOLD if DARK else ACCENT, r, 1)
	_copy_margins(tab_off, tab_on)
	var tab_hover := _box(BUTTON.lightened(0.04), Color(GOLD, 0.6) if DARK else ACCENT, r, 1)
	_copy_margins(tab_off, tab_hover)
	for type in ["TabBar", "TabContainer"]:
		t.set_stylebox("tab_unselected", type, tab_off)
		t.set_stylebox("tab_selected", type, tab_on)
		t.set_stylebox("tab_hovered", type, tab_hover)
		t.set_stylebox("tab_focus", type, StyleBoxEmpty.new())
		t.set_color("font_unselected_color", type, TEXT_DIM)
		t.set_color("font_selected_color", type, TITLE_TEXT if DARK else TEXT)
		t.set_color("font_hovered_color", type, TEXT)
	t.set_stylebox("panel", "TabContainer", _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0))

	# text fields: an inset, the gold rim when typing
	var field := _box(SLOT_BG, SLOT_BORDER, maxi(3, RADIUS - 4), 1)
	field.content_margin_left = 8
	field.content_margin_right = 8
	field.content_margin_top = 4
	field.content_margin_bottom = 4
	var field_on := _box(SLOT_BG, GOLD if DARK else ACCENT, maxi(3, RADIUS - 4), 1)
	_copy_margins(field, field_on)
	for type in ["LineEdit", "TextEdit", "SpinBox"]:
		t.set_stylebox("normal", type, field)
		t.set_stylebox("focus", type, field_on)
		t.set_stylebox("read_only", type, field)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_placeholder_color", type, Color(TEXT_DIM, 0.7))
		t.set_color("caret_color", type, GOLD if DARK else ACCENT)
		t.set_color("selection_color", type, Color(GOLD if DARK else ACCENT, 0.3))

	# scrollbars: slim, rounded
	var track := _box(Color(0, 0, 0, 0.18) if DARK else Color(0, 0, 0, 0.06), Color(0, 0, 0, 0), 4, 0)
	track.content_margin_left = 3
	track.content_margin_right = 3
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var grab := _box(Color(PANEL_BORDER, 0.85), Color(0, 0, 0, 0), 4, 0)
	var grab_hi := _box(Color(GOLD, 0.7) if DARK else ACCENT, Color(0, 0, 0, 0), 4, 0)
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, track)
		t.set_stylebox("scroll_focus", type, track)
		t.set_stylebox("grabber", type, grab)
		t.set_stylebox("grabber_highlight", type, grab_hi)
		t.set_stylebox("grabber_pressed", type, grab_hi)

	# tooltips and pop-up menus: the same glass
	var tip := _box(Color(PANEL_BG, 0.97), PANEL_BORDER, maxi(3, RADIUS - 2), 1)
	tip.set_content_margin_all(8)
	tip.shadow_color = Color(0, 0, 0, 0.4)
	tip.shadow_size = 6
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_stylebox("panel", "PopupMenu", tip)
	t.set_stylebox("hover", "PopupMenu", _box(Color(GOLD, 0.16) if DARK else Color(ACCENT, 0.25), Color(0, 0, 0, 0), 3, 0))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", TITLE_TEXT if DARK else TEXT)
	t.set_color("font_disabled_color", "PopupMenu", TEXT_DIM)

	var line := StyleBoxLine.new()
	line.color = Color(PANEL_BORDER, 0.6)
	line.thickness = 1
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 8)

	var bar_bg := _box(Color(0.05, 0.06, 0.1, 0.9), Color(0, 0, 0, 0.6), 4, 1)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_color("font_color", "ProgressBar", Color.WHITE)
	t.set_color("font_outline_color", "ProgressBar", Color(0, 0, 0, 0.8))
	t.set_constant("outline_size", "ProgressBar", 3)
	t.set_font_size("font_size", "ProgressBar", 12)

	t.set_type_variation("DimLabel", "Label")
	t.set_color("font_color", "DimLabel", TEXT_DIM)
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", TITLE_TEXT if DARK else TEXT)
	t.set_color("font_pressed_color", "CheckBox", TEXT)
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_color("font_color", "OptionButton", TEXT)

# A bar's fill: the colour with a brighter top edge (reads as a lit, rounded bar).
static func bar_fill(color: Color) -> StyleBoxFlat:
	var s := _box(color, color.lightened(0.35), 4, 0)
	s.border_width_top = 1
	return s

static func _box(bg: Color, border: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s

static func _copy_margins(from: StyleBox, to: StyleBox) -> void:
	to.content_margin_left = from.content_margin_left
	to.content_margin_right = from.content_margin_right
	to.content_margin_top = from.content_margin_top
	to.content_margin_bottom = from.content_margin_bottom