class_name InventoryWindow
extends GameWindow
## Alt+E inventory: icon grid with Item / Equip / Etc tabs.
## Drag items to storage, the hotbar, the equipment window or onto the ground to drop them.
## Double-click to use or equip; right-click for details.

const COLUMNS := 8

var _grid: GridContainer
var _footer: Label
var _tab := "usable"
var _tab_buttons := {}


func _init() -> void:
	super("Inventory", Vector2(420, 360))
	var tabs := HBoxContainer.new()
	for t in [["usable", "Item"], ["equip", "Equip"], ["etc", "Etc"]]:
		var b := GameWindow.button(t[1], func(): _set_tab(t[0]))
		b.toggle_mode = true
		_tab_buttons[t[0]] = b
		tabs.add_child(b)
	body.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(400, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(_grid)
	_footer = GameWindow.label("", true)
	body.add_child(_footer)
	_set_tab("usable")


func _ready() -> void:
	PlayerData.inventory_changed.connect(_refresh)
	PlayerData.changed.connect(func(): if visible: _update_footer())


func open() -> void:
	super()
	_refresh()


func open_tab(t: String) -> void:
	open()
	_set_tab(t)


func _set_tab(t: String) -> void:
	_tab = t
	for k in _tab_buttons:
		_tab_buttons[k].button_pressed = k == t
	_refresh()


static func tab_of(id: String) -> String:
	if GameDB.is_equip(id):          # (ammunition stays in Etc, as in RO)
		return "equip"
	return "usable" if GameDB.is_usable(id) else "etc"


func _refresh() -> void:
	if not visible:
		return
	for c in _grid.get_children():
		c.queue_free()
	var shown := 0
	for e in PlayerData.inventory:
		if tab_of(String(e.id)) != _tab or PlayerData.is_uid_equipped(int(e.uid)):
			continue
		var slot := _make_slot()
		var hb := maxi(PlayerData.item_bar.find(String(e.id)), PlayerData.skill_bar.find(String(e.id)))
		var corner := ("+%d" % int(e.refine)) if int(e.get("refine", 0)) > 0 else ""
		if int(e.uid) == PlayerData.ammo_uid:
			corner = "E"                 # the stack in the ammo slot
		slot.set_payload({"kind": "item", "source": "inventory", "id": e.id, "uid": int(e.uid), "amount": int(e.amount), "refine": int(e.get("refine", 0))},
			str(e.amount) if GameDB.is_stackable(String(e.id)) else "", corner)
		if hb >= 0:
			slot.tooltip_text = " "
		shown += 1
	var fill := maxi(0, COLUMNS * 5 - shown)
	for i in fill + (COLUMNS - (shown + fill) % COLUMNS) % COLUMNS:
		_make_slot().set_payload({})
	_update_footer()


func _make_slot() -> ItemSlot:
	var slot := ItemSlot.new(44)
	slot.accept = func(d): return d.get("kind") == "item" and d.get("source") in ["storage", "equip"]
	slot.on_drop = _on_drop
	slot.activated.connect(_on_activate)
	slot.right_clicked.connect(func(p): Game.main.ui.item_info.show_item(String(p.id), int(p.get("refine", 0)), p.get("entry", PlayerData.entry(int(p.get("uid", 0))))))
	slot.drag_failed.connect(func(p): Game.main.ui.drop_to_ground(p))
	_grid.add_child(slot)
	return slot


func _update_footer() -> void:
	set_title("Inventory  (%d / %d)" % [PlayerData.inventory.size(), PlayerData.MAX_INVENTORY])
	_footer.text = "Weight: %d / %d    Zeny: %s" % [PlayerData.weight() / 10, PlayerData.max_weight() / 10, Hud.commas(PlayerData.zeny)]


func _on_activate(p: Dictionary) -> void:
	var id := String(p.id)
	if GameDB.is_usable(id):
		Game.main.player.use_item(id)
	elif GameDB.is_upgrade(id):     # card / enchant stone: pick the gear
		Game.main.ui.compound.ask(id)
	elif GameDB.is_ammo(id):         # arrows: into the ammo slot (again: out of it)
		var err := PlayerData.equip_ammo(int(p.uid))
		var on := PlayerData.ammo_uid == int(p.uid)
		Game.message(err if err != "" else ("%s equipped as ammunition." % GameDB.item_name(id) if on else "%s taken off." % GameDB.item_name(id)), Game.COLOR_WARN if err != "" else Game.COLOR_INFO)
	elif GameDB.is_equip(id):
		var err := PlayerData.equip(int(p.uid))
		Game.message(err if err != "" else "Equipped %s." % GameDB.item_name(id), Game.COLOR_WARN if err != "" else Game.COLOR_INFO)


func _on_drop(d: Dictionary) -> void:
	match d.source:
		"storage":
			Game.main.ui.storage.withdraw_payload(d)
		"equip":
			PlayerData.unequip_slot(String(d.slot))
