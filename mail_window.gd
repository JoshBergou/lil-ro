class_name MailWindow
extends GameWindow
## Alt+M (and /mail): the mailbox (scripts/world/mail.gd). Inbox: the letters, newest first, unread
## marked, a clip on those still carrying items or zeny; a letter's words, what it carries, and
## Take items / Take zeny / Reply / Send back / Delete. Write: to whom (this computer's characters,
## friends online, players met before), title, message, up to five items from the bag (click one to
## attach it, click an attachment to take it off), zeny, and the fee.

var _tabs: Array[Button] = []
var _inbox: Control
var _write: Control
var _list: VBoxContainer
var _view: VBoxContainer
var _open_id := ""
var _to: LineEdit
var _subject: LineEdit
var _body: TextEdit
var _zeny: SpinBox
var _fee: Label
var _att_row: HBoxContainer
var _bag: GridContainer
var _attach: Array = []          ## [[uid, amount]]


func _init() -> void:
	super("Mail", Vector2(600, 440))
	var tabs := HBoxContainer.new()
	for t in [["Inbox", "inbox"], ["Write", "write"]]:
		var b := GameWindow.button(t[0], func(): _show(t[1]))
		b.toggle_mode = true
		_tabs.append(b)
		tabs.add_child(b)
	body.add_child(tabs)
	_inbox = _build_inbox()
	_write = _build_write()
	body.add_child(_inbox)
	body.add_child(_write)
	_show("inbox")


func open() -> void:
	super()
	_refresh()


func _show(which: String) -> void:
	_inbox.visible = which == "inbox"
	_write.visible = which == "write"
	_tabs[0].button_pressed = which == "inbox"
	_tabs[1].button_pressed = which == "write"
	_refresh()


func _refresh() -> void:
	if not is_inside_tree():
		return
	_tabs[0].text = "Inbox (%d)" % Mail.unread() if Mail.unread() > 0 else "Inbox"
	if _inbox.visible:
		_fill_list()
		_fill_view()
	else:
		_fill_bag()
		_fill_attach()


# ------------------------------------------------------------------ inbox

func _build_inbox() -> Control:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(230, 330)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	row.add_child(sc)
	var vs := ScrollContainer.new()
	vs.custom_minimum_size = Vector2(330, 330)
	vs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_view = VBoxContainer.new()
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vs.add_child(_view)
	row.add_child(vs)
	return row


func _clear(c: Node) -> void:
	for k in c.get_children():
		c.remove_child(k)
		k.queue_free()


func _fill_list() -> void:
	_clear(_list)
	var letters: Array = PlayerData.mailbox.duplicate()
	letters.sort_custom(func(a, b): return int(a.get("time", 0)) > int(b.get("time", 0)))
	if letters.is_empty():
		_list.add_child(GameWindow.label("No letters.", true))
	for l in letters:
		var full := not (l.get("items", []) as Array).is_empty() or int(l.get("zeny", 0)) > 0
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size = Vector2(220, 0)
		b.text = "%s%s%s  ·  %s" % ["● " if not bool(l.get("read", false)) else "", "📎 " if full else "", String(l.get("from", "?")), String(l.get("title", ""))]
		b.tooltip_text = "%s\n%s" % [String(l.get("title", "")), _date(int(l.get("time", 0)))]
		b.toggle_mode = true
		b.button_pressed = String(l.get("id", "")) == _open_id
		var id := String(l.get("id", ""))
		b.pressed.connect(func():
			_open_id = id
			var lt := Mail.find(id)
			if not lt.is_empty() and not bool(lt.get("read", false)):
				lt["read"] = true
				PlayerData.changed.emit()          # (the HUD's envelope counts down / goes)
			_refresh())
		_list.add_child(b)
	var out := Mail.pending()
	if not out.is_empty():
		_list.add_child(GameWindow.label("Outbox: %d waiting (%s)" % [out.size(), ", ".join(out.map(func(l): return String(l.get("to", ""))))], true))


func _fill_view() -> void:
	_clear(_view)
	var l := Mail.find(_open_id)
	if l.is_empty():
		_view.add_child(GameWindow.label("Choose a letter.", true))
		return
	_view.add_child(GameWindow.label("From %s  ·  %s" % [String(l.get("from", "?")), _date(int(l.get("time", 0)))], true))
	var t := GameWindow.label(String(l.get("title", "")))
	t.add_theme_font_size_override("font_size", 16)
	_view.add_child(t)
	var msg := GameWindow.label(String(l.get("body", "")))
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(320, 0)
	_view.add_child(msg)
	if String(l.get("kind", "")) == "returned":
		_view.add_child(GameWindow.label("Sent back to you. Returned letters are deleted %d days after they come back." % Mail.DELETE_DAYS, true))
	var items: Array = l.get("items", [])
	if not items.is_empty():
		var row := HBoxContainer.new()
		for it in items:
			row.add_child(_icon(String(it.id), int(it.amount), int(it.get("refine", 0))))
		_view.add_child(row)
	if int(l.get("zeny", 0)) > 0:
		_view.add_child(GameWindow.label("%s zeny" % Mail._z(int(l.zeny))))
	var acts := HFlowContainer.new()
	if not items.is_empty():
		acts.add_child(GameWindow.button("Take items", func(): _say(Mail.take_items(_open_id))))
	if int(l.get("zeny", 0)) > 0:
		acts.add_child(GameWindow.button("Take zeny", func(): _say(Mail.take_zeny(_open_id))))
	acts.add_child(GameWindow.button("Reply", func():
		_to.text = String(l.get("from", ""))
		_subject.text = ("Re: " + String(l.get("title", ""))).left(Mail.TITLE_MAX)
		_show("write")))
	if String(l.get("kind", "")) != "returned" and String(l.get("from", "")) != PlayerData.char_name:
		acts.add_child(GameWindow.button("Send back", func():
			_say(Mail.send_back(_open_id))
			_open_id = ""))
	acts.add_child(GameWindow.button("Delete", func():
		var why := Mail.delete(_open_id)
		if why == "":
			_open_id = ""
		_say(why)))
	_view.add_child(acts)


func _say(why: String) -> void:
	if why != "":
		Game.message(why, Game.COLOR_WARN)
	_refresh()


func _date(t: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(t)
	return "%04d-%02d-%02d %02d:%02d" % [d.year, d.month, d.day, d.hour, d.minute]


func _icon(id: String, n: int, refine := 0, on_click := Callable()) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(46, 46)
	var pic := TextureRect.new()
	pic.texture = GameDB.icon(id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 5
	pic.offset_top = 5
	pic.offset_right = -5
	pic.offset_bottom = -5
	b.add_child(pic)
	if n > 1:
		var cnt := Label.new()
		cnt.text = str(n)
		cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cnt.add_theme_font_size_override("font_size", 11)
		cnt.add_theme_constant_override("outline_size", 4)
		cnt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		cnt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		cnt.offset_left = -26
		cnt.offset_top = -17
		cnt.offset_right = -3
		cnt.offset_bottom = -1
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_child(cnt)
	b.tooltip_text = "%s%s%s" % ["+%d " % refine if refine > 0 else "", GameDB.item_name(id), " x%d" % n if n > 1 else ""]
	if on_click.is_valid():
		b.pressed.connect(on_click)
	else:
		b.focus_mode = Control.FOCUS_NONE
	return b


# ------------------------------------------------------------------ write

func _build_write() -> Control:
	var v := VBoxContainer.new()
	var r1 := HBoxContainer.new()
	r1.add_child(GameWindow.label("To"))
	_to = LineEdit.new()
	_to.placeholder_text = "a character's name"
	_to.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_child(_to)
	var pick := MenuButton.new()
	pick.text = "▾"
	pick.tooltip_text = "Your characters, friends online and players you've met"
	pick.about_to_popup.connect(func():
		var pm := pick.get_popup()
		pm.clear()
		for r in Mail.recipients():
			pm.add_item("%s  (%s)" % [r.name, r.where])
			pm.set_item_metadata(pm.item_count - 1, String(r.name)))
	pick.get_popup().index_pressed.connect(func(i: int): _to.text = String(pick.get_popup().get_item_metadata(i)))
	r1.add_child(pick)
	v.add_child(r1)
	var r2 := HBoxContainer.new()
	r2.add_child(GameWindow.label("Title"))
	_subject = LineEdit.new()
	_subject.max_length = Mail.TITLE_MAX
	_subject.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(_subject)
	v.add_child(r2)
	_body = TextEdit.new()
	_body.custom_minimum_size = Vector2(0, 90)
	_body.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_body.placeholder_text = "Your message (up to %d characters)" % Mail.BODY_MAX
	_body.text_changed.connect(func():
		if _body.text.length() > Mail.BODY_MAX:
			_body.text = _body.text.left(Mail.BODY_MAX)
			_body.set_caret_column(_body.text.length()))
	v.add_child(_body)
	v.add_child(GameWindow.label("Attached (click to take off):", true))
	_att_row = HBoxContainer.new()
	_att_row.custom_minimum_size = Vector2(0, 48)
	v.add_child(_att_row)
	v.add_child(GameWindow.label("Your bag (click an item to attach it):", true))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 104)
	_bag = GridContainer.new()
	_bag.columns = 11
	sc.add_child(_bag)
	v.add_child(sc)
	var r3 := HBoxContainer.new()
	r3.add_child(GameWindow.label("Zeny"))
	_zeny = SpinBox.new()
	_zeny.min_value = 0
	_zeny.max_value = 1000000000
	_zeny.step = 1
	_zeny.value_changed.connect(func(_x): _fill_attach())
	r3.add_child(_zeny)
	_fee = GameWindow.label("", true)
	_fee.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r3.add_child(_fee)
	r3.add_child(GameWindow.button("Send", _send))
	v.add_child(r3)
	return v


func _fill_bag() -> void:
	_clear(_bag)
	var used := {}
	for a in _attach:
		used[int(a[0])] = int(a[1])
	for e in PlayerData.inventory:
		var uid := int(e.uid)
		if PlayerData.is_uid_equipped(uid) or not Mail.mailable(String(e.id)):
			continue
		var left := int(e.amount) - int(used.get(uid, 0))
		if left <= 0:
			continue
		_bag.add_child(_icon(String(e.id), left, int(e.get("refine", 0)), func(): _add(uid)))


func _add(uid: int) -> void:
	if _attach.size() >= Mail.MAX_ITEMS:
		Game.message("A letter carries %d items at most." % Mail.MAX_ITEMS, Game.COLOR_WARN)
		return
	var e := PlayerData.entry(uid)
	if e.is_empty():
		return
	var n := 1
	if int(e.amount) > 1:
		n = await Game.main.ui.amount.ask("Attach how many %s?" % GameDB.item_name(String(e.id)), int(e.amount))
	if n <= 0:
		return
	_attach.append([uid, n])
	_refresh()


func _fill_attach() -> void:
	_clear(_att_row)
	for i in _attach.size():
		var a: Array = _attach[i]
		var e := PlayerData.entry(int(a[0]))
		if e.is_empty():
			continue
		var k := i
		_att_row.add_child(_icon(String(e.id), int(a[1]), int(e.get("refine", 0)), func():
			_attach.remove_at(k)
			_refresh()))
	var z := int(_zeny.value)
	_fee.text = "Fee %s z  (%s a item, %d%% of the zeny)" % [Mail._z(Mail.fee(_attach.size(), z)), Mail._z(Mail.ITEM_FEE), Mail.ZENY_FEE]


func _send() -> void:
	var why := Mail.send(_to.text, _subject.text, _body.text, _attach, int(_zeny.value))
	if why != "":
		Game.message(why, Game.COLOR_WARN)
		return
	Game.message("Letter sent to %s." % _to.text.strip_edges(), Game.COLOR_GOOD)
	_attach.clear()
	_subject.text = ""
	_body.text = ""
	_zeny.value = 0
	_refresh()
