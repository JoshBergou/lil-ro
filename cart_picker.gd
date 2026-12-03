class_name CartPicker
extends GameWindow
## Change Cart / Decorate Cart (owner 2026-11-30: "change cart 1 and 2 are not working, shall open a window and
## allow player to pick their cart sprite"): the five carts side by side, each turning slowly in its own little
## view; the ones RO keeps for higher levels (Player.cart_look) greyed out with the level they need. "Automatic"
## goes back to the cart of your level. The choice: PlayerData.quests["cart_style"].style (0 = automatic).

const LEVELS := [1, 41, 66, 81, 91]     ## RO's carts by Base Level (Player.cart_look)

var _row: HBoxContainer
var _spin: Array = []


static func chosen() -> int:
	return int((PlayerData.quests.get("cart_style", {}) as Dictionary).get("style", 0))


static func allowed(look: int) -> bool:
	return look >= 1 and look <= 5 and PlayerData.base_level >= int(LEVELS[look - 1])


static func choose(look: int) -> void:
	PlayerData.quests["cart_style"] = {"style": look}
	if Game.main and Game.main.player:
		Game.main.player.refresh_companions()
	Game.save_game()


## Opens the picker over the game's windows.
static func pop(ui: UIRoot) -> void:
	for c in ui.dialog.get_parent().get_children():
		if c is CartPicker:
			(c as CartPicker).open()
			return
	var w := CartPicker.new()
	ui.dialog.get_parent().add_child(w)
	var vp := ui.get_viewport().get_visible_rect().size
	w.position = ((vp - Vector2(720, 260)) / 2.0).round()
	w.open()


func _init() -> void:
	super("Change Cart", Vector2(720, 240))
	body.add_child(GameWindow.label("Pick your cart's look.", true))
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 8)
	body.add_child(_row)
	var auto := GameWindow.button("Automatic (the cart of your level)", func():
		choose(0)
		Game.message("Your cart follows your level again.", Game.COLOR_GOOD)
		close())
	body.add_child(auto)


func open() -> void:
	super()
	_fill()


func _fill() -> void:
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	_spin.clear()
	var current := chosen() if chosen() > 0 else Player.cart_look(PlayerData.base_level)
	for look in range(1, 6):
		var ok := allowed(look)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		var box := SubViewportContainer.new()
		box.custom_minimum_size = Vector2(128, 120)
		box.stretch = true
		box.modulate = Color(1, 1, 1) if ok else Color(0.42, 0.42, 0.45)
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.size = Vector2i(128, 120)
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		box.add_child(vp)
		var cam := Camera3D.new()
		cam.position = Vector3(0, 0.9, 1.9)
		cam.look_at_from_position(cam.position, Vector3(0, 0.38, 0))
		cam.fov = 40.0
		vp.add_child(cam)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-45, 35, 0)
		vp.add_child(sun)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
		env.environment.background_mode = Environment.BG_CLEAR_COLOR
		vp.add_child(env)
		var pivot := Node3D.new()
		vp.add_child(pivot)
		var cart := Player.cart_prop(look)
		if cart:
			cart.position = Vector3.ZERO
			pivot.add_child(cart)
			_fit(cart)
		_spin.append(pivot)
		col.add_child(box)
		var b := Button.new()
		b.text = ("Cart %d%s" % [look, "  ✓" if look == current else ""]) if ok else "Base Lv %d" % int(LEVELS[look - 1])
		b.disabled = not ok
		b.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.52))
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if ok else Control.CURSOR_FORBIDDEN
		var l := look
		b.pressed.connect(func():
			choose(l)
			Game.message("Your cart has a new look.", Game.COLOR_GOOD)
			close())
		col.add_child(b)
		if ok:          # (the picture is a button too)
			box.gui_input.connect(func(e):
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					choose(l)
					Game.message("Your cart has a new look.", Game.COLOR_GOOD)
					close())
			box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_row.add_child(col)


## Each cart scaled to fill its little view the same way, standing on its centre (they differ in size and height).
func _fit(cart: Node3D) -> void:
	var box := AABB()
	var first := true
	for mi in cart.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var a: AABB = (cart.global_transform.affine_inverse() * m.global_transform) * m.mesh.get_aabb()
		box = a if first else box.merge(a)
		first = false
	if first:
		return
	var k := 1.25 / maxf(maxf(box.size.x, box.size.z), box.size.y * 1.3)
	cart.scale = Vector3.ONE * k          # (the box is in the cart's own units: its import scale is replaced)
	var c := box.get_center() * k
	cart.position = Vector3(-c.x, -box.position.y * k, -c.z)


func _process(delta: float) -> void:
	if not visible:
		return
	for p in _spin:
		if is_instance_valid(p):
			(p as Node3D).rotate_y(delta * 0.6)
