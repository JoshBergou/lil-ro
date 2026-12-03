class_name QuestWindow
extends GameWindow
## Alt+U: the quest log (like the original client's quest window). Owner 2026-10-22: "add
## hyperlinks to connect player to the main story and objectives. all of those shall be saved on
## alt + u quest tab":
##   Story       the main line in order (Training Grounds, first and second job, rebirth, the
##               transcendent class, the story quests by level), done / current / open / locked
##   Objectives  every open quest: its step, goal and progress
##   Completed   the finished ones
## Every NPC named is a link: clicking it starts the navigation arrows there; "Track objective"
## follows the tracked quest. The log is the save's quests, so it is kept with the character.

const TABS := ["Story", "Objectives", "Completed"]

var tab := 0
var _text: RichTextLabel
var _tab_buttons: Array = []


func _init() -> void:
	super("Quests", Vector2(460, 420))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	body.add_child(top)
	for i in TABS.size():
		var b := GameWindow.button(String(TABS[i]), func(): show_tab(i))
		b.toggle_mode = true
		top.add_child(b)
		_tab_buttons.append(b)
	var track := GameWindow.button("Track objective", func(): NavGuide.guide({"kind": "quest", "label": "Quest objective"}))
	top.add_child(track)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.custom_minimum_size = Vector2(440, 360)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.meta_clicked.connect(on_link)
	body.add_child(_text)
	Quests.updated.connect(func(): if visible: refresh())
	PlayerData.changed.connect(func(): if visible: refresh())


func show_tab(i: int) -> void:
	tab = i
	for k in _tab_buttons.size():
		(_tab_buttons[k] as Button).button_pressed = k == i
	refresh()


func refresh() -> void:
	match tab:
		0: _text.text = story_text()
		1: _text.text = objectives_text()
		2: _text.text = completed_text()


static func story_text() -> String:
	var t := "[b]Main story[/b]\n"
	var marks := {"done": "[color=#8fd88f]✓[/color]", "current": "[color=#f6c25b]▶[/color]", "open": "[color=#cfe3ff]•[/color]", "locked": "[color=#777777]·[/color]"}
	for c in Quests.story_chapters():
		var col := "#777777" if c.state == "locked" else ("#b8c8b8" if c.state == "done" else "#ffffff")
		t += "\n%s [color=%s]%s[/color]" % [marks[c.state], col, c.title]
		if String(c.text) != "":
			t += "\n    [color=%s]%s[/color]" % ["#888888" if c.state == "locked" else "#c9d2dc", String(c.text).replace("\n", "\n    ")]
		if String(c.link) != "":
			t += "\n    → " + String(c.link)
		t += "\n"
	return t


static func objectives_text() -> String:
	var open: Array = []
	for qid in PlayerData.quests:
		if Quests.Q.has(qid) and not Quests.is_done(qid):
			open.append(qid)
	var owd := OverlookDungeon.objective_text()
	var cos := CosmicDimension.objective_text()
	var roads := TownPaths.log_entries()
	var hw := HalloweenTown.log_entry()       # the Halloween Town instance: its run, or where to start it
	var hw_on := bool(hw.get("running", false))
	var t := "[b]In progress (%d)[/b]\n" % (open.size() + (1 if owd != "" else 0) + (1 if cos != "" else 0) + roads.size() + (1 if hw_on else 0))
	if hw_on:
		t += "\n• [b]%s[/b]\n    %s\n" % [hw.title, String(hw.text).replace("\n", "\n    ")]
	if cos != "":
		var ct := CosmicDimension.objective_target()
		t += "\n• [b]%s[/b]\n    %s" % [cos.split("\n")[0], "\n    ".join(cos.split("\n").slice(1))]
		if not ct.is_empty():
			t += "\n    → " + Quests.place_link([String(ct.map), "Next step", ct.cell])
		t += "\n"
	if owd != "":
		var tg := OverlookDungeon.objective_target()
		t += "\n• [b]%s[/b]\n    %s" % [owd.split("\n")[0], "\n    ".join(owd.split("\n").slice(1))]
		if not tg.is_empty():
			t += "\n    → " + Quests.place_link([String(tg.map), "Sign Board", tg.cell])
		t += "\n"
	if open.is_empty() and owd == "" and cos == "" and roads.is_empty() and not hw_on:
		t += "\n[color=#99aabb]No open quests. The Story tab shows where to go next.[/color]"
	for qid in open:
		var q: Dictionary = Quests.Q[qid]
		var st := Quests.current_step(qid)
		var goal := String(st.get("goal", ""))
		var active: bool = qid == Quests.active_quest()
		if active:
			var full := Quests.objective_text()
			if full.contains("\n"):
				goal = full.substr(full.find("\n") + 1)
		t += "\n%s[b]%s[/b]  [color=#99aabb](step %d/%d)[/color]%s\n    %s" % ["[color=#f6c25b]▶[/color] " if active else "• ", q.title,
			Quests.step_of(qid) + 1, (q.steps as Array).size(), "  [color=#f6c25b]tracked[/color]" if active else "",
			(goal if goal != "" else "Talk to the quest giver.").replace("\n", "\n    ")]
		var link := Quests.place_link(Quests.step_place(qid, Quests.step_of(qid)))
		if link != "":
			t += "\n    → " + link
		t += "\n"
	for r in roads:        # the road quests to the towns (scripts/quests/town_paths.gd)
		t += "\n• [b]%s[/b]\n    %s" % [r.title, String(r.text).replace("\n", "\n    ")]
		if String(r.link) != "":
			t += "\n    → " + String(r.link)
		t += "\n"
	if not hw_on and not hw.is_empty():
		t += "\n[b]Instances[/b]\n\n• [b]%s[/b]  [color=#c79bff](instance)[/color]\n    %s" % [hw.title, String(hw.text).replace("\n", "\n    ")]
		if String(hw.link) != "":
			t += "\n    → " + String(hw.link)
		t += "\n"
	return t


static func completed_text() -> String:
	var done: Array = []
	for qid in PlayerData.quests:
		if Quests.Q.has(qid) and Quests.is_done(qid):
			done.append(qid)
	var roads := TownPaths.done_titles()
	var t := "[b]Completed (%d)[/b]\n" % (done.size() + roads.size())
	for qid in done:
		t += "\n[color=#8fd88f]✓[/color] %s" % String(Quests.Q[qid].title)
	for r in roads:
		t += "\n[color=#8fd88f]✓[/color] %s" % String(r)
	return t


## A link in the log: "nav:map,x,y" guides to that cell, "map:<id>" to that map.
func on_link(meta) -> void:
	var m := String(meta)
	if m.begins_with("nav:"):
		var p := m.substr(4).split(",")
		if p.size() >= 3:
			NavGuide.guide({"kind": "cell", "map": p[0], "cell": [int(p[1]), int(p[2])], "label": WorldMap.display_name(p[0]).split(",")[0]})
	elif m.begins_with("map:"):
		NavGuide.guide({"kind": "map", "map": m.substr(4), "label": WorldMap.display_name(m.substr(4)).split(",")[0]})


func open() -> void:
	super()
	show_tab(tab)
	# inside the screen (a position kept from a smaller window could leave it half off the edge)
	var vp := get_viewport_rect().size
	reset_size()
	position = Vector2(clampf(position.x, 8.0, maxf(8.0, vp.x - size.x - 8.0)), clampf(position.y, 8.0, maxf(8.0, vp.y - size.y - 8.0)))
