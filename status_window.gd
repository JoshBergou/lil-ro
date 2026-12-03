class_name StatusWindow
extends GameWindow
## Alt+A: base stats (+job/equipment bonus), point allocation (pre-renewal costs), derived stats,
## and the character's saved builds (Builds: stats, skills, gear and hotbars, switched in a click).

const Ro3Art := preload("res://scripts/ui/ro3_art.gd")

var _job_icon: TextureRect             ## the class icon beside the job line
var _grid: GridContainer
var _derived: Label
var _points: Label
var _builds: HBoxContainer            ## one row (owner 2026-11-10: "alt + a looks too large, reduce the builds part")
var _tab := 0                         ## 0 the attributes, 1 the traits (owner 2026-11-28: "traits shall sit in a different tab beneath attributes like in original RO")
var _tabs: Array[Button] = []
const TRAITS := ["pow", "sta", "wis", "spl", "con", "crt"]
const TRAIT_TIPS := {
	"pow": "POW: ATK +5 a point, P.ATK +1 per 3.",
	"sta": "STA: RES, what softens physical blows.",
	"wis": "WIS: MRES, what softens magic.",
	"spl": "SPL: MATK +5 a point, S.MATK +1 per 3.",
	"con": "CON: HIT and FLEE +2 a point, P.ATK and S.MATK +1 per 5.",
	"crt": "CRT: C.RATE (critical damage) and H.PLUS (healing).",
}
var _build_slot := 0                  ## the build the row shows


func _init() -> void:
	super("Status", Vector2(430, 0))        # (as tall as what it holds: see _refresh)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	body.add_child(row)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 8)
	row.add_child(_grid)
	_derived = GameWindow.label("")
	row.add_child(_derived)
	# the two pages of the stat block, picked under it as in the original client's status window
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	body.add_child(tabs)
	for k in 2:
		var tb := GameWindow.button(["Attributes", "Traits"][k], _pick_tab.bind(k))
		tb.toggle_mode = true
		tb.focus_mode = Control.FOCUS_NONE
		tb.custom_minimum_size = Vector2(96, 0)
		tabs.add_child(tb)
		_tabs.append(tb)
	_tabs[1].tooltip_text = "Traits come only from what you wear: gear bonuses, cards and enchant stones."
	_points = GameWindow.label("")
	var head := HBoxContainer.new()          # the class icon (RO3's), then job, levels and points
	_job_icon = TextureRect.new()
	_job_icon.custom_minimum_size = Vector2(22, 22)
	_job_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_job_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(_job_icon)
	head.add_child(_points)
	body.add_child(head)
	# (the note that stood here is the + buttons' tooltip now: one line less, and no line that
	# made the whole window as wide as its sentence)
	body.add_child(HSeparator.new())
	_builds = HBoxContainer.new()
	_builds.add_theme_constant_override("separation", 6)
	body.add_child(_builds)


func _ready() -> void:
	PlayerData.changed.connect(func(): if visible: _refresh())


func open() -> void:
	super()
	_refresh()


func _refresh() -> void:
	# (owner 2026-11-11: "reduce the space below build presets on alt a": the old rows used to
	# stay in the grid until the frame's end, beside the new ones; the window grew to hold both
	# sets and never shrank back, which left an empty band under the builds row)
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	var pd := PlayerData
	for k in _tabs.size():
		_tabs[k].set_pressed_no_signal(k == _tab)
	if _tab == 1:
		_refresh_traits()
		return
	_derived.tooltip_text = ""
	for s in pd.STATS:
		var name_l := GameWindow.label(s.to_upper())
		name_l.custom_minimum_size = Vector2(40, 0)
		_grid.add_child(name_l)
		var bonus := int(pd.st.get(s, 0)) - int(pd.stats[s])
		_grid.add_child(GameWindow.label("%d%s" % [int(pd.stats[s]), (" + %d" % bonus) if bonus > 0 else ""]))
		var b := GameWindow.button("+", func(): pd.raise_stat(s, 10 if Input.is_key_pressed(KEY_SHIFT) else 1))
		b.tooltip_text = "Raising a stat costs more points every 10 levels of that stat. Shift-click: +10."
		b.disabled = pd.status_points < pd.stat_cost(s) or int(pd.stats[s]) >= pd.stat_cap()
		_grid.add_child(b)
		_grid.add_child(GameWindow.label("%d" % pd.stat_cost(s), true))
		_grid.add_child(Control.new())
	var st := pd.st
	_derived.text = "ATK    %d + %d\nMATK   %d ~ %d\nHIT    %d\nCRIT   %d\nDEF    %d + %d\nMDEF   %d + %d\nFLEE   %d + %d\nASPD   %d" % [
		int(st.batk), int(st.watk) + int(st.mastery), int(st.matk_min), int(st.matk_max), int(st.hit), int(st.crit),
		int(st.hard_def), int(st.vit) / 2, int(st.mdef), int(st.int) / 2, int(st.flee), int(st.flee2), int(st.aspd)]
	_refresh_foot()


func _pick_tab(k: int) -> void:
	_tab = k
	_refresh()


## The Traits page: the six traits where the six attributes stand (no buttons: only what is worn gives them),
## and what they make of the character beside them.
func _refresh_traits() -> void:
	var st := PlayerData.st
	for t in TRAITS:
		var name_l := GameWindow.label(String(t).to_upper())
		name_l.custom_minimum_size = Vector2(40, 0)
		name_l.tooltip_text = TRAIT_TIPS[t]
		name_l.mouse_filter = Control.MOUSE_FILTER_STOP
		_grid.add_child(name_l)
		_grid.add_child(GameWindow.label("%d" % int(st.get(t, 0))))
		for k in 3:
			_grid.add_child(Control.new())
	_derived.text = "P.ATK    %d\nS.MATK   %d\nRES      %d\nMRES     %d\nH.PLUS   %d\nC.RATE   %d" % [
		int(st.get("patk", 0)), int(st.get("smatk", 0)), int(st.get("res", 0)), int(st.get("mres", 0)), int(st.get("hplus", 0)), int(st.get("crate", 0))]
	_derived.tooltip_text = "Traits come only from what you wear: gear bonuses, cards and enchant stones.\nPOW: ATK +5, P.ATK +1 per 3.  SPL: MATK +5, S.MATK +1 per 3.\nSTA: RES.  WIS: MRES.  CON: HIT and FLEE +2, P.ATK and S.MATK +1 per 5.  CRT: C.RATE and H.PLUS."
	_derived.mouse_filter = Control.MOUSE_FILTER_STOP
	_refresh_foot()


func _refresh_foot() -> void:
	var pd := PlayerData
	_points.text = "%s  ·  Base Lv %d  ·  Job Lv %d      Status points: %d" % [JobMeta.display(pd.job), pd.base_level, pd.job_level, pd.status_points]
	_job_icon.texture = Ro3Art.job(String(pd.job), true)
	_job_icon.visible = _job_icon.texture != null
	set_title(tr("Status — %s") % pd.char_name)
	_refresh_builds()
	reset_size.call_deferred()        # no taller than its rows


## The builds, in one row: which one, its name, Save and Load. What a build holds shows when the
## mouse rests on it.
func _refresh_builds() -> void:
	for c in _builds.get_children():
		_builds.remove_child(c)
		c.queue_free()
	_build_slot = clampi(_build_slot, 0, Builds.SLOTS - 1)
	var i := _build_slot
	var b := Builds.slot(i)
	var title := GameWindow.label("Build")
	title.tooltip_text = "Builds: save your stats, skills, gear and hotbars, and switch between them (free)."
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	_builds.add_child(title)
	var pick := OptionButton.new()
	pick.focus_mode = Control.FOCUS_NONE
	for k in Builds.SLOTS:
		pick.add_item("%d · %s" % [k + 1, String(Builds.slot(k).get("name", Builds.default_name(k)))])
		pick.set_item_tooltip(k, Builds.summary(k))
	pick.selected = i
	pick.tooltip_text = Builds.summary(i)
	pick.custom_minimum_size = Vector2(150, 0)
	pick.item_selected.connect(func(k: int):
		_build_slot = k
		_refresh_builds())
	_builds.add_child(pick)
	var name := LineEdit.new()
	name.text = String(b.get("name", Builds.default_name(i)))
	name.custom_minimum_size = Vector2(110, 0)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.tooltip_text = "The build's name"
	name.text_submitted.connect(func(t: String):
		Builds.rename(i, t)
		_refresh_builds())
	name.focus_exited.connect(func(): Builds.rename(i, name.text))
	_builds.add_child(name)
	_builds.add_child(GameWindow.button("Save", func():
		Builds.save(i, name.text)
		Game.message("Build \"%s\" saved." % String(Builds.slot(i).name), Game.COLOR_GOOD)
		_refresh_builds()))
	var load_b := GameWindow.button("Load", func():
		var msg := Builds.apply(i)
		Game.message(msg, Game.COLOR_GOOD if msg.begins_with("Build") else Game.COLOR_WARN))
	load_b.disabled = b.is_empty()
	load_b.tooltip_text = Builds.summary(i)
	_builds.add_child(load_b)
