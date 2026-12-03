class_name UIRoot
extends CanvasLayer
## Owns every in-game UI element. Access through Game.main.ui.
## Shortcuts follow the original client: Alt+E inventory, Alt+Q equipment, Alt+A status,
## Alt+S skills, Alt+R mercenaries, Alt+N navigation, Alt+V basic info, Ctrl+Tab minimap, Enter chat, Esc menu.

var root: Control
var hud: Hud
var dialog: DialogBox
var shop: ShopWindow
var inventory: InventoryWindow
var equipment: EquipmentWindow
var inspect: EquipmentWindow         ## the same window on someone else (a fake player's Check equipment), read-only
var storage: StorageWindow
var mail: MailWindow                 ## Alt+M, /mail: the mailbox (scripts/world/mail.gd)
var cart: StorageWindow              ## the Pushcart's load (Alt+W, as the client's)
var trade: TradeWindow               ## the table between two players (Trade autoload)
var bank: BankWindow                 ## the account's Zeny (Alt+V > Bank)
var status: StatusWindow
var skills: SkillWindow
var cosmos: CosmosShopWindow
var mercs: MercenaryWindow
var menu: GameMenu
var amount: AmountDialog
var item_info: ItemInfoWindow
var card_info: ItemInfoWindow          ## a slotted card's description, beside the item's (made on first use)
var settings: SettingsWindow
var navigation: NavigationWindow
var worldmap: WorldMapWindow          ## Ctrl+`: RO's world map; a click starts navigation
var compound: CompoundWindow
var refine: RefineWindow
var chat_room: ChatRoomWindow
var party_window: PartyWindow
var guild_window: GuildWindow
var pet_window: PetWindow
var quests: QuestWindow
var friends: FriendsWindow
var online: NetWindow
var balloons: Balloons
var _death: GameWindow
var _fade: ColorRect


func _notification(what: int) -> void:
	# a drag whose cell went away before it ended (the bag redrew: a pickup, an arrow spent): the
	# item still drops where it was let go of
	if what == NOTIFICATION_DRAG_END and not ItemSlot.drag_payload.is_empty() and not is_instance_id_valid(ItemSlot.drag_source_id):
		var p := ItemSlot.drag_payload
		ItemSlot.drag_payload = {}
		ItemSlot.dragging_from = null
		if ItemSlot.released_on_world(get_viewport()):
			drop_to_ground(p)


func _ready() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.make()
	add_child(root)
	hud = Hud.new()
	root.add_child(hud)
	dialog = DialogBox.new()
	shop = ShopWindow.new()
	inventory = InventoryWindow.new()
	equipment = EquipmentWindow.new()
	inspect = EquipmentWindow.new()
	storage = StorageWindow.new()
	cart = StorageWindow.new(true)
	mail = MailWindow.new()
	trade = TradeWindow.new()
	bank = BankWindow.new()
	status = StatusWindow.new()
	skills = SkillWindow.new()
	cosmos = CosmosShopWindow.new()
	mercs = MercenaryWindow.new()
	menu = GameMenu.new()
	item_info = ItemInfoWindow.new()
	amount = AmountDialog.new()
	settings = SettingsWindow.new()
	navigation = NavigationWindow.new()
	worldmap = WorldMapWindow.new()
	compound = CompoundWindow.new()
	refine = RefineWindow.new()
	chat_room = ChatRoomWindow.new()
	party_window = PartyWindow.new()
	guild_window = GuildWindow.new()
	pet_window = PetWindow.new()
	quests = QuestWindow.new()
	friends = FriendsWindow.new()
	online = NetWindow.new()
	add_child(BodyMask.new())      # the character's outline, for balloons that belong behind it
	add_child(BodyFront.new())     # the 3D labels and bars behind it, when zoomed in
	add_child(NpcBust.new())       # the talking NPC's head and shoulders, for the dialog box
	balloons = Balloons.new()
	root.add_child(balloons)       # under the windows: balloons never cover an open window
	root.add_child(Speech.new())   # speech / skill-name balloons, also under the windows
	for w in [quests, friends, online, pet_window, guild_window, party_window, chat_room, shop, inventory, equipment, inspect, storage, cart, mail, trade, bank, status, skills, cosmos, mercs, item_info, navigation, worldmap, compound, refine, dialog, menu, settings, amount]:
		root.add_child(w)
	var vp := get_viewport().get_visible_rect().size
	inventory.position = Vector2(vp.x - 460, 330)
	equipment.position = Vector2(vp.x - 1000, 120)
	inspect.position = Vector2(maxf(40.0, vp.x / 2 - 260), 140)
	status.position = Vector2(280, 120)
	skills.position = Vector2(280, 160)
	mercs.position = Vector2(280, 420)
	navigation.position = Vector2(vp.x - 420, 120)
	item_info.position = Vector2(vp.x / 2 - 180, 160)
	_build_death_window()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.visible = false           # clear, it would still be blended over the whole picture every frame
	root.add_child(_fade)


var _layout_bar: PanelContainer


## Drag & drop HUD editing with a small "Done" bar at the top of the screen.
func start_layout_edit() -> void:
	hud.set_layout_editing(true)
	if _layout_bar == null:
		_layout_bar = PanelContainer.new()
		_layout_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_layout_bar.position = Vector2(-210, 8)
		var row := HBoxContainer.new()
		_layout_bar.add_child(row)
		row.add_child(GameWindow.label("Drag any HUD element to move it.  "))
		row.add_child(GameWindow.button("Reset", func(): hud.reset_layout()))
		row.add_child(GameWindow.button("Done", stop_layout_edit))
		root.add_child(_layout_bar)
	_layout_bar.visible = true


func stop_layout_edit() -> void:
	hud.set_layout_editing(false)
	if _layout_bar:
		_layout_bar.visible = false


## True while the player should not move (dialogs, shop, storage, menu, typing, death).
## Windows that freeze the character. Not the Cosmos Shop (owner 2026-10-24: "opening cosmos shop
## does not stop player from attacking from now on").
func is_blocking() -> bool:
	return dialog.visible or shop.visible or storage.visible or _death.visible or menu.visible \
		or amount.visible or settings.visible


func is_typing() -> bool:
	return hud.chat.is_typing()


## A compounded card's (or enchant's) description next to the item info window (owner 2026-11-09).
func show_card_info(id: String) -> void:
	if card_info == null:
		card_info = ItemInfoWindow.new()
		root.add_child(card_info)
	card_info.show_item(id)
	card_info.open()
	card_info.position = item_info.position + Vector2(item_info.size.x + 8, 0)
	card_info._fit_on_screen()


func close_all() -> bool:
	var any := false
	if card_info and card_info.visible:
		card_info.close()
		any = true
	for w in [shop, storage, cart, bank, inventory, equipment, inspect, status, skills, cosmos, mercs, item_info, navigation, compound, refine, settings,
			quests, party_window, guild_window, pet_window, mail, friends, online, chat_room, menu]:
		if w and w.visible and w.has_method("close"):
			w.close()
			any = true
	return any


func show_death() -> void:
	close_all()
	dialog.finish()
	var tokens := _siegfried_tokens()
	_death_token.visible = tokens > 0 and not Pvp.here()
	_death_token.text = "Use a Token of Siegfried (%d)" % tokens
	_death_rejoin.visible = Pvp.can_rejoin()
	_death_rejoin.text = "Rejoin the fight (%d points left)" % Pvp.points
	_death.reset_size()
	_death.open()
	_death.position = (root.get_viewport_rect().size - _death.custom_minimum_size) / 2


var _fades := 0


func fade(to_alpha: float, time := 0.25) -> void:
	_fade.visible = true
	_fades += 1
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", to_alpha, time)
	await tw.finished
	_fades -= 1
	if _fades == 0:                  # shown only while it darkens something
		_fade.visible = _fade.color.a > 0.001


## An item dragged out of the inventory onto the world: drop it at the player's feet.
## Drop an item from the bag, or worn gear from the Equipment window, at your feet (owner
## 2026-10-24: "every item shall be droppable by player").
func drop_to_ground(p: Dictionary) -> void:
	if not p.get("source") in ["inventory", "equip"] or Game.main == null or Game.main.player == null:
		return
	var have := int(PlayerData.entry(int(p.get("uid", 0))).get("amount", 0))
	if have <= 0:
		return
	var n: int = await amount.ask("Drop how many %s?" % GameDB.item_name(String(p.id)), mini(int(p.get("amount", have)), have))
	if n <= 0:
		return
	var e := PlayerData.entry(int(p.uid))
	var refine := int(e.get("refine", 0))
	var extra := PlayerData._mods(e)
	if PlayerData.remove_uid(int(p.uid), n):
		var at: Vector3 = Game.main.player.global_position + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
		Game.main.map.drop_item(String(p.id), n, at, refine, extra)
		Game.message("Dropped %s ×%d." % [GameDB.item_name(String(p.id)), n])


var _death_rejoin: Button
var _death_token: Button


## Tokens of Siegfried carried (the MVP Hunting Box's, the Cosmos Shop's): one brings you back where you fell.
const SIEGFRIED := ["Token_Of_Siegfried", "F_Token_Of_Siegfried", "E_Token_Of_Siegfried"]


func _siegfried_tokens() -> int:
	var n := 0
	for id in SIEGFRIED:
		n += PlayerData.count(id)
	return n


func _build_death_window() -> void:
	_death = GameWindow.new("You have fallen", Vector2(340, 130), false)
	var l := GameWindow.label("Your vision fades... but this is not the end.")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 316          # a wrapping label sizes itself for its width (else tall)
	_death.body.add_child(l)
	_death.body.add_child(GameWindow.button("Return to save point", func():
		_death.close()
		Game.main.player.respawn_at_save()))
	# a Token of Siegfried (owner 2026-11-20: the MVP Hunting Box's token did nothing): up again where you fell,
	# HP and SP whole, nothing lost on the way back
	_death_token = GameWindow.button("Use a Token of Siegfried", func():
		for id in SIEGFRIED:
			if PlayerData.count(id) > 0:
				PlayerData.remove_item(id, 1)
				_death.close()
				Game.main.player.revive_here(1.0)
				PlayerData.heal(0, PlayerData.max_sp())
				Game.message("The Token of Siegfried crumbles as you rise.", Game.COLOR_INFO)
				return)
	_death_token.visible = false
	_death.body.add_child(_death_token)
	# a PvP room with points left: back into the fight (scripts/pvp/pvp.gd)
	_death_rejoin = GameWindow.button("Rejoin the fight", func():
		_death.close()
		Pvp.rejoin(Game.main.player))
	_death_rejoin.visible = false
	_death.body.add_child(_death_rejoin)
	root.add_child(_death)


## Game keys must reach the game even after a window button was clicked: a focused button
## would eat Space (press) and Tab (focus cycling, which could even land in the chat line).
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	var f := root.get_viewport().gui_get_focus_owner()
	if f != null and not (f is LineEdit or f is TextEdit or f is SpinBox):
		f.release_focus()
	if event.keycode == KEY_TAB and not event.ctrl_pressed and not is_typing():
		get_viewport().set_input_as_handled()   # Tab = run: no GUI focus cycling


func toggle_game_db() -> void:
	for c in get_children():
		if c is GameDbWindow and (c as Control).visible:
			(c as GameDbWindow).close()
			return
	SettingsPages.open_game_db_in(self)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if true:      # Alt shortcuts work during NPC conversations too
		for pair in [["win_inventory", inventory], ["win_equipment", equipment], ["win_status", status],
				["win_skills", skills], ["win_mercs", mercs], ["win_navi", navigation], ["win_worldmap", worldmap], ["win_party", party_window], ["win_guild", guild_window], ["win_pet", pet_window], ["win_quest", quests], ["win_friends", friends], ["win_mail", mail]]:
			if event.is_action_pressed(pair[0], false, true):
				pair[1].toggle()
				get_viewport().set_input_as_handled()
				return
		if event is InputEventKey and (event as InputEventKey).keycode == KEY_F9 and not is_typing():
			toggle_map_customizer()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("chat_room", false, true):
			toggle_chat_room()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("win_info", false, true):
			hud.menu_bar.toggle()
			get_viewport().set_input_as_handled()
			return
		# the Game Database on a key (owner 2026-11-28: "allow player to access database via alt + D"): the same
		# window the Esc menu opens, shown or put away
		if event.is_action_pressed("win_gamedb", false, true):
			toggle_game_db()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("win_minimap", false, true):
			hud.minimap.cycle_size()
			get_viewport().set_input_as_handled()
			return
		if event.alt_pressed and event.physical_keycode in [KEY_W]:
			if not PlayerData.cart:
				Game.message("You have no Pushcart (the Rental Master in Prontera rents them).", Game.COLOR_WARN)
			elif cart.visible:
				cart.close()
			else:
				cart.open()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("chat") and not dialog.visible and not amount.visible:
		hud.chat.focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cancel"):
		if amount.visible:
			amount.close()
		elif menu.visible:
			menu.close()
		elif not close_all():
			if dialog.visible:
				dialog.close()
			elif not _death.visible:
				menu.open()
		get_viewport().set_input_as_handled()



# ------------------------------------------------------------------ chat rooms (Alt+C)

var _room_dialog: GameWindow


## Alt+C: open a chat room (title + member limit, a balloon over the player's head) or close it.
func toggle_chat_room() -> void:
	var p: Player = Game.main.player
	if p == null:
		return
	if p.is_in_group("balloon"):
		p.remove_from_group("balloon")
		Game.message("You closed your chat room.", Game.COLOR_INFO if "COLOR_INFO" in Game else Color.WHITE)
		return
	if _room_dialog == null:
		_room_dialog = GameWindow.new("Create Chat Room", Vector2(320, 150))
		var title := LineEdit.new()
		title.placeholder_text = "Chat room title"
		title.max_length = 36
		_room_dialog.body.add_child(title)
		var row := HBoxContainer.new()
		row.add_child(GameWindow.label("Limit"))
		var lim := SpinBox.new()
		lim.min_value = 2
		lim.max_value = 20
		lim.value = 20
		row.add_child(lim)
		_room_dialog.body.add_child(row)
		var go := func():
			var t := title.text.strip_edges()
			if t == "":
				return
			p.add_to_group("balloon")
			p.set_meta("balloon_text", "%s (1/%d)" % [t, int(lim.value)])
			p.set_meta("balloon_kind", "chat")
			p.set_meta("balloon_height", 2.1 * Game.CHAR_SCALE)
			_room_dialog.close()
		title.text_submitted.connect(func(_t): go.call())
		_room_dialog.body.add_child(GameWindow.button("Create", go))
		root.add_child(_room_dialog)
	_room_dialog.open()
	_room_dialog.position = (get_viewport().get_visible_rect().size - _room_dialog.custom_minimum_size) / 2



# ------------------------------------------------------------------ player menu (right-click a player)

var _pmenu: PopupMenu
var _pmenu_bot: PopBot


func show_player_menu(bot: PopBot, at: Vector2) -> void:
	if _pmenu == null:
		_pmenu = PopupMenu.new()
		root.add_child(_pmenu)
		_pmenu.id_pressed.connect(_player_menu_pick)
	_pmenu_bot = bot
	_pmenu.clear()
	_pmenu.add_separator("%s  (%s Lv %d)" % [bot.display_name, JobMeta.display(bot.job), bot.level])
	if Party.is_member(bot.display_name):
		_pmenu.add_item("Expel from party", 1)
	else:
		_pmenu.add_item("Invite to party", 0)
	if Guild.active() and not Guild.is_member(bot.display_name):
		_pmenu.add_item("Invite to guild", 5)
	# (owner 2026-11-11: "players can trade amongst themselves, bots cannot": a friend's own
	# character, never a fake player, a mercenary or the host's bots)
	if bot is RemotePlayer and (bot as RemotePlayer).peer_id != 0:
		_pmenu.add_item("Trade", 7)
	_pmenu.add_item("Whisper", 2)
	if not PlayerData.friends.any(func(f): return String(f.name) == bot.display_name):
		_pmenu.add_item("Add to friends", 6)
	_pmenu.add_item("Check equipment", 3)
	_pmenu.add_item("Follow", 4)
	_pmenu.position = Vector2i(at)
	_pmenu.popup()


func _player_menu_pick(id: int) -> void:
	var b := _pmenu_bot
	if b == null or not is_instance_valid(b):
		return
	match id:
		0:
			Game.message(Party.invite(b), Game.COLOR_GOOD)
		1:
			Party.expel(b.display_name)
			Game.message("%s left the party." % b.display_name)
		2:                                   # a whisper line to them, ready to type (BotChat)
			BotChat.whisper(b.display_name)
		3:
			# their own Equipment window (owner 2026-11-11: "their alt q pop up shall appear, instead of
			# the description on world chat"): all they wear and their costumes, to look at only
			inspect.open_for(b.equipment_view())
		4:
			Game.main.player.walk_to(b.global_position)
		5:
			Game.message(Guild.invite(b), Game.COLOR_GOOD)
		6:
			Game.message(FriendsWindow.add(b), Game.COLOR_GOOD)
		7:
			Game.message(Trade.request(b))



# ------------------------------------------------------------------ Map Customizer (F9 / @mapedit)

var _customizer: CanvasLayer


func toggle_map_customizer() -> void:
	if _customizer and is_instance_valid(_customizer):
		(_customizer.get_child(0) as MapCustomizer).close()
		_customizer = null
		return
	if not (Game.main.map is WorldMap) or not (Game.main.map as WorldMap).ro_imported:
		Game.message("The Map Customizer edits the imported RO maps.", Game.COLOR_WARN)
		return
	_customizer = CanvasLayer.new()
	_customizer.layer = 50
	_customizer.add_child(MapCustomizer.new())
	add_child(_customizer)
