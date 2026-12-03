class_name PartyWindow
extends GameWindow
## Alt+Z: the party: name, members with level, job and HP, expel / leave.

const Ro3Art := preload("res://scripts/ui/ro3_art.gd")

var _list: VBoxContainer
var _head_label: Label


func _init() -> void:
	super("Party", Vector2(300, 260))
	_head_label = GameWindow.label("")
	body.add_child(_head_label)
	_list = VBoxContainer.new()
	body.add_child(_list)
	var row := HBoxContainer.new()
	row.add_child(GameWindow.button("Party settings", _settings))
	row.add_child(GameWindow.button("Leave party", func():
		Party.leave()
		Game.message("You left the party.")))
	body.add_child(row)


func refresh() -> void:
	if not visible:
		return
	for c in _list.get_children():
		c.queue_free()
	_head_label.text = ("Party: " + Party.party_name) if Party.active() else "Not in a party.  /organize <name> to start one."
	if not Party.active():
		return
	_list.add_child(_row("★ " + PlayerData.char_name, "%s Lv %d" % [JobMeta.display(PlayerData.job), PlayerData.base_level],
		float(PlayerData.hp) / maxf(PlayerData.max_hp(), 1.0), "", String(PlayerData.job)))
	var mp := Net.my_party()
	for id in mp.get("peers", []):               # friends online: name, class, HP as their game reports it
		if id == Net.my_id():
			continue
		var prof: Dictionary = Net.peers.get(id, {})
		var where := "" if String(prof.get("map", "")) == Game.current_map_id else "  @ " + WorldMap.display_name(String(prof.get("map", ""))).split(",")[0]
		_list.add_child(_row(("★ " if id == int(mp.get("leader", 0)) else "") + String(prof.get("name", "Friend")),
			"%s Lv %d%s" % [JobMeta.display(String(prof.get("job", "Novice"))), int(prof.get("level", 1)), where], float(prof.get("hp", 1.0)),
			String(prof.get("name", "")) if int(mp.get("leader", 0)) == Net.my_id() else "", String(prof.get("job", ""))))
	for bn in mp.get("bots", []):                # the host's fake players in the party (not this game's own)
		if not Party.is_member(String(bn)):
			_list.add_child(_row(String(bn), "companion", 1.0, String(bn) if int(mp.get("leader", 0)) == Net.my_id() else ""))
	if not Party.members.is_empty():
		# the companions' orders, all at once (owner 2026-11-14: behaviour control on Alt+Z)
		var all := HBoxContainer.new()
		all.add_child(GameWindow.label("All companions:"))
		all.add_child(_mode_pick(""))
		_list.add_child(all)
	for m in Party.members:
		var b := Party.node(String(m.name))
		var hpr := float(b.hp) / maxf(b.max_hp, 1.0) if b else 1.0
		var r := _row(String(m.name), "%s Lv %d" % [JobMeta.display(String(m.job)), int(m.level)], hpr, String(m.name), String(m.job))
		((r as VBoxContainer).get_child(0) as HBoxContainer).add_child(_mode_pick(String(m.name)))
		_list.add_child(r)


func _row(n: String, info: String, hp: float, expel: String, job := "") -> Control:
	var v := VBoxContainer.new()
	var h := HBoxContainer.new()
	var icon := Ro3Art.job(job, true) if job != "" else null    # the member's class (RO3's icon)
	if icon:
		var t := TextureRect.new()
		t.texture = icon
		t.custom_minimum_size = Vector2(20, 20)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.tooltip_text = JobMeta.display(job)
		h.add_child(t)
	var l := GameWindow.label("%s  ·  %s" % [n, info])
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	if expel != "":
		h.add_child(GameWindow.button("Expel", func():
			Party.expel(expel)
			Game.message("%s left the party." % expel)))
	v.add_child(h)
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.value = hp
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 6)
	v.add_child(bar)
	return v


## How a companion fights (Party.MODES); "" = every companion.
func _mode_pick(who: String) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	var cur := Party.mode_of(who) if who != "" else ""
	for i in Party.MODES.size():
		var md: String = Party.MODES[i]
		o.add_item(String(Party.MODE_NAMES[md]), i)
		o.set_item_tooltip(i, String(Party.MODE_TIPS[md]))
		if md == cur:
			o.select(i)
	if who == "":
		var modes: Array = Party.members.map(func(m): return String(m.get("mode", "assist")))
		o.select(Party.MODES.find(modes[0]) if modes.all(func(x): return x == modes[0]) else -1)
	o.tooltip_text = "How %s fights" % (who if who != "" else "your companions")
	o.item_selected.connect(func(i: int):
		var md: String = Party.MODES[i]
		Party.set_mode(who, md)
		Game.message("%s: %s. %s" % [who if who != "" else "Companions", String(Party.MODE_NAMES[md]), String(Party.MODE_TIPS[md])])
		refresh())
	return o


func _process(_d: float) -> void:
	if visible and Engine.get_process_frames() % 30 == 0:
		# (not while a companion's orders list is open: the rebuild would close it)
		for o in _list.find_children("*", "OptionButton", true, false):
			if (o as OptionButton).get_popup().visible:
				return
		refresh()



var _settings_win: GameWindow


func _settings() -> void:
	if not Party.active():
		Game.message("Organize a party first (/organize <name>).", Game.COLOR_WARN)
		return
	if _settings_win == null:
		_settings_win = GameWindow.new("Party Settings", Vector2(280, 150))
		var ex := OptionButton.new()
		ex.add_item("EXP: Each Take")
		ex.add_item("EXP: Even Share")
		ex.item_selected.connect(func(i): Party.set_modes("even" if i == 1 else "each", Party.item_share))
		var it := OptionButton.new()
		it.add_item("Items: Each Take")
		it.add_item("Items: Party Share")
		it.item_selected.connect(func(i): Party.set_modes(Party.exp_share, "party" if i == 1 else "each"))
		_settings_win.body.add_child(ex)
		_settings_win.body.add_child(it)
		_settings_win.body.add_child(GameWindow.button("Close", func(): _settings_win.close()))
		_settings_win.set_meta("ex", ex)
		_settings_win.set_meta("it", it)
		get_parent().add_child(_settings_win)
	(_settings_win.get_meta("ex") as OptionButton).select(1 if Party.exp_share == "even" else 0)
	(_settings_win.get_meta("it") as OptionButton).select(1 if Party.item_share == "party" else 0)
	_settings_win.open()
	_settings_win.position = position + Vector2(size.x + 8, 0)
