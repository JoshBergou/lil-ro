class_name FriendsWindow
extends GameWindow
## Alt+H: the friend list. Add players from their right-click menu; shows who is online (on this
## map), whisper, remove. Saved with the character (PlayerData.friends).

var _list: VBoxContainer


func _init() -> void:
	super("Friends", Vector2(300, 320))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(280, 260)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)


static func bot_named(n: String) -> PopBot:
	for b in Game.main.get_tree().get_nodes_in_group("population"):
		if b is PopBot and b.display_name == n:
			return b
	return null


static func add(b: PopBot) -> String:
	for f in PlayerData.friends:
		if String(f.name) == b.display_name:
			return "%s is already your friend." % b.display_name
	if PlayerData.friends.size() >= 40:
		return "Your friend list is full."
	PlayerData.friends.append({"name": b.display_name, "job": b.job, "level": b.level})
	if Game.main.ui.friends.visible:
		Game.main.ui.friends.refresh()
	return "%s is now your friend." % b.display_name


func refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	if PlayerData.friends.is_empty():
		_list.add_child(GameWindow.label("No friends yet. Right-click a player and choose \"Add to friends\".", true))
		return
	_list.add_child(GameWindow.label("%d / 40" % PlayerData.friends.size()))
	for f in PlayerData.friends:
		var b := bot_named(String(f.name))
		if b != null:
			f.job = b.job
			f.level = b.level
		var row := HBoxContainer.new()
		var l := GameWindow.label("%s %s  (%s Lv %d)" % ["●" if b != null else "○", f.name, JobMeta.display(String(f.job)), int(f.level)], true)
		l.modulate = Color(0.6, 1.0, 0.6) if b != null else Color(0.65, 0.65, 0.7)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var fname := String(f.name)
		if b != null:
			row.add_child(GameWindow.button("Whisper", func(): BotChat.whisper(fname)))
		row.add_child(GameWindow.button("Remove", func():
			PlayerData.friends = PlayerData.friends.filter(func(e): return String(e.name) != fname)
			refresh()))
		_list.add_child(row)


func open() -> void:
	super()
	refresh()


func _process(_d: float) -> void:
	if visible and Engine.get_process_frames() % 60 == 0:
		refresh()
