class_name Builds
## Saved builds (owner 2026-10-25: "allow player to save builds for each character, so they can
## switch between physical / magical stats / skills / gear"): each character keeps SLOTS named
## builds, each its stat allocation, learnt skills, worn gear (and ammo) and hotbars. Loading one
## gives every status and skill point back and spends them again the build's way, through the
## usual rules (the stat cap, each skill's prerequisites and job levels), then dresses the
## character in the build's gear that is still in the bag. Free, anywhere but in a fight's middle
## (not while knocked out). Kept in PlayerData.builds (saved with the character).

const SLOTS := 3


static func slot(i: int) -> Dictionary:
	var b: Array = PlayerData.builds
	return b[i] if i >= 0 and i < b.size() and b[i] is Dictionary else {}


static func default_name(i: int) -> String:
	return "Build %d" % (i + 1)


## The current stats, skills, gear and hotbars into slot i.
static func save(i: int, name := "") -> void:
	var pd := PlayerData
	while pd.builds.size() < SLOTS:
		pd.builds.append({})
	var gear := {}
	for s in pd.equipment:
		var uid := int(pd.equipment[s])
		if uid != 0:
			gear[s] = [uid, String(pd.entry(uid).get("id", ""))]
	pd.builds[i] = {
		"name": name.strip_edges() if name.strip_edges() != "" else String(slot(i).get("name", default_name(i))),
		"job": pd.job,
		"stats": pd.stats.duplicate(),
		"skills": pd.skills.duplicate(),
		"gear": gear,
		"ammo": [pd.ammo_uid, pd.ammo_id()],
		"skill_bar": pd.skill_bar.duplicate(),
		"item_bar": pd.item_bar.duplicate(),
		"quick_slots": pd.quick_slots.duplicate(),
		"saved": Time.get_datetime_string_from_system(false, true),
	}
	Game.save_game()


static func rename(i: int, name: String) -> void:
	if not slot(i).is_empty() and name.strip_edges() != "":
		PlayerData.builds[i]["name"] = name.strip_edges()


## One line about slot i: its job, main stats, skills and gear.
static func summary(i: int) -> String:
	var b := slot(i)
	if b.is_empty():
		return "empty"
	var st: Dictionary = b.get("stats", {})
	var top: Array = PlayerData.STATS.duplicate()
	top.sort_custom(func(a, c): return int(st.get(a, 1)) > int(st.get(c, 1)))
	var learnt := 0
	for k in b.get("skills", {}):
		learnt += int(b.skills[k])
	return "%s · %s · %d skill levels · %d pieces of gear" % [JobMeta.display(String(b.get("job", ""))),
		" ".join(top.slice(0, 3).map(func(s): return "%s %d" % [String(s).to_upper(), int(st.get(s, 1))])), learnt, (b.get("gear", {}) as Dictionary).size()]


## Switches to slot i. Returns what happened, for the chat (and what could not be done).
static func apply(i: int) -> String:
	var pd := PlayerData
	var b := slot(i)
	if b.is_empty():
		return "That build slot is empty."
	if pd.is_dead():
		return "You can't change builds while knocked out."
	var notes: Array = []
	# stats: everything back, then the build's values, biggest first
	pd.reset_stats()
	var want: Dictionary = b.get("stats", {})
	var order: Array = pd.STATS.duplicate()
	order.sort_custom(func(a, c): return int(want.get(a, 1)) > int(want.get(c, 1)))
	for s in order:
		var target := int(want.get(s, 1))
		if target > int(pd.stats[s]):
			pd.raise_stat(s, target - int(pd.stats[s]))
		if int(pd.stats[s]) < target:
			notes.append("%s %d of %d" % [String(s).to_upper(), int(pd.stats[s]), target])
	# skills: everything back, then each of the build's skills to its level (prerequisites first)
	pd.reset_skills()
	var sk: Dictionary = b.get("skills", {})
	var short: Array = []
	for id in sk:
		var target := int(sk[id])
		var guard := 0
		while pd.skill_level(id) < target and guard < 20:
			guard += 1
			if pd.learn_with_prereqs(id) != "":
				break
		if pd.skill_level(id) < target:
			short.append(String(GameDB.skill(id).get("name", id)))
	if not short.is_empty():
		notes.append("not learnt: " + ", ".join(short.slice(0, 4)) + ("..." if short.size() > 4 else ""))
	# gear: off with what is worn, on with the build's (the weapon first: a shield after a 2h sword)
	for s in pd.equipment.keys():
		pd.unequip_slot(s)
	var gear: Dictionary = b.get("gear", {})
	var slots: Array = gear.keys()
	slots.sort_custom(func(a, c): return (0 if a == "weapon" else 1) < (0 if c == "weapon" else 1))
	var missing: Array = []
	var done := {}
	for s in slots:
		var uid := int(gear[s][0])
		var id := String(gear[s][1])
		if done.has(uid):
			continue            # a two-handed weapon fills two slots
		if pd.entry(uid).is_empty() or String(pd.entry(uid).get("id", "")) != id:
			uid = pd.first_uid(id)     # the very piece is gone: another of the same, if any
		if uid <= 0 or pd.equip(uid) != "":
			missing.append(GameDB.item_name(id))
			continue
		done[uid] = true
	var ammo: Array = b.get("ammo", [0, ""])
	if String(ammo[1]) != "":
		var au := int(ammo[0]) if not pd.entry(int(ammo[0])).is_empty() else pd.first_uid(String(ammo[1]))
		if au > 0:
			pd.equip_ammo(au, false)
	if not missing.is_empty():
		notes.append("gear not in your bag: " + ", ".join(missing))
	pd.skill_bar = (b.get("skill_bar", pd.skill_bar) as Array).duplicate()
	pd.item_bar = (b.get("item_bar", pd.item_bar) as Array).duplicate()
	pd.quick_slots = (b.get("quick_slots", pd.quick_slots) as Dictionary).duplicate()
	pd.recalc()
	pd.hp = mini(pd.hp, pd.max_hp())
	pd.sp = mini(pd.sp, pd.max_sp())
	pd.changed.emit()
	pd.inventory_changed.emit()
	Game.save_game()
	var msg := "Build \"%s\" loaded." % String(b.get("name", default_name(i)))
	return msg + ("" if notes.is_empty() else " (" + "; ".join(notes) + ")")
