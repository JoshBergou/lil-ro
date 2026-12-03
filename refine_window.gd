class_name RefineWindow
extends GameWindow
## The refiner's window (owner 2026-10-21: "make that npc open a refining UI"), like the client's
## refine UI: the gear you can refine (worn first, then carried) on the left; the chosen piece,
## the next level, the material, the fee and the chance on the right; Refine. Pre-renewal rules
## (db/pre-re/refine.yml through GameDB.refine_row), up to +11: one material and the fee per try; past
## the safe level a failure breaks the piece. The material's Enriched kind betters the chance, its
## HD kind (from +7) takes one level off on a failure instead (GameDB.refine_materials).

## readable on the light and the dark skins alike
static var GREEN: Color:
	get: return Color(0.1, 0.55, 0.2) if UITheme.PANEL_BG.get_luminance() > 0.5 else Color(0.4, 0.85, 0.5)
static var AMBER: Color:
	get: return Color(0.72, 0.48, 0.05) if UITheme.PANEL_BG.get_luminance() > 0.5 else Color(0.98, 0.78, 0.35)
static var RED: Color:
	get: return Color(0.78, 0.15, 0.1) if UITheme.PANEL_BG.get_luminance() > 0.5 else Color(1.0, 0.5, 0.45)

var _list: ItemList
var _icon: TextureRect
var _name: Label
var _next: Label
var _mat_icon: TextureRect
var _mat: Label
var _mat_pick: OptionButton
var _mats: Array = []            ## the step's materials you carry (GameDB.refine_materials)
var _fee: Label
var _rate: Label
var _warn: Label
var _result: Label
var _ok: Button
var _uids: Array = []
var _busy := false
var _weapons_only := false


func _init() -> void:
	super("Refine", Vector2(560, 380))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(260, 300)
	_list.fixed_icon_size = Vector2i(28, 28)
	_list.item_selected.connect(func(_i):
		_result.text = ""
		_update())
	row.add_child(_list)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(270, 0)
	side.add_theme_constant_override("separation", 6)
	row.add_child(side)
	var top := HBoxContainer.new()
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(56, 56)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(_icon)
	var names := VBoxContainer.new()
	_name = GameWindow.label("")
	_name.add_theme_font_size_override("font_size", 15)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	_name.custom_minimum_size.x = 200
	names.add_child(_name)
	_next = GameWindow.label("")
	names.add_child(_next)
	top.add_child(names)
	side.add_child(top)
	var mrow := HBoxContainer.new()
	_mat_icon = TextureRect.new()
	_mat_icon.custom_minimum_size = Vector2(28, 28)
	_mat_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mat_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mrow.add_child(_mat_icon)
	_mat = GameWindow.label("")
	mrow.add_child(_mat)
	side.add_child(mrow)
	_mat_pick = OptionButton.new()
	_mat_pick.item_selected.connect(func(_i): _update())
	side.add_child(_mat_pick)
	_fee = GameWindow.label("")
	side.add_child(_fee)
	_rate = GameWindow.label("")
	side.add_child(_rate)
	_warn = GameWindow.label("")
	_warn.autowrap_mode = TextServer.AUTOWRAP_WORD
	_warn.custom_minimum_size.x = 260
	side.add_child(_warn)
	_result = GameWindow.label("")
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD
	_result.custom_minimum_size.x = 260
	side.add_child(_result)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_ok = GameWindow.button("Refine", _refine)
	buttons.add_child(_ok)
	buttons.add_child(GameWindow.button("Close", close))
	side.add_child(buttons)
	PlayerData.inventory_changed.connect(func(): if visible and not _busy: _fill())


func open_refiner(title := "Refine", weapons_only := false) -> void:
	set_title(title)
	_weapons_only = weapons_only
	_result.text = ""
	_fill()
	open()
	reset_size()
	position = ((get_viewport_rect().size - size) / 2).round()


## Every refineable piece: worn first, then carried.
func targets() -> Array:
	var out: Array = []
	var seen := {}
	for slot in PlayerData.EQUIP_SLOTS:
		var uid := int(PlayerData.equipment.get(slot, 0))
		if uid != 0 and not seen.has(uid) and _refineable(PlayerData.entry(uid)):
			seen[uid] = true
			out.append(uid)
	for e in PlayerData.inventory:
		var uid := int(e.uid)
		if not seen.has(uid) and _refineable(e):
			seen[uid] = true
			out.append(uid)
	return out


func _refineable(e: Dictionary) -> bool:
	var id := String(e.get("id", ""))
	if _weapons_only and GameDB.item_type(id) != "weapon":
		return false
	return GameDB.is_equip(id) and bool(GameDB.item(id).get("refineable", true)) and not GameDB.is_ammo(id) \
		and not bool(GameDB.item(id).get("costume", false))


func _fill() -> void:
	var keep := _selected_uid()
	_list.clear()
	_uids = targets()
	for uid in _uids:
		var e := PlayerData.entry(uid)
		var text := PlayerData.full_name(e)
		if PlayerData.is_uid_equipped(uid):
			text = "[E] " + text
		_list.add_item(text, GameDB.icon(String(e.id)))
	if _uids.is_empty():
		_list.add_item("You have no weapon to refine." if _weapons_only else "Nothing you carry can be refined.")
		_list.set_item_disabled(0, true)
	else:
		_list.select(maxi(0, _uids.find(keep)))
	_update()


func _selected_uid() -> int:
	var sel := _list.get_selected_items() if _list else PackedInt32Array()
	return int(_uids[sel[0]]) if not sel.is_empty() and sel[0] < _uids.size() else 0


## The selected piece's next try: [row, material, fee, chance %] (empty row when at +11); `material`
## "": the one picked in the window (or the table's own).
func plan(uid: int, material := "") -> Array:
	var e := PlayerData.entry(uid)
	var lv := int(e.get("refine", 0))
	if lv >= GameDB.MAX_REFINE:
		return [{}, "", 0, 0]
	var row := GameDB.refine_row(String(e.id), lv + 1)
	var base := String(row.get("material", "Elunium"))
	var mat := material if material != "" else _picked(base)
	return [row, mat, int(row.get("price", 2000)), GameDB.refine_rate(mat, int(row.get("rate", 10000)) / 100)]


## The material picked in the window for a step whose table material is `base`: the first kind
## carried (the table's own, Enriched, HD), or the table's own when none is.
func _picked(base: String) -> String:
	var kinds := GameDB.refine_materials(base)
	if _mat_pick and _mat_pick.item_count > 0 and _mats.size() == _mat_pick.item_count and kinds.has(String(_mats[0])):
		return String(_mats[clampi(_mat_pick.selected, 0, _mats.size() - 1)])
	for k in kinds:
		if PlayerData.count(String(k)) > 0:
			return String(k)
	return base


func _fill_materials(base: String) -> void:
	var kinds := GameDB.refine_materials(base).filter(func(k): return PlayerData.count(String(k)) > 0)
	if kinds.is_empty():
		kinds = [base]
	if kinds == _mats:
		return
	var keep := String(_mats[_mat_pick.selected]) if not _mats.is_empty() and _mat_pick.selected >= 0 else ""
	_mats = kinds
	_mat_pick.clear()
	for k in kinds:
		_mat_pick.add_icon_item(GameDB.icon(String(k)), "%s (%d)" % [GameDB.item_name(String(k)), PlayerData.count(String(k))])
	_mat_pick.select(maxi(0, kinds.find(keep)))


func _update() -> void:
	var uid := _selected_uid()
	_ok.disabled = uid == 0 or _busy
	if uid == 0:
		for l in [_name, _next, _mat, _fee, _rate, _warn]:
			l.text = ""
		_icon.texture = null
		_mat_icon.texture = null
		return
	var e := PlayerData.entry(uid)
	var lv := int(e.get("refine", 0))
	_icon.texture = GameDB.icon(String(e.id))
	_name.text = PlayerData.full_name(e)
	var row0 := GameDB.refine_row(String(e.id), lv + 1)
	_mat_pick.visible = not row0.is_empty()
	if not row0.is_empty():
		_fill_materials(String(row0.get("material", "Elunium")))
	var p := plan(uid)
	if (p[0] as Dictionary).is_empty():
		_next.text = "+%d: it can't go any higher." % lv
		_mat.text = ""
		_fee.text = ""
		_rate.text = ""
		_warn.text = ""
		_mat_icon.texture = null
		_ok.disabled = true
		return
	_next.text = "+%d  →  +%d" % [lv, lv + 1]
	var have := PlayerData.count(String(p[1]))
	_mat_icon.texture = GameDB.icon(String(p[1]))
	_mat.text = "%s ×1   (you have %d)" % [GameDB.item_name(String(p[1])), have]
	_mat.add_theme_color_override("font_color", UITheme.TEXT if have > 0 else RED)
	_fee.text = "Fee: %s zeny" % Hud.commas(int(p[2]))
	var rate := int(p[3])
	_rate.text = "Success: %d%%" % rate
	_rate.add_theme_color_override("font_color", GREEN if rate >= 100 else (AMBER if rate >= 50 else RED))
	_warn.add_theme_color_override("font_color", RED)
	if rate >= 100:
		_warn.text = ""
	elif _hd_saves(String(p[1]), lv):
		_warn.add_theme_color_override("font_color", AMBER)
		_warn.text = "Past the safe level: with %s a failure takes one level off instead of breaking it." % GameDB.item_name(String(p[1]))
	else:
		_warn.text = "Past the safe level: a failure breaks the %s." % GameDB.item_name(String(e.id))
	_ok.disabled = have <= 0 or PlayerData.zeny < int(p[2])


## HD ores keep a piece from +7 up: a failure costs a level, not the piece (renewal's rule).
static func _hd_saves(material: String, level: int) -> bool:
	return material.begins_with("HD_") and level >= 7


func _refine() -> void:
	var uid := _selected_uid()
	if uid == 0 or _busy:
		return
	var p := plan(uid)
	if (p[0] as Dictionary).is_empty():
		return
	var mat := String(p[1])
	if PlayerData.count(mat) <= 0:
		_result.text = "You need a %s." % GameDB.item_name(mat)
		return
	if not PlayerData.pay(int(p[2])):
		_result.text = "You don't have enough zeny."
		return
	_busy = true
	_ok.disabled = true
	PlayerData.remove_uid(PlayerData.first_uid(mat), 1)
	var e := PlayerData.entry(uid)
	var name := GameDB.item_name(String(e.id))
	var lv := int(e.get("refine", 0))
	_result.text = "Clang... clang..."
	_result.add_theme_color_override("font_color", UITheme.TEXT)
	# the original client's refine effect over the character: the same hammering either way, then
	# its word; the window says the result as the word shows (friends online see it too)
	var ok := randi() % 100 < int(p[3])
	var shown := Game.main != null and Game.main.player != null and StrEffect.refine(Game.main.player, ok) != null
	if shown:
		Net.share_event("refine_ok" if ok else "refine_fail")
	await get_tree().create_timer(float(StrEffect.REFINE_SHOWS[ok]) if shown else 0.8).timeout
	if ok:
		e.refine = lv + 1
		PlayerData.recalc()
		PlayerData.inventory_changed.emit()
		PlayerData.changed.emit()
		if not shown:
			Sound.play("refine_ok")
			if Game.main and Game.main.player:
				Fx.sparkle(Game.main.map, Game.main.player.global_position + Vector3(0, 1.2, 0), Color(1, 0.9, 0.5), 1.0)
		_result.text = "Success! Your %s is now +%d." % [name, lv + 1]
		WorldNews.player_refine(String(e.id), lv + 1)
		_result.add_theme_color_override("font_color", GREEN)
	elif _hd_saves(mat, lv):
		e.refine = maxi(0, lv - 1)
		PlayerData.recalc()
		PlayerData.inventory_changed.emit()
		PlayerData.changed.emit()
		if not shown:
			Sound.play("refine_fail")
		_result.text = "It failed, but the %s held: the %s is +%d now." % [GameDB.item_name(mat), name, maxi(0, lv - 1)]
		_result.add_theme_color_override("font_color", AMBER)
	else:
		PlayerData.unequip_uid(uid)
		PlayerData.remove_uid(uid, 1)
		if not shown:
			Sound.play("refine_fail")
		_result.text = "Crack... the %s broke." % name
		_result.add_theme_color_override("font_color", RED)
	_busy = false
	_fill()
