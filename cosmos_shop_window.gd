class_name CosmosShopWindow
extends GameWindow
## Cosmos Shop: costumes and convenience items bought with account-wide Cosmos tokens, laid out like
## RO's Cash Shop (owner 2026-10-23: "make the cosmos shop look like the cash shop, with multiple 3x3
## tabs listing items"): the balance on top, category tabs (a tab with "sub", Costumes: Upper / Middle
## / Lower / Garment, has a second row), nine item cards a page with page arrows, the selected item's details
## and a cart on the right (add several, buy them in one go). Tabs: data/cosmos_shop.json.
## Clicking a card selects it, its "Add" button puts it in the cart, a double click buys it at once.
## A tab with an "intro" shows a banner over its page (owner 2026-10-24: "add a new Gacha tab to the
## cosmic shop, introducing the new box"): the box's art, a headline and a few words, the box
## selected so its odds show in the details.

const PER_PAGE := 9
const GOLD := Color(0.93, 0.78, 0.38)
const CARD_BG := Color(0.11, 0.09, 0.19, 0.92)
const CARD_EDGE := Color(0.36, 0.3, 0.55)

var _tabs: HBoxContainer
var _subtabs: HBoxContainer
var _banner: PanelContainer
var _banner_art: TextureRect
var _banner_title: Label
var _banner_text: RichTextLabel
var _grid: GridContainer
var _pager: Label
var _prev: Button
var _next: Button
var _info: RichTextLabel
var _balance: Label
var _buy: Button
var _cart_list: VBoxContainer
var _cart_total: Label
var _cart_buy: Button
var _search: LineEdit
var _query := ""
var _tab := 0
var _sub := 0
var _page := 0
var _selected := ""
var _price := 0
var _cards := {}                        ## item id -> its card (selection highlight)
var cart: Array = []                    ## [{"id", "price", "qty"}]


func _init() -> void:
	super("Cosmos Shop", Vector2(820, 600))
	# the balance band
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	body.add_child(top)
	_balance = Label.new()
	_balance.add_theme_font_size_override("font_size", 20)
	_balance.add_theme_color_override("font_color", GOLD)
	top.add_child(_balance)
	var hint := GameWindow.label("Earn 15 tokens every 10 minutes played and every 100 monsters defeated.", true)
	hint.add_theme_font_size_override("font_size", 12)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART       # (two lines beside the search box: the window stays its width)
	hint.custom_minimum_size.x = 150
	top.add_child(hint)
	# a search over the whole shop (owner 2026-11-29: "add a text search to the cosmic shop"): what is typed is
	# looked for in every tab's item names, in the language shown and in English; the pages below then list the
	# finds. Emptied (or a tab clicked), the tab comes back.
	_search = LineEdit.new()
	_search.placeholder_text = "Search the shop..."
	_search.clear_button_enabled = true
	_search.custom_minimum_size = Vector2(170, 28)
	_search.text_changed.connect(_on_search)
	top.add_child(_search)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 2)
	body.add_child(_tabs)
	_subtabs = HBoxContainer.new()
	_subtabs.add_theme_constant_override("separation", 2)
	body.add_child(_subtabs)
	_banner = PanelContainer.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.09, 0.07, 0.2, 0.96)
	bs.border_color = GOLD
	bs.set_border_width_all(1)
	bs.set_corner_radius_all(10)
	bs.content_margin_left = 12
	bs.content_margin_right = 12
	bs.content_margin_top = 8
	bs.content_margin_bottom = 8
	_banner.add_theme_stylebox_override("panel", bs)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 14)
	_banner.add_child(bh)
	_banner_art = TextureRect.new()
	_banner_art.custom_minimum_size = Vector2(96, 96)      # the 48 px pixel-art icon at 2x, hard pixels
	_banner_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_banner_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bh.add_child(_banner_art)
	var bv := VBoxContainer.new()
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(bv)
	_banner_title = Label.new()
	_banner_title.add_theme_font_size_override("font_size", 20)
	_banner_title.add_theme_color_override("font_color", GOLD)
	bv.add_child(_banner_title)
	_banner_text = RichTextLabel.new()
	_banner_text.bbcode_enabled = true
	# a few lines high with a scroll bar of its own (the Gacha's words run long: fitted whole they made the
	# window wider and taller than the screen's share it should take)
	_banner_text.fit_content = false
	_banner_text.scroll_active = true
	_banner_text.custom_minimum_size = Vector2(480, 86)
	_banner_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_banner_text.add_theme_font_size_override("normal_font_size", 13)
	bv.add_child(_banner_text)
	_banner.visible = false
	body.add_child(_banner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	# the 3 x 3 page and its arrows
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	row.add_child(left)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.custom_minimum_size = Vector2(3 * 176 + 16, 3 * 122 + 16)
	left.add_child(_grid)
	var pg := HBoxContainer.new()
	pg.alignment = BoxContainer.ALIGNMENT_CENTER
	pg.add_theme_constant_override("separation", 16)
	left.add_child(pg)
	_prev = GameWindow.button("◀", func(): _turn(-1))
	_next = GameWindow.button("▶", func(): _turn(1))
	_pager = GameWindow.label("")
	_pager.custom_minimum_size.x = 120
	_pager.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pg.add_child(_prev)
	pg.add_child(_pager)
	pg.add_child(_next)
	# the selected item and the cart
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(250, 0)
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	right.add_child(_heading("Item"))
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.custom_minimum_size = Vector2(250, 150)
	right.add_child(_info)
	_buy = GameWindow.button("Buy now", _purchase)
	right.add_child(_buy)
	right.add_child(_heading("Cart"))
	var cs := ScrollContainer.new()
	cs.custom_minimum_size = Vector2(250, 150)
	cs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(cs)
	_cart_list = VBoxContainer.new()
	_cart_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cs.add_child(_cart_list)
	_cart_total = GameWindow.label("")
	_cart_total.add_theme_color_override("font_color", GOLD)
	right.add_child(_cart_total)
	var cb := HBoxContainer.new()
	right.add_child(cb)
	_cart_buy = GameWindow.button("Buy all", _buy_cart)
	_cart_buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb.add_child(_cart_buy)
	cb.add_child(GameWindow.button("Clear", func():
		cart.clear()
		_refresh_cart()))
	Account.tokens_changed.connect(func(_b): _update_balance())


func _heading(t: String) -> Label:
	var l := GameWindow.label(t)
	l.add_theme_color_override("font_color", GOLD)
	l.add_theme_font_size_override("font_size", 14)
	return l


func open() -> void:
	super()
	position = ((get_viewport_rect().size - get_combined_minimum_size()) / 2).max(Vector2.ZERO)
	for c in _tabs.get_children():
		c.queue_free()
	var tabs: Array = GameDB.cosmos_shop.get("tabs", [])
	for i in tabs.size():
		_tabs.add_child(_tab_button(String(tabs[i].name), func(): _show_tab(i)))
	_show_tab(0)
	_refresh_cart()


## A cash-shop tab: rounded on top, gold rim when it's the open one.
func _tab_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	# (as wide as its word: eleven tabs at a fixed 92 px made the whole window 1,050 px wide; owner 2026-11-28:
	# "make the cosmos shop look less wide")
	b.custom_minimum_size = Vector2(52, 30)
	b.add_theme_font_size_override("font_size", 13)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb := StyleBoxFlat.new()
		var on: bool = String(st).begins_with("pressed") or st == "hover_pressed"
		sb.bg_color = Color(0.3, 0.24, 0.5) if on else (Color(0.2, 0.17, 0.33) if st == "hover" else Color(0.14, 0.12, 0.24))
		sb.border_color = GOLD if on else CARD_EDGE
		sb.set_border_width_all(1)
		sb.border_width_bottom = 0 if on else 1
		sb.corner_radius_top_left = 8
		sb.corner_radius_top_right = 8
		sb.content_margin_left = 7
		sb.content_margin_right = 7
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_hover_pressed_color", GOLD)
	b.pressed.connect(cb)
	return b


func _on_search(t: String) -> void:
	_query = t.strip_edges().to_lower()
	_page = 0
	if _query == "":
		_show_tab(_tab, _sub)
		return
	for k in _tabs.get_child_count():
		(_tabs.get_child(k) as Button).set_pressed_no_signal(false)
	_subtabs.visible = false
	_banner.visible = false
	_selected = ""
	_info.text = "[color=#a9a3c4]Select an item to see it here.[/color]"
	_fill()


## Every item of the shop whose name has the words typed (each word, in any order), once, in the tabs' order.
func _found() -> Array:
	var out: Array = []
	var seen := {}
	var words := _query.split(" ", false)
	for tab in GameDB.cosmos_shop.get("tabs", []):
		for t in (tab as Dictionary).get("sub", [tab]):
			for e in (t as Dictionary).get("items", []):
				var id := String(e.item)
				if seen.has(id):
					continue
				var name := (GameDB.item_name(id) + " " + String(GameDB.item(id).get("name_en", ""))).to_lower()
				var hit := true
				for w in words:
					if not name.contains(w):
						hit = false
						break
				if hit:
					seen[id] = true
					out.append(e)
	return out


func _items() -> Array:
	if _query != "":
		return _found()
	var tabs: Array = GameDB.cosmos_shop.get("tabs", [])
	if tabs.is_empty():
		return []
	var tab: Dictionary = tabs[clampi(_tab, 0, tabs.size() - 1)]
	var subs: Array = tab.get("sub", [])
	if not subs.is_empty():
		tab = subs[clampi(_sub, 0, subs.size() - 1)]
	return tab.get("items", [])


func _show_tab(i: int, sub := 0) -> void:
	_tab = i
	_sub = sub
	_page = 0
	if _query != "":             # (a tab clicked: the search is over)
		_query = ""
		_search.text = ""
	for k in _tabs.get_child_count():
		(_tabs.get_child(k) as Button).set_pressed_no_signal(k == i)
	for c in _subtabs.get_children():
		c.queue_free()
	var tab: Dictionary = GameDB.cosmos_shop.tabs[i]
	var subs: Array = tab.get("sub", [])
	_subtabs.visible = not subs.is_empty()
	for k in subs.size():
		var sb := _tab_button(String(subs[k].name), func(): _show_tab(i, k))
		sb.custom_minimum_size = Vector2(80, 26)
		sb.set_pressed_no_signal(k == sub)
		_subtabs.add_child(sb)
	_selected = ""
	_info.text = "[color=#a9a3c4]Select an item to see it here.[/color]"
	var intro: Dictionary = tab.get("intro", {})
	_banner.visible = not intro.is_empty()
	if not intro.is_empty():
		var art := "res://assets/icons/%s.png" % String(intro.get("art", ""))
		_banner_art.texture = load(art) if ResourceLoader.exists(art) else null
		_banner_title.text = String(intro.get("title", ""))
		_banner_text.text = String(intro.get("text", ""))
	_fill()
	if not intro.is_empty() and not _items().is_empty():
		_select(String(_items()[0].item), int(_items()[0].price))       # its odds in the details


func _turn(d: int) -> void:
	var pages := maxi(1, ceili(_items().size() / float(PER_PAGE)))
	_page = clampi(_page + d, 0, pages - 1)
	_fill()


func _fill() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_cards.clear()
	var items := _items()
	var pages := maxi(1, ceili(items.size() / float(PER_PAGE)))
	_page = clampi(_page, 0, pages - 1)
	if items.is_empty():
		_grid.add_child(GameWindow.label("Nothing here yet." if _query == "" else "Nothing in the shop is called that."))
	for k in range(_page * PER_PAGE, mini(items.size(), (_page + 1) * PER_PAGE)):
		var e: Dictionary = items[k]
		var card := _card(String(e.item), int(e.price))
		_grid.add_child(card)
		_cards[String(e.item)] = card
	_pager.text = "Page %d / %d" % [_page + 1, pages]
	_prev.disabled = _page <= 0
	_next.disabled = _page >= pages - 1
	_update_balance()


## One item: its icon, name, an Owned tag, price and an Add button.
func _card(id: String, price: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(176, 122)
	card.add_theme_stylebox_override("panel", _card_style(false))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_select(id, price)
			if ev.double_click:
				_purchase())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var slot := ItemSlot.new(52)
	slot.draggable = false
	slot.set_payload({"kind": "item", "source": "cosmos", "id": id})
	slot.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_select(id, price))
	slot.activated.connect(func(_p): _purchase())
	top.add_child(slot)
	var name := Label.new()
	name.text = GameDB.item_name(id)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.custom_minimum_size = Vector2(100, 0)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.add_theme_font_size_override("font_size", 13)
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(name)
	var tags: Array = []
	if bool(GameDB.item(id).get("costume", false)) and PlayerData.count(id) > 0:
		tags.append("[color=#9fe39f]Owned[/color]")
	var tl := RichTextLabel.new()
	tl.bbcode_enabled = true
	tl.fit_content = true
	tl.scroll_active = false
	tl.text = "  ".join(tags)
	tl.add_theme_font_size_override("normal_font_size", 11)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tl)
	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bottom)
	var pl := Label.new()
	pl.text = "✦ %s" % Hud.commas(price)
	pl.add_theme_color_override("font_color", GOLD)
	pl.add_theme_font_size_override("font_size", 15)
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(pl)
	var add := GameWindow.button("Add", func(): _add_to_cart(id, price))
	add.custom_minimum_size = Vector2(56, 24)
	add.add_theme_font_size_override("font_size", 12)
	bottom.add_child(add)
	return card


func _card_style(on: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.15, 0.3, 0.95) if on else CARD_BG
	sb.border_color = GOLD if on else CARD_EDGE
	sb.set_border_width_all(2 if on else 1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 8
	sb.content_margin_bottom = 6
	return sb


func _select(id: String, price: int) -> void:
	_selected = id
	_price = price
	for k in _cards:
		if is_instance_valid(_cards[k]):
			(_cards[k] as PanelContainer).add_theme_stylebox_override("panel", _card_style(k == id))
	_info.text = "[b]%s[/b]\n[color=#e8c060]✦ %s Cosmos tokens[/color]\n\n%s" % [GameDB.item_name(id), Hud.commas(price), GameDB.describe(id)]
	_update_balance()


func _update_balance() -> void:
	_balance.text = "✦ %s Cosmos tokens" % Hud.commas(Account.tokens())
	_buy.disabled = _selected == "" or Account.tokens() < _price
	if _cart_buy:
		_cart_buy.disabled = cart.is_empty() or Account.tokens() < cart_total()


## Buy the selected item now.
func _purchase() -> void:
	if _selected == "":
		return
	if not PlayerData.has_room(_selected) or not PlayerData.can_carry(_selected, 1):
		Game.message("Make room in your inventory first.", Game.COLOR_WARN)
		return
	if not Account.spend_tokens(_price):
		Game.message("Not enough Cosmos tokens.", Game.COLOR_WARN)
		return
	PlayerData.add_item(_selected, 1)
	Sound.play("coin", 0.0)
	Game.message("Bought %s for %d Cosmos tokens." % [GameDB.item_name(_selected), _price], Game.COLOR_GOOD)
	Account.save_account()
	var keep := _selected
	_fill()
	_select(keep, _price)


# ------------------------------------------------------------------ the cart

func _add_to_cart(id: String, price: int) -> void:
	_select(id, price)
	for e in cart:
		if String(e.id) == id:
			if not bool(GameDB.item(id).get("costume", false)):     # one of a costume is enough
				e.qty = int(e.qty) + 1
			_refresh_cart()
			return
	cart.append({"id": id, "price": price, "qty": 1})
	_refresh_cart()


func cart_total() -> int:
	var t := 0
	for e in cart:
		t += int(e.price) * int(e.qty)
	return t


func _refresh_cart() -> void:
	for c in _cart_list.get_children():
		_cart_list.remove_child(c)
		c.queue_free()
	if cart.is_empty():
		var l := GameWindow.label("Empty: Add items from the cards.", true)
		l.add_theme_font_size_override("font_size", 12)
		_cart_list.add_child(l)
	for i in cart.size():
		var e: Dictionary = cart[i]
		var r := HBoxContainer.new()
		var n := GameWindow.label("%s%s" % [GameDB.item_name(String(e.id)), (" x%d" % int(e.qty)) if int(e.qty) > 1 else ""])
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		n.add_theme_font_size_override("font_size", 12)
		r.add_child(n)
		var p := GameWindow.label("✦ %s" % Hud.commas(int(e.price) * int(e.qty)))
		p.add_theme_color_override("font_color", GOLD)
		p.add_theme_font_size_override("font_size", 12)
		r.add_child(p)
		var x := GameWindow.button("×", func():
			cart.remove_at(i)
			_refresh_cart())
		x.custom_minimum_size = Vector2(24, 22)
		r.add_child(x)
		_cart_list.add_child(r)
	_cart_total.text = "Total: ✦ %s" % Hud.commas(cart_total())
	_update_balance()


## Everything in the cart, in one go (all or nothing: tokens and room are checked first).
func _buy_cart() -> void:
	if cart.is_empty():
		return
	var total := cart_total()
	if Account.tokens() < total:
		Game.message("Not enough Cosmos tokens for the cart (%s needed)." % Hud.commas(total), Game.COLOR_WARN)
		return
	for e in cart:
		if not PlayerData.has_room(String(e.id)) or not PlayerData.can_carry(String(e.id), int(e.qty)):
			Game.message("Make room in your inventory for %s first." % GameDB.item_name(String(e.id)), Game.COLOR_WARN)
			return
	if not Account.spend_tokens(total):
		return
	for e in cart:
		PlayerData.add_item(String(e.id), int(e.qty))
	Sound.play("coin", 0.0)
	Game.message("Bought %d item%s for %s Cosmos tokens." % [cart.size(), "" if cart.size() == 1 else "s", Hud.commas(total)], Game.COLOR_GOOD)
	cart.clear()
	Account.save_account()
	_refresh_cart()
	_fill()
