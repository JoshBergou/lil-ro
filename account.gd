extends Node
## Local accounts: login, up to 10 characters each (own save file per character),
## storage shared by the whole account, and the account-wide Cosmos token balance.
##
## Files: user://accounts/<user>/account.json and user://accounts/<user>/char_<slot>.json

signal tokens_changed(balance: int)

const ROOT := "user://accounts"
const MAX_CHARS := 10         ## (owner 2026-11-28: "make it be 10 slots"; it was 9)
const DEFAULT_USER := "ragnarok"
const DEFAULT_PASS := "ragnarok"
## Automated tests and screenshot runs play on an account of their own (owner 2026-11-10: "why
## isn't the characters I've been creating today being saved?": the tests logged into the default
## account, where the owner plays too, deleted whatever stood in its last slot at every run to put
## their test character there, and the Doram / Lasagna tests the slot before it). In a test run
## nothing is ever written to or deleted from any other account (_write, delete_character).
const TEST_USER := "autotest"
const TEST_PASS := "autotest"
const OLD_SAVE := "user://save.json"

# Cosmos token rules (same formula as the user's cash-shop mod).
const STARTER_TOKENS := 250
const PLAY_MINUTES_PER_REWARD := 10
const PLAY_REWARD := 15
const KILLS_PER_REWARD := 100
const KILL_REWARD := 15

var username := ""
var data: Dictionary = {}   ## account.json contents
var current_slot := -1
var _minute_t := 0.0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	if not FileAccess.file_exists(_account_path(DEFAULT_USER)):
		create_account(DEFAULT_USER, DEFAULT_PASS, DEFAULT_PASS)
		_migrate_old_save()


func is_logged_in() -> bool:
	return username != ""


# ------------------------------------------------------------------ accounts

## A new account's own fields.
static func create_account_defaults() -> Dictionary:
	return {"storage": [], "cosmos_tokens": 0, "starter_given": false, "play_minutes": 0, "kills": 0, "bank": 0, "first_boot": true}


func create_account(user: String, password: String, confirm: String) -> String:
	user = user.strip_edges().to_lower()
	if user.length() < 4 or user.length() > 23 or not _is_alnum(user):
		return "User names need 4-23 letters or numbers."
	if password.length() < 4:
		return "Passwords need at least 4 characters."
	if password != confirm:
		return "The passwords don't match."
	if FileAccess.file_exists(_account_path(user)):
		return "That user name is already taken."
	var salt := str(randi()) + str(Time.get_ticks_usec())
	var acc := {"user": user, "salt": salt, "hash": _hash(salt, password), "created": Time.get_datetime_string_from_system()}
	acc.merge(create_account_defaults())
	DirAccess.make_dir_recursive_absolute(_dir(user))
	_write(_account_path(user), acc)
	return ""


func login(user: String, password: String) -> String:
	user = user.strip_edges().to_lower()
	if not FileAccess.file_exists(_account_path(user)):
		return "That account doesn't exist."
	var acc := _read(_account_path(user))
	if acc.get("hash", "") != _hash(String(acc.get("salt", "")), password):
		return "Incorrect password."
	if bool(acc.get("disabled", false)):
		return "This account is disabled (Settings > Accounts)."
	return login_with_data(user, acc)


## "Remember me": store the user name and a random token (never the password). The account keeps
## its few latest tokens (owner 2026-10-24: "sometimes the remember me feature at login isn't
## working": one token, replaced at every login, was lost whenever an older copy of the account was
## saved over it: a second game open, a test run). Test and screenshot runs remember in a file of
## their own, as they keep their own settings.
const REMEMBER_PATH := "user://login.json"
const REMEMBER_DEV_PATH := "user://login_dev.json"
const MAX_TOKENS := 8
var _revoked: Array = []        ## tokens given up this session (never merged back from disk)


func remember_path() -> String:
	return REMEMBER_PATH if Settings.path == Settings.PATH else REMEMBER_DEV_PATH


func remembered_user() -> String:
	if not FileAccess.file_exists(remember_path()):
		return ""
	var d = JSON.parse_string(FileAccess.get_file_as_string(remember_path()))
	return String(d.get("user", "")) if typeof(d) == TYPE_DICTIONARY else ""


## The account's valid "remember me" tokens (the single one older saves kept, too).
static func _tokens(acc: Dictionary) -> Array:
	var out: Array = (acc.get("remember_tokens", []) as Array).duplicate()
	if String(acc.get("remember_token", "")) != "" and not out.has(acc.remember_token):
		out.append(String(acc.remember_token))
	return out


func remember(on: bool) -> void:
	var stored := _read(remember_path()) if FileAccess.file_exists(remember_path()) else {}
	var old := String(stored.get("token", "")) if String(stored.get("user", "")) == username else ""
	var tokens := _tokens(data)
	data.erase("remember_token")
	if not on or username == "":
		if FileAccess.file_exists(remember_path()):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(remember_path()))
		if username != "" and old != "":
			tokens.erase(old)
			_revoked.append(old)
			data["remember_tokens"] = tokens
			save_account()
		return
	if old != "" and tokens.has(old):          # this device's token is still good: keep it
		data["remember_tokens"] = tokens
		return
	var token := _hash(str(randi()), str(Time.get_ticks_usec()))
	tokens.append(token)
	data["remember_tokens"] = tokens.slice(-MAX_TOKENS)
	save_account()
	_write(remember_path(), {"user": username, "token": token})


## Log in with the stored token (empty password field + "Remember me").
func login_remembered() -> String:
	if not FileAccess.file_exists(remember_path()):
		return "Please enter your password."
	var d := _read(remember_path())
	var user := String(d.get("user", ""))
	if not FileAccess.file_exists(_account_path(user)):
		return "That account doesn't exist."
	var acc := _read(_account_path(user))
	if String(d.get("token", "")) == "" or not _tokens(acc).has(d.get("token", "")):
		return "Please enter your password."
	if bool(acc.get("disabled", false)):
		return "This account is disabled (Settings > Accounts)."
	return login_with_data(user, acc)


var first_boot_session := false     ## this session is the account's first: clear skies (Seasons.weather)


func login_with_data(user: String, acc: Dictionary) -> String:
	username = user
	data = acc
	for k in ["storage", "cosmos_tokens", "starter_given", "play_minutes", "kills", "bank"]:
		if not data.has(k):
			data[k] = [] if k == "storage" else (false if k == "starter_given" else 0)
	data.storage = _int_amounts(data.storage)
	# items taken out of the game (PlayerData.REMOVED_ITEMS): out of the storage too, their tokens back
	for e in (data.storage as Array).duplicate():
		if e is Dictionary and (PlayerData.REMOVED_ITEMS.has(String(e.get("id", ""))) or GameDB.is_gone(String(e.get("id", "")))):
			data.cosmos_tokens = int(data.cosmos_tokens) + int(PlayerData.REMOVED_ITEMS.get(String(e.id), 0)) * maxi(int(e.get("amount", 1)), 1)
			(data.storage as Array).erase(e)
	if not data.starter_given:
		data.starter_given = true
		add_tokens(STARTER_TOKENS, "welcome gift")
	# a new account's first session shows the world under clear skies, whatever the weather settings say (owner
	# 2026-11-29: "make the first boot of a new account present clear skies and weather, no matter their settings,
	# so they can see how beautiful the game is clearly"); from the next login on, the weather is as set
	first_boot_session = bool(data.get("first_boot", false))
	data.erase("first_boot")
	save_account()
	return ""


## The tests' own account: made on first use, with tokens to spend in the shop tests.
func login_for_tests() -> String:
	if not FileAccess.file_exists(_account_path(TEST_USER)):
		var err := create_account(TEST_USER, TEST_PASS, TEST_PASS)
		if err != "":
			return err
	var out := login(TEST_USER, TEST_PASS)
	if out == "" and int(data.get("cosmos_tokens", 0)) < 30000:
		data["cosmos_tokens"] = 30000
		save_account()
	return out


func logout() -> void:
	Settings.flush()
	if current_slot >= 0:
		save_character()
	username = ""
	data = {}
	current_slot = -1


## Places found by any character of the account (owner 2026-11-17: "make the Area Discovering feature
## a account bound constant, meaning areas just need to be discovered once by a single character, and
## the whole account benefits from it"). Returns true when the account had not found it before.
func discover(id: String) -> bool:
	var d: Array = data.get("discovered", [])
	if d.has(id):
		return false
	d.append(id)
	data["discovered"] = d
	return true


func discovered(id: String) -> bool:
	return (data.get("discovered", []) as Array).has(id)


## Every map any character of the account has stood on (owner 2026-12-02: "if player hasn't discovered that area yet,
## then navigation shows the way there on foot instead of showing the way to warper npc"): Navigation offers a Warper
## trip only to these.
func see_map(id: String) -> void:
	var d: Array = data.get("seen_maps", [])
	if not d.has(id):
		d.append(id)
		data["seen_maps"] = d


func saw_map(id: String) -> bool:
	return (data.get("seen_maps", []) as Array).has(id)


func save_account() -> void:
	if username == "":
		return
	# "remember me" tokens another game (or a test run) saved since this copy was read stay valid
	if FileAccess.file_exists(_account_path(username)):
		var disk := _tokens(_read(_account_path(username)))
		var mine := _tokens(data)
		for t in disk:
			if not mine.has(t) and not _revoked.has(t):
				mine.push_front(t)
		data.erase("remember_token")
		data["remember_tokens"] = mine.slice(-MAX_TOKENS)
	_write(_account_path(username), data)


# ------------------------------------------------------------------ characters

## Array of MAX_CHARS entries: a summary Dictionary, or null for an empty slot.
func characters() -> Array:
	var out: Array = []
	for slot in MAX_CHARS:
		var p := _char_path(slot)
		if FileAccess.file_exists(p):
			var c := _read(p)
			out.append({"slot": slot, "name": c.get("char_name", "?"), "job": c.get("job", "Novice"),
				"base_level": int(c.get("base_level", 1)), "job_level": int(c.get("job_level", 1)),
				"map": c.get("location", {}).get("map", "prontera"), "gender": c.get("gender", "M"),
				"hair_style": c.get("hair_style", "short"), "hair_color": int(c.get("hair_color", 0)), "face": int(c.get("face", 0)),
				"cloth_color": int(c.get("cloth_color", 0)), "cloth_accent": int(c.get("cloth_accent", 0)), "dyes": _saved_dyes(c),
				"look": _saved_look(c.get("look", {})),
				"equipment_ids": c.get("equipment_ids", {}), "zeny": int(c.get("zeny", 0)),
				"stats": c.get("stats", {}), "hp": int(c.get("hp", 0)), "sp": int(c.get("sp", 0))})
		else:
			out.append(null)
	return out


## A saved look as the game made it: JSON gives every number back as a float (a colour or a dye is an index).
static func _saved_look(lk) -> Dictionary:
	if not lk is Dictionary or (lk as Dictionary).is_empty():
		return {}
	var out: Dictionary = (lk as Dictionary).duplicate(true)
	for k in ["hair_color", "face", "cloth_color", "cloth_accent"]:
		if out.has(k):
			out[k] = int(out[k])
	if out.get("dyes", {}) is Dictionary:
		var d := {}
		for slot in out.dyes:
			d[slot] = int(out.dyes[slot])
		out["dyes"] = d
	return out


## The dyes on what a saved character wears, slot -> dye (PlayerData.equipment_dyes, read from the file).
static func _saved_dyes(c: Dictionary) -> Dictionary:
	var by_uid := {}
	for e in c.get("inventory", []):
		if e is Dictionary and int(e.get("dye", 0)) > 0:
			by_uid[int(e.get("uid", 0))] = int(e.dye)
	var out := {}
	var eq: Dictionary = c.get("equipment", {}) if c.get("equipment", {}) is Dictionary else {}
	for slot in eq:
		var uid := int(eq[slot])
		if uid != 0 and by_uid.has(uid):
			out[slot] = by_uid[uid]
	return out


## Every character on this computer's accounts: [{"user", "slot", "name"}] (the mail's addresses).
func all_characters() -> Array:
	var out: Array = []
	var users: Array = [username] if username != "" else []
	var da := DirAccess.open(ROOT)
	if da:
		for u in Array(da.get_directories()):
			if not users.has(u) and FileAccess.file_exists(_account_path(u)):
				users.append(u)
	for u in users:
		for slot in MAX_CHARS:
			var p := "%s/char_%d.json" % [_dir(u), slot]
			if FileAccess.file_exists(p):
				var c := _read(p)
				out.append({"user": u, "slot": slot, "name": String(c.get("char_name", "?"))})
	return out


## A character by name (this account's first), {} when there is none.
func find_character(char_name: String) -> Dictionary:
	for c in all_characters():
		if String(c.name).to_lower() == char_name.to_lower():
			return c
	return {}


## A letter into a character's mailbox (Mail): the one being played takes it at once, any other in
## its save. False when there is no such character.
func deliver_mail(char_name: String, letter: Dictionary) -> bool:
	var c := find_character(char_name)
	if c.is_empty():
		return false
	if String(c.user) == username and int(c.slot) == current_slot:
		Mail.receive(letter)
		return true
	var p := "%s/char_%d.json" % [_dir(String(c.user)), int(c.slot)]
	var d := _read(p)
	var box: Array = d.get("mailbox", [])
	var l: Dictionary = letter.duplicate(true)
	l["read"] = false
	box.append(l)
	d["mailbox"] = box
	_write(p, d)
	return true


func name_taken(char_name: String) -> bool:
	return name_problem(char_name) != ""


## One name, one character (owner 2026-12-01: "prevent people from using the same name more than once, for instance:
## two friends playing together create a char called Joker, that cannot happen"). With no server between players,
## that is: no two characters on this computer (every account) share a name, nor does a new one take the name of a
## friend's character met online (KNOWN_NAMES); and the host turns away a friend whose character's name is already
## playing (Net). Letter case doesn't count. `except_*`: the character being renamed. "" when the name is free.
## (A test run looks at its own account only, and not at the names met online.)
func name_problem(char_name: String, except_user := "", except_slot := -1) -> String:
	var n := char_name.strip_edges().to_lower()
	var tests := Settings.is_test_run()
	for c in all_characters():
		if String(c.user) == except_user and int(c.slot) == except_slot:
			continue
		if tests and String(c.user) != username:
			continue
		if String(c.name).to_lower() == n:
			return "You already have a character with that name." if String(c.user) == username else \
				"A character on this computer is already called %s." % String(c.name)
	if not tests:
		var met: Dictionary = known_names()
		if met.has(n):
			return "%s is already the name of a friend's character. Pick another name." % String((met[n] as Dictionary).get("name", char_name))
	return ""


const KNOWN_NAMES := "user://known_names.json"     ## character names met online: {lower: {"name", "seen" (unix)}}


func known_names() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(KNOWN_NAMES)) if FileAccess.file_exists(KNOWN_NAMES) else null
	return d if d is Dictionary else {}


## A friend's character seen online (Net): its name is theirs from now on. Not one of this computer's own (the same
## character played from two computers), not in a test run.
func remember_name(char_name: String) -> void:
	var n := char_name.strip_edges()
	if n == "" or Settings.is_test_run():
		return
	for c in all_characters():
		if String(c.name).to_lower() == n.to_lower():
			return
	var d := known_names()
	d[n.to_lower()] = {"name": n, "seen": int(Time.get_unix_time_from_system())}
	var f := FileAccess.open(KNOWN_NAMES, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d, "\t"))


func create_character(slot: int, info: Dictionary) -> String:
	var n := String(info.get("name", "")).strip_edges()
	if n.length() < 2 or n.length() > 23:
		return "Names need 2-23 characters."
	var why := name_problem(n)
	if why != "":
		return why
	if FileAccess.file_exists(_char_path(slot)):
		return "That slot is already in use."
	PlayerData.new_character(info)
	current_slot = slot
	save_character()
	current_slot = -1
	return ""


## A character's name, changed on the selection screen (owner 2026-11-27: "allow users to change character names
## and positions on character selection screen"). "" when done, else why not. The letters other characters on
## this computer still have on their way to it, and the addresses they remember, follow the new name.
func rename_character(slot: int, new_name: String) -> String:
	var n := new_name.strip_edges()
	if slot < 0 or slot >= MAX_CHARS or not FileAccess.file_exists(_char_path(slot)):
		return "There is no character in that slot."
	if slot == current_slot:
		return "Leave the game with that character first."
	if n.length() < 2 or n.length() > 23:
		return "Names need 2-23 characters."
	var d := _read(_char_path(slot))
	var old := String(d.get("char_name", ""))
	if n == old:
		return ""
	if n.to_lower() != old.to_lower():           # (a change of letter case alone is still the same name)
		var why := name_problem(n, username, slot)
		if why != "":
			return why
	if Settings.is_test_run() and username != TEST_USER:
		push_error("a test run never renames a character of the account '%s'" % username)
		return "There is no character in that slot."
	d["char_name"] = n
	_write(_char_path(slot), d)
	for c in all_characters():
		var p := "%s/char_%d.json" % [_dir(String(c.user)), int(c.slot)]
		var o := _read(p)
		var touched := false
		for l in o.get("mail_outbox", []):
			if l is Dictionary and String(l.get("to", "")).to_lower() == old.to_lower():
				l["to"] = n
				touched = true
		var known: Array = o.get("mail_known", [])
		for i in known.size():
			if String(known[i]).to_lower() == old.to_lower():
				known[i] = n
				touched = true
		if touched:
			_write(p, o)
	return ""


## A character moved to another slot of the selection screen; the one standing there, if any, takes its place.
## Its deletion countdown goes with it. "" when done, else why not.
func move_character(from: int, to: int) -> String:
	if from < 0 or from >= MAX_CHARS or to < 0 or to >= MAX_CHARS or not FileAccess.file_exists(_char_path(from)):
		return "There is no character in that slot."
	if from == to:
		return ""
	if current_slot == from or current_slot == to:
		return "Leave the game with that character first."
	if Settings.is_test_run() and username != TEST_USER:
		push_error("a test run never moves a character of the account '%s'" % username)
		return "There is no character in that slot."
	if frozen:
		return ""
	var a := _read(_char_path(from))
	if FileAccess.file_exists(_char_path(to)):
		var b := _read(_char_path(to))
		_write(_char_path(to), a)
		_write(_char_path(from), b)
	else:
		_write(_char_path(to), a)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_char_path(from)))
	var req: Dictionary = data.get("delete_requests", {})
	var ra = req.get(str(from))
	var rb = req.get(str(to))
	req.erase(str(from))
	req.erase(str(to))
	if ra != null:
		req[str(to)] = ra
	if rb != null:
		req[str(from)] = rb
	if not req.is_empty() or data.has("delete_requests"):
		data["delete_requests"] = req
	save_account()
	return ""


func delete_character(slot: int) -> void:
	if Settings.is_test_run() and username != TEST_USER:
		push_error("a test run never deletes a character of the account '%s'" % username)
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_char_path(slot)))
	cancel_delete(slot)


## Settings > Accounts "Character deletion": "now" (confirm and it's gone) or "day" (Delete
## starts a 24-hour countdown on the slot; the final Delete after it removes the character).
const DELETE_DELAY := 86400


func delete_delayed() -> bool:
	return String(Settings.get_value("char_delete_delay")) == "day"


## Seconds until `slot` can be deleted: -1 no request, 0 ready.
func delete_wait(slot: int) -> int:
	var at = (data.get("delete_requests", {}) as Dictionary).get(str(slot))
	if at == null:
		return -1
	return maxi(0, int(at) + DELETE_DELAY - int(Time.get_unix_time_from_system()))


func request_delete(slot: int) -> void:
	if not data.has("delete_requests"):
		data["delete_requests"] = {}
	data.delete_requests[str(slot)] = int(Time.get_unix_time_from_system())
	save_account()


func cancel_delete(slot: int) -> void:
	if (data.get("delete_requests", {}) as Dictionary).erase(str(slot)):
		save_account()


func load_character(slot: int) -> bool:
	if not FileAccess.file_exists(_char_path(slot)):
		return false
	PlayerData.from_dict(_read(_char_path(slot)))
	current_slot = slot
	_minute_t = 0.0
	# the places this character found count for the whole account (owner 2026-11-17)
	for c in PlayerData.visited:
		discover(String(c))
	Mail.expire()                 # letters past their days go back or away
	return true


func save_character(location := {}, look := {}) -> void:
	if current_slot < 0 or username == "":
		return
	var d := PlayerData.to_dict()
	if not look.is_empty():
		d["look"] = look              # (exactly what the game shows: the character selection screen draws this;
		                              # saved without one, the screen builds the look from the record)
	Trade.add_held(d)            # what lies on a trade table is still the character's own
	if not location.is_empty():
		d["location"] = location
	elif FileAccess.file_exists(_char_path(current_slot)):
		d["location"] = _read(_char_path(current_slot)).get("location", {})
	_write(_char_path(current_slot), d)
	save_account()


func leave_character() -> void:
	current_slot = -1


# ------------------------------------------------------------------ storage + cosmos

func storage() -> Array:
	return data.get("storage", [])


## The Bank (owner 2026-11-11): Zeny kept for the whole account, every character's to put in and
## take out (BankWindow, in the Alt+V menu).
const BANK_MAX := 999999999999
const PURSE_MAX := 2000000000


func bank() -> int:
	return int(data.get("bank", 0))


## Zeny from the character into the bank (n > 0) or back out (n < 0); "" or why not. Both the
## character and the account are saved at once, so the two never disagree.
func bank_move(n: int) -> String:
	if n == 0:
		return "Enter an amount first."
	if n > 0:
		if n > PlayerData.zeny:
			return "You only carry %d Zeny." % PlayerData.zeny
		if bank() + n > BANK_MAX:
			return "The bank cannot hold that much."
	else:
		if -n > bank():
			return "The bank only holds %d Zeny." % bank()
		if PlayerData.zeny - n > PURSE_MAX:
			return "You cannot carry that much Zeny."
	PlayerData.zeny -= n
	data["bank"] = bank() + n
	PlayerData.changed.emit()
	Game.message(("%d Zeny deposited." % n) if n > 0 else ("%d Zeny withdrawn." % -n), Game.COLOR_GOOD)
	if current_slot >= 0 and Game.main and Game.in_world:
		Game.save_game()
	else:
		save_account()
	return ""


func tokens() -> int:
	return int(data.get("cosmos_tokens", 0))


func add_tokens(amount: int, reason := "") -> void:
	data.cosmos_tokens = tokens() + amount
	tokens_changed.emit(tokens())
	if reason != "":
		Game.message("Cosmos: +%d tokens (%s). Balance: %d." % [amount, reason, tokens()], Color(0.55, 0.85, 1.0))


func spend_tokens(amount: int) -> bool:
	if tokens() < amount:
		return false
	data.cosmos_tokens = tokens() - amount
	tokens_changed.emit(tokens())
	return true


func on_monster_killed() -> void:
	if username == "":
		return
	data.kills = int(data.get("kills", 0)) + 1
	while int(data.kills) >= KILLS_PER_REWARD:
		data.kills = int(data.kills) - KILLS_PER_REWARD
		add_tokens(KILL_REWARD, "monster kills")


func _process(delta: float) -> void:
	if username == "" or current_slot < 0 or not Game.in_world:
		return
	_minute_t += delta
	if _minute_t >= 60.0:
		_minute_t -= 60.0
		data.play_minutes = int(data.get("play_minutes", 0)) + 1
		while int(data.play_minutes) >= PLAY_MINUTES_PER_REWARD:
			data.play_minutes = int(data.play_minutes) - PLAY_MINUTES_PER_REWARD
			add_tokens(PLAY_REWARD, "play time")


# ------------------------------------------------------------------ migration of the pre-account save

const OLD_IDS := {
	"red_potion": "Red_Potion", "orange_potion": "Orange_Potion", "yellow_potion": "Yellow_Potion",
	"white_potion": "White_Potion", "blue_potion": "Blue_Potion", "green_potion": "Green_Potion",
	"apple": "Apple", "meat": "Meat", "fly_wing": "Wing_Of_Fly", "butterfly_wing": "Wing_Of_Butterfly",
	"knife": "Knife", "cutter": "Cutter", "main_gauche": "Main_Gauche", "sword": "Sword",
	"falchion": "Falchion", "blade": "Blade", "cotton_shirt": "Cotton_Shirt", "jacket": "Leather_Jacket",
	"adventurers_suit": "Adventure_Suit", "guard": "Guard", "hood": "Hood", "sandals": "Sandals",
	"hat": "Hat", "jelly_gloop": "Jellopy", "sprout_leaf": "Jellopy", "sticky_dew": "Sticky_Mucus",
}


func _migrate_old_save() -> void:
	if not FileAccess.file_exists(OLD_SAVE):
		return
	var old = JSON.parse_string(FileAccess.get_file_as_string(OLD_SAVE))
	if typeof(old) != TYPE_DICTIONARY or not old.has("player"):
		return
	var p: Dictionary = old.player
	var inv: Array = []
	for e in p.get("inventory", []):
		var id: String = OLD_IDS.get(String(e.id), "")
		if id != "":
			inv.append({"id": id, "amount": int(e.amount)})
	var equip_ids := {}
	for slot in p.get("equipment", {}):
		var id: String = OLD_IDS.get(String(p.equipment[slot]), "")
		if id != "":
			inv.append({"id": id, "amount": 1})
			equip_ids["armor" if slot == "body" else slot] = id
	var char := {
		"char_name": p.get("char_name", "Adventurer"), "gender": "M", "hair_style": "short", "hair_color": 0,
		"job": "Novice", "base_level": int(p.get("base_level", 1)), "job_level": int(p.get("job_level", 1)),
		"base_exp": int(p.get("base_exp", 0)), "job_exp": int(p.get("job_exp", 0)),
		"stats": p.get("stats", {}), "status_points": int(p.get("status_points", 0)),
		"skill_points": int(p.get("skill_points", 0)), "zeny": int(p.get("zeny", 0)),
		"inventory": inv, "migrate_equip": equip_ids,
		"location": {"map": old.get("map", "prontera"), "pos": old.get("position", [])},
	}
	_write(_dir(DEFAULT_USER) + "/char_0.json", char)
	var acc := _read(_account_path(DEFAULT_USER))
	for e in p.get("storage", []):
		var id: String = OLD_IDS.get(String(e.id), "")
		if id != "":
			acc.storage.append({"id": id, "amount": int(e.amount)})
	_write(_account_path(DEFAULT_USER), acc)
	DirAccess.rename_absolute(ProjectSettings.globalize_path(OLD_SAVE), ProjectSettings.globalize_path("user://save.migrated.json"))
	print("[account] migrated the old save into %s slot 1" % DEFAULT_USER)


# ------------------------------------------------------------------ administration (Settings > Accounts)

## Every local account: [{user, created, disabled, chars}].
func list_accounts() -> Array:
	var out: Array = []
	var da := DirAccess.open(ROOT)
	if da == null:
		return out
	var names := Array(da.get_directories())
	names.sort()
	for u in names:
		if not FileAccess.file_exists(_account_path(u)):
			continue
		var acc := _read(_account_path(u))
		var n := 0
		for slot in MAX_CHARS:
			n += int(FileAccess.file_exists("%s/char_%d.json" % [_dir(u), slot]))
		out.append({"user": u, "created": String(acc.get("created", "")), "disabled": bool(acc.get("disabled", false)), "chars": n})
	return out


## New password for `user`: "" or why not (the same rule as a new account).
func set_password(user: String, password: String, confirm: String) -> String:
	if not FileAccess.file_exists(_account_path(user)):
		return "That account doesn't exist."
	if password.length() < 4:
		return "Passwords need at least 4 characters."
	if password != confirm:
		return "The passwords don't match."
	var acc := _read(_account_path(user))
	acc.salt = str(randi()) + str(Time.get_ticks_usec())
	acc.hash = _hash(String(acc.salt), password)
	acc.erase("remember_token")          # "remember me" asks for the new password
	acc.erase("remember_tokens")
	_write(_account_path(user), acc)
	if user == username:
		data.salt = acc.salt
		data.hash = acc.hash
		data.erase("remember_token")
		_revoked.append_array(_tokens(data))
		data.erase("remember_tokens")
	return ""


## A disabled account can't log in; its characters stay.
func set_disabled(user: String, on: bool) -> String:
	if not FileAccess.file_exists(_account_path(user)):
		return "That account doesn't exist."
	if on and user == username:
		return "You can't disable the account you're logged in with."
	var acc := _read(_account_path(user))
	acc.disabled = on
	_write(_account_path(user), acc)
	return ""


# ------------------------------------------------------------------ helpers

func _dir(user: String) -> String:
	return "%s/%s" % [ROOT, user]


func _account_path(user: String) -> String:
	return _dir(user) + "/account.json"


func _char_path(slot: int) -> String:
	return "%s/char_%d.json" % [_dir(username), slot]


func _hash(salt: String, password: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update((salt + ":" + password).to_utf8_buffer())
	return ctx.finish().hex_encode()


func _is_alnum(s: String) -> bool:
	for ch in s:
		if not (ch >= "a" and ch <= "z") and not (ch >= "0" and ch <= "9"):
			return false
	return true


func _read(path: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if typeof(d) == TYPE_DICTIONARY else {}


## Set after a restore (Settings > Save data): nothing is written until the game restarts.
var frozen := false


func _write(path: String, d: Dictionary) -> void:
	if frozen:
		return
	# a test run writes its own account's files only: a player's characters, tokens and storage
	# are never touched by one
	# (its own account, and the spare ones a test makes for itself: TEST_USER + letters / numbers)
	if Settings.is_test_run() and path.begins_with(ROOT) and not path.begins_with(_dir(TEST_USER)):
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "  "))


func _int_amounts(list: Array) -> Array:
	var out: Array = []
	for e in list:
		var entry := {"id": String(e.id), "amount": int(e.amount)}
		if e.has("refine"):
			entry["refine"] = int(e.refine)
		out.append(entry)
	return out
