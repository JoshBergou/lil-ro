class_name LoadingScreen
extends CanvasLayer
## RO's loading screen (owner 2026-10-27: "add loading screens to the game when loading maps or game
## information when logging in or teleporting to another city etc, just like in original RO"): a
## full-screen loading illustration with a progress bar along the bottom, the place's name and the
## percentage, from the moment a map is left (or the world entered after the character select)
## until the new map is built. The art: the patcher's cover (assets/ui/loading/cover.png: the anime
## key art, art/source/title/keyart_canva.png at full size) with its logo top right, as the patcher
## shows it (owner 2026-10-27:
## "I don't want any official RO background images for loading, use our background art from the
## patcher"). Shown by Main.load_map; WorldMap.build reports its stages through `progress`.

const LAYER := 95                 ## over the UI (1), the customizer (50); under the patcher (100)
const MIN_SHOWN := 0.9            ## s: the illustration stays at least this long (a fast load would flash it)
const COVER := "res://assets/ui/loading/cover.png"
const LOGO := "res://assets/ui/loading/logo.png"
const BAR_H := 26.0
const BLUE := Color(0.36, 0.62, 1.0)

static var _inst: LoadingScreen

var _root: Control
var _fill: ColorRect
var _label: Label
var _title := ""
var _shown_at := 0.0
var _value := 0.0


## The screen up (or its title changed) for the place being loaded.
static func show_for(tree: SceneTree, title: String) -> LoadingScreen:
	if _inst and is_instance_valid(_inst):
		_inst._title = title
		_inst._update(0.0, "")
		return _inst
	_inst = LoadingScreen.new()
	_inst._title = title
	tree.root.add_child.call_deferred(_inst)      # (the first map loads from Main._ready: the root is still setting up)
	return _inst


## WorldMap.build's stages (0..1, what is being built).
static func progress(f: float, what := "") -> void:
	if _inst and is_instance_valid(_inst):
		_inst._update(f, what)


## The bar full, the illustration held to its minimum, then faded away.
static func finish(tree: SceneTree) -> void:
	if _inst == null or not is_instance_valid(_inst):
		return
	var s := _inst
	_inst = null
	s._update(1.0, "")
	var left := MIN_SHOWN - (Time.get_ticks_msec() / 1000.0 - s._shown_at)
	if left > 0.0:
		await tree.create_timer(left).timeout
	if not is_instance_valid(s):
		return
	if s._root == null:          # never drawn (freed before its first frame)
		s.queue_free()
		return
	var tw := s.create_tween()
	tw.tween_property(s._root, "modulate:a", 0.0, 0.35)
	await tw.finished
	if is_instance_valid(s):
		s.queue_free()


static func showing() -> bool:
	return _inst != null and is_instance_valid(_inst)


func _init() -> void:
	layer = LAYER
	_shown_at = Time.get_ticks_msec() / 1000.0


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP       # nothing under it is clickable meanwhile
	add_child(_root)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(back)
	# the cover, filling the screen; the logo top right as on the patcher
	var pic := TextureRect.new()
	pic.texture = load(COVER) as Texture2D
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_root.add_child(pic)
	if ResourceLoader.exists(LOGO):
		var logo := TextureRect.new()
		logo.texture = load(LOGO) as Texture2D
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		logo.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		var vp := _root.get_viewport_rect().size
		var lw := vp.x * 0.26
		logo.offset_left = -lw - 24
		logo.offset_right = -24
		logo.offset_top = 18
		logo.offset_bottom = 18 + lw * 0.285
		_root.add_child(logo)
	# the bar along the bottom, as the original draws it over the picture
	var strip := ColorRect.new()
	strip.color = Color(0, 0, 0, 0.55)
	strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	strip.offset_top = -BAR_H - 34          # the bar and the label line, legible over a bright picture
	_root.add_child(strip)
	var track := ColorRect.new()
	track.color = Color(1, 1, 1, 0.12)
	track.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	track.offset_left = 16
	track.offset_right = -16
	track.offset_top = -BAR_H + 9
	track.offset_bottom = -BAR_H + 17
	_root.add_child(track)
	_fill = ColorRect.new()
	_fill.color = BLUE
	_fill.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_fill.offset_left = 16
	_fill.offset_top = -BAR_H + 9
	_fill.offset_bottom = -BAR_H + 17
	_fill.offset_right = 16
	_root.add_child(_fill)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_label.offset_top = -BAR_H - 30
	_label.offset_bottom = -BAR_H - 4
	_label.offset_right = -16
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.add_theme_color_override("font_color", Color(0.95, 0.95, 1.0))
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	_label.add_theme_font_size_override("font_size", 16)
	_root.add_child(_label)
	_update(0.0, "")


func _update(f: float, what: String) -> void:
	_value = clampf(f, 0.0, 1.0)
	if _fill:
		var w: float = _root.get_viewport_rect().size.x - 32.0
		_fill.offset_right = 16.0 + w * _value
	if _label:
		var pct := int(round(_value * 100.0))
		_label.text = "Loading %s  %d%%" % [_title, pct] if what == "" else "Loading %s  (%s)  %d%%" % [_title, what, pct]
