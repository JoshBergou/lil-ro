class_name CinemaFilter
## The cinematic filter (owner 2026-10-25: "add a cinematographic filter to the game, which can be
## toggled on/off via settings. off as default"): a full-screen pass over the 3D view and under
## every window (shaders/cinema_filter.gdshader: split toning, film curve, vignette, grain,
## letterbox). Settings "cinematic" adds or removes it (Settings._apply).

const SHADER := preload("res://shaders/cinema_filter.gdshader")
const NAME := "CinemaFilter"


static func sync(tree: SceneTree, on: bool) -> void:
	if tree == null or tree.root == null:
		return
	var old := tree.root.get_node_or_null(NAME)
	if not on:
		if old:
			old.queue_free()
		return
	if old:
		return
	var layer := CanvasLayer.new()
	layer.name = NAME
	layer.layer = 0                  # over the world and the login backdrop (-1), under the UI (1)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SHADER
	r.material = m
	layer.add_child(r)
	tree.root.add_child.call_deferred(layer)
