class_name GuildWindow
extends GameWindow
## Alt+G: the guild: emblem (choose an image), notice, members with job, level, title (editable)
## and whether they are online (on this map), expel / disband; the guild skills (every one, at
## its top level: the commands are clicked or dragged to the hotbar like class skills).

var _list: VBoxContainer
var _head_label: Label
var _notice: LineEdit
var _emblem: TextureRect
var _dialog: FileDialog
var _skills: GridContainer
var _skill_head: Label


func _init() -> void:
	super("Guild", Vector2(460, 420))
	var top := HBoxContainer.new()
	_emblem = TextureRect.new()
	_emblem.custom_minimum_size = Vector2(48, 48)
	_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_emblem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.add_child(_emblem)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head_label = GameWindow.label("")
	tv.add_child(_head_label)
	tv.add_child(GameWindow.button("Choose emblem...", _pick_emblem))
	top.add_child(tv)
	body.add_child(top)
	_notice = LineEdit.new()
	_notice.placeholder_text = "Guild notice"
	_notice.text_submitted.connect(func(t): Guild.notice = t)
	body.add_child(_notice)
	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(440, 250)
	body.add_child(tabs)
	var members := VBoxContainer.new()
	members.name = "Members"
	tabs.add_child(members)
	var skills_box := VBoxContainer.new()
	skills_box.name = "Skills"
	tabs.add_child(skills_box)
	_skill_head = GameWindow.label("", true)
	_skill_head.autowrap_mode = TextServer.AUTOWRAP_WORD
	_skill_head.custom_minimum_size.x = 420
	skills_box.add_child(_skill_head)
	var ssc := ScrollContainer.new()
	ssc.custom_minimum_size = Vector2(430, 190)
	_skills = GridContainer.new()
	_skills.columns = 2
	ssc.add_child(_skills)
	skills_box.add_child(ssc)
	var head := HBoxContainer.new()
	for h in [["Member", 150], ["Job / Lv", 110], ["Title", 110]]:
		var l := GameWindow.label(h[0])
		l.custom_minimum_size.x = h[1]
		head.add_child(l)
	members.add_child(head)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(420, 200)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	members.add_child(sc)
	body.add_child(GameWindow.button("Disband guild", func():
		Guild.disband()
		Game.message("The guild was disbanded.")))


## The emblem library (owner 2026-10-25: the player's Emblem folder), a page at a time; a file of
## one's own from the button under it.
var _lib_win: GameWindow
var _lib_grid: GridContainer
var _lib_page := 0
var _lib_label: Label
const LIB_PAGE := 96


func _pick_emblem() -> void:
	if not Guild.active():
		return
	if Guild.library().is_empty():
		_pick_file()
		return
	if _lib_win == null:
		_lib_win = GameWindow.new("Guild emblems", Vector2(520, 470))
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(500, 380)
		_lib_grid = GridContainer.new()
		_lib_grid.columns = 12
		sc.add_child(_lib_grid)
		_lib_win.body.add_child(sc)
		var nav := HBoxContainer.new()
		nav.add_child(GameWindow.button("<", func(): _lib_show(_lib_page - 1)))
		_lib_label = GameWindow.label("")
		nav.add_child(_lib_label)
		nav.add_child(GameWindow.button(">", func(): _lib_show(_lib_page + 1)))
		nav.add_child(GameWindow.button("From a file...", func():
			_lib_win.close()
			_pick_file()))
		_lib_win.body.add_child(nav)
		get_parent().add_child(_lib_win)
	_lib_show(_lib_page)
	_lib_win.open()


func _lib_show(page: int) -> void:
	var lib := Guild.library()
	var pages := maxi(1, (lib.size() + LIB_PAGE - 1) / LIB_PAGE)
	_lib_page = clampi(page, 0, pages - 1)
	for c in _lib_grid.get_children():
		c.queue_free()
	for i in range(_lib_page * LIB_PAGE, mini(lib.size(), (_lib_page + 1) * LIB_PAGE)):
		var path := lib[i]
		var b := TextureButton.new()
		b.texture_normal = Guild.library_texture(path)
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.custom_minimum_size = Vector2(36, 36)
		b.tooltip_text = path.get_file().get_basename()
		b.pressed.connect(func():
			Game.message(Guild.set_emblem_from(path))
			_lib_win.close())
		_lib_grid.add_child(b)
	_lib_label.text = "  page %d / %d  " % [_lib_page + 1, pages]


func _pick_file() -> void:
	if _dialog == null:
		_dialog = FileDialog.new()
		_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_dialog.filters = PackedStringArray(["*.png, *.bmp, *.jpg, *.jpeg, *.webp ; Images"])
		_dialog.file_selected.connect(func(p): Game.message(Guild.set_emblem_from(p)))
		add_child(_dialog)
	_dialog.popup_centered(Vector2i(720, 480))


func _online(n: String) -> String:
	for b in get_tree().get_nodes_in_group("population"):
		if b is PopBot and (b as PopBot).display_name == n:
			return "Online · " + Game.current_map_id
	return "Offline"


func _row(n: String, info: String, title: String, editable_name: String, status: String) -> Control:
	var h := HBoxContainer.new()
	var l := GameWindow.label(n)
	l.custom_minimum_size.x = 150
	l.tooltip_text = status
	h.add_child(l)
	var j := GameWindow.label(info)
	j.custom_minimum_size.x = 110
	h.add_child(j)
	var t := LineEdit.new()
	t.text = title
	t.custom_minimum_size.x = 110
	t.text_submitted.connect(func(v):
		if editable_name == "":
			Guild.master_title = v
		else:
			for m in Guild.members:
				if String(m.name) == editable_name:
					m.title = v)
	h.add_child(t)
	var s := GameWindow.label(status)
	s.add_theme_font_size_override("font_size", 11)
	h.add_child(s)
	if editable_name != "":
		h.add_child(GameWindow.button("Expel", func(): Guild.expel(editable_name)))
	return h


## The guild skills: icon (click to use, drag to the hotbar), name, level, what it does.
func _fill_skills() -> void:
	for c in _skills.get_children():
		c.queue_free()
	var left := Guild.wait_left()
	_skill_head.text = ("Every guild skill, at its top level. The four commands share a 5 minute wait%s." %
		((": ready" if left <= 0.0 else ": %d:%02d left" % [int(left) / 60, int(left) % 60]))) if Guild.active() else "Found a guild to use guild skills."
	for id in Guild.SKILLS:
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(212, 46)
		var slot := ItemSlot.new(40)
		var active := not SkillEngine.is_passive(id)
		slot.draggable = active and Guild.active()
		slot.set_payload({"kind": "skill", "id": id})
		slot.activated.connect(func(_p): if active: Game.main.player.use_skill(id))
		slot.tooltip_text = "%s\n%s" % [GameDB.skill(id).get("name", id), Guild.SKILL_TEXT.get(id, "")]
		slot.modulate = Color.WHITE if Guild.active() else Color(0.5, 0.5, 0.55)
		row.add_child(slot)
		var l := GameWindow.label("%s\nLv %d%s" % [GameDB.skill(id).get("name", id), int(GameDB.skill(id).get("max", 1)), "" if active else " · always on"])
		l.add_theme_font_size_override("font_size", 12)
		l.tooltip_text = slot.tooltip_text
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(l)
		_skills.add_child(row)


func refresh() -> void:
	if not visible:
		return
	_fill_skills()
	for c in _list.get_children():
		c.queue_free()
	_emblem.texture = Guild.emblem_texture()
	if not Guild.active():
		_head_label.text = "Not in a guild.  /guild <name> founds one (needs an Emperium)."
		_notice.visible = false
		return
	_notice.visible = true
	_notice.text = Guild.notice
	_head_label.text = "%s   ·   %d / %d members%s" % [Guild.guild_name, Guild.members.size() + 1, Guild.max_members(),
		("   ·   %s EXP" % Hud.commas(Guild.guild_exp)) if Guild.guild_exp > 0 else ""]
	_list.add_child(_row("★ " + PlayerData.char_name, "%s Lv %d" % [JobMeta.display(PlayerData.job), PlayerData.base_level],
		Guild.master_title, "", "Online · " + Game.current_map_id))
	for m in Guild.members:
		_list.add_child(_row(String(m.name), "%s Lv %d" % [JobMeta.display(String(m.job)), int(m.level)],
			String(m.get("title", "Member")), String(m.name), _online(String(m.name))))


func open() -> void:
	super()
	refresh()
