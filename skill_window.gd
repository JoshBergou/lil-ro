class_name SkillWindow
extends GameWindow
## Alt+S, renewal layout: one tab per job the character has been (Novice | Swordman | Knight),
## each job's skills on the client's 7-column grid (data/skill_tree_view.json, from the renewal
## skilltreeview): a skill's prerequisites sit above it in its column; locked
## skills are dimmed. "+" also spends points on the prerequisites it needs. Drag a skill to the
## hotbar, or select it and press 1-9.

const COLS := 7
const CELL := Vector2(112, 128)      ## owner 2026-10-20: roomier, easier to read
const ICON := 48
const Ro3Art := preload("res://scripts/ui/ro3_art.gd")

var _tabs: HBoxContainer
var _grid: Control
var _points: Label
var _tab_job := ""
var _selected := ""
var _cells := {}          ## skill id -> cell rect (for the prerequisite lines)
var _icons := {}          ## skill id -> its icon (the cooldown is shown on it)
static var _view := {}


func _init() -> void:
	super("Skills", Vector2(COLS * CELL.x + 40, 660))
	_points = GameWindow.label("")
	body.add_child(_points)
	_tabs = HBoxContainer.new()
	body.add_child(_tabs)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(COLS * CELL.x + 16, 540)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_grid = Control.new()
	# (no prerequisite lines behind the cards: owner 2026-10-21, they read as background clutter)
	scroll.add_child(_grid)
	body.add_child(GameWindow.label("Prerequisites sit above a skill. + on a locked skill learns them too.", true))


## The class a transcendent tab stands for: High Swordman -> Swordman, Lord Knight -> Knight.
static func base_of(job: String) -> String:
	if not JobMeta.is_trans(job):
		return ""
	if job == "Novice_High":
		return "Novice"
	for k in JobMeta.HIGH_FIRST:
		if JobMeta.HIGH_FIRST[k] == job:
			return k
	return String(JobMeta.info(job).get("base2", ""))


## A tab's skills: its own, plus (transcendent tabs) the skills of the class it was before
## rebirth, which the imported tree marks as inherited (after rebirth they're learned again).
static func tab_nodes(job: String) -> Array:
	var base := base_of(job)
	var base_own := {}
	if base != "":
		for n in GameDB.skill_tree(base):
			if not n.get("inherited", false):
				base_own[String(n.name)] = true
	return GameDB.skill_tree(job).filter(func(n): return not n.get("inherited", false) or base_own.has(String(n.name)))


## The base class's grid with the transcendent skills in their own slots (or free ones).
static func tab_layout(job: String) -> Dictionary:
	var base := base_of(job)
	if base == "":
		return layout(job)
	var lay: Dictionary = layout(base).duplicate()
	var used := {}
	for k in lay:
		used[int(lay[k])] = true
	var own := layout(job)
	for k in own:
		if not used.has(int(own[k])):
			lay[k] = own[k]
			used[int(own[k])] = true
	return lay


static func layout(job: String) -> Dictionary:
	if _view.is_empty() and FileAccess.file_exists("res://data/skill_tree_view.json"):
		_view = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_tree_view.json"))
	return _view.get(job, {})


## A skill's wait on its icon here too, as on the skill bar (owner 2026-11-29: "show the cooldown on the skill list
## window too"): Player.skill_wait, every frame while the window is open.
func _process(_delta: float) -> void:
	if not visible or Game.main == null or not is_instance_valid(Game.main.player):
		return
	for sid in _icons:
		var ic = _icons[sid]
		if is_instance_valid(ic):
			var w: Array = Game.main.player.skill_wait(String(sid))
			(ic as ItemSlot).set_cooldown(float(w[0]), float(w[1]))


func _ready() -> void:
	PlayerData.changed.connect(func(): if visible: _refresh())
	PlayerData.job_changed.connect(func(_j):
		_tab_job = ""
		if visible: _refresh())


func open() -> void:
	super()
	_refresh()


func _refresh() -> void:
	var pd := PlayerData
	var lineage := pd.job_lineage()
	if _tab_job == "" or not lineage.has(_tab_job):
		_tab_job = lineage.back()
	for c in _tabs.get_children():
		c.queue_free()
	for j in lineage:
		var b := GameWindow.button(JobMeta.display(j), func():
			_tab_job = j
			_refresh())
		b.icon = Ro3Art.job(String(j), true)        # each job tab with its class icon (RO3's)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 18)
		b.toggle_mode = true
		b.button_pressed = j == _tab_job
		_tabs.add_child(b)
	set_title(tr("Skills — %s") % JobMeta.display(pd.job))
	_points.text = "Skill points: %d" % pd.skill_points
	for ch in _grid.get_children():
		ch.queue_free()
	_cells.clear()
	_icons.clear()
	var lay := tab_layout(_tab_job)
	var nodes: Array = tab_nodes(_tab_job)
	var used := {}
	for n in nodes:
		if lay.has(String(n.name)):
			used[int(lay[String(n.name)])] = true
	var free := 0
	var rows := 1
	for n in nodes:
		var id := String(n.name)
		var slot: int
		if lay.has(id):
			slot = int(lay[id])
		else:                              # not in the client layout: the first free slot
			while used.has(free):
				free += 1
			slot = free
			used[slot] = true
		var r := Rect2(Vector2(slot % COLS, slot / COLS) * CELL, CELL)
		_cells[id] = r
		rows = maxi(rows, slot / COLS + 1)
		var cell := _cell(n)
		cell.position = r.position
		_grid.add_child(cell)
	_grid.custom_minimum_size = Vector2(COLS * CELL.x, rows * CELL.y)
	_grid.queue_redraw()


func _cell(node: Dictionary) -> Control:
	var pd := PlayerData
	var id := String(node.name)
	var lv := pd.skill_level(id)
	var plan := pd.plan_skill(id)
	var learnable: bool = plan.error == "" and int(plan.cost) <= pd.skill_points
	# each skill on its own card (gold edge once learned), with room around it
	var card := PanelContainer.new()
	card.custom_minimum_size = CELL - Vector2(8, 8)
	card.size = CELL - Vector2(8, 8)
	card.position = Vector2(4, 4)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.12, 0.2, 0.55) if lv > 0 else Color(0.07, 0.08, 0.13, 0.4)
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.95, 0.78, 0.35, 0.75) if lv > 0 else Color(0.35, 0.4, 0.55, 0.45)
	sb.content_margin_top = 4
	sb.content_margin_bottom = 3
	card.add_theme_stylebox_override("panel", sb)
	var holder := Control.new()
	holder.custom_minimum_size = CELL
	holder.size = CELL
	holder.add_child(card)
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 1)
	cell.alignment = BoxContainer.ALIGNMENT_BEGIN
	card.add_child(cell)
	var top := CenterContainer.new()
	cell.add_child(top)
	var slot := ItemSlot.new(ICON)
	slot.draggable = lv > 0 and not SkillEngine.is_passive(id) and id != "NV_DOUBLEJUMP"
	slot.set_payload({"kind": "skill", "id": id})
	_icons[id] = slot
	slot.activated.connect(func(_p): Game.main.player.use_skill(id))
	slot.right_clicked.connect(func(_p): Game.main.ui.item_info.show_skill(id))      # RO: right-click = skill info
	slot.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _selected = id)
	var alt := String(GameDB.skill(id).get("alt_name", ""))
	slot.tooltip_text = "%s%s\n%s" % [GameDB.skill(id).get("name", id), (" (also: %s)" % alt) if alt != "" else "", GameDB.skill(id).get("desc", SkillEngine.note(id))]
	# locked (prerequisites missing) or not learned yet: dimmed, like the client
	slot.modulate = Color.WHITE if lv > 0 else (Color(0.85, 0.85, 0.85) if learnable or plan.error == "" else Color(0.45, 0.45, 0.5))
	top.add_child(slot)
	var name_l := Label.new()
	name_l.text = String(GameDB.skill(id).get("name", id))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", 12)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.max_lines_visible = 2
	name_l.custom_minimum_size = Vector2(CELL.x - 16, 30)
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.mouse_filter = Control.MOUSE_FILTER_PASS
	name_l.tooltip_text = slot.tooltip_text
	if not (SkillEngine.is_available(id) or id == "NV_DOUBLEJUMP"):
		name_l.theme_type_variation = "DimLabel"
	cell.add_child(name_l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 2)
	var lv_l := Label.new()
	lv_l.text = "Lv %d / %d" % [lv, int(node.max)]
	lv_l.add_theme_font_size_override("font_size", 12)
	lv_l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45) if lv > 0 else Color(0.7, 0.72, 0.78))
	row.add_child(lv_l)
	var up := GameWindow.button("+", func():
		var err := pd.learn_with_prereqs(id)
		if err != "":
			Game.message(err, Game.COLOR_WARN))
	up.custom_minimum_size = Vector2(22, 20)
	up.add_theme_font_size_override("font_size", 13)
	up.focus_mode = Control.FOCUS_NONE
	up.disabled = not learnable
	if plan.error != "":
		up.tooltip_text = plan.error
	elif int(plan.cost) > 1:
		var steps: Array = []
		for s in plan.plan:
			steps.append("%s Lv %d" % [GameDB.skill(String(s[0])).get("name", s[0]), int(s[1])])
		up.tooltip_text = "Costs %d points: %s" % [int(plan.cost), ", ".join(steps)]
	else:
		up.tooltip_text = "Costs 1 point."
	row.add_child(up)
	cell.add_child(row)
	return holder


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or _selected == "":
		return
	var slot := Game.hotbar_slot(event)
	if slot.x == 0:
		if PlayerData.skill_level(_selected) > 0 and not SkillEngine.is_passive(_selected):
			Game.main.ui.hud.bind_skill(slot.y, _selected)
		get_viewport().set_input_as_handled()
