class_name LoginCinema
extends Control
## The login and character-select backdrop (owner 2026-10-22: "login screen shall show beautiful
## scenic cuts of main cities, maybe using a warm sunset / moonlight filter"): stills of the main
## cities rendered in the game itself (data/login_cuts.json, autotest section logincuts ->
## assets/ui/login/<id>.png), shown one after another with a slow pan and zoom (the Ken Burns
## move), a crossfade, a soft vignette and the city's name. Stills, not a live map: switching
## cities never stalls the screen while someone types.

const HOLD := 9.0          ## seconds per cut
const FADE := 2.4          ## the cross-dissolve

var _cuts: Array = []
var _title: Label
var _subtitle: Label
var _i := -1
var _t := 0.0


## The cut's mood on a map's environment (also used to render the stills): warm sunset or cool
## moonlight tone curves, a touch more saturation and glow.
static func grade(map: Node, mood: String) -> void:
	var we: WorldEnvironment = null
	for c in map.find_children("*", "WorldEnvironment", true, false):
		we = c
	if we == null or we.environment == null:
		return
	var env := we.environment
	var g := Gradient.new()
	if mood == "anime":
		# the RO anime's afternoons: lifted violet-blue shadows, clean pastel mids, warm cream lights
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(0.1, 0.1, 0.2), Color(0.56, 0.54, 0.6), Color(1.0, 0.97, 0.9)])
	elif mood == "sunset":
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(0.1, 0.04, 0.12), Color(0.62, 0.43, 0.36), Color(1.0, 0.94, 0.82)])
	else:
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(0.02, 0.04, 0.1), Color(0.36, 0.45, 0.66), Color(0.88, 0.93, 1.0)])
	var tex := GradientTexture1D.new()
	tex.gradient = g
	env.adjustment_enabled = true
	env.adjustment_color_correction = tex
	env.adjustment_saturation = {"sunset": 1.18, "anime": 1.28}.get(mood, 1.05)
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.12


## The two stills drawn by one shader (owner 2026-10-23: "login screen's background images are
## shaking, smoothen them up and add crossed dissolution transitions"): each still's pan and zoom is
## a UV transform in floats (no control resized each frame, so no snapping to whole pixels), and
## the next still dissolves over the last while both keep moving.
const SHADER := """
shader_type canvas_item;
uniform sampler2D tex_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_b : filter_linear_mipmap, repeat_disable;
uniform vec4 xf_a = vec4(1.0, 1.0, 0.0, 0.0);   // UV scale x / y, offset x / y
uniform vec4 xf_b = vec4(1.0, 1.0, 0.0, 0.0);
uniform float mix_b = 0.0;
void fragment() {
	vec2 ua = vec2(0.5) + (UV - vec2(0.5)) * xf_a.xy + xf_a.zw;
	vec2 ub = vec2(0.5) + (UV - vec2(0.5)) * xf_b.xy + xf_b.zw;
	vec3 a = texture(tex_a, ua).rgb;
	vec3 b = texture(tex_b, ub).rgb;
	float m = smoothstep(0.0, 1.0, mix_b);
	COLOR = vec4(mix(a, b, m), 1.0);
}
"""

var _screen: ColorRect
var _mat: ShaderMaterial
var _slot := [{}, {}]          ## a / b: {"tex", "t0", "dir"}
var _on_b := false            ## which slot the current still is in
var _mix := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/login_cuts.json")) if FileAccess.file_exists("res://data/login_cuts.json") else null
	for c in (d.get("cuts", []) if d is Dictionary else []):
		var path := "res://assets/ui/login/%s.png" % c.id
		if ResourceLoader.exists(path) or FileAccess.file_exists(path):
			_cuts.append(c)
	_screen = ColorRect.new()
	_screen.color = Color(0.02, 0.02, 0.05)
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = SHADER
	_screen.material = _mat
	add_child(_screen)
	# the vignette: the corners fall away to near black, the city glows in the middle
	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec2 d = UV - vec2(0.5);\n\tfloat v = smoothstep(0.28, 0.85, length(d * vec2(1.25, 1.0)));\n\tCOLOR = vec4(0.0, 0.0, 0.02, v * 0.78);\n}\n"
	vig.material = sm
	add_child(vig)
	var cap := VBoxContainer.new()
	cap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cap.position = Vector2(48, -130)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cap)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 34)
	_title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.85))
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_title.add_theme_constant_override("outline_size", 6)
	cap.add_child(_title)
	_subtitle = Label.new()
	_subtitle.add_theme_font_size_override("font_size", 16)
	_subtitle.add_theme_color_override("font_color", Color(0.9, 0.86, 0.78, 0.9))
	_subtitle.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_subtitle.add_theme_constant_override("outline_size", 4)
	cap.add_child(_subtitle)
	_cuts.shuffle()
	_next()
	_mix = 1.0 if _on_b else 0.0           # the first still is simply there


## The next still dissolves in over the last one, each on its own slow move.
func _next() -> void:
	if _cuts.is_empty():
		return
	_i = (_i + 1) % _cuts.size()
	var c: Dictionary = _cuts[_i]
	_on_b = not _on_b
	var now := Time.get_ticks_msec() / 1000.0
	_slot[1 if _on_b else 0] = {"tex": load("res://assets/ui/login/%s.png" % c.id), "t0": now, "dir": 1.0 if _i % 2 == 0 else -1.0}
	_mat.set_shader_parameter("tex_b" if _on_b else "tex_a", _slot[1 if _on_b else 0].tex)
	_t = 0.0
	_title.text = String(c.get("title", ""))
	_subtitle.text = String(c.get("subtitle", ""))
	_title.modulate.a = 0.0
	_subtitle.modulate.a = 0.0
	var tc := create_tween()
	tc.tween_interval(FADE * 0.6)
	tc.tween_property(_title, "modulate:a", 1.0, 1.2)
	tc.parallel().tween_property(_subtitle, "modulate:a", 1.0, 1.6)
	tc.tween_interval(HOLD - FADE * 2.0 - 1.2)
	tc.tween_property(_title, "modulate:a", 0.0, 0.8)
	tc.parallel().tween_property(_subtitle, "modulate:a", 0.0, 0.8)


## The Ken Burns move of one still at `now`: a slow push in, drifting sideways (alternate stills the
## other way), as a UV transform that keeps the screen covered.
func _xf(slot: Dictionary, now: float) -> Vector4:
	if slot.is_empty() or slot.tex == null:
		return Vector4(1, 1, 0, 0)
	var k := clampf((now - float(slot.t0)) / (HOLD + FADE * 2.0), 0.0, 1.0)
	var z := lerpf(1.04, 1.14, k)
	var tex: Texture2D = slot.tex
	var ia := float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
	var sa := size.x / maxf(1.0, size.y)
	var sx := 1.0
	var sy := 1.0
	if ia > sa:
		sx = sa / ia                         # wider than the screen: show its middle
	else:
		sy = ia / sa
	sx /= z
	sy /= z
	var room := (1.0 - sx) * 0.5             # how far it can drift and still cover the screen
	var drift := float(slot.dir) * lerpf(-0.6, 0.6, k) * room
	return Vector4(sx, sy, drift, 0.0)


func _process(delta: float) -> void:
	if _mat == null or _cuts.is_empty():
		return
	_t += delta
	var now := Time.get_ticks_msec() / 1000.0
	_mat.set_shader_parameter("xf_a", _xf(_slot[0], now))
	_mat.set_shader_parameter("xf_b", _xf(_slot[1], now))
	_mix = move_toward(_mix, 1.0 if _on_b else 0.0, delta / FADE)
	_mat.set_shader_parameter("mix_b", _mix)
	if _t >= HOLD:
		_next()
