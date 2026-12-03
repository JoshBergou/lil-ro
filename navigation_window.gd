class_name NavigationWindow
extends GameWindow
## Navigation (Alt+N or /navi): choose an NPC, monster, quest objective, exit or town and a
## trail of floor arrows (NavGuide) leads the way. Arrow colour is purple by default.

const TABS := ["NPCs", "Monsters", "Quests", "Exits", "Towns", "Maps"]

var _tabs: TabBar
var _search: LineEdit
var _list: ItemList
var _status: Label
var _color: ColorPickerButton
var _rows: Array = []      ## goal dictionaries, parallel to the list items


func _init() -> void:
	super("Navigation", Vector2(360, 430))
	_tabs = TabBar.new()
	for t in TABS:
		_tabs.add_tab(t)
	_tabs.tab_changed.connect(func(_i): refresh())
	body.add_child(_tabs)
	_search = LineEdit.new()
	_search.placeholder_text = "Search..."
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t): refresh())
	body.add_child(_search)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(340, 250)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_activated.connect(_go)
	body.add_child(_list)
	_status = GameWindow.label("", true)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.add_child(_status)
	var row := HBoxContainer.new()
	row.add_child(GameWindow.button("Guide me", func():
		var sel := _list.get_selected_items()
		if sel.size() > 0:
			_go(sel[0])))
	row.add_child(GameWindow.button("Stop", func(): NavGuide.stop()))
	row.add_child(GameWindow.button("Refresh", refresh))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	row.add_child(GameWindow.label("Arrows", true))
	_color = ColorPickerButton.new()
	_color.custom_minimum_size = Vector2(36, 26)
	_color.edit_alpha = false
	_color.color_changed.connect(func(c: Color): Settings.set_value("nav_color", c.to_html(false)))
	row.add_child(_color)
	row.add_child(GameWindow.button("Purple", func():
		Settings.set_value("nav_color", NavGuide.DEFAULT_COLOR.to_html(false))
		_color.color = NavGuide.DEFAULT_COLOR))
	body.add_child(row)


func open() -> void:
	super()
	_color.color = NavGuide.color()
	refresh()


func _process(_d: float) -> void:
	if not visible:
		return
	if NavGuide.active():
		_status.text = "Guiding to %s  ·  %s" % [String(NavGuide.instance.goal.get("label", "")), NavGuide.instance.status]
	else:
		_status.text = "Double-click a row to show the way. /navi <map> <x> <y> works too."


func refresh() -> void:
	_list.clear()
	_rows.clear()
	if Game.main == null or not (Game.main.map is WorldMap):
		return
	var wm := Game.main.map as WorldMap
	var p: Player = Game.main.player
	var q := _search.text.strip_edges().to_lower()
	var rows: Array = []    # [text, goal, sort distance]
	match TABS[_tabs.current_tab]:
		"NPCs":
			for c in wm.get_children():
				if c is Npc and c.visible and String(c.display_name) != "":
					rows.append([c.display_name, {"kind": "npc", "map": wm.map_id, "name": c.display_name,
						"cell": NavGuide._cell_of(wm, c), "label": c.display_name}, _d(p, c)])
		"Monsters":
			var seen := {}
			for c in wm.get_children():
				if c is Monster and c.is_alive():
					var id := String(c.monster_id)
					if not seen.has(id):
						seen[id] = {"n": 0, "d": INF, "name": String(c.data.get("name", id)), "lv": int(c.level)}
					seen[id].n += 1
					seen[id].d = minf(seen[id].d, _d(p, c))
			for id in seen:
				var s: Dictionary = seen[id]
				rows.append(["%s  (Lv %d, ×%d)" % [s.name, s.lv, s.n], {"kind": "monster", "map": wm.map_id, "name": id, "label": s.name}, s.d])
			# then every monster of the world, where most of it lives (owner 2026-12-02: "navigation shall englobe all maps
			# and monsters"; data/maps/monster_maps.json, tools/pipeline/travel_graph.py)
			var mobs: Dictionary = _monster_maps()
			for id in mobs:
				if seen.has(id) or not GameDB.monsters.has(id):
					continue
				var places: Array = (mobs[id] as Array).filter(func(e): return WorldMap.exists(String(e[0])) and not String(e[0]).contains("@"))
				if places.is_empty():
					continue
				var where := String(places[0][0])
				var d: Dictionary = GameDB.monster(String(id))
				var nm := String(d.get("name", id))
				rows.append(["%s  (Lv %d)  —  %s" % [nm, int(d.get("level", 1)), WorldMap.display_name(where).split(",")[0]],
					{"kind": "monster", "map": where, "name": String(id), "label": nm}, INF])
		"Quests":
			var t := Quests.objective_target()
			if not t.is_empty():
				rows.append(["%s  —  %s" % [Quests.objective_text().split("\n")[0], WorldMap.display_name(String(t.map)).split(",")[0]],
					{"kind": "quest", "label": "Quest objective"}, 0.0])
		"Exits":
			var seen := {}
			for c in wm.get_children():
				if c is Warp and not seen.has(c.target_map):
					seen[c.target_map] = true
					var name := WorldMap.display_name(c.target_map).split(",")[0]
					var cell := wm.cell_at(c.global_position)
					rows.append(["%s%s" % [name, "  (door)" if c.door else ""], {"kind": "cell", "map": wm.map_id, "cell": [cell.x, cell.y],
						"label": "exit to " + name}, _d(p, c)])
		"Towns":
			for id in WorldMap.index():
				if WorldMap.is_city(id):
					var name := WorldMap.display_name(id).split(",")[0]
					var route: bool = Quests.next_hop(wm.map_id, id) != "" or id == wm.map_id
					rows.append([name + ("" if route else "  (no walking route)"), {"kind": "map", "map": id, "label": name}, 0.0 if route else 1.0])
		"Maps":
			# every map of the world (instances are entered by their NPCs), searched by name or by code
			for id in WorldMap.index():
				if String(id).contains("@") or not WorldMap.exists(String(id)):
					continue
				var name := WorldMap.display_name(String(id)).split(",")[0]
				rows.append(["%s  (%s)" % [name, id], {"kind": "map", "map": String(id), "label": name}, 0.0 if String(id) == wm.map_id else 1.0])
	rows = rows.filter(func(r): return q == "" or String(r[0]).to_lower().contains(q))
	rows.sort_custom(func(a, b): return a[2] < b[2] if a[2] != b[2] else String(a[0]) < String(b[0]))
	for r in rows:
		var text: String = r[0]
		if r[2] > 0.0 and r[2] < INF and TABS[_tabs.current_tab] in ["NPCs", "Monsters", "Exits"]:
			text += "   %d m" % int(r[2])
		_list.add_item(text)
		_rows.append(r[1])
	if rows.is_empty():
		_list.add_item("(nothing here)")
		_list.set_item_disabled(0, true)


func _d(p: Node3D, n: Node3D) -> float:
	return Vector2(n.global_position.x - p.global_position.x, n.global_position.z - p.global_position.z).length()


func _go(i: int) -> void:
	if i < 0 or i >= _rows.size():
		return
	NavGuide.guide(_rows[i])


static var _mobs := {}


## {monster id: [[map, how many], ...] most first} (tools/pipeline/travel_graph.py)
static func _monster_maps() -> Dictionary:
	if _mobs.is_empty():
		var p := "res://data/maps/monster_maps.json"
		var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
		_mobs = d.get("mobs", {}) if d is Dictionary else {"_": []}
	return _mobs
