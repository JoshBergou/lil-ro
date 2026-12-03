class_name EquipmentWindow
extends GameWindow
## Alt+Q: the character's front view (live 3D preview with all gear and costumes)
## surrounded by equipment slots. Drag gear onto a slot to equip it, drag it out or
## double-click it to take it off. The Costume tab shows the costume slots.

const LEFT := ["head_top", "armor", "shield", "garment", "accessory_l"]
const RIGHT := ["head_mid", "head_low", "weapon", "shoes", "accessory_r"]
const COSTUME_LEFT := ["costume_head_top", "costume_head_low"]
const COSTUME_RIGHT := ["costume_head_mid", "costume_garment"]
## owner 2026-11-30: the hands named for what holds them (the weapon is in the right hand, the shield
## or a two-handed weapon's other grip in the left)
const HAND_NAMES := {"weapon": "Right Hand", "shield": "Left Hand"}

var _slots: Dictionary = {}
var _left: VBoxContainer
var _right: VBoxContainer
var _viewport: SubViewport
var _preview: CharacterVisual
var _pivot: Node3D
var _costume := false
var _tab_buttons: Array[Button] = []
var _summary: Label
## Someone else's equipment, looked at (owner 2026-11-11: "when checking a bot's equipment, their
## alt q pop up shall appear, instead of the description on world chat"): the same window, filled
## from that character and read-only. Nothing can be dropped on its slots or taken off them: a
## fake player's gear and costumes are its own. {} on the player's own window.
##   {"name", "job", "level", "look": its look ("gear": slot -> [item, refine], "equipment": what
##    shows, costumes among it), "st": its stats when it has a sheet}
var viewed := {}


func _init() -> void:
	super("Equipment", Vector2(520, 430))
	var tabs := HBoxContainer.new()
	for t in [["Equip", false], ["Costume", true]]:
		var b := GameWindow.button(t[0], func(): _set_costume(t[1]))
		b.toggle_mode = true
		_tab_buttons.append(b)
		tabs.add_child(b)
	body.add_child(tabs)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	_left = VBoxContainer.new()
	_right = VBoxContainer.new()
	row.add_child(_left)
	row.add_child(_build_preview())
	row.add_child(_right)
	_summary = GameWindow.label("", true)
	body.add_child(_summary)
	# RO's Off buttons under the equipment (owner 2026-11-14: carts and mounts off from Alt+Q too)
	_offs = HBoxContainer.new()
	_offs.add_theme_constant_override("separation", 6)
	body.add_child(_offs)
	_set_costume(false)


var _offs: HBoxContainer


func _update_offs() -> void:
	if _offs == null:
		return
	for c in _offs.get_children():
		_offs.remove_child(c)
		c.queue_free()
	if not viewed.is_empty():
		return
	var p: Player = Game.main.player if Game.main else null
	if PlayerData.mounted and p:
		_offs.add_child(GameWindow.button("Mount Off", func():
			if PlayerData.mounted:
				p.toggle_mount()
			_update_offs()))
	if PlayerData.cart:
		_offs.add_child(GameWindow.button("Cart Off", func():
			PlayerData.remove_cart()
			Game.message("You take off your cart. What it carries stays in it for your next one.")
			_update_offs()))
	if PlayerData.falcon:
		_offs.add_child(GameWindow.button("Falcon Off", func():
			PlayerData.falcon = false
			if p:
				p.refresh_companions()
			PlayerData.recalc()
			PlayerData.changed.emit()
			_update_offs()))


func _build_preview() -> Control:
	var box := VBoxContainer.new()
	var container := SubViewportContainer.new()
	container.custom_minimum_size = Vector2(220, 300)
	container.stretch = true
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.size = Vector2i(220, 300)
	container.add_child(_viewport)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.85, 0.9)
	e.ambient_light_energy = 0.6
	env.environment = e
	_viewport.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 25, 0)
	_viewport.add_child(light)
	_pivot = Node3D.new()
	_viewport.add_child(_pivot)
	_preview = CharacterVisual.new()
	_preview.always_armed = true      # gear previews show the weapon
	_pivot.add_child(_preview)
	var cam := Camera3D.new()
	cam.cull_mask &= ~(1 << 19)      # a preview: not under the world's character light rig (char_light.gdshaderinc)
	cam.position = Vector3(0, 0.9, 3.7)    # whole character, feet to helmet tips / wings
	cam.fov = 32
	_viewport.add_child(cam)
	box.add_child(container)
	var rot := HBoxContainer.new()
	rot.alignment = BoxContainer.ALIGNMENT_CENTER
	rot.add_child(GameWindow.button("⟲", func(): _pivot.rotation.y -= PI / 4))
	rot.add_child(GameWindow.button("Front", func(): _pivot.rotation.y = 0))
	rot.add_child(GameWindow.button("⟳", func(): _pivot.rotation.y += PI / 4))
	box.add_child(rot)
	return box


func _ready() -> void:
	PlayerData.inventory_changed.connect(func(): if visible and viewed.is_empty(): _refresh())
	PlayerData.changed.connect(func():
		if visible and viewed.is_empty():
			_update_summary()
			_update_offs())


func open() -> void:
	super()
	_refresh()
	_update_offs()


## Opens on another character (a fake player): see `viewed`.
func open_for(who: Dictionary) -> void:
	viewed = who
	_set_costume(false)
	super.open()
	_refresh()
	_update_offs()


## The slot's piece on the character looked at: [item, refine], or [] when the slot is empty.
func _viewed_piece(slot_name: String) -> Array:
	var look: Dictionary = viewed.get("look", {})
	var gear: Dictionary = look.get("gear", {})
	var eq: Dictionary = look.get("equipment", {})
	if slot_name.begins_with("costume_"):
		return [String(eq[slot_name]), 0] if eq.has(slot_name) else []
	if gear.has(slot_name):
		return [String(gear[slot_name][0]), int(gear[slot_name][1])]
	# (a two-handed weapon fills the shield's slot too; a look without the full gear list shows what it wears)
	if eq.has(slot_name) and gear.is_empty():
		return [String(eq[slot_name]), 0]
	return []


func _set_costume(on: bool) -> void:
	_costume = on
	_tab_buttons[0].button_pressed = not on
	_tab_buttons[1].button_pressed = on
	for c in _left.get_children() + _right.get_children():
		c.queue_free()
	_slots.clear()
	for s in (COSTUME_LEFT if on else LEFT):
		_add_slot(_left, s)
	for s in (COSTUME_RIGHT if on else RIGHT):
		_add_slot(_right, s)
	_refresh()


func _add_slot(parent: VBoxContainer, slot_name: String) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var l := GameWindow.label(HAND_NAMES.get(slot_name, GameDB.SLOT_NAMES[slot_name]), true)
	l.add_theme_font_size_override("font_size", 11)
	v.add_child(l)
	var s := ItemSlot.new(52)
	s.placeholder = ""
	s.draggable = viewed.is_empty()
	s.accept = func(d): return viewed.is_empty() and d.get("kind") == "item" and d.get("source") == "inventory" and GameDB.equip_slots(String(d.id)).has(slot_name) or (slot_name.begins_with("accessory") and d.get("kind") == "item" and GameDB.item(String(d.id)).get("locations", []).has("Both_Accessory"))
	s.on_drop = func(d):
		if not viewed.is_empty():
			return                        # (someone else's: nothing is put on them)
		var err := PlayerData.equip(int(d.uid))
		if err != "":
			Game.message(err, Game.COLOR_WARN)
	s.activated.connect(func(_p):
		if viewed.is_empty():
			PlayerData.unequip_slot(slot_name))
	s.right_clicked.connect(func(p): Game.main.ui.item_info.show_item(String(p.id), int(p.get("refine", 0)),
		p.get("entry", PlayerData.entry(int(p.get("uid", 0))) if viewed.is_empty() else {"id": String(p.id), "refine": int(p.get("refine", 0))})))
	s.drag_failed.connect(func(p):
		if viewed.is_empty():
			Game.main.ui.drop_to_ground(p))      # onto the world: dropped (double-click takes it off)
	v.add_child(s)
	parent.add_child(v)
	_slots[slot_name] = s


func _refresh() -> void:
	if not visible:
		return
	if not viewed.is_empty():
		for slot_name in _slots:
			var piece := _viewed_piece(slot_name)
			if piece.is_empty():
				_slots[slot_name].set_payload({})
			else:
				_slots[slot_name].set_payload({"kind": "item", "source": "viewed", "slot": slot_name, "id": piece[0], "uid": 0, "refine": int(piece[1])},
					"", "+%d" % int(piece[1]) if int(piece[1]) > 0 else "")
		var look: Dictionary = (viewed.get("look", {}) as Dictionary).duplicate(true)
		_preview.apply(look)
		_update_summary()
		return
	for slot_name in _slots:
		var uid: int = int(PlayerData.equipment.get(slot_name, 0))
		var e := PlayerData.entry(uid)
		if e.is_empty():
			_slots[slot_name].set_payload({})
		else:
			_slots[slot_name].set_payload({"kind": "item", "source": "equip", "slot": slot_name, "id": e.id, "uid": uid, "refine": int(e.get("refine", 0))},
				"", "+%d" % int(e.refine) if int(e.get("refine", 0)) > 0 else "")
	_preview.apply({"job": PlayerData.job, "gender": PlayerData.gender, "hair_style": PlayerData.hair_style,
		"hair_color": PlayerData.hair_color, "face": PlayerData.face, "cloth_color": PlayerData.cloth_color, "cloth_accent": PlayerData.cloth_accent,
		"equipment": PlayerData.equipment_ids()})
	_update_summary()


func _update_summary() -> void:
	if not viewed.is_empty():
		var vs: Dictionary = viewed.get("st", {})
		set_title(tr("Equipment — %s (%s Lv %d)") % [String(viewed.get("name", "")), JobMeta.display(String(viewed.get("job", "Novice"))), int(viewed.get("level", 1))])
		_summary.text = "" if vs.is_empty() else "ATK %d + %d    DEF %d    MDEF %d    ASPD %d" % [int(vs.get("batk", 0)), int(vs.get("watk", 0)), int(vs.get("hard_def", 0)), int(vs.get("mdef", 0)), int(vs.get("aspd", 0))]
		return
	var st := PlayerData.st
	set_title(tr("Equipment — %s (%s)") % [PlayerData.char_name, JobMeta.display(PlayerData.job)])
	_summary.text = "ATK %d + %d    DEF %d    MDEF %d    ASPD %d" % [int(st.batk), int(st.watk), int(st.hard_def), int(st.mdef), int(st.aspd)]


func _process(delta: float) -> void:
	if visible and _preview.anim:
		_preview.play("Idle")
