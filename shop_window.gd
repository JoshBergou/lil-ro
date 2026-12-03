class_name ShopWindow
extends GameWindow
## Buy from / sell to an NPC shop. Sell price is half the base price; Merchant's
## Discount and Overcharge skills adjust prices like in pre-renewal.

enum Mode { BUY, SELL, STORE_BUY, STORE_SELL }
var _store: Npc = null       ## a player's vending stall / buying store (Population)

var _mode := Mode.BUY
var _shop_id := ""
var _list: ItemList
var _info: Label
var _amount: SpinBox
var _total: Label
var _confirm: Button


func _init() -> void:
	super("Shop", Vector2(440, 450))
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(420, 270)
	_list.fixed_icon_size = Vector2i(32, 32)
	_list.item_selected.connect(func(_i): _update())
	_list.item_activated.connect(func(_i): _confirm_trade())
	_list.allow_rmb_select = true
	_list.item_clicked.connect(func(i, _at, btn):
		if btn == MOUSE_BUTTON_RIGHT:     # RO: right-click = item information
			var m: Dictionary = _list.get_item_metadata(i)
			Game.main.ui.item_info.show_item(String(m.id), 0, {}))
	body.add_child(_list)
	_info = GameWindow.label("", true)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info.custom_minimum_size = Vector2(420, 40)
	body.add_child(_info)
	var row := HBoxContainer.new()
	row.add_child(GameWindow.label("Amount"))
	_amount = SpinBox.new()
	_amount.min_value = 1
	_amount.max_value = 999
	_amount.value_changed.connect(func(_v): _update())
	row.add_child(_amount)
	_total = GameWindow.label("")
	_total.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_total)
	body.add_child(row)
	_confirm = GameWindow.button("Buy", _confirm_trade)
	body.add_child(_confirm)
	PlayerData.inventory_changed.connect(func(): if visible and _mode == Mode.SELL: _fill())


func open_buy(shop_id: String) -> void:
	_mode = Mode.BUY
	_shop_id = shop_id
	set_title("%s — Buy%s" % [GameDB.shops[shop_id].title, (" (-%d%%)" % NpcScripts.discount()) if NpcScripts.discount() > 0 else ""])
	_confirm.text = "Buy"
	_open_centered()


func open_sell(shop_id: String) -> void:
	_mode = Mode.SELL
	_shop_id = shop_id
	set_title("%s — Sell%s" % [GameDB.shops[shop_id].title, (" (+%d%%)" % NpcScripts.overcharge()) if NpcScripts.overcharge() > 0 else ""])
	_confirm.text = "Sell"
	_open_centered()


## A vending stall (buy its stock at its prices) or a buying store (sell it what it wants).
func open_store(npc: Npc) -> void:
	_store = npc
	var buying := bool(npc.params.get("buying", false))
	_mode = Mode.STORE_SELL if buying else Mode.STORE_BUY
	set_title("%s — %s" % [String(npc.params.get("title", npc.display_name)), npc.display_name])
	_confirm.text = "Sell" if buying else "Buy"
	_open_centered()


func _store_entry(id: String) -> Dictionary:
	for e in _store.params.items:
		if String(e.id) == id:
			return e
	return {}


func buy_price(id: String) -> int:
	var custom: Dictionary = (GameDB.shops.get(_shop_id, {}) as Dictionary).get("prices", {})
	if custom.has(id):           # mod shops with their own price list
		return int(custom[id]) * (100 - NpcScripts.discount()) / 100
	return int(GameDB.item(id).get("price", 0)) * (100 - NpcScripts.discount()) / 100


func sell_price(id: String) -> int:
	return GameDB.sell_price(id) * (100 + NpcScripts.overcharge()) / 100


func _open_centered() -> void:
	_fill()
	open()
	position = (get_viewport_rect().size - custom_minimum_size) / 2


func _fill() -> void:
	_list.clear()
	if _mode == Mode.STORE_BUY:
		for e in _store.params.items:
			if int(e.amount) <= 0:
				continue
			var i := _list.add_item("%s ×%d   —   %s z" % [GameDB.item_name(String(e.id)), int(e.amount), Hud.commas(int(e.price))], GameDB.icon(String(e.id)))
			_list.set_item_metadata(i, {"id": String(e.id), "amount": int(e.amount)})
	elif _mode == Mode.STORE_SELL:
		for e in _store.params.items:
			if int(e.amount) <= 0:
				continue
			var have := PlayerData.count(String(e.id))
			var i := _list.add_item("%s   wants %d   —   %s z each   (you have %d)" % [GameDB.item_name(String(e.id)), int(e.amount),
				Hud.commas(int(e.price)), have], GameDB.icon(String(e.id)))
			_list.set_item_metadata(i, {"id": String(e.id), "amount": mini(int(e.amount), have)})
			_list.set_item_disabled(i, have <= 0)
	elif _mode == Mode.BUY:
		for id in GameDB.shops[_shop_id].items:
			var i := _list.add_item("%s   —   %s z" % [GameDB.item_name(id), Hud.commas(buy_price(id))], GameDB.icon(id))
			_list.set_item_metadata(i, {"id": id})
	else:
		for e in PlayerData.inventory:
			if PlayerData.is_uid_equipped(int(e.uid)) or GameDB.sell_price(String(e.id)) <= 0:
				continue
			var label := "%s%s ×%d   —   %s z" % [("+%d " % int(e.refine)) if int(e.get("refine", 0)) > 0 else "", GameDB.item_name(String(e.id)), int(e.amount), Hud.commas(sell_price(String(e.id)))]
			var i := _list.add_item(label, GameDB.icon(String(e.id)))
			_list.set_item_metadata(i, {"id": e.id, "uid": int(e.uid), "amount": int(e.amount)})
	if _list.item_count > 0:
		_list.select(0)
	_update()


func _selected() -> Dictionary:
	var sel := _list.get_selected_items()
	return {} if sel.is_empty() else _list.get_item_metadata(sel[0])


func _update() -> void:
	var m := _selected()
	_confirm.disabled = m.is_empty()
	if m.is_empty():
		_info.text = ""
		_total.text = ""
		return
	var id: String = m.id
	_info.text = GameDB.describe(id, 0, true).replace("\n", " · ")
	var n := int(_amount.value)
	if _mode == Mode.SELL:
		n = mini(n, int(m.amount))
	if _mode == Mode.STORE_BUY or _mode == Mode.STORE_SELL:
		n = mini(n, int(m.amount))
	var unit := buy_price(id) if _mode == Mode.BUY else sell_price(id)
	if _mode == Mode.STORE_BUY or _mode == Mode.STORE_SELL:
		unit = int(_store_entry(id).get("price", 0))
	_total.text = "Total: %s z   (You have %s z)" % [Hud.commas(unit * n), Hud.commas(PlayerData.zeny)]


func _confirm_trade() -> void:
	var m := _selected()
	if m.is_empty():
		return
	var id: String = m.id
	var n := int(_amount.value)
	if _mode == Mode.STORE_BUY or _mode == Mode.STORE_SELL:
		_store_trade(id, mini(n, int(m.amount)))
		return
	if _mode == Mode.BUY:
		var cost := buy_price(id) * n
		if PlayerData.zeny < cost:
			Game.message("You don't have enough zeny.", Game.COLOR_WARN)
		elif not PlayerData.can_carry(id, n):
			Game.message("That would be too heavy to carry.", Game.COLOR_WARN)
		elif not PlayerData.has_room(id):
			Game.message("Your inventory is full.", Game.COLOR_WARN)
		else:
			PlayerData.pay(cost)
			PlayerData.add_item(id, n, true)
			Game.message("Bought %s ×%d for %s zeny." % [GameDB.item_name(id), n, Hud.commas(cost)], Game.COLOR_GOOD)
	else:
		n = mini(n, int(m.amount))
		var gain := sell_price(id) * n
		if n > 0 and PlayerData.remove_uid(int(m.uid), n):
			PlayerData.earn(gain)
			Game.message("Sold %s ×%d for %s zeny." % [GameDB.item_name(id), n, Hud.commas(gain)], Game.COLOR_GOOD)
	_amount.value = 1
	_update()


func _store_trade(id: String, n: int) -> void:
	var e := _store_entry(id)
	if e.is_empty() or n <= 0:
		return
	var price := int(e.price)
	if _mode == Mode.STORE_BUY:
		if PlayerData.zeny < price * n:
			Game.message("You don't have enough zeny.", Game.COLOR_WARN)
			return
		if not PlayerData.can_carry(id, n) or not PlayerData.has_room(id):
			Game.message("You can't carry that much.", Game.COLOR_WARN)
			return
		PlayerData.pay(price * n)
		PlayerData.add_item(id, n, true)
		Game.message("Bought %s ×%d from %s for %s zeny." % [GameDB.item_name(id), n, _store.display_name, Hud.commas(price * n)], Game.COLOR_GOOD)
	else:
		var uid := PlayerData.first_uid(id)
		if uid == 0 or PlayerData.is_uid_equipped(uid) or not PlayerData.remove_uid(uid, n):
			Game.message("You don't have that to sell.", Game.COLOR_WARN)
			return
		PlayerData.earn(price * n)
		Game.message("Sold %s ×%d to %s for %s zeny." % [GameDB.item_name(id), n, _store.display_name, Hud.commas(price * n)], Game.COLOR_GOOD)
	e.amount = int(e.amount) - n
	_amount.value = 1
	_fill()
