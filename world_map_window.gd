class_name WorldMapWindow
extends GameWindow
## The world map (Ctrl+`; owner 2026-11-17: "allow player to view the world map, like its allowed in
## original RO, and that should be a way to activate navigation by clicking on specific maps as
## well"). Every field and town this game has, where RO's client places them, and the dungeons'
## markers (data/maps/worldview.json, tools/import_worldview.py), over our own painted map (owner
## 2026-11-17: "take that map as inspiration and create ours with canva, also adding a switch button
## to the cosmic dimension"; assets/ui/worldmap/). A click on a field or a town starts navigation to
## it, on a dungeon marker offers its floors. Where you are glows; the towns you have found are framed.
## Hovering a place shows its card (owner 2026-11-17: "show the maps informations when hovering above
## with mouse on world map"): name, kind and levels, its monsters, whether the Warper (or the Fissure
## Gate) takes you there yet.
## The cosmic view is the same lands' echoes: every mirrored field and dungeon (cx_<map>), the towns'
## echoes where the towns stand, Cosmopolis where Prontera is.

const DATA := "res://data/maps/worldview.json"
const ART := {"midgard": "res://assets/ui/worldmap/midgard.png", "cosmic": "res://assets/ui/worldmap/cosmic.png"}
const MOBS_SHOWN := 6

var _data: Dictionary = {}
var _views := {}            ## "midgard" / "cosmic": {"maps": {place: rect}, "dungeons": [[x1, y1, x2, y2, lv, floors]]}
var _view := "midgard"
var _canvas: Control
var _image: TextureRect
var _marks: Control
var _tip: Label
var _card: PanelContainer
var _card_box: VBoxContainer
var _tabs := {}             ## view: Button
var _scale := 0.7
var _hover := ""            ## a place (a map id, "e:<town>" a town's echo), or "d<n>" for a dungeon marker
var _floors: PopupMenu
var _floor_ids: Array = []
var _info_cache := {}       ## map: {"type", "mobs": [[id, n, boss]]}
## Cities, roads and the way (owner 2026-11-17: "show where all cities are on the world map
## distinctively and display the links between maps / pathway from where player is to where they
## wanna go"): a house and its name on every town (gold once found), the portals between neighbouring
## maps as dotted roads, and the route (WorldRoute) from where you stand to the place under the
## pointer, or to navigation's goal: gold on foot, dashed violet where an NPC carries you.
## (owner 2026-11-18: no "Roads" box of their own; "Lines & dots" shows or hides them with the rest)
## Zoom and the marks' visibility (owner 2026-11-17: "Allow player to zoom in the world map and to hide
## the lines and dots"): the mouse wheel zooms about the pointer (up to ZOOM_MAX), a drag pans, the
## - / + buttons step; "Lines & dots" off hides the roads, the route and the dungeon pins (the towns,
## the hover and where you are stay).
const ZOOM_MAX := 4.0
const ZOOM_STEP := 1.25
static var show_marks := true
var _marks_box: CheckBox
var _zoom := 1.0
var _pan := Vector2.ZERO           ## where the painting's corner sits in the window, zoomed
var _press_at := Vector2.INF       ## a press on the map: a click unless it turns into a drag
var _dragged := false
var _route_cache := {}      ## target map: legs
var _route_legs: Array = [] ## the legs drawn (route_points: where they sit on the map now)
var _route_to := ""
const ROAD_REACH := 170.0   ## px of the 1280 frame: a link this far apart is a road on the map


func _init() -> void:
	super("World Map", Vector2(940, 812))
	if FileAccess.file_exists(DATA):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_data = d if d is Dictionary else {}
	var size: Array = _data.get("size", [1280, 1024])
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	body.add_child(tabs)
	var group := ButtonGroup.new()
	for v in [["midgard", "Midgard"], ["cosmic", "Cosmic Dimension"]]:
		var b := Button.new()
		b.text = tr(v[1])
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(150, 28)
		b.button_pressed = v[0] == _view
		b.pressed.connect(func(): show_view(String(v[0])))
		tabs.add_child(b)
		_tabs[v[0]] = b
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(gap)
	_marks_box = CheckBox.new()
	_marks_box.text = tr("Lines & dots")
	_marks_box.button_pressed = show_marks
	_marks_box.focus_mode = Control.FOCUS_NONE
	_marks_box.toggled.connect(func(on: bool):
		show_marks = on
		_marks.queue_redraw())
	tabs.add_child(_marks_box)
	for z in [["-", 1.0 / ZOOM_STEP], ["+", ZOOM_STEP]]:
		var zb := Button.new()
		zb.text = String(z[0])
		zb.focus_mode = Control.FOCUS_NONE
		zb.custom_minimum_size = Vector2(30, 28)
		zb.tooltip_text = tr("Zoom (mouse wheel); drag to move the map")
		zb.pressed.connect(func(): zoom_at(_canvas.custom_minimum_size * 0.5, float(z[1])))
		tabs.add_child(zb)
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(float(size[0]), float(size[1])) * _scale
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.clip_contents = true
	body.add_child(_canvas)
	_image = TextureRect.new()
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_SCALE
	_image.size = _canvas.custom_minimum_size
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_image)
	# the marks on their own layer over the painting (a parent draws under its children)
	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.size = _canvas.custom_minimum_size
	_canvas.add_child(_marks)
	_marks.draw.connect(_draw_marks)
	_canvas.gui_input.connect(_on_input)
	_canvas.mouse_exited.connect(func(): _set_hover(""))
	_tip = GameWindow.label("")
	_tip.add_theme_color_override("font_color", Color(1.0, 0.95, 0.75))
	body.add_child(_tip)
	_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.11, 0.94)
	sb.border_color = Color(1.0, 0.85, 0.4, 0.8)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	_card.add_theme_stylebox_override("panel", sb)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.top_level = true
	_card.visible = false
	_card.z_index = 10
	add_child(_card)
	_card_box = VBoxContainer.new()
	_card_box.add_theme_constant_override("separation", 2)
	_card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_box)
	_floors = PopupMenu.new()
	_floors.id_pressed.connect(func(i: int): if i >= 0 and i < _floor_ids.size(): _go(String(_floor_ids[i])))
	add_child(_floors)
	_build_views()
	_load_art()
	if _data.is_empty():
		_tip.text = tr("The world map needs the RO client data (python3 tools/import_worldview.py).")


func open() -> void:
	super.open()
	_route_cache.clear()
	_zoom = 1.0
	_pan = Vector2.ZERO
	_fit_pan()
	_update_route()
	_marks.queue_redraw()
	_hint()


func close() -> void:
	_card.visible = false
	super.close()


func _hint() -> void:
	if _view == "cosmic" and not Warper.cosmic_open():
		_tip.text = tr("The cosmic dimension opens with the New Dimensions quest (the Cosmic Soul, Thanatos Tower).")
	else:
		_tip.text = tr("Click a field or a town to be guided there; a dungeon marker lists its floors. Wheel: zoom, drag: move.")


## Midgard (the client's places) and its echo: the mirrored maps where their lands lie.
func _build_views() -> void:
	var maps: Dictionary = _data.get("maps", {})
	var dl: Array = _data.get("dungeons", [])
	_views["midgard"] = {"maps": maps, "dungeons": dl}
	var cm := {}
	for id in maps:
		var m := String(id)
		if m == "prontera":
			cm["cosmopolis"] = maps[id]
		elif WorldMap.exists("cx_" + m):
			cm["cx_" + m] = maps[id]
		elif WorldMap.is_city(m) and CosmicDimension.world().get("crossings", {}).has(m):
			cm["e:" + m] = maps[id]
	var cd: Array = []
	for d in dl:
		var floors: Array = (d[5] as Array).filter(func(f): return WorldMap.exists("cx_" + String(f))).map(func(f): return "cx_" + String(f))
		if not floors.is_empty():
			cd.append([d[0], d[1], d[2], d[3], d[4], floors])
	_views["cosmic"] = {"maps": cm, "dungeons": cd}


## Our painted maps (Canva); without them, the client's picture (the cosmic one darkened).
func _load_art() -> void:
	var path := String(ART[_view])
	_image.modulate = Color.WHITE
	if not ResourceLoader.exists(path):
		path = String(_data.get("image", ""))
		if _view == "cosmic":
			_image.modulate = Color(0.45, 0.38, 0.75)
	if ResourceLoader.exists(path):
		_image.texture = load(path)
	elif path != "" and FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		_image.texture = ImageTexture.create_from_image(img) if img else null
	else:
		_image.texture = null


func show_view(v: String) -> void:
	if not _views.has(v):
		return
	_view = v
	if _tabs.has(v) and not (_tabs[v] as Button).button_pressed:
		(_tabs[v] as Button).button_pressed = true
	_set_hover("")
	_update_route()
	_load_art()
	_hint()
	_marks.queue_redraw()


func _places() -> Dictionary:
	return _views.get(_view, {}).get("maps", {})


func _dungeons() -> Array:
	return _views.get(_view, {}).get("dungeons", [])


func _rect(r: Array) -> Rect2:
	var k := _scale * _zoom
	return Rect2(Vector2(float(r[0]), float(r[1])) * k + _pan, Vector2(float(r[2]) - float(r[0]), float(r[3]) - float(r[1])) * k)


## Zoom by `factor` about `at` (a point of the window's map), the painting kept covering the window.
func zoom_at(at: Vector2, factor: float) -> void:
	var z := clampf(_zoom * factor, 1.0, ZOOM_MAX)
	if is_equal_approx(z, _zoom):
		return
	_pan = at - (at - _pan) * (z / _zoom)
	_zoom = z
	_fit_pan()


func pan_by(d: Vector2) -> void:
	_pan += d
	_fit_pan()


func _fit_pan() -> void:
	var view := _canvas.custom_minimum_size
	var full := view * _zoom
	_pan = Vector2(clampf(_pan.x, view.x - full.x, 0.0), clampf(_pan.y, view.y - full.y, 0.0))
	_image.position = _pan
	_image.size = full
	_marks.queue_redraw()
	if _card.visible:
		_card.visible = false
		_hover = ""


func _draw_marks() -> void:
	if _image.texture == null:
		_marks.draw_rect(Rect2(Vector2.ZERO, _marks.size), Color(0.07, 0.09, 0.15))
	var maps := _places()
	var here := Game.current_map_id
	var cosmic := _view == "cosmic"
	for id in maps:
		var r := _rect(maps[id])
		if _image.texture == null:
			_marks.draw_rect(r, Color(0.3, 0.4, 0.55, 0.5), false, 1.0)
	if show_marks:
		for seg in roads():
			var a := pos_of(String(seg[0]), 0)
			var b := pos_of(String(seg[1]), 0)
			_marks.draw_dashed_line(a, b, Color(0.06, 0.05, 0.04, 0.55), 3.0, 5.0)
			_marks.draw_dashed_line(a, b, Color(1.0, 0.95, 0.82, 0.75), 1.4, 5.0)
	var dl := _dungeons()
	for i in (dl.size() if show_marks else 0):           # a dungeon: a round pin on the painting
		var r := _rect(dl[i])
		var c := r.get_center()
		var rad := clampf(minf(r.size.x, r.size.y) * 0.42, 5.0, 9.0)
		_marks.draw_circle(c, rad + 1.5, Color(0, 0, 0, 0.55))
		_marks.draw_circle(c, rad, Color(0.5, 0.3, 0.85, 0.95) if cosmic else Color(0.72, 0.16, 0.14, 0.95))
		_marks.draw_arc(c, rad, 0.0, TAU, 20, Color(1.0, 0.92, 0.8), 1.5, true)
		_marks.draw_circle(c, rad * 0.35, Color(1.0, 0.92, 0.8, 0.9))
	# where you are (a dungeon floor: its marker)
	var at := Rect2()
	if maps.has(here):
		at = _rect(maps[here])
	else:
		for d in dl:
			if (d[5] as Array).has(here):
				at = _rect(d)
	if at.size != Vector2.ZERO:
		_marks.draw_rect(at, Color(0.4, 1.0, 0.6, 0.35))
		_marks.draw_rect(at, Color(0.5, 1.0, 0.7), false, 2.0)
	# the place under the mouse
	if _hover != "":
		var hr := _rect(dl[int(_hover.substr(1))]) if _is_dungeon(_hover) else _rect(maps.get(_hover, [0, 0, 0, 0]))
		_marks.draw_rect(hr, Color(1.0, 1.0, 1.0, 0.25))
		_marks.draw_rect(hr, Color.WHITE, false, 2.0)
	# the towns, distinct: a house and the name (gold once found, pale before)
	var font := get_theme_default_font()
	var taken: Array = []          ## the labels' rects so far (a crowded name moves above / beside)
	for id in cities():
		var c := _rect(maps[id]).get_center()
		var found := _found(String(id))
		var fill := (Color(0.82, 0.68, 1.0) if cosmic else Color(1.0, 0.82, 0.32)) if found else Color(0.86, 0.86, 0.9)
		var house := PackedVector2Array([c + Vector2(-7, -1), c + Vector2(0, -8), c + Vector2(7, -1), c + Vector2(5, -1), c + Vector2(5, 6), c + Vector2(-5, 6), c + Vector2(-5, -1)])
		_marks.draw_colored_polygon(house, fill)
		house.append(house[0])
		_marks.draw_polyline(house, Color(0.1, 0.07, 0.04), 1.5, true)
		_marks.draw_rect(Rect2(c + Vector2(-1.5, 1.5), Vector2(3, 4.5)), Color(0.15, 0.1, 0.06))
		var name := city_label(String(id))
		var fs := 12
		var w := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at2 := c + Vector2(-w * 0.5, 19)
		for cand in [c + Vector2(-w * 0.5, 19), c + Vector2(-w * 0.5, -11), c + Vector2(10, 5), c + Vector2(-w - 10, 5)]:
			var box := Rect2(cand + Vector2(-2, -fs), Vector2(w + 4, fs + 4))
			if not taken.any(func(t): return (t as Rect2).intersects(box)):
				at2 = cand
				break
		taken.append(Rect2(at2 + Vector2(-2, -fs), Vector2(w + 4, fs + 4)))
		_marks.draw_string_outline(font, at2, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0.05, 0.04, 0.03, 0.95))
		_marks.draw_string(font, at2, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fill.lightened(0.25) if found else Color(0.92, 0.92, 0.95))
	# the way: from where you are to the place under the pointer (or navigation's goal)
	if show_marks:
		_draw_route()


## The towns of the view: Midgard's cities; the cosmic one's Cosmopolis and the towns' echoes.
func cities() -> Array:
	var out: Array = []
	for id in _places():
		var k := String(id)
		if (_view == "midgard" and WorldMap.is_city(k)) or (_view == "cosmic" and (k == "cosmopolis" or k.begins_with("e:"))):
			out.append(k)
	return out


func city_label(id: String) -> String:
	if id.begins_with("e:"):
		return Warper.city_name(id.substr(2))
	return Warper.city_name(id)


## Where a map sits on this view (Vector2.INF: not on it): its own place, the dungeon marker of its
## floor, its twin's place in the other view, else (a house, a room) the placed map it opens onto.
func pos_of(map_id: String, hops := 1) -> Vector2:
	var places := _places()
	if places.has(map_id):
		return _rect(places[map_id]).get_center()
	if map_id == "cosmopolis" or map_id == "prontera":
		var k := "cosmopolis" if _view == "cosmic" else "prontera"
		if places.has(k):
			return _rect(places[k]).get_center()
	for d in _dungeons():
		if (d[5] as Array).has(map_id):
			return _rect(d).get_center()
	var base := map_id.trim_prefix("cx_")
	var mid: Dictionary = _views.get("midgard", {}).get("maps", {})
	if mid.has(base):
		return _rect(mid[base]).get_center()
	for d in _views.get("midgard", {}).get("dungeons", []):
		if (d[5] as Array).has(base):
			return _rect(d).get_center()
	if hops > 0:
		for l in WorldMap.index().get(map_id, {}).get("links", []):
			var p := pos_of(String(l), hops - 1)
			if p != Vector2.INF:
				return p
	return Vector2.INF


## The roads of the view: [from, to] for every portal between two of its places close on the map
## (a crossing to a far echo is not drawn as a road; the route shows it when it is taken).
func roads() -> Array:
	var v: Dictionary = _views.get(_view, {})
	if v.has("roads"):
		return v.roads
	var out: Array = []
	var seen := {}
	var ids: Array = (v.get("maps", {}) as Dictionary).keys().filter(func(k): return not String(k).begins_with("e:"))
	for d in v.get("dungeons", []):
		ids.append(String(d[5][0]))
	for a in ids:
		var pa := pos_of(String(a), 0)
		if pa == Vector2.INF:
			continue
		for b in WorldMap.index().get(String(a), {}).get("links", []):
			var pb := pos_of(String(b), 0)
			var far := pb.distance_to(pa) / _zoom
			if pb == Vector2.INF or far < 2.0 or far > ROAD_REACH * _scale:
				continue
			var key := "%d,%d|%d,%d" % [mini(int(pa.x), int(pb.x)), mini(int(pa.y), int(pb.y)), maxi(int(pa.x), int(pb.x)), maxi(int(pa.y), int(pb.y))]
			if seen.has(key):
				continue
			seen[key] = true
			out.append([String(a), String(b)])          # (ids: drawn where they sit at the zoom shown)
	v["roads"] = out
	return out


## The way to `target` (WorldRoute's legs from where you stand), planned once per target while open.
func route_legs(target: String) -> Array:
	if target == "" or target == Game.current_map_id:
		return []
	if _route_cache.has(target):
		return _route_cache[target]
	var from := Vector2.ZERO
	if Game.main and Game.main.map is WorldMap and Game.main.player:
		var c: Vector2i = (Game.main.map as WorldMap).cell_at(Game.main.player.global_position)
		from = Vector2(c)
	var legs := WorldRoute.plan(Game.current_map_id, from, target)
	_route_cache[target] = legs
	return legs


## The points of the way drawn: to the place under the pointer, else to navigation's goal.
func _update_route() -> void:
	var target := ""
	if _hover != "" and _clickable():
		target = String(_dungeons()[int(_hover.substr(1))][5][0]) if _is_dungeon(_hover) else target_of(_hover)
	elif NavGuide.active():
		target = String(NavGuide.instance.goal.get("map", ""))
	_route_to = target
	_route_legs = route_legs(target)


## The route's points on the map as it is shown: [[Vector2, leg kind]], where you are first.
func route_points() -> Array:
	if _route_legs.is_empty():
		return []
	var out: Array = [[pos_of(Game.current_map_id), "start"]]
	for e in _route_legs:
		out.append([pos_of(String(e.to)), String(e.kind)])
	return out


func _draw_route() -> void:
	var pts: Array = route_points().filter(func(p): return p[0] != Vector2.INF)
	if pts.size() < 2:
		return
	var gold := Color(1.0, 0.8, 0.25)
	var ride := Color(0.8, 0.55, 1.0)
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1][0]
		var b: Vector2 = pts[i][0]
		if a.distance_to(b) < 1.0:
			continue
		var walk := String(pts[i][1]) == "warp"
		if walk:
			_marks.draw_line(a, b, Color(0.08, 0.05, 0.0, 0.85), 6.0, true)
			_marks.draw_line(a, b, gold, 3.0, true)
		else:
			_marks.draw_dashed_line(a, b, Color(0.05, 0.02, 0.1, 0.85), 6.0, 8.0)
			_marks.draw_dashed_line(a, b, ride, 3.0, 8.0)
		# an arrowhead halfway, pointing on
		var mid := a.lerp(b, 0.55)
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		_marks.draw_colored_polygon(PackedVector2Array([mid + dir * 6.0, mid - dir * 4.0 + side * 4.5, mid - dir * 4.0 - side * 4.5]), gold if walk else ride)
	var you: Vector2 = pts[0][0]
	_marks.draw_circle(you, 6.5, Color(0, 0, 0, 0.7))
	_marks.draw_circle(you, 5.0, Color(0.45, 1.0, 0.6))
	var end: Vector2 = pts[pts.size() - 1][0]
	_marks.draw_circle(end, 8.0, Color(0, 0, 0, 0.6))
	_marks.draw_arc(end, 7.0, 0.0, TAU, 24, Color(1.0, 0.35, 0.3), 3.0, true)


## A town the account has found (Midgard), a town's echo crossed (cosmic).
func _found(place: String) -> bool:
	if place.begins_with("e:"):
		return CosmicDimension.echo_found(place.substr(2))
	if place == "cosmopolis":
		return Warper.cosmic_open()
	return _view == "midgard" and WorldMap.is_city(place) and PlayerData.discovered(place)


func _is_dungeon(h: String) -> bool:
	return h.begins_with("d") and h.substr(1).is_valid_int()


func _place_at(p: Vector2) -> String:
	var dl := _dungeons()
	for i in dl.size():
		if _rect(dl[i]).grow(2.0).has_point(p):
			return "d%d" % i
	var maps := _places()
	var best := ""
	var area := INF
	for id in maps:
		var r := _rect(maps[id])
		if r.has_point(p) and r.get_area() < area:
			area = r.get_area()
			best = String(id)
	return best


func _set_hover(h: String) -> void:
	if h == _hover:
		_place_card()
		return
	_hover = h
	_update_route()
	_marks.queue_redraw()
	if h == "":
		_card.visible = false
		return
	_fill_card(card_lines(h))
	_place_card()


# ------------------------------------------------------------------ the place's card

## A map's kind and monsters (its data file, read once).
func _info(map_id: String) -> Dictionary:
	if _info_cache.has(map_id):
		return _info_cache[map_id]
	var out := {"type": String(WorldMap.index().get(map_id, {}).get("type", "")), "mobs": []}
	var count := {}
	var boss := {}
	if WorldMap.exists(map_id):
		for s in WorldMap.load_info(map_id).get("spawns", []):
			var id := String(s.get("mob", ""))
			if GameDB.monster(id).is_empty() or CosmicDimension.held_back(map_id, id):
				continue
			count[id] = int(count.get(id, 0)) + maxi(int(s.get("n", 1)), 1)
			boss[id] = bool(boss.get(id, false)) or bool(s.get("boss", false))
	for id in count:
		out.mobs.append([id, int(count[id]), bool(boss[id])])
	_info_cache[map_id] = out
	return out


static func _mob_name(id: String) -> String:
	return I18n.name_of("monsters", id, String(GameDB.monster(id).get("name", id)))


## The name shared by a dungeon's floors ("Thanatos Tower F1".."F12": "Thanatos Tower").
static func dungeon_name(floors: Array) -> String:
	var names: Array = floors.map(func(m): return WorldMap.display_name(String(m)).split(",")[0])
	if names.size() == 1:
		return String(names[0])
	var pre := String(names[0])
	for n in names:
		var s := String(n)
		var k := 0
		while k < mini(pre.length(), s.length()) and pre[k] == s[k]:
			k += 1
		pre = pre.substr(0, k)
	var re := RegEx.create_from_string("[\\s\\-:]*(F|B|L)?\\d*[\\s\\-:]*$")
	pre = re.sub(pre, "").strip_edges()
	return pre if pre.length() >= 4 else String(names[0])


## The card's lines: [text, kind] with kind "title", "sub", "head", "mob", "boss", "ok", "locked", "hint".
func card_lines(h: String) -> Array:
	var out := _place_lines(h)
	if not _clickable():
		return out
	var target := String(_dungeons()[int(h.substr(1))][5][0]) if _is_dungeon(h) else target_of(h)
	var line := route_line(target)
	if not line.is_empty():
		var at := out.size()
		if not out.is_empty() and String(out[out.size() - 1][1]) == "hint":
			at -= 1
		out.insert(at, line)
	return out


## The card's line about the way there: how many maps, and who carries you on it.
func route_line(target: String) -> Array:
	if target == "" or target == Game.current_map_id:
		return []
	var legs := route_legs(target)
	if legs.is_empty():
		return [tr("No way from here yet"), "locked"]
	var rides: Array = []
	for e in legs:
		var who := ""
		match String(e.kind):
			"kafra":
				who = "Kafra"
			"warper":
				who = "Warper"
			"npc":
				who = String(e.get("npc", ""))
		if who != "" and not rides.has(tr(who)):
			rides.append(tr(who))
	if legs.size() == 1:
		return [tr("Route: the next map, on foot") if rides.is_empty() else tr("Route: one trip, by %s") % ", ".join(rides), "route"]
	if rides.is_empty():
		return [tr("Route: %d maps on foot") % legs.size(), "route"]
	return [tr("Route: %d maps, by %s") % [legs.size(), ", ".join(rides)], "route"]


func _place_lines(h: String) -> Array:
	var out: Array = []
	var cosmic := _view == "cosmic"
	var mobs: Array = []
	var levels: Array = []
	if _is_dungeon(h):
		var d: Array = _dungeons()[int(h.substr(1))]
		var floors: Array = d[5]
		out.append([dungeon_name(floors), "title"])
		out.append([tr("Dungeon") + "  ·  " + (tr("%d floors") % floors.size() if floors.size() > 1 else tr("1 floor")) + _lv_text(String(d[4]), floors), "sub"])
		for f in floors:
			mobs.append_array(_info(String(f)).mobs)
		var city := Warper.dungeon_city({"floors": [[String(floors[0]).trim_prefix("cx_")]]})
		_status(out, h, city, true)
		if floors.has(Game.current_map_id):
			out.append([tr("You are here"), "ok"])
		_mob_lines(out, mobs)
		if _clickable():
			out.append([tr("Click: choose a floor to be guided to"), "hint"])
		return out
	if h.begins_with("e:"):
		var town := h.substr(2)
		out.append([I18n.text("Echo of %s") % Warper.city_name(town), "title"])
		out.append([tr("A town's echo: the roads where %s should stand") % Warper.city_name(town), "sub"])
		_status(out, h, town, false)
		var roads: Array = CosmicDimension.world().get("crossings", {}).get(town, [])
		if not roads.is_empty():
			out.append([tr("Roads on:") + " " + ", ".join(roads.map(func(r): return WorldMap.display_name(String(r[0])).split(",")[0])), "sub"])
		if _clickable():
			out.append([tr("Click: be guided there"), "hint"])
		return out
	var kind := String(_info(h).type)
	out.append([WorldMap.display_name(h).split(",")[0], "title"])
	var kinds := {"city": "Town", "field": "Field", "dungeon": "Dungeon", "interior": "Indoors", "cosmic": "The Mirror City"}
	var lv := ""
	if _places().has(h):
		lv = String((_places()[h] as Array)[4])
	out.append([tr(String(kinds.get(kind, "Field"))) + _lv_text(lv, [h]), "sub"])
	if WorldMap.is_city(h) and not cosmic:
		_status(out, h, h, false)
	elif cosmic:
		_status(out, h, "", false)
	if h == Game.current_map_id:
		out.append([tr("You are here"), "ok"])
	_mob_lines(out, _info(h).mobs)
	if _clickable():
		out.append([tr("Click: be guided there"), "hint"])
	return out


## " · Lv 30~45": the monsters' levels when the map has them (the cosmic echoes are stronger than
## the client's numbers), else the client's.
func _lv_text(client_lv: String, maps: Array) -> String:
	var lo := 9999
	var hi := 0
	for m in maps:
		for e in _info(String(m)).mobs:
			if bool(e[2]):
				continue
			var l := int(GameDB.monster(String(e[0])).get("level", 0))
			lo = mini(lo, l)
			hi = maxi(hi, l)
	if hi > 0:
		return "  ·  " + (tr("Lv %d") % lo if lo == hi else tr("Lv %d~%d") % [lo, hi])
	return ("  ·  " + tr("Lv %s") % client_lv) if client_lv != "" else ""


## Whether the Warper (Midgard) or the Fissure Gate (cosmic) takes you there yet.
func _status(out: Array, place: String, city: String, dungeon: bool) -> void:
	if _view == "cosmic":
		if not Warper.cosmic_open():
			out.append([tr("Sealed until the New Dimensions quest begins"), "locked"])
		elif place == "cosmopolis":
			out.append([tr("The Mirror City: the Cosmic Soul's home"), "ok"])
		elif place.begins_with("e:"):
			out.append([tr("Echo found: the Fissure Gate takes you here") if CosmicDimension.echo_found(city) else tr("Not found yet: walk through it once to open the Fissure Gate's way"), "ok" if CosmicDimension.echo_found(city) else "locked"])
		elif dungeon and city != "":
			out.append([tr("Fissure Gate: open") if CosmicDimension.echo_found(city) else tr("Fissure Gate: find the echo of %s first") % Warper.city_name(city), "ok" if CosmicDimension.echo_found(city) else "locked"])
		return
	if dungeon:
		out.append([tr("Warper: open") if Warper.city_open(city) else tr("Warper: opens once you have found %s") % Warper.city_name(city), "ok" if Warper.city_open(city) else "locked"])
	elif city != "":
		out.append([tr("Discovered: the Warper takes you here") if Warper.city_open(city) else tr("Not discovered yet: walk there once to open the Warper's way"), "ok" if Warper.city_open(city) else "locked"])


## The monsters, most numerous first (bosses on top).
func _mob_lines(out: Array, mobs: Array) -> void:
	var by := {}
	for e in mobs:
		var id := String(e[0])
		if by.has(id):
			by[id][1] = int(by[id][1]) + int(e[1])
			by[id][2] = bool(by[id][2]) or bool(e[2])
		else:
			by[id] = [id, int(e[1]), bool(e[2])]
	var list: Array = by.values()
	if list.is_empty():
		return
	list.sort_custom(func(a, b): return (a[2] and not b[2]) or (a[2] == b[2] and int(a[1]) > int(b[1])))
	out.append([tr("Monsters"), "head"])
	for i in mini(list.size(), MOBS_SHOWN):
		var e: Array = list[i]
		var lv := int(GameDB.monster(String(e[0])).get("level", 0))
		if bool(e[2]):
			out.append(["%s  ·  %s  ·  %s" % [_mob_name(String(e[0])), tr("Lv %d") % lv, tr("Boss")], "boss"])
		else:
			out.append(["%s  ·  %s  ·  ×%d" % [_mob_name(String(e[0])), tr("Lv %d") % lv, int(e[1])], "mob"])
	if list.size() > MOBS_SHOWN:
		out.append([tr("…and %d more") % (list.size() - MOBS_SHOWN), "hint"])


func _clickable() -> bool:
	return _view == "midgard" or Warper.cosmic_open()


func _fill_card(lines: Array) -> void:
	for c in _card_box.get_children():
		_card_box.remove_child(c)
		c.queue_free()
	var colors := {"title": Color(1.0, 0.88, 0.5), "sub": Color(0.78, 0.8, 0.86), "head": Color(0.95, 0.75, 0.45),
		"mob": Color(0.92, 0.92, 0.92), "boss": Color(1.0, 0.55, 0.45), "ok": Color(0.55, 1.0, 0.65),
		"locked": Color(1.0, 0.6, 0.5), "hint": Color(0.65, 0.68, 0.75), "route": Color(1.0, 0.82, 0.35)}
	if _view == "cosmic":
		colors.title = Color(0.82, 0.7, 1.0)
	for l in lines:
		var lab := Label.new()
		lab.text = String(l[0])
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lab.add_theme_color_override("font_color", colors.get(l[1], Color.WHITE))
		lab.add_theme_font_size_override("font_size", 17 if l[1] == "title" else 13)
		if l[1] == "head":
			var sep := HSeparator.new()
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_card_box.add_child(sep)
		_card_box.add_child(lab)
	_card.reset_size()
	_card.visible = true


## By the mouse, kept on screen (to the cursor's left near the right edge).
func _place_card() -> void:
	if not _card.visible:
		return
	var m := get_global_mouse_position()
	var sz := _card.get_combined_minimum_size()
	var vp := get_viewport_rect().size
	var p := m + Vector2(18, 18)
	if p.x + sz.x > vp.x - 4.0:
		p.x = m.x - sz.x - 18.0
	if p.y + sz.y > vp.y - 4.0:
		p.y = m.y - sz.y - 18.0
	_card.global_position = Vector2(maxf(p.x, 4.0), maxf(p.y, 4.0))


func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		var held := mm.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE) != 0
		if held and _press_at != Vector2.INF and (_dragged or mm.position.distance_to(_press_at) > 5.0):
			_dragged = true
			pan_by(mm.relative)
			return
		_set_hover(_place_at(mm.position))
		return
	if not (e is InputEventMouseButton):
		return
	var mb := e as InputEventMouseButton
	if mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_at(mb.position, ZOOM_STEP if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP)
		_canvas.accept_event()
		return
	if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		if mb.pressed:
			_press_at = mb.position
			_dragged = false
			return
		var was_drag := _dragged
		_press_at = Vector2.INF
		_dragged = false
		if was_drag or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		click(mb.position)


## A click at `p` on the map: a dungeon marker offers its floors, a place starts the guide there.
func click(p: Vector2) -> void:
	var h := _place_at(p)
	if h == "" or not _clickable():
		return
	if _is_dungeon(h):
		var d: Array = _dungeons()[int(h.substr(1))]
		_floors.clear()
		_floor_ids = d[5]
		for i in _floor_ids.size():
			_floors.add_item(WorldMap.display_name(String(_floor_ids[i])).split(",")[0], i)
		_floors.position = Vector2i(get_global_mouse_position()) + get_window().position
		_floors.popup()
	else:
		_go(target_of(h))


## The map a place's click guides to (a town's echo: its first road).
func target_of(h: String) -> String:
	if h.begins_with("e:"):
		var roads: Array = CosmicDimension.world().get("crossings", {}).get(h.substr(2), [])
		return String(roads[0][0]) if not roads.is_empty() else ""
	return h


## Navigation to a map (NavGuide; WorldRoute finds the way, airships, Kafras and the cosmic roads included).
func _go(map_id: String) -> void:
	if map_id == "":
		return
	NavGuide.guide({"kind": "map", "map": map_id, "label": WorldMap.display_name(map_id).split(",")[0]})
	_update_route()
	_marks.queue_redraw()
