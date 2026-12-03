class_name AnnounceBalloons
extends VBoxContainer
## The big messages across the top of the screen: world broadcasts, castles taken, a new city, a
## job change, an instance's stages (owner 2026-10-22: "make top screen global notifications look
## better and inside a balloon"). Each one is a speech balloon hanging under the top edge: a
## dark glassy body, the message's colour on its rim and icon, a little tail. Up to three at
## once, newest at the bottom; each pops in, stays a few seconds (longer for long ones) and
## floats away.

const MAX := 3
const ICON_SVG := {
	"megaphone": "<path d='M5,13 H10 L22,6 V26 L10,19 H5 Z' fill='{c}'/><path d='M8,19 L10,27 H14 L12,19' fill='{c}'/><path d='M25,11 Q28,16 25,21' fill='none' stroke='{c}' stroke-width='2.2' stroke-linecap='round'/>",
	"castle": "<path d='M5,28 V10 H9 V14 H12 V10 H14 V6 H18 V10 H20 V14 H23 V10 H27 V28 Z' fill='{c}'/><path d='M14,28 V21 Q16,18 18,21 V28 Z' fill='#151826'/><path d='M16,6 V1 L21,3 L16,4' fill='{c}'/>",
	"map": "<path d='M4,8 L11,5 L21,8 L28,5 V24 L21,27 L11,24 L4,27 Z' fill='{c}'/><path d='M11,5 V24 M21,8 V27' stroke='#151826' stroke-width='1.6'/>",
	"star": "<path d='M16,3 L19.6,12 L29,12.6 L21.6,18.6 L24.2,28 L16,22.6 L7.8,28 L10.4,18.6 L3,12.6 L12.4,12 Z' fill='{c}'/>",
	"swords": "<path d='M5,4 L9,4 L24,19 L22,21 Z M27,4 L23,4 L8,19 L10,21 Z' fill='{c}'/><path d='M19,22 L25,16 M7,16 L13,22' stroke='{c}' stroke-width='2.6' stroke-linecap='round'/><path d='M22,22 L26,26 M10,22 L6,26' stroke='{c}' stroke-width='2.4' stroke-linecap='round'/>",
	"moon": "<path d='M20,4 A12,12 0 1,0 28,22 A10,10 0 1,1 20,4 Z' fill='{c}'/>",
}
static var _icons := {}


func _init() -> void:
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	position.y = 30.0
	alignment = BoxContainer.ALIGNMENT_BEGIN
	add_theme_constant_override("separation", 4)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A balloon for `text`; `icon` one of ICON_SVG (a megaphone when empty).
func push(text: String, color: Color, icon := "") -> void:
	var b := Balloon.new(text, color, icon_texture(icon if ICON_SVG.has(icon) else "megaphone", color))
	add_child(b)
	while get_child_count() > MAX:
		var old := get_child(0)
		remove_child(old)
		old.queue_free()
	b.modulate.a = 0.0
	b.scale = Vector2(0.85, 0.85)
	b.resized.connect(func(): b.pivot_offset = Vector2(b.size.x * 0.5, 0.0))
	var hold := clampf(3.5 + text.length() / 30.0, 4.0, 8.0)
	var tw := b.create_tween()
	tw.set_parallel(true)
	tw.tween_property(b, "modulate:a", 1.0, 0.22)
	tw.tween_property(b, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(hold)
	tw.chain().tween_property(b, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(b.queue_free)


static func icon_texture(key: String, color: Color) -> Texture2D:
	var id := key + color.to_html(false)
	if _icons.has(id):
		return _icons[id]
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='32' height='32' viewBox='0 0 32 32'>%s</svg>" % String(ICON_SVG[key]).replace("{c}", "#" + color.to_html(false))
	var img := Image.new()
	img.load_svg_from_string(svg, 1.0)
	_icons[id] = ImageTexture.create_from_image(img)
	return _icons[id]


## One speech balloon: a rounded body with the icon and the words, a tail under its middle.
class Balloon extends Control:
	const TAIL := 9.0
	const WRAP := 620.0
	var _sb := StyleBoxFlat.new()
	var _rim := Color.WHITE
	var _row := HBoxContainer.new()
	var _label := Label.new()

	func _init(text: String, color: Color, icon: Texture2D) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_rim = color
		_sb.bg_color = Color(0.06, 0.07, 0.12, 0.84)
		_sb.border_color = Color(color, 0.85)
		_sb.set_border_width_all(2)
		_sb.set_corner_radius_all(16)
		_sb.shadow_color = Color(0, 0, 0, 0.45)
		_sb.shadow_size = 6
		_sb.shadow_offset = Vector2(0, 2)
		_sb.content_margin_left = 16
		_sb.content_margin_right = 20
		_sb.content_margin_top = 8
		_sb.content_margin_bottom = 8
		_row.add_theme_constant_override("separation", 10)
		_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_row)
		var ic := TextureRect.new()
		ic.texture = icon
		ic.custom_minimum_size = Vector2(24, 24)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_row.add_child(ic)
		_label.text = text
		_label.add_theme_font_size_override("font_size", 18)
		_label.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.45))
		_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		_label.add_theme_constant_override("shadow_offset_y", 1)
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_row.add_child(_label)

	func _ready() -> void:
		# long messages wrap inside a wide balloon instead of running off the screen
		var font := _label.get_theme_font("font")
		if font and font.get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > WRAP:
			_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_label.custom_minimum_size.x = WRAP
		_row.minimum_size_changed.connect(_fit)
		_fit()

	func _fit() -> void:
		var m := _row.get_combined_minimum_size()
		_row.position = Vector2(_sb.content_margin_left, _sb.content_margin_top)
		_row.size = m
		custom_minimum_size = m + Vector2(_sb.content_margin_left + _sb.content_margin_right, _sb.content_margin_top + _sb.content_margin_bottom + TAIL)
		queue_redraw()

	func _draw() -> void:
		var body := Rect2(Vector2.ZERO, Vector2(size.x, size.y - TAIL))
		draw_style_box(_sb, body)
		# the tail: filled over the rim where it joins, then its two rim edges
		var cx := body.size.x * 0.5
		var top := body.size.y - 2.0
		var pts := PackedVector2Array([Vector2(cx - 9, top), Vector2(cx + 9, top), Vector2(cx + 1, size.y)])
		draw_colored_polygon(pts, _sb.bg_color)
		draw_line(Vector2(cx - 9, top + 1), Vector2(cx + 1, size.y), _sb.border_color, 2.0, true)
		draw_line(Vector2(cx + 9, top + 1), Vector2(cx + 1, size.y), _sb.border_color, 2.0, true)
		# a soft gloss along the top of the body
		draw_line(Vector2(16, 3), Vector2(body.size.x - 16, 3), Color(1, 1, 1, 0.07), 2.0)
