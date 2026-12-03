class_name CompoundWindow
extends GameWindow
## Double-click a card or an enchant stone: lists the gear it fits (equipped first, then the
## inventory) and compounds it into the chosen piece. Cards need a free slot; an enchant stone goes
## into a free socket (four, less the card slots), and on a full piece it takes the first stone's
## place (the Universal Enchanter lets you choose which). Compounding can't be undone.

var _item := ""
var _intro: Label
var _list: ItemList
var _info: Label
var _ok: Button
var _targets: Array = []


func _init() -> void:
	super("Compound", Vector2(400, 360))
	_intro = GameWindow.label("")
	_intro.autowrap_mode = TextServer.AUTOWRAP_WORD
	_intro.custom_minimum_size.x = 380
	body.add_child(_intro)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(380, 220)
	_list.fixed_icon_size = Vector2i(28, 28)
	_list.item_selected.connect(func(_i): _update_info())
	_list.item_activated.connect(func(_i): _confirm())
	body.add_child(_list)
	_info = GameWindow.label("", true)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info.custom_minimum_size.x = 380
	body.add_child(_info)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	_ok = GameWindow.button("Compound", _confirm)
	row.add_child(_ok)
	row.add_child(GameWindow.button("Cancel", close))
	body.add_child(row)
	PlayerData.inventory_changed.connect(func(): if visible: _fill())


func ask(item_id: String) -> void:
	_item = item_id
	var enchant := GameDB.item_type(item_id) == "enchant"
	set_title(("Enchant with " if enchant else "Compound ") + GameDB.item_name(item_id))
	_intro.text = ("Choose the gear to enchant. A piece holds four stones, less its card slots." if enchant
		else "Choose the gear to put %s into. Only gear with a free card slot is listed." % GameDB.item_name(item_id))
	_ok.text = "Enchant" if enchant else "Compound"
	_fill()
	open()
	reset_size()
	position = (get_viewport_rect().size - custom_minimum_size) / 2


func _fill() -> void:
	_list.clear()
	_targets = PlayerData.compound_targets(_item)
	for t in _targets:
		var e := PlayerData.entry(int(t.uid))
		var text := PlayerData.full_name(e)
		if GameDB.item_type(_item) == "card":
			text += "   (%d free slot%s)" % [int(t.free), "" if int(t.free) == 1 else "s"]
		else:
			text += "   " + tr("(%d of %d stones)") % [Array(t.stones).size(), int(t.room)]
		if t.equipped:
			text = "[E] " + text
		_list.add_item(text, GameDB.icon(String(t.id)))
	if _targets.is_empty():
		_list.add_item("No gear you carry can take this %s." % ("stone" if GameDB.item_type(_item) == "enchant" else "card"))
		_list.set_item_disabled(0, true)
	else:
		_list.select(0)
	_update_info()


func _update_info() -> void:
	var sel := _list.get_selected_items()
	_ok.disabled = sel.is_empty() or _targets.is_empty() or PlayerData.count(_item) <= 0
	if _ok.disabled:
		_info.text = ""
		return
	var t: Dictionary = _targets[sel[0]]
	if GameDB.item_type(_item) == "enchant" and _full(t):
		_info.text = tr("Every socket is taken: it replaces %s. The Universal Enchanter in Prontera lets you choose which.") % GameDB.item_name(String(t.stones[0]))
	else:
		_info.text = ("The Card Exchanger in Prontera can take it out again. %d %s left." if GameDB.item_type(_item) == "card"
			else "This can't be undone. %d %s left.") % [PlayerData.count(_item), GameDB.item_name(_item)]


## An enchant target with a stone in every socket.
static func _full(t: Dictionary) -> bool:
	return Array(t.get("stones", [])).size() >= int(t.get("room", 1))


func _confirm() -> void:
	var sel := _list.get_selected_items()
	if sel.is_empty() or _targets.is_empty():
		return
	var t: Dictionary = _targets[sel[0]]
	var err := PlayerData.compound(_item, int(t.uid), 0 if GameDB.item_type(_item) == "enchant" and _full(t) else -1)
	if err != "":
		Game.message(err, Game.COLOR_WARN)
		return
	Sound.play("refine_ok", 0.0)
	Game.message("%s is now %s." % [GameDB.item_name(String(t.id)), PlayerData.full_name(PlayerData.entry(int(t.uid)))], Game.COLOR_GOOD)
	if PlayerData.count(_item) <= 0:
		close()
	else:
		_fill()
