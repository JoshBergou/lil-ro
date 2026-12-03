class_name NetWindow
extends GameWindow
## Play Online (Esc menu, /online): host a game and share its invite link, or join a friend's
## (owner 2026-11-09, "like it happens on Ragnarok Offline").

var _status: Label
var _link: LineEdit
var _join: LineEdit
var _host_b: Button
var _leave_b: Button


func _init() -> void:
	super("Play Online", Vector2(440, 270))
	var intro := GameWindow.label("Host a game and send friends the link, or paste a friend's link to join them.", true)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size.x = 400
	body.add_child(intro)
	_status = GameWindow.label(Net.status)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 400
	body.add_child(_status)
	_link = LineEdit.new()
	_link.editable = false
	_link.placeholder_text = "your invite link shows here"
	body.add_child(_link)
	var row := HBoxContainer.new()
	body.add_child(row)
	_host_b = GameWindow.button("Host a game", _host)
	row.add_child(_host_b)
	row.add_child(GameWindow.button("Copy link", _copy))
	_join = LineEdit.new()
	_join.placeholder_text = "rnd://address:%d" % Net.PORT
	body.add_child(_join)
	var row2 := HBoxContainer.new()
	body.add_child(row2)
	row2.add_child(GameWindow.button("Join", _join_game))
	_leave_b = GameWindow.button("Leave", _leave)
	row2.add_child(_leave_b)
	Net.changed.connect(_refresh)
	_refresh()


func _host() -> void:
	Game.message(Net.host())


func _copy() -> void:
	if Net.link == "":
		Game.message("Host a game first: the link appears here.", Game.COLOR_WARN)
		return
	DisplayServer.clipboard_set(Net.link)
	Game.message("Invite link copied: %s" % Net.link)


func _join_game() -> void:
	Game.message(Net.join(_join.text))


func _leave() -> void:
	Game.message(Net.leave())


func _refresh() -> void:
	_status.text = Net.status + ("\nOnline with %d friend(s)." % Net.peers.size() if Net.connected() else "")
	_link.text = Net.link
	_host_b.disabled = Net.is_online()
	_leave_b.disabled = not Net.is_online()
