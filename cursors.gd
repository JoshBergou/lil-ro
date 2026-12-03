extends Node
## The mouse cursor kit. The picture changes with what is under the pointer: default (UI), walk
## (ground), attack (monster), talk (NPC), pickup (item), target (single-target skill), ground
## (area skill) and rotate (camera). Colour, contrast, shine and size come from Settings (cursor_*).
##
## The pictures are painted ones (owner 2026-11-10: "I want better looking mouse cursor icons now,
## while keeping its current functionalities"; ornate fantasy, the owner's pick): cut out of the
## owner's Canva sheet by tools/art/make_cursors.py into assets/ui/cursors/<state>.png, with each
## one's hotspot in cursors.json. The settings work on them as they did on the old drawn shapes:
## at their defaults a picture shows as painted; the hue slider turns its colours round (gold to
## the chosen colour, the gems staying opposite), saturation and brightness scale them, shine
## lifts the highlights, contrast sets the dark rim's weight, size scales. Without the pictures
## (a checkout without them) the old vector shapes below stand in.

const STATES := ["default", "walk", "attack", "talk", "pickup", "target", "ground", "rotate"]
## Hotspots in the 32x32 design space.
const HOTSPOTS := {"default": Vector2(3, 2), "walk": Vector2(3, 2), "attack": Vector2(3, 3), "talk": Vector2(3, 3),
	"pickup": Vector2(14, 3), "target": Vector2(16, 16), "ground": Vector2(16, 16), "rotate": Vector2(16, 16)}

const SHAPES := {
	"default": """<path d="M3,2 L3,25 L9.5,19 L13.5,28.5 L18,26.5 L14,17.5 L22,17.5 Z" fill="url(#g)" stroke="{dark}" stroke-width="{sw}" stroke-linejoin="round"/>
		<circle cx="7" cy="12" r="2.4" fill="{gem}" stroke="{dark}" stroke-width="0.8"/>""",
	"walk": """<path d="M3,2 L3,25 L9.5,19 L13.5,28.5 L18,26.5 L14,17.5 L22,17.5 Z" fill="url(#g)" stroke="{dark}" stroke-width="{sw}" stroke-linejoin="round"/>
		<ellipse cx="24" cy="24" rx="2.2" ry="3.2" fill="{gem}" stroke="{dark}" stroke-width="0.8"/>
		<ellipse cx="28.5" cy="19.5" rx="2" ry="3" fill="{gem}" stroke="{dark}" stroke-width="0.8"/>""",
	"attack": """<path d="M3,3 L7,3 L21,17 L17,21 L3,7 Z" fill="url(#g)" stroke="{dark}" stroke-width="{sw}" stroke-linejoin="round"/>
		<path d="M15,23 L23,15 L25.5,17.5 L17.5,25.5 Z" fill="{gem}" stroke="{dark}" stroke-width="{sw}"/>
		<path d="M21,23 L23,21 L29,27 L27,29 Z" fill="{grip}" stroke="{dark}" stroke-width="{sw}"/>""",
	"talk": """<path d="M4,4 H27 Q29,4 29,6 V18 Q29,20 27,20 H14 L8,26 L9,20 H6 Q4,20 4,18 V6 Q4,4 6,4 Z" fill="url(#g)" stroke="{dark}" stroke-width="{sw}" stroke-linejoin="round"/>
		<circle cx="11" cy="12" r="1.8" fill="{dark}"/><circle cx="16.5" cy="12" r="1.8" fill="{dark}"/><circle cx="22" cy="12" r="1.8" fill="{dark}"/>""",
	"pickup": """<path d="M9,14 V7 Q9,5 11,5 Q13,5 13,7 V13 V4 Q13,2 15,2 Q17,2 17,4 V13 V5 Q17,3 19,3 Q21,3 21,5 V14 V8 Q21,6 23,6 Q25,6 25,8 V19 Q25,28 17,29 Q10,29 7,22 L4,16 Q3,13 6,13 Q8,13 9,16 Z" fill="url(#g)" stroke="{dark}" stroke-width="{sw}" stroke-linejoin="round"/>""",
	"target": """<circle cx="16" cy="16" r="10" fill="none" stroke="{dark}" stroke-width="{sw2}"/>
		<circle cx="16" cy="16" r="10" fill="none" stroke="{fill}" stroke-width="{sw}"/>
		<path d="M16,2 V9 M16,23 V30 M2,16 H9 M23,16 H30" stroke="{dark}" stroke-width="{sw2}" stroke-linecap="round"/>
		<path d="M16,2 V9 M16,23 V30 M2,16 H9 M23,16 H30" stroke="{fill}" stroke-width="{sw}" stroke-linecap="round"/>
		<circle cx="16" cy="16" r="2" fill="{gem}"/>""",
	"ground": """<ellipse cx="16" cy="22" rx="13" ry="6" fill="none" stroke="{dark}" stroke-width="{sw2}" stroke-dasharray="4 2.5"/>
		<ellipse cx="16" cy="22" rx="13" ry="6" fill="none" stroke="{fill}" stroke-width="{sw}" stroke-dasharray="4 2.5"/>
		<path d="M16,3 V17 M11,12 L16,17 L21,12" fill="none" stroke="{dark}" stroke-width="{sw2}" stroke-linecap="round" stroke-linejoin="round"/>
		<path d="M16,3 V17 M11,12 L16,17 L21,12" fill="none" stroke="{gem}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>""",
	"rotate": """<path d="M6,16 A10,10 0 0 1 24,10 M24,4 V10 H18 M26,16 A10,10 0 0 1 8,22 M8,28 V22 H14" fill="none" stroke="{dark}" stroke-width="{sw2}" stroke-linecap="round" stroke-linejoin="round"/>
		<path d="M6,16 A10,10 0 0 1 24,10 M24,4 V10 H18 M26,16 A10,10 0 0 1 8,22 M8,28 V22 H14" fill="none" stroke="{fill}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"/>""",
}

const ART_DIR := "res://assets/ui/cursors/"
const ART_PX := 36.0           ## a painted cursor's square at size 1 (before the 1.15 the kit always had)
const ART_HUE := 0.08          ## the hue slider's value at which the pictures show as painted (its default)
const ART_SATURATION := 0.75   ## likewise for saturation
const ART_SHINE := 0.6         ## and shine

var _textures: Dictionary = {}
var _hot: Dictionary = {}      ## state -> hotspot in the built texture's pixels
var _state := ""
var _scale := 1.0
var _art: Dictionary = {}      ## state -> Image (RGBA8, the painted picture)
var _art_hot: Dictionary = {}  ## state -> Vector2, 0..1 of the picture
var painted := false           ## the painted pictures are on this machine (all eight found)

## More ways to make the pointer one's own (owner 2026-11-11: "add more cursor options for player
## to customize their mouse cursors"), all in Settings > Cursor:
##   cursor_style      "royal" (Royal: the painted gauntlets), "classic" (Classic: a thick
##                     arrowhead turning on its own axis, after the original client's, with the
##                     other pointers as thick shapes in its white and blue; owner 2026-11-12),
##                     "shapes" (Shapes: the flat drawn shapes the game had first) or "system"
##                     (System: the computer's own arrow; nothing of ours is drawn).
##                     (Until 2026-11-12 these were "painted", "retro", "classic": Settings
##                     renames a saved one once.)
##   cursor_by_action  each action in its own colour, so the pointer tells what a click will do
##                     even at a glance: attack red, talk blue, pick up green, skill target violet,
##                     ground skill teal; pointing, walking and turning keep the chosen colour
##   cursor_outline    the rim: "auto" (the cursor's colour, darkened), "black", "white", "gold"
##   cursor_glow       a soft halo round the pointer (for dark or busy ground)
##   cursor_shadow     a drop shadow under it
##   cursor_opacity    see-through pointers
##   cursor_mirror     flipped left to right (left-handed: the gauntlet points up-right)
## and the colour themes on that page, which set the colour sliders in one click (THEMES).
const STYLES := ["royal", "classic", "shapes", "system"]
const OUTLINES := {"black": Color(0.03, 0.03, 0.05), "white": Color(0.97, 0.97, 0.97), "gold": Color(0.96, 0.78, 0.3)}
## The colour an action's pointer turns to (a hue; the painted gold sits at ART_GOLD).
const ACTION_HUES := {"attack": 0.0, "talk": 0.6, "pickup": 0.36, "target": 0.78, "ground": 0.5}
const ART_GOLD := 0.11
## The colour themes: [name, hue, saturation, brightness, shine]. The hue is the colour the
## pointer itself takes, whatever the style (-1: the style's own colour). Owner 2026-11-12: "the
## new cursor color presets only cater to painted preset, it shall match the other pointers
## accordingly": the hue slider means something else on each style (it turns Royal's painted gold,
## turns Classic's sky blue, and is the Shapes' colour outright), so a theme works out the slider
## from the style in use (NATURAL: each style's own colour, which the slider's default shows), and
## is worked out again when the style changes while it is on. Moving a colour slider by hand ends
## the theme (cursor_theme "").
const THEMES := [["Original", -1.0, 0.75, 1.0, 0.6], ["Gold", 0.11, 0.75, 1.0, 0.6], ["Silver", -1.0, 0.06, 1.0, 0.75],
	["Ruby", 0.0, 0.85, 1.0, 0.6], ["Emerald", 0.36, 0.8, 1.0, 0.6], ["Sapphire", 0.6, 0.85, 1.0, 0.6],
	["Amethyst", 0.78, 0.8, 1.0, 0.6], ["Rose", 0.93, 0.6, 1.0, 0.7], ["Obsidian", -1.0, 0.12, 0.45, 0.3]]
const NATURAL := {"royal": 0.11, "classic": 0.585, "shapes": 0.08}
const COLOUR_KEYS := ["cursor_hue", "cursor_saturation", "cursor_brightness", "cursor_shine"]
static var _theming := false


## Sets the colour sliders to a theme's for the style in use, and remembers the theme.
static func apply_theme(theme_name: String) -> void:
	for t in THEMES:
		if String(t[0]) == theme_name:
			var style := String(Settings.get_value("cursor_style"))
			var own := float(NATURAL.get(style, ART_GOLD))
			_theming = true
			Settings.set_value("cursor_hue", ART_HUE if float(t[1]) < 0.0 else snappedf(fposmod(float(t[1]) - own + ART_HUE, 1.0), 0.001))
			# (Classic is white running to its colour: a named colour needs it a little deeper to read)
			Settings.set_value("cursor_saturation", minf(1.0, float(t[2]) * 1.3) if style == "classic" and float(t[1]) >= 0.0 else float(t[2]))
			Settings.set_value("cursor_brightness", float(t[3]))
			Settings.set_value("cursor_shine", float(t[4]))
			_theming = false
			Settings.set_value("cursor_theme", theme_name)
			return


## The pointer's own colour as the sliders stand, as a hue (the theme buttons' test: what colour is it?).
static func main_hue() -> float:
	var style := String(Settings.get_value("cursor_style"))
	return fposmod(float(NATURAL.get(style, ART_GOLD)) + float(Settings.get_value("cursor_hue")) - ART_HUE, 1.0)


func _on_setting(key: String) -> void:
	if _theming:
		return
	if key == "cursor_style" and String(Settings.get_value("cursor_theme")) != "":
		apply_theme(String(Settings.get_value("cursor_theme")))          # the same colour on the new style
	elif key in COLOUR_KEYS and String(Settings.get_value("cursor_theme")) != "":
		Settings.set_value("cursor_theme", "")                           # a colour of the player's own now


func _ready() -> void:
	rebuild.call_deferred()
	Settings.changed.connect(_on_setting)


func _load_art() -> void:
	_art.clear()
	_art_hot.clear()
	var spots := {}
	if FileAccess.file_exists(ART_DIR + "cursors.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string(ART_DIR + "cursors.json"))
		spots = d.get("hotspots", {}) if d is Dictionary else {}
	for state in STATES:
		var path: String = ART_DIR + state + ".png"
		if not ResourceLoader.exists(path) or not spots.has(state):
			_art.clear()
			break
		var img: Image = (load(path) as Texture2D).get_image()
		if img == null:
			_art.clear()
			break
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		_art[state] = img
		_art_hot[state] = Vector2(float(spots[state][0]), float(spots[state][1]))
	painted = _art.size() == STATES.size()


func rebuild() -> void:
	if not is_inside_tree():
		return
	var s := Settings
	_scale = clampf(float(s.get_value("cursor_size")), 0.6, 2.0) * 1.15
	if _art.is_empty() and not painted:
		_load_art()
	var style := String(s.get_value("cursor_style"))
	if style == "system":            # the computer's own pointer
		_textures.clear()
		_hot.clear()
		_frames.clear()
		_state = ""
		set_process(false)
		Input.set_custom_mouse_cursor(null)
		return
	_frames.clear()
	if style == "classic":
		_build_classic()
	elif painted and style != "shapes":
		_build_painted()
	else:
		_build_vector()
	for state in STATES:
		if _frames.has(state):             # a pointer that moves: every frame the same way
			var out: Array = []
			var spot: Vector2 = _hot.get(state, Vector2.ZERO)
			for tex in _frames[state]:
				var made := _decorate((tex as ImageTexture).get_image(), _hot.get(state, Vector2.ZERO), state)
				out.append(made[0] if made[0] != null else tex)
				spot = made[1]
			_frames[state] = out
			_textures[state] = out[0]
			_hot[state] = spot
		elif _textures.has(state):
			var done := _decorate((_textures[state] as ImageTexture).get_image(), _hot.get(state, Vector2.ZERO), state)
			if done[0] != null:
				_textures[state] = done[0]
				_hot[state] = done[1]
	set_process(not _frames.is_empty())
	var current := _state
	_state = ""
	set_state(current if current != "" else "default")


## The painted pictures at the size and with the colours the settings ask for.
func _build_painted() -> void:
	var s := Settings
	var hue := float(s.get_value("cursor_hue"))
	var turn := hue - ART_HUE
	var sat := float(s.get_value("cursor_saturation")) / ART_SATURATION
	var bright := clampf(float(s.get_value("cursor_brightness")), 0.2, 1.0)
	var contrast := float(s.get_value("cursor_contrast"))
	var shine := clampf(float(s.get_value("cursor_shine")), 0.0, 1.0) - ART_SHINE
	var recolour := absf(turn) > 0.004 or absf(sat - 1.0) > 0.01 or bright < 0.995 or absf(shine) > 0.01
	# the dark rim that keeps a cursor readable on any ground: the old shapes' outline, its weight
	# and darkness from the contrast slider, tinted by the cursor's own colour
	var base := Color.from_hsv(hue, float(s.get_value("cursor_saturation")), bright)
	var by_action := bool(s.get_value("cursor_by_action"))
	var rim_px := clampf(0.95 * contrast * _scale / 1.15, 0.0, 4.0)
	var reach := int(ceil(rim_px))
	var px := maxi(8, int(round(ART_PX * _scale)))
	var side := px + 2 * (reach + 1)
	for state in STATES:
		# (an action's own colour: the whole picture turned until its gold is that colour)
		var acts := by_action and ACTION_HUES.has(state)
		var turn_s := float(ACTION_HUES[state]) - ART_GOLD if acts else turn
		var recolour_s := recolour or acts
		var rim := _rim_colour(Color.from_hsv(float(ACTION_HUES[state]), 0.8, bright) if acts else base, contrast)
		var img: Image = (_art[state] as Image).duplicate()
		img.resize(px, px, Image.INTERPOLATE_LANCZOS)
		var src := img.get_data()
		var out := PackedByteArray()
		out.resize(side * side * 4)
		var alpha := PackedByteArray()          # the picture's alpha on the padded square
		alpha.resize(side * side)
		var off := reach + 1
		for y in px:
			for x in px:
				var i := (y * px + x) * 4
				var a := src[i + 3]
				if a == 0:
					continue
				var o := ((y + off) * side + x + off)
				alpha[o] = a
				var r := src[i]
				var g := src[i + 1]
				var b := src[i + 2]
				if recolour_s:
					var c := Color8(r, g, b)
					var v := c.v
					var sv := c.s
					var hl := smoothstep(0.5, 0.95, v)          # the highlights: shine lifts or dulls them
					v = clampf((v + shine * 0.45 * hl) * bright, 0.0, 1.0)
					sv = clampf(sv * sat * (1.0 - maxf(shine, 0.0) * 0.5 * hl), 0.0, 1.0)
					c = Color.from_hsv(fposmod(c.h + turn_s, 1.0), sv, v)
					r = c.r8
					g = c.g8
					b = c.b8
				out[o * 4] = r
				out[o * 4 + 1] = g
				out[o * 4 + 2] = b
				out[o * 4 + 3] = a
		if reach > 0:
			# the rim: the alpha spread by rim_px (rows, then columns), under the picture
			var row := PackedByteArray()
			row.resize(side * side)
			for y in side:
				for x in side:
					var m := 0
					for k in range(maxi(0, x - reach), mini(side, x + reach + 1)):
						m = maxi(m, alpha[y * side + k])
					row[y * side + x] = m
			var soft := clampf(rim_px - float(reach - 1), 0.0, 1.0)      # a part pixel of rim: fainter
			for y in side:
				for x in side:
					var m := 0
					for k in range(maxi(0, y - reach), mini(side, y + reach + 1)):
						m = maxi(m, row[k * side + x])
					if m == 0:
						continue
					var o := y * side + x
					var a := alpha[o]
					if a >= 250:
						continue
					var near := 0                    # is the picture right next to this pixel?
					for dy in range(-1, 2):
						for dx in range(-1, 2):
							var q := o + dy * side + dx
							if q >= 0 and q < side * side:
								near = maxi(near, alpha[q])
					var ra := float(m) / 255.0 * 0.92 * (1.0 if near > 0 or reach == 1 else soft)
					var fa := float(a) / 255.0
					var oa := fa + ra * (1.0 - fa)
					if oa <= 0.0:
						continue
					out[o * 4] = int((float(out[o * 4]) * fa + rim.r8 * ra * (1.0 - fa)) / oa)
					out[o * 4 + 1] = int((float(out[o * 4 + 1]) * fa + rim.g8 * ra * (1.0 - fa)) / oa)
					out[o * 4 + 2] = int((float(out[o * 4 + 2]) * fa + rim.b8 * ra * (1.0 - fa)) / oa)
					out[o * 4 + 3] = int(oa * 255.0)
		_textures[state] = ImageTexture.create_from_image(Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, out))
		_hot[state] = ((_art_hot[state] as Vector2) * px + Vector2(off, off)).floor()


## The rim under a cursor: the outline setting's colour, or the cursor's own colour darkened by the
## contrast slider.
func _rim_colour(base: Color, contrast: float) -> Color:
	var o := String(Settings.get_value("cursor_outline"))
	return OUTLINES[o] if OUTLINES.has(o) else base.darkened(clampf(0.72 + 0.2 * (contrast - 1.0), 0.3, 0.97))


## The glow, the shadow, the opacity and the mirror, on a built cursor: [ImageTexture, hotspot]
## ([null, hotspot] when none of them is on).
func _decorate(img: Image, hot: Vector2, state: String) -> Array:
	var s := Settings
	var glow := clampf(float(s.get_value("cursor_glow")), 0.0, 1.0)
	var shadow := clampf(float(s.get_value("cursor_shadow")), 0.0, 1.0)
	var opacity := clampf(float(s.get_value("cursor_opacity")), 0.25, 1.0)
	var mirror := bool(s.get_value("cursor_mirror"))
	if img == null or (glow <= 0.01 and shadow <= 0.01 and opacity >= 0.995 and not mirror):
		return [null, hot]             # nothing to add: the cursor as built
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var gr := int(ceil(glow * 5.0 * _scale)) if glow > 0.01 else 0                  # the halo's reach
	var so := Vector2i(roundi(2.0 * _scale), roundi(3.0 * _scale)) if shadow > 0.01 else Vector2i.ZERO
	var sr := int(ceil(1.6 * _scale)) if shadow > 0.01 else 0
	var pad := maxi(gr * 2, maxi(so.x, so.y) + sr * 2) + 1 if (gr > 0 or sr > 0) else 0
	var bw := w + 2 * pad
	var bh := h + 2 * pad
	var src := img.get_data()
	var a := PackedFloat32Array()
	a.resize(bw * bh)
	for y in h:
		for x in w:
			a[(y + pad) * bw + x + pad] = float(src[(y * w + x) * 4 + 3]) / 255.0
	var halo: PackedFloat32Array = _blur(_blur(a, bw, bh, gr), bw, bh, gr) if gr > 0 else PackedFloat32Array()
	var dark: PackedFloat32Array = _blur(_blur(a, bw, bh, sr), bw, bh, sr) if sr > 0 else PackedFloat32Array()
	# the halo in the cursor's own colour, lifted toward white (an action's colour when each has one)
	var hue := main_hue()
	if bool(s.get_value("cursor_by_action")) and ACTION_HUES.has(state):
		hue = float(ACTION_HUES[state])
	var gc := Color.from_hsv(fposmod(hue, 1.0), minf(float(s.get_value("cursor_saturation")), 0.75), 1.0).lerp(Color.WHITE, 0.35)
	if String(s.get_value("cursor_style")) == "classic":     # the white and blue set glows in its own sky blue
		gc = (_classic_colours(state).mid as Color).lerp(Color.WHITE, 0.25)
	var out := PackedByteArray()
	out.resize(bw * bh * 4)
	for y in bh:
		for x in bw:
			var o := y * bw + x
			var cr := 0.0
			var cg := 0.0
			var cb := 0.0
			var ca := 0.0
			if sr > 0:              # the shadow, cast down and to the right
				var sx := x - so.x
				var sy := y - so.y
				if sx >= 0 and sy >= 0:
					ca = dark[sy * bw + sx] * 0.7 * shadow
			if gr > 0:              # the halo over it
				var ga := clampf(halo[o] * 2.4, 0.0, 1.0) * (0.35 + 0.6 * glow)
				var na := ga + ca * (1.0 - ga)
				if na > 0.0:
					cr = (gc.r * ga + cr * ca * (1.0 - ga)) / na
					cg = (gc.g * ga + cg * ca * (1.0 - ga)) / na
					cb = (gc.b * ga + cb * ca * (1.0 - ga)) / na
				ca = na
			var px := x - pad
			var py := y - pad
			if px >= 0 and py >= 0 and px < w and py < h:      # the cursor itself on top
				var i := (py * w + px) * 4
				var fa := float(src[i + 3]) / 255.0
				if fa > 0.0:
					var na := fa + ca * (1.0 - fa)
					cr = (float(src[i]) / 255.0 * fa + cr * ca * (1.0 - fa)) / na
					cg = (float(src[i + 1]) / 255.0 * fa + cg * ca * (1.0 - fa)) / na
					cb = (float(src[i + 2]) / 255.0 * fa + cb * ca * (1.0 - fa)) / na
					ca = na
			out[o * 4] = int(clampf(cr, 0.0, 1.0) * 255.0)
			out[o * 4 + 1] = int(clampf(cg, 0.0, 1.0) * 255.0)
			out[o * 4 + 2] = int(clampf(cb, 0.0, 1.0) * 255.0)
			out[o * 4 + 3] = int(clampf(ca * opacity, 0.0, 1.0) * 255.0)
	var res := Image.create_from_data(bw, bh, false, Image.FORMAT_RGBA8, out)
	var spot := hot + Vector2(pad, pad)
	if mirror:
		res.flip_x()
		spot.x = float(bw - 1) - spot.x
	return [ImageTexture.create_from_image(res), spot]


## A box blur of a plane of values (radius r pixels; 0: the plane itself).
static func _blur(a: PackedFloat32Array, w: int, h: int, r: int) -> PackedFloat32Array:
	if r <= 0:
		return a
	var n := float(2 * r + 1)
	var tmp := PackedFloat32Array()
	tmp.resize(w * h)
	for y in h:
		var sum := 0.0
		for x in range(-r, r + 1):
			if x >= 0 and x < w:
				sum += a[y * w + x]
		for x in w:
			tmp[y * w + x] = sum / n
			var add := x + r + 1
			var drop := x - r
			if add < w:
				sum += a[y * w + add]
			if drop >= 0:
				sum -= a[y * w + drop]
	var out := PackedFloat32Array()
	out.resize(w * h)
	for x in w:
		var sum := 0.0
		for y in range(-r, r + 1):
			if y >= 0 and y < h:
				sum += tmp[y * w + x]
		for y in h:
			out[y * w + x] = sum / n
			var add := y + r + 1
			var drop := y - r
			if add < h:
				sum += tmp[add * w + x]
			if drop >= 0:
				sum -= tmp[drop * w + x]
	return out


## The old drawn shapes (Settings > Cursor > Style: Classic; also a project without the pictures).
func _build_vector() -> void:
	var s := Settings
	var bright := clampf(float(s.get_value("cursor_brightness")), 0.2, 1.0)
	var contrast := float(s.get_value("cursor_contrast"))
	var shine := clampf(float(s.get_value("cursor_shine")), 0.0, 1.0)
	var by_action := bool(s.get_value("cursor_by_action"))
	for state in STATES:
		# (the painted set's slider default, 0.08, is its gold; the shapes take the hue as it is)
		var hue := float(ACTION_HUES[state]) if by_action and ACTION_HUES.has(state) else float(s.get_value("cursor_hue"))
		var base := Color.from_hsv(hue, float(s.get_value("cursor_saturation")), bright)
		var dark: Color = OUTLINES.get(String(s.get_value("cursor_outline")), base.darkened(clampf(0.55 + 0.25 * (contrast - 1.0), 0.2, 0.95)))
		var gem := Color.from_hsv(fmod(hue + 0.5, 1.0), 0.6, 1.0)
		var grip := base.darkened(0.35)
		var body: String = SHAPES[state]
		body = body.replace("{dark}", "#" + dark.to_html(false)).replace("{fill}", "#" + base.to_html(false))
		body = body.replace("{gem}", "#" + gem.to_html(false)).replace("{grip}", "#" + grip.to_html(false))
		body = body.replace("{sw2}", "%.2f" % (3.4 * contrast)).replace("{sw}", "%.2f" % (1.3 * contrast))
		var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">
			<defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
			<stop offset="0" stop-color="#%s"/><stop offset="0.45" stop-color="#%s"/><stop offset="1" stop-color="#%s"/>
			</linearGradient></defs>%s</svg>""" % [base.lerp(Color.WHITE, shine * 0.85).to_html(false), base.to_html(false), base.darkened(0.25).to_html(false), body]
		var img := Image.new()
		if img.load_svg_from_string(svg, _scale) == OK:
			_textures[state] = ImageTexture.create_from_image(img)
			_hot[state] = (HOTSPOTS[state] as Vector2) * _scale


func set_state(state: String) -> void:
	if state == _state or not _textures.has(state):
		return
	_state = state
	_frame_i = -1
	Input.set_custom_mouse_cursor(frame_now(state), Input.CURSOR_ARROW, _hot.get(state, Vector2.ZERO))


# ------------------------------------------------------------------ pointers that move

const FPS := 14.0                  ## frames a second of a moving pointer
const SPIN_FRAMES := 16            ## the arrow's half turn (its two faces are alike, so it loops)
var _frames: Dictionary = {}       ## state -> [ImageTexture...] for the pointers that move
var _anim_t := 0.0
var _frame_i := -1


func _process(delta: float) -> void:
	_anim_t += delta
	var fr: Array = _frames.get(_state, [])
	if fr.size() < 2:
		return
	var i := int(_anim_t * FPS) % fr.size()
	if i != _frame_i:
		_frame_i = i
		Input.set_custom_mouse_cursor(fr[i], Input.CURSOR_ARROW, _hot.get(_state, Vector2.ZERO))


## A state's frames (one picture for a pointer that does not move).
func frames(state: String) -> Array:
	return _frames.get(state, [_textures[state]] if _textures.has(state) else [])


## The picture a state shows at this moment.
func frame_now(state: String) -> Texture2D:
	var fr: Array = _frames.get(state, [])
	return fr[int(_anim_t * FPS) % fr.size()] if not fr.is_empty() else _textures.get(state)


## The old-school set (Settings > Cursor > Style: Spinning arrow), after the look of the original
## client's pointer and dressed up (owner 2026-11-12: "make it look kinda like the original RO
## arrow but prettier"; then: only the triangular tip, no shaft): a thick arrowhead in glossy white
## and sky blue with a navy outline, turning about its own length. Each frame is that solid turned a step further and drawn face by face:
## the flat face that looks at the viewer with a light running from its upper left to a blue lower
## right and a paler raised middle inside a darker rim (a bevel), the edge faces that look at the
## viewer in deeper blues, each lit by how it faces the light; the tip never leaves the hotspot.
## Half a turn is enough: the back face is the front's twin. The colour sliders turn and deepen
## the blue; "a colour for each action" gives each pointer its own. The other pointers are the
## classic shapes in the same white and blue, a deep blue copy under each for depth, with gold for
## their small parts; the skill target's ring turns.
const ARROW_TIP := Vector2(3.5, 2.5)
const ARROW_TILT := 36.0           ## degrees the arrow leans from upright (tip up-left)
## The flat shape, [along, across] from the tip, one side (the other mirrors it; a point on the
## middle line stands once). Owner 2026-11-12: "I don't want that long ass leg to the cursor. I only
## want the triangular pointed tip, like in the original game": the head alone, no shaft: its
## barb's point, and the back's middle drawn in a little.
const ARROW_SHAPE := [Vector2(22.5, 10.8), Vector2(18.6, 0.0)]
const ARROW_DEPTH := 6.0           ## how thick the arrow is
const ARROW_BEVEL := 1.4           ## how far in from the outline the raised middle begins


func _classic_colours(state: String) -> Dictionary:
	var s := Settings
	var bright := clampf(float(s.get_value("cursor_brightness")), 0.2, 1.0)
	var sat_k := float(s.get_value("cursor_saturation")) / ART_SATURATION
	var shine := clampf(float(s.get_value("cursor_shine")), 0.0, 1.0) / ART_SHINE
	var acts := bool(s.get_value("cursor_by_action")) and ACTION_HUES.has(state)
	# (at the sliders' defaults: sky blue, hue 0.585; an action's colour runs deeper)
	var hue := float(ACTION_HUES[state]) if acts else fposmod(float(NATURAL.classic) + float(s.get_value("cursor_hue")) - ART_HUE, 1.0)
	var deep := 1.45 if acts else 1.0
	var hsv := func(h: float, sat: float, val: float) -> Color:
		return Color.from_hsv(fposmod(h, 1.0), clampf(sat * sat_k * deep, 0.0, 1.0), clampf(val * bright, 0.0, 1.0))
	return {"hi": hsv.call(hue, 0.02, 1.0).lerp(Color.WHITE, clampf(0.5 * shine, 0.0, 1.0) * bright),
		"mid": hsv.call(hue, 0.2, 1.0), "low": hsv.call(hue, 0.5, 0.95),
		"side_hi": hsv.call(hue + 0.01, 0.62, 0.84), "side_lo": hsv.call(hue + 0.03, 0.78, 0.5),
		"line": OUTLINES.get(String(s.get_value("cursor_outline")), Color.from_hsv(fposmod(hue + 0.04, 1.0), clampf(0.75 * sat_k, 0.0, 1.0), 0.17)),
		"gem": Color.from_hsv(fposmod(hue + 0.52, 1.0), 0.68, 1.0)}


## The arrow turned `theta` about its own length, as SVG shapes (34 x 34 design space).
func _classic_arrow(theta: float, col: Dictionary, sw: float) -> String:
	var tilt := deg_to_rad(ARROW_TILT)
	var along := Vector2(sin(tilt), cos(tilt))              # from the tip to the tail, on screen
	var across := Vector2(along.y, -along.x)
	var shape: Array = [Vector2.ZERO]
	for pt in ARROW_SHAPE:
		shape.append(pt)
	for i in range(ARROW_SHAPE.size() - 1, -1, -1):
		if ARROW_SHAPE[i].y > 0.01:
			shape.append(Vector2(ARROW_SHAPE[i].x, -ARROW_SHAPE[i].y))
	var c := cos(theta)
	var sn := sin(theta)
	var half := ARROW_DEPTH * 0.5
	var at := func(pt: Vector2, face: float) -> Vector2:     # a corner of the solid on the screen
		return ARROW_TIP + along * pt.x + across * (pt.y * c - face * half * sn)
	var light := Vector3(-0.5, -0.55, 0.67).normalized()
	var lit_of := func(n_along: float, n_across: float, n_out: float) -> float:
		var n2 := along * n_along + across * n_across
		return clampf(0.1 + 1.0 * maxf(n2.x * light.x + n2.y * light.y + n_out * light.z, 0.0), 0.0, 1.0)
	var hex := func(cc: Color) -> String: return "#" + cc.to_html(false)
	var pts_of := func(pts: Array) -> String: return " ".join(pts.map(func(q): return "%.2f,%.2f" % [q.x, q.y]))
	var line := String(hex.call(col.line))
	var out := ""
	# the edge faces that look at the viewer (the shape runs clockwise in [along, across])
	for i in shape.size():
		var a: Vector2 = shape[i]
		var b: Vector2 = shape[(i + 1) % shape.size()]
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)                         # outward, in the shape's own plane
		var facing := n.y * sn                               # how much of it looks out of the screen
		if facing > 0.02:
			var k: float = lit_of.call(n.x, n.y * c, facing)
			out += "<polygon points=\"%s\" fill=\"%s\" stroke=\"%s\" stroke-width=\"%.2f\" stroke-linejoin=\"round\"/>" % [
				pts_of.call([at.call(a, 1.0), at.call(b, 1.0), at.call(b, -1.0), at.call(a, -1.0)]),
				hex.call((col.side_lo as Color).lerp(col.side_hi as Color, k)), line, sw]
	# the flat face that looks at the viewer: lit from the upper left, a paler raised middle
	if absf(c) > 0.02:
		var face := 1.0 if c > 0.0 else -1.0
		var cap: Array = shape.map(func(pt): return at.call(pt, face))
		var k: float = lit_of.call(0.0, -sn * face, absf(c))
		var lo := Vector2(1e9, 1e9)
		var hi := Vector2(-1e9, -1e9)
		for q in cap:
			lo = lo.min(q)
			hi = hi.max(q)
		var defs := "<defs><linearGradient id=\"c\" gradientUnits=\"userSpaceOnUse\" x1=\"%.2f\" y1=\"%.2f\" x2=\"%.2f\" y2=\"%.2f\"><stop offset=\"0\" stop-color=\"%s\"/><stop offset=\"0.5\" stop-color=\"%s\"/><stop offset=\"1\" stop-color=\"%s\"/></linearGradient>" % [
			lo.x, lo.y, hi.x, hi.y, hex.call((col.low as Color).lerp(col.hi as Color, k)), hex.call((col.side_hi as Color).lerp(col.mid as Color, k)), hex.call((col.side_lo as Color).lerp(col.side_hi as Color, k))]
		defs += "<linearGradient id=\"i\" gradientUnits=\"userSpaceOnUse\" x1=\"%.2f\" y1=\"%.2f\" x2=\"%.2f\" y2=\"%.2f\"><stop offset=\"0\" stop-color=\"%s\"/><stop offset=\"0.45\" stop-color=\"%s\"/><stop offset=\"1\" stop-color=\"%s\"/></linearGradient></defs>" % [
			lo.x, lo.y, hi.x, hi.y, hex.call((col.mid as Color).lerp(Color.WHITE, k)), hex.call((col.low as Color).lerp(col.hi as Color, k)), hex.call((col.side_hi as Color).lerp(col.low as Color, k))]
		out += defs + "<polygon points=\"%s\" fill=\"url(#c)\" stroke=\"%s\" stroke-width=\"%.2f\" stroke-linejoin=\"round\"/>" % [pts_of.call(cap), line, sw]
		for inner in Geometry2D.offset_polygon(PackedVector2Array(cap), -ARROW_BEVEL, Geometry2D.JOIN_ROUND):
			if inner.size() >= 3 and not Geometry2D.is_polygon_clockwise(inner) == Geometry2D.is_polygon_clockwise(PackedVector2Array(cap)):
				continue                               # (a hole, not the middle)
			if inner.size() >= 3:
				out += "<polygon points=\"%s\" fill=\"url(#i)\"/>" % pts_of.call(Array(inner))
	return out


func _build_classic() -> void:
	var contrast := float(Settings.get_value("cursor_contrast"))
	var sw := 1.15 * contrast
	var px := 34.0
	var svg := func(body: String) -> ImageTexture:
		var img := Image.new()
		if img.load_svg_from_string("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\" viewBox=\"0 0 %d %d\">%s</svg>" % [int(px), int(px), int(px), int(px), body], _scale) != OK:
			return null
		return ImageTexture.create_from_image(img)
	# the arrow: pointing and walking
	var spin: Array = []
	var col := _classic_colours("default")
	for k in SPIN_FRAMES:
		var tex: ImageTexture = svg.call(_classic_arrow(PI * float(k) / SPIN_FRAMES, col, sw))
		if tex:
			spin.append(tex)
	for state in ["default", "walk"]:
		if not spin.is_empty():
			_frames[state] = spin
			_textures[state] = spin[0]
			_hot[state] = (ARROW_TIP * _scale).floor()
	# the others: the classic shapes in the same white and blue, a deep blue copy under each for depth
	for state in STATES:
		if state in ["default", "walk"]:
			continue
		var cs := _classic_colours(state)
		var hex := func(k: String) -> String: return "#" + (cs[k] as Color).to_html(false)
		var pale := "#" + (cs.hi as Color).lerp(cs.mid as Color, 0.4).to_html(false)
		var top: String = String(SHAPES[state]).replace("{dark}", hex.call("line")).replace("{fill}", pale).replace("{gem}", hex.call("gem")) \
			.replace("{grip}", hex.call("side_hi")).replace("{sw2}", "%.2f" % (3.3 * contrast)).replace("{sw}", "%.2f" % sw)
		var under: String = String(SHAPES[state]).replace("url(#g)", hex.call("side_lo")).replace("{dark}", hex.call("line")).replace("{fill}", hex.call("side_lo")) \
			.replace("{gem}", hex.call("side_lo")).replace("{grip}", hex.call("side_lo")).replace("{sw2}", "%.2f" % (3.3 * contrast)).replace("{sw}", "%.2f" % sw)
		var defs := "<defs><linearGradient id=\"g\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\"><stop offset=\"0\" stop-color=\"%s\"/><stop offset=\"0.5\" stop-color=\"%s\"/><stop offset=\"1\" stop-color=\"%s\"/></linearGradient></defs>" % [
			hex.call("hi"), hex.call("mid"), hex.call("low")]
		var steps := SPIN_FRAMES if state == "target" else 1      # the target's ring turns a quarter and repeats
		var made: Array = []
		for k in steps:
			var turn := "rotate(%.2f 16 16)" % (90.0 * float(k) / steps)
			var tex: ImageTexture = svg.call("%s<g transform=\"translate(1.2 1.6) %s\">%s</g><g transform=\"%s\">%s</g>" % [defs, turn, under, turn, top])
			if tex:
				made.append(tex)
		if made.is_empty():
			continue
		if made.size() > 1:
			_frames[state] = made
		_textures[state] = made[0]
		_hot[state] = ((HOTSPOTS[state] as Vector2) * _scale).floor()


## Where the pointer's own point is on a state's picture, in its pixels (tests, previews).
func hotspot(state: String) -> Vector2:
	return _hot.get(state, Vector2.ZERO)


func texture(state: String) -> Texture2D:
	return _textures.get(state)


func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)
	_textures.clear()
