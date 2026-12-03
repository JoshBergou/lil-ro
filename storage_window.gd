class_name StorageWindow
extends GameWindow
## Account-wide storage (shared by every character). Drag items between the two grids
## or double-click them; stacks ask how many to move.

const COLUMNS := 6

var _inv_grid: GridContainer
var _sto_grid: GridContainer
var cart_mode := false          ## the same two grids for the Pushcart's load (Alt+W)
var _labels: Array = []


func _init(cart := false) -> void:
	cart_mode = cart
	super("Cart" if cart else "Storage", Vector2(640, 420))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	_inv_grid = _column(row, "Your inventory (drag here to take out)" if cart else "Your inventory (drag here to withdraw)", "storage")
	_sto_grid = _column(row, "Your cart (drag here to load)" if cart else "Account storage (drag here to deposit)", "inventory")
	if cart:
		# the cart off (owner 2026-11-14: "possible to be removed via alt w and alt q"); its load stays in it
		var off := GameWindow.button("Remove cart", func():
			PlayerData.remove_cart()
			Game.message("You take off your cart. What it carries stays in it for your next one.")
			close())
		off.tooltip_text = "Unhitch the cart. Its load waits for the next cart you rent."
		body.add_child(off)
	body.add_child(GameWindow.label("The cart carries 8000 weight and 100 kinds of item; what it carries makes Cart Revolution and Cart Termination hit harder." if cart
		else "Storage is shared by every character on this account.", true))


func _store() -> Array:
	return PlayerData.cart_items if cart_mode else Account.storage()


func _ready() -> void:
	PlayerData.inventory_changed.connect(func(): if visible: _refresh())


func _column(parent: Control, title: String, accepts_from: String) -> GridContainer:
	var v := VBoxContainer.new()
	v.add_child(GameWindow.label(title, true))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 320)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var g := GridContainer.new()
	g.columns = COLUMNS
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	g.set_meta("accepts", accepts_from)
	scroll.add_child(g)
	v.add_child(scroll)
	parent.add_child(v)
	return g


func open() -> void:
	super()
	position = (get_viewport_rect().size - custom_minimum_size) / 2
	_refresh()


func _refresh() -> void:
	if cart_mode:
		set_title("Cart  (weight %d / %d, %d / %d items)" % [PlayerData.cart_weight() / 10, PlayerData.CART_MAX_WEIGHT / 10, PlayerData.cart_items.size(), PlayerData.CART_MAX_ITEMS])
	else:
		set_title("Storage  (%d / %d)" % [Account.storage().size(), PlayerData.MAX_STORAGE])
	_fill(_inv_grid, _inventory_payloads())
	var sto: Array = []
	for i in _store().size():
		var s: Dictionary = _store()[i]
		sto.append({"kind": "item", "source": "storage", "id": s.id, "index": i, "amount": int(s.amount), "refine": int(s.get("refine", 0)), "entry": s})
	_fill(_sto_grid, sto)


func _inventory_payloads() -> Array:
	var out: Array = []
	for e in PlayerData.inventory:
		if not PlayerData.is_uid_equipped(int(e.uid)):
			out.append({"kind": "item", "source": "inventory", "id": e.id, "uid": int(e.uid), "amount": int(e.amount), "refine": int(e.get("refine", 0))})
	return out


func _fill(grid: GridContainer, payloads: Array) -> void:
	for c in grid.get_children():
		c.queue_free()
	var accepts: String = grid.get_meta("accepts")
	for i in maxi(payloads.size() + COLUMNS, COLUMNS * 6):
		var slot := ItemSlot.new(44)
		slot.accept = func(d): return d.get("kind") == "item" and d.get("source") == accepts
		slot.on_drop = func(d): _move(d)
		slot.activated.connect(func(p): _move(p))
		slot.right_clicked.connect(func(p): Game.main.ui.item_info.show_item(String(p.id), int(p.get("refine", 0)), p.get("entry", PlayerData.entry(int(p.get("uid", 0))))))
		slot.drag_failed.connect(func(p): Game.main.ui.drop_to_ground(p))      # bag items onto the world
		grid.add_child(slot)
		if i < payloads.size():
			var p: Dictionary = payloads[i]
			slot.set_payload(p, str(p.amount) if GameDB.is_stackable(String(p.id)) else "", "+%d" % int(p.refine) if int(p.refine) > 0 else "")
		else:
			slot.set_payload({})


func _move(p: Dictionary) -> void:
	if p.source == "inventory":
		var n: int = await Game.main.ui.amount.ask("%s how many %s?" % ["Load" if cart_mode else "Deposit", GameDB.item_name(String(p.id))], int(p.amount))
		if n > 0:
			var err := PlayerData.cart_put(int(p.uid), n) if cart_mode else PlayerData.deposit(int(p.uid), n)
			if err != "":
				Game.message(err, Game.COLOR_WARN)
	elif p.source == "storage":
		await withdraw_payload(p)
	_refresh()


## Alt + right-click on an item while the storage is open (owner 2026-10-24: "alt + right click
## shall send items between tabs like storage and inventory"): the whole stack goes across with no
## question, out of storage as much of it as you can carry. False when there's nowhere to send it.
func quick_move(p: Dictionary) -> bool:
	if not visible:
		return false
	var err := ""
	if p.get("source") == "inventory":
		err = PlayerData.cart_put(int(p.uid), int(p.amount)) if cart_mode else PlayerData.deposit(int(p.uid), int(p.amount))
	elif p.get("source") == "storage":
		var n := int(p.amount)
		var w := int(GameDB.item(String(p.id)).get("weight", 0))
		if w > 0 and not PlayerData.can_carry(String(p.id), n):
			n = mini(n, (PlayerData.max_weight() - PlayerData.weight()) / w)
		err = (PlayerData.cart_take(int(p.index), n) if cart_mode else PlayerData.withdraw(int(p.index), n)) if n > 0 else "That would be too heavy to carry."
	else:
		return false
	if err != "":
		Game.message(err, Game.COLOR_WARN)
	_refresh()
	return true


func withdraw_payload(p: Dictionary) -> void:
	var n: int = await Game.main.ui.amount.ask("%s how many %s?" % ["Take out" if cart_mode else "Withdraw", GameDB.item_name(String(p.id))], int(p.amount))
	if n > 0:
		var err := PlayerData.cart_take(int(p.index), n) if cart_mode else PlayerData.withdraw(int(p.index), n)
		if err != "":
			Game.message(err, Game.COLOR_WARN)
	if visible:
		_refresh()
