class_name DatabaseWindow
extends GameWindow
## Settings > Tools > Database (after Ragnarok Offline's database browser): the tables on the
## left (DbTables), the open table's rows on the right with a filter and pages. Editing starts
## off; with it on, cells can be changed, rows of bags and storage added or deleted, and
## everything is reviewed and saved together (a backup of every account is taken first).

const PAGE := 100

var _tables: ItemList
var _search: LineEdit
var _filter: LineEdit
var _grid: Tree
var _heading: Label
var _page_label: Label
var _edit: Button
var _save: Button
var _discard: Button
var _add_row: HBoxContainer
var _add_id: LineEdit
var _add_amount: SpinBox
var _add_owner: OptionButton
var _status: Label
var _review: VBoxContainer
var _review_list: Label

var table := ""
var editing := false
var _rows: Array = []          ## the open table's rows after the filter
var _page := 0
var staged: Dictionary = {}    ## row id -> {table, key, set: {}, delete}
var inserts: Array = []        ## [{table, insert: {}}]


func _init() -> void:
	super("Database", Vector2(980, 600))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	body.add_child(top)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(190, 0)
	top.add_child(left)
	_search = LineEdit.new()
	_search.placeholder_text = "Find a table"
	_search.text_changed.connect(func(_t): _fill_tables())
	left.add_child(_search)
	_tables = ItemList.new()
	_tables.custom_minimum_size = Vector2(190, 470)
	_tables.item_selected.connect(func(i): open_table(String(_tables.get_item_metadata(i))))
	left.add_child(_tables)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(right)
	var bar := HBoxContainer.new()
	_heading = GameWindow.label("Pick a table")
	_heading.custom_minimum_size.x = 220
	bar.add_child(_heading)
	_filter = LineEdit.new()
	_filter.placeholder_text = "Filter rows (any column contains…)"
	_filter.custom_minimum_size.x = 260
	_filter.text_changed.connect(func(_t):
		_page = 0
		_load_rows())
	bar.add_child(_filter)
	bar.add_child(GameWindow.button("◀", func():
		_page = maxi(0, _page - 1)
		_paint()))
	_page_label = GameWindow.label("", true)
	bar.add_child(_page_label)
	bar.add_child(GameWindow.button("▶", func():
		_page = mini(_page + 1, maxi(0, (_rows.size() - 1) / PAGE))
		_paint()))
	_edit = GameWindow.button("Editing: off", _toggle_edit)
	bar.add_child(_edit)
	right.add_child(bar)
	_grid = Tree.new()
	_grid.custom_minimum_size = Vector2(760, 400)
	_grid.hide_root = true
	_grid.column_titles_visible = true
	_grid.select_mode = Tree.SELECT_ROW
	_grid.item_edited.connect(_on_edited)
	_grid.button_clicked.connect(_on_button)
	right.add_child(_grid)
	_add_row = HBoxContainer.new()
	_add_row.add_child(GameWindow.label("Add an item to"))
	_add_owner = OptionButton.new()
	_add_row.add_child(_add_owner)
	_add_id = LineEdit.new()
	_add_id.placeholder_text = "item id (e.g. Red_Potion)"
	_add_id.custom_minimum_size.x = 200
	_add_row.add_child(_add_id)
	_add_amount = SpinBox.new()
	_add_amount.min_value = 1
	_add_amount.max_value = 30000
	_add_amount.value = 1
	_add_row.add_child(_add_amount)
	_add_row.add_child(GameWindow.button("Add row", _add))
	_add_row.visible = false
	right.add_child(_add_row)
	var bottom := HBoxContainer.new()
	_status = GameWindow.label("No changes", true)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	bottom.add_child(_status)
	_discard = GameWindow.button("Discard", discard)
	bottom.add_child(_discard)
	_save = GameWindow.button("Review and save…", _open_review)
	bottom.add_child(_save)
	bottom.add_child(GameWindow.button("Close", close))
	body.add_child(bottom)
	_review = VBoxContainer.new()
	_review.visible = false
	_review.add_child(SettingsWindow.header("Review changes"))
	_review_list = GameWindow.label("", true)
	_review_list.autowrap_mode = TextServer.AUTOWRAP_WORD
	_review_list.custom_minimum_size.x = 940
	_review.add_child(_review_list)
	var rb := HBoxContainer.new()
	rb.add_child(GameWindow.button("Back", func(): _review.visible = false))
	rb.add_child(GameWindow.button("Save", func(): save()))
	_review.add_child(rb)
	body.add_child(_review)


func open() -> void:
	super()
	reset_size()
	position = ((get_viewport_rect().size - size) / 2).round()
	_fill_tables()
	_paint_header()


func _fill_tables() -> void:
	_tables.clear()
	var q := _search.text.strip_edges().to_lower()
	for t in DbTables.tables():
		if q != "" and not String(t.name).contains(q):
			continue
		var i := _tables.add_item("%s%s  (%d)%s" % [t.name, " •" if _dirty_tables().has(t.name) else "", t.rows, "  read-only" if t.game else ""])
		_tables.set_item_metadata(i, t.name)
		if t.name == table:
			_tables.select(i)


func open_table(t: String) -> void:
	table = t
	_page = 0
	_load_rows()


func _load_rows() -> void:
	var all := DbTables.rows(table)
	var q := _filter.text.strip_edges().to_lower()
	_rows = all if q == "" else all.filter(func(r): return (r as Dictionary).values().any(func(v): return str(v).to_lower().contains(q)))
	_paint()


func _row_id(key: Dictionary) -> String:
	return table + "|" + JSON.stringify(key)


func _paint() -> void:
	var cols := DbTables.columns(table)
	_grid.clear()
	_grid.columns = cols.size() + 1
	for i in cols.size():
		_grid.set_column_title(i, String(cols[i][0]))
		_grid.set_column_expand(i, true)
		_grid.set_column_custom_minimum_width(i, 70)
	_grid.set_column_title(cols.size(), "")
	_grid.set_column_expand(cols.size(), false)
	_grid.set_column_custom_minimum_width(cols.size(), 64)
	var root := _grid.create_item()
	var from := _page * PAGE
	for r in _rows.slice(from, from + PAGE):
		var row: Dictionary = r
		var key := DbTables.key_of(table, row)
		var st: Dictionary = staged.get(_row_id(key), {})
		var it := _grid.create_item(root)
		it.set_metadata(0, key)
		for i in cols.size():
			var c := String(cols[i][0])
			var v = (st.get("set", {}) as Dictionary).get(c, row.get(c))
			it.set_text(i, JSON.stringify(v) if cols[i][1] == "json" else str(v))
			it.set_editable(i, editing and bool(cols[i][2]) and DbTables.editable(table) and not st.get("delete", false))
			if (st.get("set", {}) as Dictionary).has(c):
				it.set_custom_color(i, Color(0.95, 0.7, 0.25))
			if st.get("delete", false):
				it.set_custom_color(i, Color(0.85, 0.3, 0.25))
		if editing and DbTables.GROWS.has(table):
			it.add_button(cols.size(), null, 0, false, "Undo delete" if st.get("delete", false) else "Delete")
			it.set_text(cols.size(), "undo" if st.get("delete", false) else "delete")
	for ins in inserts:
		if String(ins.table) != table:
			continue
		var it := _grid.create_item(root)
		for i in cols.size():
			it.set_text(i, str((ins.insert as Dictionary).get(String(cols[i][0]), "(new)")))
			it.set_custom_color(i, Color(0.4, 0.8, 0.45))
	var pages := maxi(1, int(ceil(_rows.size() / float(PAGE))))
	_page_label.text = "%d / %d" % [_page + 1, pages]
	_heading.text = "%s · %d rows%s" % [table, _rows.size(), "" if DbTables.editable(table) else " · read-only"]
	_add_row.visible = editing and DbTables.GROWS.has(table)
	if _add_row.visible:
		_fill_owners()
	_paint_header()


func _fill_owners() -> void:
	_add_owner.clear()
	if table == "storage":
		for a in DbTables.rows("accounts"):
			_add_owner.add_item("%s's storage" % a.user)
			_add_owner.set_item_metadata(_add_owner.item_count - 1, {"user": a.user})
	else:
		for c in DbTables.rows("characters"):
			_add_owner.add_item("%s (%s, slot %d)" % [c.char_name, c.user, c.slot])
			_add_owner.set_item_metadata(_add_owner.item_count - 1, {"user": c.user, "slot": c.slot})


func _toggle_edit() -> void:
	editing = not editing
	_paint()


func _on_edited() -> void:
	var it := _grid.get_edited()
	var col := _grid.get_edited_column()
	var cols := DbTables.columns(table)
	var c := String(cols[col][0])
	var kind := String(cols[col][1])
	var key: Dictionary = it.get_metadata(0)
	var v = DbTables.parse(kind, it.get_text(col))
	var why := "" if v != null else "%s needs a %s value." % [c, kind]
	if why == "":
		why = DbTables.check(table, c, v)
	if why != "":
		_status.text = why
		_paint()
		return
	var id := _row_id(key)
	if not staged.has(id):
		staged[id] = {"table": table, "key": key, "set": {}}
	staged[id].set[c] = v
	_paint()


func _on_button(it: TreeItem, _col: int, _id: int, _mouse: int) -> void:
	var key: Dictionary = it.get_metadata(0)
	var id := _row_id(key)
	if staged.has(id) and staged[id].get("delete", false):
		staged.erase(id)
	else:
		staged[id] = {"table": table, "key": key, "delete": true}
	_paint()


func _add() -> void:
	var id := _add_id.text.strip_edges()
	if not GameDB.has_item(id):
		_status.text = "%s isn't an item." % id
		return
	if _add_owner.selected < 0:
		return
	var owner: Dictionary = _add_owner.get_item_metadata(_add_owner.selected)
	var ins := owner.duplicate()
	ins["id"] = id
	ins["amount"] = int(_add_amount.value)
	inserts.append({"table": table, "insert": ins})
	_add_id.text = ""
	_paint()


func changes() -> Array:
	var out: Array = []
	for s in staged.values():
		if s.get("delete", false) or not (s.get("set", {}) as Dictionary).is_empty():
			out.append(s)
	return out + inserts


func _dirty_tables() -> Dictionary:
	var d := {}
	for c in changes():
		d[String(c.table)] = true
	return d


func _paint_header() -> void:
	var n := changes().size()
	_status.text = "No changes" if n == 0 else "%d change%s staged" % [n, "" if n == 1 else "s"]
	_save.disabled = n == 0
	_discard.disabled = n == 0
	_edit.text = "Editing: on" if editing else "Editing: off"
	if editing:
		_edit.add_theme_color_override("font_color", Color(0.9, 0.35, 0.3))
	else:
		_edit.remove_theme_color_override("font_color")


func discard() -> void:
	staged.clear()
	inserts.clear()
	_review.visible = false
	if table != "":
		_paint()
	_paint_header()


func _open_review() -> void:
	var lines := PackedStringArray()
	for c in changes():
		if c.has("insert"):
			lines.append("+ %s: add %s" % [c.table, JSON.stringify(c.insert)])
		elif c.get("delete", false):
			lines.append("− %s %s: delete the row" % [c.table, JSON.stringify(c.key)])
		else:
			lines.append("~ %s %s: %s" % [c.table, JSON.stringify(c.key), JSON.stringify(c.set)])
	lines.append("")
	lines.append("All changes are saved together. Your game is saved first and every account is backed up; the character you're playing is read back in.")
	_review_list.text = "\n".join(lines)
	_review.visible = true


func save() -> Dictionary:
	var r := DbTables.apply(changes())
	_review.visible = false
	if String(r.error) != "":
		_status.text = String(r.error)
		return r
	staged.clear()
	inserts.clear()
	if table != "":
		_load_rows()
	_fill_tables()
	_paint_header()
	_status.text = "Saved %d change%s. Backup: %s" % [r.applied, "" if int(r.applied) == 1 else "s", r.backup]
	return r
