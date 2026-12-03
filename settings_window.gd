class_name SettingsWindow
extends GameWindow
# Esc > Settings (also on the title screen): the player's options (graphics, audio, controls,
# gameplay, interface, cursor) and, after Ragnarok Offline's settings window, the game's own
# rules and data: General (world clock, diagnostics), Rates, Population, Accounts, Save data,
# Mods and Tools (SettingsPages). Options apply at once and are saved by Settings.

const TABS := ["General", "Graphics", "Audio", "Controls", "Gameplay", "Interface", "Cursor", "Rates", "Population",
	"Accounts", "Save data", "Mods", "Tools"]

# Pages that read the disk (accounts, backups, mods): built again each time they're shown.
const LIVE := ["Accounts", "Save data", "Mods", "Tools"]

var _pages: Dictionary = {}
var _page_keys: Dictionary = {}     ## tab -> the setting keys on it ("Restore this tab's defaults")
var _tab_buttons: Dictionary = {}
var _content: ScrollContainer
var _shown := ""
var _restore: Button
var _waiting_action := ""
var _waiting_button: Button
var _cursor_preview: HBoxContainer
var _building: Array = []

func _init() -> void:
	super("Settings", Vector2(720, 600))
	var tabs := HFlowContainer.new()        # two rows, like the app's
	tabs.custom_minimum_size = Vector2(700, 0)
	body.add_child(tabs)
	for t in TABS:
		var b := GameWindow.button(t, func(): _show(t))
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		_tab_buttons[t] = b
		tabs.add_child(b)
	_content = ScrollContainer.new()
	_content.custom_minimum_size = Vector2(700, 470)
	_content.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_content)
	var bottom := HBoxContainer.new()
	_restore = GameWindow.button("Restore this tab's defaults", func():
		if _shown == "Controls":
			Settings.keys = Settings.DEFAULT_KEYS.duplicate(true)
			Settings.apply_keys()
			Settings.save()
		for k in _page_keys.get(_shown, []):
			Settings.set_value(k, Settings.DEFAULTS[k])
		_drop(_shown)
		_show(_shown))
	bottom.add_child(_restore)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	bottom.add_child(GameWindow.button("Close", close))
	body.add_child(bottom)

func open() -> void:
	super()
	position = ((get_viewport_rect().size - custom_minimum_size) / 2).round()
	_show(_shown if _shown != "" else "General")

func _rebuild() -> void:
	for t in _pages.keys():
		_drop(t)
	_show(_shown if _shown != "" else "General")

func _drop(t: String) -> void:
	if _pages.has(t):
		var p: Control = _pages[t]
		if p.get_parent():
			p.get_parent().remove_child(p)
			p.queue_free()
		_pages.erase(t)

func _build(t: String) -> Control:
	_building = []
	var p: Control
	match t:
		"General":
			p = SettingsPages.general(self)
		"Graphics":
			p = _page([
				["check", "Fullscreen", "fullscreen"], ["check", "V-Sync", "vsync"],
				["option", "FPS limit", "fps_cap", [["Unlimited", 0], ["30", 30], ["60", 60], ["120", 120]]],
				["option", "Anti-aliasing", "msaa", [["FXAA", 0], ["2x", 1], ["2x + SMAA", 4], ["4x", 2], ["8x", 3]]],
				["option", "Shadow quality", "shadows", [["Low", 0], ["Medium", 1], ["High", 2]]],
				["slider", "Render scale", "render_scale", 0.5, 1.0, 0.05],
				["check", "Auto resolution (keeps 120 fps in big windows)", "auto_resolution"],
				["option", "Renderer (macOS; the game starts with it next time)", "renderer", [["Metal (faster)", "metal"], ["Vulkan", "vulkan"]]],
				["check", "Skill & hit effects", "effects"], ["check", "Day / night cycle", "day_night"],
				["check", "Weather (rain, storms, snow; off: the sky stays clear)", "weather"],
				["check", "Film colour grade (soft highlights, painted shadows)", "look_grade"],
				["check", "Cinematic filter (film tones, grain, vignette, letterbox)", "cinematic"],
				["check", "Depth of field (blurs behind the character up close, facing it)", "depth_of_field"],
				["check", "Ambient occlusion", "ssao"], ["check", "Indirect light (SSIL, costly)", "ssil"],
				["check", "Grass (applies on next map)", "grass"], ["check", "Anime cel shading + outlines (next map)", "toon"],
			])
		"Audio":
			p = _page([
				["slider", "Master volume", "vol_master", 0.0, 1.0, 0.05], ["slider", "Music (BGM)", "vol_bgm", 0.0, 1.0, 0.05],
				["slider", "Sound effects", "vol_sfx", 0.0, 1.0, 0.05], ["check", "Mute everything", "mute"],
				["note", "Placeholder audio: music and some effects stream from your own Ragnarok Online client folder (never copied into the game). Leave the folder empty to auto-detect."],
			])
			p.add_child(_folder_row())
		"Controls":
			p = _controls_page()
		"Gameplay":
			p = _page([
				["check", "Show damage numbers", "show_damage"], ["check", "Show monster names on hover", "show_monster_names"],
				["check", "HP / SP bars", "overhead_bars"],
				["check", "Show item names on the ground", "show_drop_names"], ["check", "Enchanted gear drops (light pillars)", "enchanted_loot"], ["check", "Show chat bubbles", "show_bubbles"],
				["check", "Show item-obtained pop-ups", "show_item_popups"], ["check", "Exp messages in chat", "exp_messages"],
				["check", "World messages (castles, MVPs, rare drops, +10s)", "world_messages"],
				["option", "War of Emperium", "woe_schedule", [["Every in-game evening (19:00-22:00)", "evening"],
					["The real weekly schedule (Tue & Thu 20-22, Sat 16-18)", "weekly"], ["Off", "off"]]],
				["check", "Show click marker on the ground", "tile_cursor"], ["check", "Camera follows behind while walking", "camera_follow"],
				["slider", "Camera rotation sensitivity", "mouse_sensitivity", 0.3, 2.5, 0.05], ["slider", "Zoom speed", "zoom_speed", 0.3, 2.5, 0.05],
				["check", "Invert camera Y", "invert_y"],
			] + ([["check", "Player @commands (@where, @iteminfo, @autoloot, @duel...)", "player_commands"]] if Commands.player_commands_unlocked() or Commands.dev_build()
				else [["note", "Player @commands unlock for your account once one of its characters is a transcendent class at Base Lv 99 and Job Lv 70."]]))
		"Interface":
			p = _page([
				["option", "Language", "language", I18n.choices()],
				["option", "Window skin", "ui_skin", [["Celestial", "Celestial"], ["Classic", "Classic"], ["Midnight", "Midnight"], ["Parchment", "Parchment"], ["Royal", "Royal"], ["Forest", "Forest"], ["Glass", "Glass"], ["Aurora", "Aurora"]]],
				["slider", "Accent color (hue shift)", "ui_accent", 0.0, 1.0, 0.02], ["slider", "Window opacity", "ui_opacity", 0.3, 1.0, 0.05],
				["check", "Remember window positions", "remember_windows"], ["check", "Show FPS counter (bottom right)", "show_fps"],
				["slider", "Interface scale", "ui_scale", 0.75, 1.5, 0.05], ["slider", "Chat background opacity", "chat_opacity", 0.0, 1.0, 0.05],
				["slider", "Minimap opacity", "minimap_opacity", 0.2, 1.0, 0.05],
				["option", "Chat text size", "chat_font", [["Small", 12], ["Normal", 14], ["Large", 17]]],
			])
			p.add_child(_layout_row())
		"Cursor":
			p = _cursor_page()
		"Rates":
			p = SettingsPages.rates(self)
		"Population":
			p = SettingsPages.population(self)
		"Accounts":
			p = SettingsPages.accounts(self)
		"Save data":
			p = SettingsPages.save_data(self)
		"Mods":
			p = SettingsPages.mods(self)
		"Tools":
			p = SettingsPages.tools(self)
	_page_keys[t] = _building.duplicate()
	if t == "Cursor":
		_page_keys[t] = (Settings.DEFAULTS.keys() as Array).filter(func(k): return String(k).begins_with("cursor"))
	return p

func _show(t: String) -> void:
	if LIVE.has(t) and t != _shown:
		_drop(t)
	if not _pages.has(t):
		_pages[t] = _build(t)
	if _content.get_child_count() > 0:
		_content.remove_child(_content.get_child(0))
	_content.add_child(_pages[t])
	_pages[t].visible = true
	_shown = t
	for k in _tab_buttons:
		_tab_buttons[k].button_pressed = k == t
	_restore.visible = t == "Controls" or not (_page_keys.get(t, []) as Array).is_empty()

# Rows: ["check", label, key], ["slider", label, key, min, max, step, format?],
# ["option", label, key, [[text, value]...]], ["spin", label, key, min, max, step],
# ["text", label, key, placeholder], ["note", text], ["header", text].
func _page(rows: Array, into: VBoxContainer = null) -> VBoxContainer:
	var v := into if into != null else VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for r in rows:
		var kind: String = r[0]
		if kind == "note":
			var n := GameWindow.label(r[1], true)
			n.autowrap_mode = TextServer.AUTOWRAP_WORD
			n.custom_minimum_size.x = 660
			v.add_child(n)
			continue
		if kind == "header":
			v.add_child(header(String(r[1])))
			continue
		var row := HBoxContainer.new()
		var l := GameWindow.label(r[1])
		l.custom_minimum_size = Vector2(280, 0)
		row.add_child(l)
		var key: String = r[2]
		_building.append(key)
		match kind:
			"check":
				var c := CheckBox.new()
				c.button_pressed = bool(Settings.get_value(key))
				c.toggled.connect(func(on): Settings.set_value(key, on))
				row.add_child(c)
			"slider":
				var s := HSlider.new()
				s.min_value = r[3]
				s.max_value = r[4]
				s.step = r[5]
				s.value = float(Settings.get_value(key))
				s.custom_minimum_size = Vector2(240, 0)
				var fmt: String = r[6] if r.size() > 6 else "%.2f"
				var as_int := fmt.contains("%d")
				var val := GameWindow.label((fmt % int(s.value)) if as_int else (fmt % s.value), true)
				val.custom_minimum_size = Vector2(64, 0)
				var on_release: bool = Settings.APPLY_ON_RELEASE.has(key)
				s.value_changed.connect(func(x):
					val.text = (fmt % int(x)) if as_int else (fmt % x)
					Settings.set_value(key, int(x) if as_int else x, not on_release))
				if on_release:
					s.drag_ended.connect(func(_changed): Settings.set_value(key, s.value))
				s.focus_mode = Control.FOCUS_NONE
				row.add_child(s)
				row.add_child(val)
			"option":
				var o := OptionButton.new()
				var choices: Array = r[3]
				for i in choices.size():
					o.add_item(choices[i][0])
					if choices[i][1] == Settings.get_value(key):
						o.select(i)
				o.item_selected.connect(func(i): Settings.set_value(key, choices[i][1]))
				row.add_child(o)
			"spin":
				var sp := SpinBox.new()
				sp.min_value = r[3]
				sp.max_value = r[4]
				sp.step = r[5]
				sp.value = float(Settings.get_value(key))
				sp.custom_minimum_size = Vector2(120, 0)
				sp.value_changed.connect(func(x): Settings.set_value(key, int(x)))
				row.add_child(sp)
			"text":
				var e := LineEdit.new()
				e.text = String(Settings.get_value(key))
				e.placeholder_text = String(r[3]) if r.size() > 3 else ""
				e.custom_minimum_size = Vector2(200, 0)
				e.text_changed.connect(func(x): Settings.set_value(key, x.strip_edges()))
				row.add_child(e)
		v.add_child(row)
	return v

static func header(text: String) -> Label:
	var h := GameWindow.label(text.to_upper(), true)
	h.add_theme_font_size_override("font_size", 12)
	return h

func _layout_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := GameWindow.label("HUD layout")
	l.custom_minimum_size = Vector2(280, 0)
	row.add_child(l)
	var edit := GameWindow.button("Edit layout (drag & drop)", func():
		if Game.main and Game.main.ui:
			close()
			Game.main.ui.start_layout_edit())
	edit.disabled = not Game.in_world
	row.add_child(edit)
	row.add_child(GameWindow.button("Reset", func():
		if Game.main and Game.main.ui:
			Game.main.ui.hud.reset_layout()
			Settings.set_value("window_pos", {})))
	return row

func _folder_row() -> VBoxContainer:
	var v := VBoxContainer.new()
	var row := HBoxContainer.new()
	var l := GameWindow.label("Sound folder (RO client)")
	l.custom_minimum_size = Vector2(180, 0)
	row.add_child(l)
	var edit := LineEdit.new()
	edit.text = String(Settings.get_value("sound_folder"))
	edit.placeholder_text = "auto-detect"
	edit.custom_minimum_size = Vector2(300, 0)
	row.add_child(edit)
	var status := GameWindow.label(Sound.status_text(), true)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD
	status.custom_minimum_size = Vector2(560, 0)
	row.add_child(GameWindow.button("Apply", func():
		Settings.set_value("sound_folder", edit.text.strip_edges())
		if Game.in_world:
			Sound.play_map_music(Game.current_map_id)
		else:
			Sound.play_title_music()
		status.text = Sound.status_text()))
	v.add_child(row)
	v.add_child(status)
	return v

func _controls_page() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.add_child(GameWindow.label("Click a key, then press the new key (modifiers like Alt/Ctrl/Shift count). Esc cancels.", true))
	for action in Settings.KEY_LABELS:
		var row := HBoxContainer.new()
		var l := GameWindow.label(Settings.KEY_LABELS[action])
		l.custom_minimum_size = Vector2(280, 0)
		row.add_child(l)
		var b := Button.new()
		b.text = Settings.key_text(action)
		b.custom_minimum_size = Vector2(160, 0)
		b.pressed.connect(func():
			_waiting_action = action
			_waiting_button = b
			b.text = "Press a key...")
		row.add_child(b)
		v.add_child(row)
	v.add_child(GameWindow.label("Fixed: F1-F9 mirror hotkeys 1-9 · Tab+hotkey = items tab · Shift = run · Esc = menu · mouse buttons", true))
	return v

func _cursor_page() -> VBoxContainer:
	var v := _page([
		["option", "Style", "cursor_style", [["Royal", "royal"], ["Classic", "classic"], ["Shapes", "shapes"], ["System", "system"]]],
		["slider", "Color (hue)", "cursor_hue", 0.0, 1.0, 0.01], ["slider", "Saturation", "cursor_saturation", 0.0, 1.0, 0.01],
		["slider", "Brightness", "cursor_brightness", 0.3, 1.0, 0.01], ["slider", "Contrast (outline)", "cursor_contrast", 0.5, 1.8, 0.05],
		["slider", "Shine", "cursor_shine", 0.0, 1.0, 0.05], ["slider", "Size", "cursor_size", 0.7, 2.0, 0.05],
	])
	# colour themes: a colour by name, the same on whichever style is in use (Cursors.THEMES)
	var themes := HBoxContainer.new()
	themes.add_theme_constant_override("separation", 6)
	var tl := GameWindow.label("Colour theme")
	tl.custom_minimum_size = Vector2(280, 0)
	themes.add_child(tl)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 4)
	_theme_buttons = []
	for t in Cursors.THEMES:
		var b := GameWindow.button(String(t[0]), func():
			Cursors.apply_theme(String(t[0]))
			_drop("Cursor")
			_show("Cursor"))
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_pressed = String(Settings.get_value("cursor_theme")) == String(t[0])
		b.tooltip_text = "Each style's own colours." if String(t[0]) == "Original" else ""
		flow.add_child(b)
		_theme_buttons.append(b)
	themes.add_child(flow)
	v.add_child(themes)
	_page([
		["check", "A colour for each action (attack red, talk blue, pick up green, skills violet and teal)", "cursor_by_action"],
		["option", "Outline", "cursor_outline", [["Dark, from the cursor's colour", "auto"], ["Black", "black"], ["White", "white"], ["Gold", "gold"]]],
		["slider", "Glow", "cursor_glow", 0.0, 1.0, 0.05], ["slider", "Drop shadow", "cursor_shadow", 0.0, 1.0, 0.05],
		["slider", "Opacity", "cursor_opacity", 0.3, 1.0, 0.05],
		["check", "Mirrored (for the left hand)", "cursor_mirror"],
	], v)
	v.add_child(GameWindow.label("Preview — default · walk · attack · talk · pick up · target · ground · rotate", true))
	_cursor_preview = HBoxContainer.new()
	_cursor_preview.add_theme_constant_override("separation", 12)
	v.add_child(_cursor_preview)
	_refresh_cursor_preview()
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	return v

var _theme_buttons: Array = []

func _on_setting_changed(k: String) -> void:
	if k.begins_with("cursor"):
		_refresh_cursor_preview.call_deferred()
	if k == "cursor_theme":              # which theme is on (none once a slider is moved by hand)
		for b in _theme_buttons:
			if is_instance_valid(b):
				(b as Button).set_pressed_no_signal(String(Settings.get_value("cursor_theme")) == (b as Button).text)
	elif k == "cursor_style" and _shown == "Cursor" and String(Settings.get_value("cursor_theme")) != "":
		_reshow_cursor.call_deferred()   # the theme moved the sliders for the new style

func _reshow_cursor() -> void:
	if _shown == "Cursor":
		_drop("Cursor")
		_show("Cursor")

func _refresh_cursor_preview() -> void:
	if _cursor_preview == null or not is_instance_valid(_cursor_preview):
		return
	for c in _cursor_preview.get_children():
		_cursor_preview.remove_child(c)
		c.queue_free()
	if String(Settings.get_value("cursor_style")) == "system":
		_cursor_preview.add_child(GameWindow.label("Your computer's own pointer is in use: the options above are for the other three styles.", true))
		return
	var moving := false
	for state in Cursors.STATES:
		var t := TextureRect.new()
		t.texture = Cursors.frame_now(state)
		t.custom_minimum_size = Vector2(52, 52)
		t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		t.set_meta("state", state)
		_cursor_preview.add_child(t)
		moving = moving or Cursors.frames(state).size() > 1
	if moving:                       # the pointers that move, moving here too
		var tick := Timer.new()
		tick.wait_time = 1.0 / Cursors.FPS
		tick.autostart = true
		tick.timeout.connect(func():
			for c in _cursor_preview.get_children():
				if c is TextureRect:
					(c as TextureRect).texture = Cursors.frame_now(String(c.get_meta("state", "default"))))
		_cursor_preview.add_child(tick)

func _input(event: InputEvent) -> void:
	if _waiting_action == "" or not (event is InputEventKey) or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	if event.keycode == KEY_ESCAPE:
		_waiting_button.text = Settings.key_text(_waiting_action)
	elif event.keycode in [KEY_ALT, KEY_SHIFT, KEY_META] or (event.keycode == KEY_CTRL and _waiting_action != "dash"):
		return  # wait for the real key of a combination
	else:
		Settings.rebind(_waiting_action, event)
		_waiting_button.text = Settings.key_text(_waiting_action)
		_waiting_action = ""