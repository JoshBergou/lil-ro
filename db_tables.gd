class_name DbTables
## Settings > Tools > Database (after Ragnarok Offline's database browser, owner 2026-10-21):
## the game's save data as tables you can browse and edit, plus the game's own data read-only.
##   accounts    one row per account (user://accounts/<user>/account.json)
##   characters  one row per character (char_<slot>.json): levels, exp, zeny, stats, looks, map
##   inventory   one row per item a character carries (equipped pieces say where)
##   storage     one row per item in an account's shared storage
##   items / monsters / skills   the game's tables (data/db), read-only
## Edits are staged by the window and saved together by apply(): the game's state is written
## first, a backup of every account is taken, then the files change, and the character you're
## playing (and its account) are read back in.

const ROOT := "user://accounts"
const GAME_TABLES := ["items", "monsters", "skills"]

## Per table: columns [name, kind ("str" | "int" | "float" | "bool" | "json"), editable].
const SCHEMA := {
	"accounts": [["user", "str", false], ["created", "str", false], ["disabled", "bool", true], ["cosmos_tokens", "int", true],
		["play_minutes", "int", true], ["kills", "int", true], ["starter_given", "bool", true], ["characters", "int", false]],
	"characters": [["user", "str", false], ["slot", "int", false], ["char_name", "str", true], ["job", "str", true], ["gender", "str", true],
		["base_level", "int", true], ["job_level", "int", true], ["base_exp", "int", true], ["job_exp", "int", true], ["zeny", "int", true],
		["status_points", "int", true], ["skill_points", "int", true], ["hp", "int", true], ["sp", "int", true],
		["str", "int", true], ["agi", "int", true], ["vit", "int", true], ["int", "int", true], ["dex", "int", true], ["luk", "int", true],
		["hair_style", "str", true], ["hair_color", "int", true], ["cloth_color", "int", true], ["map", "str", true],
		["save_map", "str", true], ["save_x", "int", true], ["save_y", "int", true]],
	"inventory": [["user", "str", false], ["slot", "int", false], ["char_name", "str", false], ["uid", "int", false], ["id", "str", true],
		["name", "str", false], ["amount", "int", true], ["refine", "int", true], ["equipped", "str", false], ["extra", "json", false]],
	"storage": [["user", "str", false], ["index", "int", false], ["id", "str", true], ["name", "str", false], ["amount", "int", true],
		["refine", "int", true]],
	"items": [["id", "str", false], ["name", "str", false], ["type", "str", false], ["subtype", "str", false], ["weight", "int", false],
		["buy", "int", false], ["slots", "int", false], ["atk", "int", false], ["def", "int", false], ["weapon_level", "int", false],
		["equip_level", "int", false], ["refineable", "bool", false]],
	"monsters": [["id", "str", false], ["name", "str", false], ["level", "int", false], ["hp", "int", false], ["race", "str", false],
		["element", "str", false], ["element_level", "int", false], ["size", "str", false], ["base_exp", "int", false],
		["job_exp", "int", false], ["mvp_exp", "int", false], ["drops", "json", false]],
	"skills": [["id", "str", false], ["name", "str", false], ["max_level", "int", false], ["target", "str", false],
		["type", "str", false], ["element", "str", false], ["range", "json", false]],
}
const KEYS := {"accounts": ["user"], "characters": ["user", "slot"], "inventory": ["user", "slot", "uid"],
	"storage": ["user", "index"], "items": ["id"], "monsters": ["id"], "skills": ["id"]}
## Tables you can add rows to (an item into a bag or storage) and delete rows from.
const GROWS := ["inventory", "storage"]


static func tables() -> Array:
	var out: Array = []
	for t in SCHEMA:
		out.append({"name": t, "game": GAME_TABLES.has(t), "rows": rows(t).size()})
	return out


static func editable(table: String) -> bool:
	return not GAME_TABLES.has(table)


static func columns(table: String) -> Array:
	return SCHEMA.get(table, [])


# ------------------------------------------------------------------ reading

static func _users() -> Array:
	var da := DirAccess.open(ROOT)
	if da == null:
		return []
	var out := Array(da.get_directories()).filter(func(u): return FileAccess.file_exists("%s/%s/account.json" % [ROOT, u]))
	out.sort()
	return out


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


static func _write(path: String, d: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d, "  "))
		f.close()


static func _acc_path(user: String) -> String:
	return "%s/%s/account.json" % [ROOT, user]


static func _char_path(user: String, slot: int) -> String:
	return "%s/%s/char_%d.json" % [ROOT, user, slot]


## Every row of `table` as a Dictionary (column -> value).
static func rows(table: String) -> Array:
	var out: Array = []
	match table:
		"accounts":
			for u in _users():
				var a := _read(_acc_path(u))
				var n := 0
				for s in Account.MAX_CHARS:
					n += int(FileAccess.file_exists(_char_path(u, s)))
				out.append({"user": u, "created": String(a.get("created", "")), "disabled": bool(a.get("disabled", false)),
					"cosmos_tokens": int(a.get("cosmos_tokens", 0)), "play_minutes": int(a.get("play_minutes", 0)),
					"kills": int(a.get("kills", 0)), "starter_given": bool(a.get("starter_given", false)), "characters": n})
		"characters", "inventory":
			for u in _users():
				for s in Account.MAX_CHARS:
					if not FileAccess.file_exists(_char_path(u, s)):
						continue
					var c := _read(_char_path(u, s))
					if table == "characters":
						var st: Dictionary = c.get("stats", {})
						var sp: Dictionary = c.get("save_point", {})
						var cell: Array = sp.get("cell", [0, 0])
						var row := {"user": u, "slot": s, "map": String((c.get("location", {}) as Dictionary).get("map", "")),
							"save_map": String(sp.get("map", "")), "save_x": int(cell[0]) if cell.size() > 0 else 0, "save_y": int(cell[1]) if cell.size() > 1 else 0}
						for col in SCHEMA.characters:
							var k := String(col[0])
							if not row.has(k):
								row[k] = st.get(k, 0) if k in ["str", "agi", "vit", "int", "dex", "luk"] else c.get(k, "" if col[1] == "str" else 0)
						out.append(row)
					else:
						var where := {}
						for slot_name in (c.get("equipment", {}) as Dictionary):
							var uid := int(c.equipment[slot_name])
							if uid != 0:
								where[uid] = (String(where.get(uid, "")) + ("," if where.has(uid) else "") + String(slot_name))
						for e in c.get("inventory", []):
							var extra := (e as Dictionary).duplicate()
							for k in ["uid", "id", "amount", "refine"]:
								extra.erase(k)
							out.append({"user": u, "slot": s, "char_name": String(c.get("char_name", "")), "uid": int(e.get("uid", 0)),
								"id": String(e.get("id", "")), "name": GameDB.item_name(String(e.get("id", ""))), "amount": int(e.get("amount", 1)),
								"refine": int(e.get("refine", 0)), "equipped": String(where.get(int(e.get("uid", 0)), "")), "extra": extra})
		"storage":
			for u in _users():
				var a := _read(_acc_path(u))
				var i := 0
				for e in a.get("storage", []):
					out.append({"user": u, "index": i, "id": String(e.get("id", "")), "name": GameDB.item_name(String(e.get("id", ""))),
						"amount": int(e.get("amount", 1)), "refine": int(e.get("refine", 0))})
					i += 1
		"items":
			for id in GameDB.items:
				var it: Dictionary = GameDB.items[id]
				out.append({"id": id, "name": String(it.get("name", id)), "type": String(it.get("type", "")), "subtype": String(it.get("subtype", it.get("weapon_type", ""))),
					"weight": int(it.get("weight", 0)), "buy": int(it.get("buy", it.get("price", 0))), "slots": int(it.get("slots", 0)),
					"atk": int(it.get("atk", 0)), "def": int(it.get("def", 0)), "weapon_level": int(it.get("weapon_level", 0)),
					"equip_level": int(it.get("equip_level", 0)), "refineable": bool(it.get("refineable", false))})
		"monsters":
			for id in GameDB.monsters:
				var m: Dictionary = GameDB.monsters[id]
				out.append({"id": id, "name": String(m.get("name", id)), "level": int(m.get("level", 0)), "hp": int(m.get("hp", 0)),
					"race": String(m.get("race", "")), "element": String(m.get("element", "")), "element_level": int(m.get("element_level", 0)),
					"size": String(m.get("size", "")), "base_exp": int(m.get("base_exp", 0)), "job_exp": int(m.get("job_exp", 0)),
					"mvp_exp": int(m.get("mvp_exp", 0)), "drops": m.get("drops", [])})
		"skills":
			for id in GameDB.skills:
				var sk = GameDB.skills[id]
				if not (sk is Dictionary):
					continue
				out.append({"id": id, "name": String(sk.get("name", id)), "max_level": int(sk.get("max_level", sk.get("maxlv", 0))),
					"target": String(sk.get("target", "")), "type": String(sk.get("type", "")), "element": str(sk.get("element", "")),
					"range": sk.get("range", "")})
	# JSON reads every number as a float: each column in its own kind
	var cols: Array = SCHEMA.get(table, [])
	for row in out:
		for c in cols:
			var k := String(c[0])
			if row.has(k) and row[k] != null:
				match String(c[1]):
					"int":
						row[k] = int(row[k]) if (row[k] is float or row[k] is int or str(row[k]).is_valid_float()) else 0
					"bool":
						row[k] = bool(row[k])
	return out


static func key_of(table: String, row: Dictionary) -> Dictionary:
	var k := {}
	for c in KEYS.get(table, []):
		k[c] = row.get(c)
	return k


# ------------------------------------------------------------------ writing

## Turns typed text back into the column's kind; null when it doesn't fit.
static func parse(kind: String, text: String) -> Variant:
	text = text.strip_edges()
	match kind:
		"int":
			return int(text) if text.is_valid_int() else null
		"float":
			return float(text) if text.is_valid_float() else null
		"bool":
			if text.to_lower() in ["true", "1", "yes", "on"]:
				return true
			if text.to_lower() in ["false", "0", "no", "off"]:
				return false
			return null
	return text


## What's wrong with a change before it's saved ("" when nothing).
static func check(table: String, col: String, value) -> String:
	if col == "id" and table in ["inventory", "storage"] and not GameDB.has_item(String(value)):
		return "%s isn't an item." % value
	if col == "job" and GameDB.job(String(value)).is_empty():
		return "%s isn't a job." % value
	if col == "gender" and not String(value) in ["M", "F"]:
		return "Gender is M or F."
	if col in ["amount"] and int(value) < 1:
		return "Amount is at least 1."
	if col in ["map", "save_map"] and not FileAccess.file_exists("res://data/maps/%s.json" % value):
		return "%s isn't a map." % value
	return ""


## Saves `changes` ([{table, key, set: {col: value}} | {table, key, delete: true} |
## {table, insert: {col: value}}]) together: {applied, backup, error}.
static func apply(changes: Array) -> Dictionary:
	if changes.is_empty():
		return {"applied": 0, "backup": "", "error": ""}
	for ch in changes:
		if not editable(String(ch.table)):
			return {"applied": 0, "backup": "", "error": "%s is read-only." % ch.table}
	# what's in play goes to disk first, then a backup of every account
	if Game.in_world:
		Game.save_game()
	elif Account.is_logged_in():
		Account.save_account()
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var backup := "user://backups/before-database-edit-%s.zip" % stamp
	var err := SaveBackup.make(backup, ["accounts"])
	if err != "":
		return {"applied": 0, "backup": "", "error": "No backup could be made (%s); nothing was saved." % err}
	var files := {}        # path -> Dictionary, written once at the end
	var load := func(path: String) -> Dictionary:
		if not files.has(path):
			files[path] = _read(path)
		return files[path]
	var applied := 0
	# deletes last within a list (indices stay right): storage rows by index, highest first
	var ordered := changes.duplicate()
	ordered.sort_custom(func(a, b): return int(a.get("delete", false)) < int(b.get("delete", false)) or \
		(a.get("delete", false) and b.get("delete", false) and int((a.key as Dictionary).get("index", 0)) > int((b.key as Dictionary).get("index", 0))))
	for ch in ordered:
		var t := String(ch.table)
		var key: Dictionary = ch.get("key", {})
		var user := String(key.get("user", (ch.get("insert", {}) as Dictionary).get("user", "")))
		match t:
			"accounts":
				var a: Dictionary = load.call(_acc_path(user))
				for c in ch.get("set", {}):
					a[c] = ch.set[c]
				applied += 1
			"characters":
				var c: Dictionary = load.call(_char_path(user, int(key.slot)))
				for col in ch.get("set", {}):
					var v = ch.set[col]
					if col in ["str", "agi", "vit", "int", "dex", "luk"]:
						if not c.has("stats"):
							c["stats"] = {}
						c.stats[col] = v
					elif col == "map":
						c["location"] = {"map": v}          # placed at the map's start point
					elif col in ["save_map", "save_x", "save_y"]:
						var sp: Dictionary = c.get("save_point", {"map": "prontera", "cell": [156, 191]})
						var cell: Array = sp.get("cell", [156, 191])
						if col == "save_map":
							sp["map"] = v
						else:
							cell[0 if col == "save_x" else 1] = v
						sp["cell"] = cell
						c["save_point"] = sp
					else:
						c[col] = v
				applied += 1
			"inventory":
				var slot := int(key.get("slot", (ch.get("insert", {}) as Dictionary).get("slot", 0)))
				var c: Dictionary = load.call(_char_path(user, slot))
				var inv: Array = c.get("inventory", [])
				if ch.has("insert"):
					var nu := int(c.get("next_uid", 1))
					var ins: Dictionary = ch.insert
					inv.append({"uid": nu, "id": String(ins.get("id", "")), "amount": int(ins.get("amount", 1)), "refine": int(ins.get("refine", 0))})
					c["next_uid"] = nu + 1
				else:
					for i in range(inv.size() - 1, -1, -1):
						if int(inv[i].get("uid", 0)) != int(key.uid):
							continue
						if ch.get("delete", false):
							inv.remove_at(i)
							var eq: Dictionary = c.get("equipment", {})
							for s in eq:
								if int(eq[s]) == int(key.uid):
									eq[s] = 0
							if int(c.get("ammo", 0)) == int(key.uid):
								c["ammo"] = 0
						else:
							for col in ch.get("set", {}):
								inv[i][col] = ch.set[col]
				c["inventory"] = inv
				applied += 1
			"storage":
				var a: Dictionary = load.call(_acc_path(user))
				var sto: Array = a.get("storage", [])
				if ch.has("insert"):
					var ins: Dictionary = ch.insert
					sto.append({"id": String(ins.get("id", "")), "amount": int(ins.get("amount", 1)), "refine": int(ins.get("refine", 0))})
				else:
					var i := int(key.index)
					if i >= 0 and i < sto.size():
						if ch.get("delete", false):
							sto.remove_at(i)
						else:
							for col in ch.get("set", {}):
								sto[i][col] = ch.set[col]
				a["storage"] = sto
				applied += 1
	for path in files:
		_write(path, files[path])
	_reload_active(files.keys())
	return {"applied": applied, "backup": ProjectSettings.globalize_path(backup), "error": ""}


## The account you're logged in with and the character you're playing read their files again.
static func _reload_active(paths: Array) -> void:
	if not Account.is_logged_in():
		return
	if paths.has(_acc_path(Account.username)):
		var a := _read(_acc_path(Account.username))
		if not a.is_empty():
			Account.data = a
			Account.tokens_changed.emit(Account.tokens())
	if Account.current_slot >= 0 and paths.has(_char_path(Account.username, Account.current_slot)):
		var c := _read(_char_path(Account.username, Account.current_slot))
		var keep_loc = c.get("location", {})
		PlayerData.from_dict(c)
		PlayerData.recalc()
		PlayerData.inventory_changed.emit()
		PlayerData.changed.emit()
		if Game.main and Game.main.player and Game.main.player.has_method("refresh_look"):
			Game.main.player.refresh_look()
		if keep_loc is Dictionary and String(keep_loc.get("map", "")) != Game.current_map_id and String(keep_loc.get("map", "")) != "" and Game.in_world:
			Game.change_map(String(keep_loc.map), "")
