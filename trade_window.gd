class_name TradeWindow
extends GameWindow
## The trade table between two players (Trade autoload; owner 2026-11-11: "players can trade
## amongst themselves, bots cannot"). First the question ("Mira wants to trade with you": Accept /
## Decline), then the table: this player's side on the left (drag items from the bag onto it, or
## Alt + right-click them; double-click one to take it back; type the Zeny), the friend's on the
## right. OK fixes a side; with both fixed, Trade hands the goods over once both have pressed it.
## Closing the window cancels.

const COLUMNS := 5

var _ask: VBoxContainer
var _ask_text: Label
var _table: VBoxContainer
var _my_grid: GridContainer
var _their_grid: GridContainer
var _their_title: Label
var _my_state: Label
var _their_state: Label
var _zeny: SpinBox
var _their_zeny: Label
var _ok: Button
var _trade: Button
var _filling := false


func _init() -> void:
	super("Trade", Vector2(540, 300))
	_ask = VBoxContainer.new()
	_ask.add_theme_constant_override("separation", 10)
	_ask_text = GameWindow.label("")
	_ask_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ask.add_child(_ask_text)
	var yn := HBoxContainer.new()
	yn.add_theme_constant_override("separation", 8)
	yn.add_child(GameWindow.button("Accept", func(): Trade.answer(true)))
	yn.add_child(GameWindow.button("Decline", func(): Trade.answer(false)))
	_ask.add_child(yn)
	body.add_child(_ask)
	_table = VBoxContainer.new()
	_table.add_theme_constant_override("separation", 8)
	body.add_child(_table)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_table.add_child(row)
	# this side
	var mine := VBoxContainer.new()
	mine.add_child(GameWindow.label("You offer (drag from your bag)", true))
	_my_grid = _grid(mine)
	var zrow := HBoxContainer.new()
	zrow.add_child(GameWindow.label("Zeny"))
	_zeny = SpinBox.new()
	_zeny.min_value = 0
	_zeny.step = 1
	_zeny.custom_minimum_size.x = 150
	_zeny.value_changed.connect(func(v):
		if not _filling:
			Trade.set_zeny(int(v)))
	zrow.add_child(_zeny)
	mine.add_child(zrow)
	_my_state = GameWindow.label("", true)
	mine.add_child(_my_state)
	row.add_child(mine)
	# the friend's side
	var theirs := VBoxContainer.new()
	_their_title = GameWindow.label("They offer", true)
	theirs.add_child(_their_title)
	_their_grid = _grid(theirs)
	_their_zeny = GameWindow.label("Zeny  0")
	_their_zeny.custom_minimum_size.y = 31
	theirs.add_child(_their_zeny)
	_their_state = GameWindow.label("", true)
	theirs.add_child(_their_state)
	row.add_child(theirs)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	_ok = GameWindow.button("OK", func(): Trade.lock())
	_ok.tooltip_text = "Fix your side of the table. It cannot change afterwards."
	_trade = GameWindow.button("Trade", func():
		var why := Trade.confirm()
		if why != "":
			Game.message(why, Game.COLOR_WARN))
	_trade.tooltip_text = "With both sides fixed: hand the goods over."
	btns.add_child(_ok)
	btns.add_child(_trade)
	btns.add_child(GameWindow.button("Cancel", func(): close()))
	_table.add_child(btns)


func _grid(parent: Control) -> GridContainer:
	var g := GridContainer.new()
	g.columns = COLUMNS
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	parent.add_child(g)
	return g


func _ready() -> void:
	Trade.changed.connect(_sync)
	PlayerData.changed.connect(func(): if visible and Trade.active(): _limits())


## Follows the Trade autoload: the question, the table, or nothing.
func _sync() -> void:
	if Trade.asked != 0:
		_ask.visible = true
		_table.visible = false
		set_title("Trade")
		_ask_text.text = "%s wants to trade with you." % Trade.asked_name()
		if not visible:
			open()
	elif Trade.active():
		_ask.visible = false
		_table.visible = true
		set_title(tr("Trade with %s") % Trade.partner_name)
		_fill()
		if not visible:
			open()
			var inv: GameWindow = Game.main.ui.inventory
			if not inv.visible:
				inv.open()       # the bag to drag from
	elif visible:
		super.close()


func open() -> void:
	super()
	if not bool(Settings.get_value("remember_windows")) or not (Settings.get_value("window_pos") as Dictionary).has(_pos_key()):
		position = (get_viewport_rect().size - custom_minimum_size) / 2 - Vector2(0, 60)


## The X and the Cancel button: the trade (or the question) is called off.
func close() -> void:
	if Trade.active() or Trade.asked != 0:
		var why := Trade.cancel()
		if why != "":
			Game.message(why, Game.COLOR_WARN)
		return               # (Trade.changed closes the window when the trade really ended)
	super()


func _limits() -> void:
	_filling = true
	_zeny.max_value = PlayerData.zeny + Trade.my_zeny
	_zeny.value = Trade.my_zeny
	_zeny.editable = not Trade.my_lock
	_filling = false


func _fill() -> void:
	_limits()
	_their_title.text = tr("%s offers") % Trade.partner_name
	_their_zeny.text = "Zeny  %s" % _commas(Trade.their_zeny)
	_my_state.text = _state(Trade.my_lock, Trade.my_ok)
	_their_state.text = _state(Trade.their_lock, Trade.their_ok)
	_ok.disabled = Trade.my_lock
	_trade.disabled = not (Trade.my_lock and Trade.their_lock) or Trade.my_ok
	_slots(_my_grid, Trade.mine, true)
	_slots(_their_grid, Trade.theirs, false)
	_my_grid.modulate = Color(0.78, 0.78, 0.78) if Trade.my_lock else Color.WHITE
	_their_grid.modulate = Color(0.78, 0.78, 0.78) if Trade.their_lock else Color.WHITE


static func _state(locked: bool, agreed: bool) -> String:
	return "Agreed to trade." if agreed else ("OK pressed: this side is fixed." if locked else "Still laying out...")


static func _commas(n: int) -> String:
	var s := str(n)
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out


func _slots(grid: GridContainer, list: Array, own: bool) -> void:
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	for i in Trade.SLOTS:
		var slot := ItemSlot.new(44)
		slot.draggable = false
		if own:
			slot.accept = func(d): return d.get("kind") == "item" and d.get("source") == "inventory" and Trade.active() and not Trade.my_lock
			slot.on_drop = func(d): _add(d)
			slot.activated.connect(func(p):
				var why := Trade.take_back(int(p.index))
				if why != "":
					Game.message(why, Game.COLOR_WARN))
		slot.right_clicked.connect(func(p): Game.main.ui.item_info.show_item(String(p.id), int(p.get("refine", 0)), p.get("entry", {})))
		grid.add_child(slot)
		if i < list.size():
			var e: Dictionary = list[i]
			slot.set_payload({"kind": "item", "source": "trade", "id": String(e.id), "index": i, "amount": int(e.amount), "refine": int(e.get("refine", 0)), "entry": e},
				str(int(e.amount)) if GameDB.is_stackable(String(e.id)) else "", "+%d" % int(e.refine) if int(e.get("refine", 0)) > 0 else "")
		else:
			slot.set_payload({})


## An item of the bag dropped on the table: a stack asks how many.
func _add(p: Dictionary) -> void:
	var n: int = await Game.main.ui.amount.ask("Offer how many %s?" % GameDB.item_name(String(p.id)), int(p.amount))
	if n <= 0:
		return
	var why := Trade.offer(int(p.uid), n)
	if why != "":
		Game.message(why, Game.COLOR_WARN)


## Alt + right-click on a bag item while the table is open: the whole stack goes on it. False when
## no trade is open (the storage takes its turn).
func quick_move(p: Dictionary) -> bool:
	if not visible or not Trade.active() or p.get("source") != "inventory":
		return false
	var why := Trade.offer(int(p.uid), int(p.amount))
	if why != "":
		Game.message(why, Game.COLOR_WARN)
	return true
