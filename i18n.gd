class_name I18n
## The game in other languages (owner 2026-11-16: "add multiple language supports to the game:
## Portuguese (Brasil), Spanish, Italian, French, German, Russian, Korean, Japanese, Chinese").
##
## Godot translates a control's text when it is drawn (auto translate): every label, button, tab and
## window title whose English text has an entry in the language's table shows that entry instead, so
## no window needs to know about languages. The tables are res://data/i18n/<code>.json, {English: text}.
## Text put together from pieces ("Lv %d") is translated where it is put together (tr on the pattern).
## The game's content too (owner 2026-11-16: "translate all the game content too, start with Portuguese"):
## data/i18n/content/<code>/text.json (dialogue, quests, messages written for this game; {English: text},
## patterns with %s / %d whose filled-in parts are translated in turn; "%.0s" leaves a part out, for
## English plural endings) and names.json (items, monsters,
## skills, maps by key: GameDB.localize / display_name). The client's own item descriptions are not
## translated here (they are the official text: a localized client's would be imported instead).
## The setting: Settings "language" (Interface page). Missing entries show the English text.
##
## Recording what the game shows (to know what to translate): I18N_RECORD=<file> before a run swaps
## in a table that answers every request with the English text and writes each one it saw to <file>.
const LANGS := [["en", "English"], ["pt_BR", "Português (Brasil)"], ["es", "Español"], ["it", "Italiano"],
	["fr", "Français"], ["de", "Deutsch"], ["ru", "Русский"], ["ko", "한국어"], ["ja", "日本語"], ["zh_CN", "简体中文"]]
static var _loaded := {}
static var _recorder: Recorder
static var _tables := {}            ## code -> Table
static var names := {}              ## the current language's names: {"items": {key: name}, "monsters", "skills", "maps", "jobs", "npcs" (by English name)}


## The choices for the settings' option row: each language by its own name.
static func choices() -> Array:
	return LANGS.map(func(l): return [l[1], l[0]])


static func apply(lang: String) -> void:
	if OS.get_environment("I18N_RECORD") != "":
		_record(OS.get_environment("I18N_RECORD"))
		return
	lang = lang if LANGS.any(func(l): return l[0] == lang) else "en"
	if lang != "en" and not _loaded.has(lang):
		_loaded[lang] = true
		var t := Table.new()
		t.locale = lang
		for path in ["res://data/i18n/%s.json" % lang, "res://data/i18n/content/%s/text.json" % lang]:
			if FileAccess.file_exists(path):
				var d = JSON.parse_string(FileAccess.get_file_as_string(path))
				if d is Dictionary:
					t.add(d)
		_tables[lang] = t
		TranslationServer.add_translation(t)
	names = {}
	var np := "res://data/i18n/content/%s/names.json" % lang
	if lang != "en" and FileAccess.file_exists(np):
		var nd = JSON.parse_string(FileAccess.get_file_as_string(np))
		if nd is Dictionary:
			names = nd
	# class names alone (a menu listing jobs, a label) and NPC names (the label over an NPC: Label3D
	# translates its text; the dialogue's speaker) translate as the names table says
	if _tables.has(lang):
		var msgs: Dictionary = (_tables[lang] as Table).msgs
		var jt = names.get("jobs")
		if jt is Dictionary:
			for id in jt:
				var en := String(JobMeta.info(id).name)
				if not msgs.has(en):
					msgs[en] = String(jt[id])
		var nt = names.get("npcs")
		if nt is Dictionary:
			for en in nt:
				if not msgs.has(en) and String(nt[en]) != "":
					msgs[en] = String(nt[en])
	TranslationServer.set_locale(lang)
	UITheme.cjk(lang)
	if Engine.get_main_loop() and GameDB:
		GameDB.localize()


## A sentence of the game in the current language (exact, by its pattern, or line by line).
static func text(s: String) -> String:
	if s == "" or TranslationServer.get_locale() == "en":
		return s
	var out := String(TranslationServer.translate(s))
	if out == s and s.contains("\n"):
		out = "\n".join(Array(s.split("\n")).map(func(l): return String(TranslationServer.translate(l)) if l != "" else l))
	return out


## Out of the TranslationServer before quitting (Settings._exit_tree): see there.
static func shutdown() -> void:
	if _recorder:
		_recorder.flush()
		TranslationServer.remove_translation(_recorder)
		_recorder = null
	for code in _tables:
		TranslationServer.remove_translation(_tables[code])
	_tables.clear()
	_loaded.clear()
	names = {}


## A name from the content tables ({kind: {key: name}}), or the English one.
static func name_of(kind: String, key: String, english: String) -> String:
	var t = names.get(kind)
	return String(t.get(key, english)) if t is Dictionary else english


## The tables of a language: exact entries, then patterns (%s, %d, %.1f) whose filled-in parts are
## looked up in turn (a name inside a sentence comes out translated too); misses are remembered.
class Table extends Translation:
	var msgs := {}
	var pats: Array = []           ## [RegEx, translated pattern, first literal chunk]
	var miss := {}

	func add(d: Dictionary) -> void:
		for k in d:
			var src := String(k)
			var dst := String(d[k])
			if dst == "":
				continue
			# "%.0s" in a translation drops that part (an English plural ending: "coin%s"): only the
			# filled-in sentence can do that, so the bare pattern is left to come back as English
			if not dst.contains("%.0s"):
				msgs[src] = dst
			if src.contains("%"):
				var rx := _regex(src)
				if rx:
					pats.append([rx, dst, src.get_slice("%", 0)])

	static func _regex(src: String) -> RegEx:
		var body := ""
		var i := 0
		while i < src.length():
			var c := src[i]
			if c == "%" and i + 1 < src.length():
				var j := i + 1
				while j < src.length() and "0123456789.-+".contains(src[j]):
					j += 1
				if j < src.length() and "sdf".contains(src[j]):
					body += "(.+?)" if src[j] == "s" else "(-?[0-9][0-9.,]*)"
					i = j + 1
					continue
				if j < src.length() and src[j] == "%":
					body += "%"
					i = j + 1
					continue
			body += "\\" + c if "\\^$.|?*+()[]{}".contains(c) else c
			i += 1
		var rx := RegEx.new()
		return rx if rx.compile("^" + body + "$") == OK else null

	func _get_message(src: StringName, _context: StringName) -> StringName:
		var s := String(src)
		if msgs.has(s):
			return StringName(msgs[s])
		if miss.has(s) or s.length() > 2000:
			return src
		for p in pats:
			if not s.begins_with(String(p[2])):
				continue
			var m: RegExMatch = (p[0] as RegEx).search(s)
			if m == null:
				continue
			var out := String(p[1])
			var k := 1
			# fill the translated pattern's slots in order with the parts, each translated if it can be
			var parts := RegEx.create_from_string("%[0-9.\\-+]*[sdf]")
			var pos := 0
			var built := ""
			for slot in parts.search_all(out):
				built += out.substr(pos, slot.get_start() - pos)
				var arg := m.get_string(k) if k <= m.get_group_count() else ""
				if slot.get_string() != "%.0s":
					# a part is looked up in turn, patterns too ("Next  (Clothes: Black, 3 / 11)"); it is
					# shorter than the sentence, so this ends
					built += String(msgs[arg]) if msgs.has(arg) else (String(_get_message(StringName(arg), &"")) if arg.length() < s.length() and arg != "" else arg)
				pos = slot.get_end()
				k += 1
			built += out.substr(pos)
			msgs[s] = built.replace("%%", "%")
			return StringName(msgs[s])
		miss[s] = true
		return src


## Every text the game asks to have translated, written to `path` (one JSON list) as it goes.
class Recorder extends Translation:
	var seen := {}
	var path := ""
	var _dirty := 0

	func _get_message(src: StringName, _context: StringName) -> StringName:
		var s := String(src)
		if s != "" and not seen.has(s):
			seen[s] = true
			_dirty += 1
			if _dirty >= 20:
				flush()
		return src

	func flush() -> void:
		_dirty = 0
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(seen.keys(), "\t"))


static func _record(path: String) -> void:
	if _recorder:
		return
	_recorder = Recorder.new()
	_recorder.locale = "xx"
	_recorder.path = path
	TranslationServer.add_translation(_recorder)
	TranslationServer.set_locale("xx")


static func flush() -> void:
	if _recorder:
		_recorder.flush()
