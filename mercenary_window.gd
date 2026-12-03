class_name MercenaryWindow
extends GameWindow
## Alt+R: hired mercenaries, their HP and behaviour.

var _list: VBoxContainer
var _info: Label
var _hire_row: VBoxContainer      ## the guild's classes, A to Z, in a scrolling list
var _hire_list: VBoxContainer
var _hire_msg: Label
var _confirm := ""          ## the mercenary whose Dismiss was clicked once


func _init() -> void:
	super("Mercenaries", Vector2(380, 220))
	_info = GameWindow.label("", true)
	body.add_child(_info)
	_list = VBoxContainer.new()
	body.add_child(_list)
	# Settings > Population "Companions": hiring from this window (free choice, or paid). Every class the guild
	# has, A to Z, in a list that scrolls (owner 2026-11-30: "organize the mercenaries to be hired in an alphabetic
	# order ... add them all, and make it a scrollable window"); a class not yet offered says from which Base Lv
	_hire_row = VBoxContainer.new()
	_hire_row.add_child(GameWindow.label("Hire a mercenary", true))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(360, 230)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_hire_list = VBoxContainer.new()
	_hire_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_hire_list)
	_hire_row.add_child(sc)
	body.add_child(_hire_row)
	_hire_msg = GameWindow.label("", true)
	body.add_child(_hire_msg)


func open() -> void:
	super()
	_hire_msg.text = ""
	_fill_hire()
	refresh()


func _fill_hire() -> void:
	_hire_row.visible = Mercenary.hire_mode() in ["free", "panel"]
	for c in _hire_list.get_children():
		_hire_list.remove_child(c)
		c.queue_free()
	for cls in Mercenary.sorted_classes():
		var row := HBoxContainer.new()
		var lv := int(Mercenary.TIER_LEVEL[String(Mercenary.CLASSES[cls].get("tier", "second"))])
		var hired := PlayerData.mercenaries.has(cls)
		var open_ := Mercenary.unlocked(cls)
		var l := GameWindow.label("%s (%s)" % [Mercenary.label(cls), Mercenary.CLASSES[cls].role], not open_ or hired)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var id := String(cls)
		var b := GameWindow.button("With you" if hired else ("Hire" if open_ else "Base Lv %d" % lv), func():
			_hire_msg.text = Mercenary.hire(id)
			_fill_hire()
			refresh())
		b.disabled = hired or not open_
		b.custom_minimum_size.x = 96
		row.add_child(b)
		_hire_list.add_child(row)


func refresh() -> void:
	if not visible:
		return
	for c in _list.get_children():
		c.queue_free()
	var where := "here or at the Mercenary Guild" if Mercenary.hire_mode() == "free" else ("here" if Mercenary.hire_mode() == "panel" else "at the Mercenary Guild in central Prontera")
	_info.text = "Leading %d / %d (Base Lv 15/30/60/90 unlock more; second classes from Lv 30, transcendent from 90). Hire %s (%s)." % [
		PlayerData.mercenaries.size(), Mercenary.slots_for_level(PlayerData.base_level), where, Mercenary.fee_text()]
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info.custom_minimum_size.x = 360
	for m in Game.main.mercenaries:
		var row := HBoxContainer.new()
		var l := GameWindow.label("%s  Lv %d  HP %d/%d%s" % [m.display_name, m.level, maxi(0, m.hp), m.max_hp, "" if m.is_alive() else " (fainted)"])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var mode := GameWindow.button("Aggressive" if m.aggressive else "Passive", func():
			m.aggressive = not m.aggressive
			refresh())
		row.add_child(mode)
		# send them back to the guild (owner 2026-10-23: "allow player to also remove hired
		# mercenaries through the alt v pop up"); a second click confirms
		var cls: String = m.class_id
		var sure := _confirm == cls
		var drop := GameWindow.button("Sure?" if sure else "Dismiss", func():
			if _confirm == cls:
				_confirm = ""
				Mercenary.dismiss(cls)
				_fill_hire()             # they can be hired again
			else:
				_confirm = cls
			refresh())
		drop.tooltip_text = "Send %s back to the Mercenary Guild" % m.display_name
		row.add_child(drop)
		_list.add_child(row)
	if Game.main.mercenaries.is_empty():
		_list.add_child(GameWindow.label("No mercenaries hired.", true))


func _process(_d: float) -> void:
	if visible and Engine.get_process_frames() % 30 == 0:
		refresh()
