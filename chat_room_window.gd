class_name ChatRoomWindow
extends GameWindow
## A chat room (Alt+C in RO): its title, the people inside and what they say. Fake players
## (Population) open rooms in towns and chat in them; the player can open one (Alt+C) or join.

var _owner: Node = null
var _log: RichTextLabel
var _members: Label
var _input: LineEdit
var _t := 0.0


func _init() -> void:
	super("Chat Room", Vector2(380, 320))
	_members = GameWindow.label("", true)
	body.add_child(_members)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(360, 190)
	body.add_child(_log)
	var row := HBoxContainer.new()
	_input = LineEdit.new()
	_input.placeholder_text = "Say something..."
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.text_submitted.connect(func(t): _say(t))
	row.add_child(_input)
	row.add_child(GameWindow.button("Leave", func(): close()))
	body.add_child(row)


func open_room(owner_node: Node) -> void:
	_owner = owner_node
	var title := String(owner_node.get_meta("balloon_text", "Chat"))
	var who := String(owner_node.get("display_name")) if "display_name" in owner_node else PlayerData.char_name
	set_title("💬 " + title)
	_members.text = "Members: %s (owner)%s" % [who, "" if owner_node is Player else ", " + PlayerData.char_name]
	_log.text = "[color=#99a]You entered the chat room '%s'.[/color]" % title
	open()
	position = (get_viewport_rect().size - custom_minimum_size) / 2
	_input.grab_focus()


func _say(t: String) -> void:
	if t.strip_edges() == "":
		return
	_log.append_text("\n[b]%s:[/b] %s" % [PlayerData.char_name, t.replace("[", "[lb]")])
	_input.text = ""


func _process(delta: float) -> void:
	if not visible or _owner == null or not is_instance_valid(_owner) or _owner is Player:
		return
	_t -= delta
	if _t <= 0.0:       # the room's owner keeps chatting
		_t = randf_range(5.0, 12.0)
		var lines := Population.chat_lines(["banter", "party", "shop", "question", "idle"].pick_random())
		if not lines.is_empty():
			_log.append_text("\n[b]%s:[/b] %s" % [String(_owner.display_name), String(lines.pick_random()).replace("[", "[lb]").replace("{map}", Game.current_map_id)])
