class_name GameDbWindow
extends GameWindow
## Settings > Tools > Game Database (owner 2026-10-22: "I just want the in-game item / monster /
## map DB for player to search stuff"): search items, monsters and maps by name; each entry links
## to the others: an item shows who drops it, a monster its drops and the maps it lives on, a map
## its monsters and the maps it leads to (and can start the navigation there).

const MAX_RESULTS := 300
const TABS := ["Items", "Monsters", "Maps"]
const Ro3Art := preload("res://scripts/ui/ro3_art.gd")

var tab := 0
var _search: LineEdit
var _list: ItemList
var _text: RichTextLabel
var _face: TextureRect                ## the open monster's portrait, above its page
var _tab_buttons: Array = []
var _ids: Array = []                  ## the list's rows, in order

static var _drops_of := {}            ## item -> [[monster, rate]]
static var _spawns := {}              ## {"monsters": {mob: [[map, n]]}, "maps": {map: [[mob, n, boss]]}}


func _init() -> void:
	super("Game Database", Vector2(900, 560))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	body.add_child(top)
	for i in TABS.size():
		var b := GameWindow.button(String(TABS[i]), func(): show_tab(i))
		b.toggle_mode = true
		top.add_child(b)
		_tab_buttons.append(b)
	_search = LineEdit.new()
	_search.placeholder_text = "Search by name..."
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_t): _fill())
	top.add_child(_search)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 8)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(split)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(300, 470)
	_list.fixed_icon_size = Vector2i(24, 24)
	_list.item_selected.connect(func(i): _show(String(_ids[i])))
	split.add_child(_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_face = TextureRect.new()
	_face.custom_minimum_size = Vector2(0, 128)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.visible = false
	right.add_child(_face)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.custom_minimum_size = Vector2(560, 330)
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.meta_clicked.connect(_on_link)
	right.add_child(_text)


func open() -> void:
	super()
	_index()
	show_tab(tab)
	_search.grab_focus()


func show_tab(i: int) -> void:
	tab = i
	for k in _tab_buttons.size():
		(_tab_buttons[k] as Button).button_pressed = k == i
	_fill()
	_text.text = "[color=#9ab]Pick an entry on the left, or search by name.[/color]"
	_face.visible = false


## Everything on the open tab whose name (or id) holds the search text.
func results(q: String) -> Array:
	q = q.strip_edges().to_lower()
	var out: Array = []
	match tab:
		0:
			for id in GameDB.items:
				var n := GameDB.item_name(String(id))
				if q == "" or n.to_lower().contains(q) or String(id).to_lower().contains(q):
					out.append([n, String(id)])
		1:
			for id in GameDB.monsters:
				var n := String((GameDB.monsters[id] as Dictionary).get("name", id))
				if q == "" or n.to_lower().contains(q) or String(id).to_lower().contains(q):
					out.append([n, String(id)])
		2:
			for id in WorldMap.index():
				var n := WorldMap.display_name(String(id))
				if q == "" or n.to_lower().contains(q) or String(id).to_lower().contains(q):
					out.append([n, String(id)])
	out.sort_custom(func(a, b): return String(a[0]).naturalnocasecmp_to(String(b[0])) < 0)
	return out


func _fill() -> void:
	_list.clear()
	_ids.clear()
	var r := results(_search.text)
	var seen := {}
	for row in r:
		seen[row[0]] = int(seen.get(row[0], 0)) + 1
	for row in r.slice(0, MAX_RESULTS):
		var label := String(row[0])
		if tab == 1:
			label = "%s (Lv %d)" % [label, int((GameDB.monster(String(row[1])) as Dictionary).get("level", 1))]
		if tab != 2 and int(seen[row[0]]) > 1:           # same name, different entries (event monsters...)
			label += "  · %s" % row[1]
		elif tab == 2:
			label = "%s — %s" % [label, row[1]]
		var icon: Texture2D = GameDB.icon(String(row[1])) if tab == 0 else (Ro3Art.monster(String(row[1])) if tab == 1 else null)
		var i := _list.add_item(label, icon)
		_list.set_item_tooltip(i, String(row[1]))
		_ids.append(row[1])
	if r.size() > MAX_RESULTS:
		_list.add_item("... %d more: narrow the search" % (r.size() - MAX_RESULTS))
		_list.set_item_disabled(_list.item_count - 1, true)
		_ids.append("")


func _show(id: String) -> void:
	if id == "":
		return
	match tab:
		0: _text.text = item_page(id)
		1: _text.text = monster_page(id)
		2: _text.text = map_page(id)
	# a monster's face above its page (RO3's portrait, or the owner's)
	_face.texture = Ro3Art.monster(id) if tab == 1 else null
	_face.visible = _face.texture != null
	_text.scroll_to_line(0)


## Open an entry on its tab (from a link or a test).
func open_entry(kind: String, id: String) -> void:
	var t := {"item": 0, "mob": 1, "map": 2}.get(kind, 0) as int
	if t != tab:
		show_tab(t)
	_show(id)


func _on_link(meta) -> void:
	var m := String(meta)
	var p := m.split(":", true, 1)
	if p.size() < 2:
		return
	if p[0] == "go":
		NavGuide.guide({"kind": "map", "map": p[1], "label": WorldMap.display_name(p[1]).split(",")[0]})
		return
	open_entry(p[0], p[1])


# ------------------------------------------------------------------ pages

static func _link(kind: String, id: String, text: String) -> String:
	return "[color=#8fd0ff][url=%s:%s]%s[/url][/color]" % [kind, id, text]


static func _pct(rate: int) -> String:
	var p := rate / 100.0
	return ("%.2f" % p).trim_suffix("0").trim_suffix("0").trim_suffix(".") + "%"


static func item_page(id: String) -> String:
	var t := "[b]%s[/b]  [color=#9ab](%s)[/color]\n\n" % [GameDB.item_name(id), id]
	t += GameDB.describe(id)
	var by: Array = _drops_of.get(id, [])
	t += "\n\n[b]Dropped by[/b]\n"
	if by.is_empty():
		t += "[color=#9ab]No monster drops it.[/color]"
	for d in by.slice(0, 40):
		var mon: Dictionary = GameDB.monster(String(d[0]))
		t += "• %s (Lv %d): %s\n" % [_link("mob", String(d[0]), String(mon.get("name", d[0]))), int(mon.get("level", 1)), _pct(int(d[1]))]
	return t


static func monster_page(id: String) -> String:
	var m: Dictionary = GameDB.monster(id)
	if m.is_empty():
		return id
	var atk: Array = m.get("atk", [0, 0])
	var st: Dictionary = m.get("stats", {})
	var t := "[b]%s[/b]  [color=#9ab](%s)[/color]%s\n\n" % [String(m.get("name", id)), id, "  [color=#f6c25b]MVP[/color]" if int(m.get("mvp_exp", 0)) > 0 else ""]
	t += "Level %d · HP %s · Base EXP %s · Job EXP %s\n" % [int(m.get("level", 1)), _num(int(m.get("hp", 0))), _num(int(m.get("base_exp", 0))), _num(int(m.get("job_exp", 0)))]
	t += "%s · %s %d · %s\n" % [String(m.get("race", "")), String(m.get("element", "")), int(m.get("element_level", 1)), String(m.get("size", ""))]
	t += "ATK %d–%d · DEF %d · MDEF %d · Range %d\n" % [int(atk[0]) if atk.size() > 0 else 0, int(atk[1]) if atk.size() > 1 else 0, int(m.get("def", 0)), int(m.get("mdef", 0)), int(m.get("attack_range", 1))]
	t += "STR %d · AGI %d · VIT %d · INT %d · DEX %d · LUK %d\n" % [int(st.get("str", 0)), int(st.get("agi", 0)), int(st.get("vit", 0)), int(st.get("int", 0)), int(st.get("dex", 0)), int(st.get("luk", 0))]
	t += "\n[b]Drops[/b]\n"
	var drops: Array = m.get("drops", [])
	if drops.is_empty():
		t += "[color=#9ab]Nothing.[/color]\n"
	for d in drops:
		if GameDB.has_item(String(d.item)):
			t += "• %s: %s\n" % [_link("item", String(d.item), GameDB.item_name(String(d.item))), _pct(int(d.rate))]
	t += "\n[b]Found in[/b]\n"
	var where: Array = (_spawns.get("monsters", {}) as Dictionary).get(id, [])
	if where.is_empty():
		t += "[color=#9ab]It doesn't appear on any map (summoned, event or instance only).[/color]"
	for w in where.slice(0, 40):
		t += "• %s: %d\n" % [_link("map", String(w[0]), WorldMap.display_name(String(w[0])).split(",")[0]), int(w[1])]
	return t


static func map_page(id: String) -> String:
	var info: Dictionary = WorldMap.index().get(id, {})
	var t := "[b]%s[/b]  [color=#9ab](%s)[/color]\n" % [WorldMap.display_name(id), id]
	t += "%s · %s   %s\n" % [String(info.get("type", "field")).capitalize(), String(info.get("region", "")).capitalize(),
		"[color=#8fd0ff][url=go:%s]Guide me there[/url][/color]" % id]
	t += "\n[b]Monsters[/b]\n"
	var mobs: Array = (_spawns.get("maps", {}) as Dictionary).get(id, [])
	if mobs.is_empty():
		t += "[color=#9ab]None.[/color]\n"
	for r in mobs:
		var mon: Dictionary = GameDB.monster(String(r[0]))
		if mon.is_empty():
			continue
		t += "• %s (Lv %d) × %d%s\n" % [_link("mob", String(r[0]), String(mon.get("name", r[0]))), int(mon.get("level", 1)), int(r[1]), "  [color=#f6c25b]boss[/color]" if bool(r[2]) else ""]
	t += "\n[b]Leads to[/b]\n"
	var links: Array = (info.get("links", []) as Array).filter(func(l): return String(l) != id)
	if links.is_empty():
		t += "[color=#9ab]Nowhere on foot.[/color]"
	for l in links:
		t += "• %s\n" % _link("map", String(l), WorldMap.display_name(String(l)).split(",")[0])
	return t


static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


## Who drops what (from the monster table) and the world's spawns (data/db/spawn_index.json,
## tools/pipeline/spawn_index.py), once.
static func _index() -> void:
	if _drops_of.is_empty():
		for mid in GameDB.monsters:
			for d in (GameDB.monsters[mid] as Dictionary).get("drops", []):
				var it := String(d.item)
				if not _drops_of.has(it):
					_drops_of[it] = []
				(_drops_of[it] as Array).append([String(mid), int(d.rate)])
		for it in _drops_of:
			(_drops_of[it] as Array).sort_custom(func(a, b): return int(a[1]) > int(b[1]))
	if _spawns.is_empty():
		var p := "res://data/db/spawn_index.json"
		var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
		_spawns = d if d is Dictionary else {"monsters": {}, "maps": {}}
