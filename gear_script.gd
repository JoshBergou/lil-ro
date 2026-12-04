class_name GearScript
## rAthena equipment / card / combo scripts (pre-renewal) read into what the game applies while
## the gear is worn (consumables are ItemScript):
##   bonus    {Str: 2, Flee: 20 ...}            single-value `bonus bX,n;`
##   flags    {DefEle: "Water", NoGemStone: 1}   `bonus bX,Name;` / `bonus bX;`
##   b2       {AddRace: {Brute: 20} ...}         `bonus2 bX,key,n;` summed per key
##   fx       [{"t": "AutoSpell", "a": ["MG_FIREBOLT", "3", "50"]}]  every bonus2..5 / autobonus
##   grants   {skill: level}                     `skill "X",n;`
##   cond     [{"if": expr, "then": {...}, "else": {...}}]  refine / job / stat conditions, decided
##            when the gear is worn (getrefine(), BaseClass, BaseJob, readparam(), isequipped())
## owner 2026-10-20: "copy all cards" (every card effect works, its conditions included).

const PREFIXES := ["RC2_", "RC_", "Ele_", "Size_", "Class_", "Eff_", "SC_", "ATF_", "BF_"]


static func empty() -> Dictionary:
	return {"bonus": {}, "flags": {}, "b2": {}, "fx": [], "grants": {}, "cond": []}


static func parse(src: String) -> Dictionary:
	var acc := empty()
	var nodes := _stmts(src)
	_collect(nodes, acc)
	# a script that counts (renewal gear: `.@r = getrefine();`, `bonus bMdef,10+(4*.@a);`,
	# getskilllv(), BaseLevel) is run line by line when the gear is worn (_run) instead
	# ...and so is one whose bonus VALUE is a formula (`bonus bAgi,readparam(bLuk)/18;`, `bonus bVit,getrefine()-5;`):
	# read once it was kept as text and never counted (2026-11-30, found scanning the cosmic cards: 96 items,
	# Variant Shoes, the stat gloves, Krieger weapons, Ancient Mimic / Dimik / Seyren Cards...)
	if DYN.search(src) != null or FORMULA.search(src) != null:
		acc["dyn"] = nodes
	return acc


static var DYN := RegEx.create_from_string("\\.@|getskilllv|BaseLevel|JobLevel|getequiprefinerycnt|getenchantgrade")
static var FORMULA := RegEx.create_from_string("bonus\\d? +b\\w+,[^;]*(readparam|getrefine)")


# ------------------------------------------------------------------ statements

static func _stmts(src: String) -> Array:
	var out: Array = []
	var i := 0
	while i < src.length():
		var r := _next(src, i)
		out.append_array(r[0])
		if int(r[1]) <= i:
			break
		i = int(r[1])
	return out


## One statement from `i`: a { block }, an if / else, or a plain statement up to its ';'.
static func _next(src: String, i: int) -> Array:
	i = _skip_ws(src, i)
	var n := src.length()
	if i >= n:
		return [[], n]
	if src[i] == "{":
		var j := _match(src, i)
		return [_stmts(src.substr(i + 1, j - i - 1)), j + 1]
	if _word_at(src, i, "if"):
		var p := src.find("(", i)
		if p < 0:
			return [[], n]
		var pe := _match(src, p)
		var then_r := _next(src, pe + 1)
		var node := {"if": src.substr(p + 1, pe - p - 1), "then": then_r[0], "else": []}
		var k := _skip_ws(src, int(then_r[1]))
		if _word_at(src, k, "else"):
			var else_r := _next(src, k + 4)
			node["else"] = else_r[0]
			return [[node], else_r[1]]
		return [[node], then_r[1]]
	var e := _stmt_end(src, i)
	var text := src.substr(i, e - i).strip_edges()
	return [[{"s": text}] if text != "" else [], e + 1]


static func _word_at(src: String, i: int, w: String) -> bool:
	if src.substr(i, w.length()) != w:
		return false
	var j := i + w.length()
	return j >= src.length() or not (src[j] == "_" or src[j].is_valid_identifier())


static func _skip_ws(src: String, i: int) -> int:
	var n := src.length()
	while i < n:
		var c := src[i]
		if c == " " or c == "\t" or c == "\n" or c == "\r":
			i += 1
		elif src.substr(i, 2) == "//":
			var e := src.find("\n", i)
			i = n if e < 0 else e + 1
		elif src.substr(i, 2) == "/*":
			var e := src.find("*/", i)
			i = n if e < 0 else e + 2
		else:
			break
	return i


## Index of the bracket closing the one at `i` ( "(" or "{" ), quotes respected.
static func _match(src: String, i: int) -> int:
	var open := src[i]
	var close := ")" if open == "(" else "}"
	var depth := 0
	var q := false
	var j := i
	while j < src.length():
		var c := src[j]
		if q:
			if c == "\\":
				j += 1
			elif c == "\"":
				q = false
		elif c == "\"":
			q = true
		elif c == open:
			depth += 1
		elif c == close:
			depth -= 1
			if depth == 0:
				return j
		j += 1
	return src.length() - 1


static func _stmt_end(src: String, i: int) -> int:
	var q := false
	var depth := 0
	var j := i
	while j < src.length():
		var c := src[j]
		if q:
			if c == "\\":
				j += 1
			elif c == "\"":
				q = false
		elif c == "\"":
			q = true
		elif c == "{" or c == "(":
			depth += 1
		elif c == "}" or c == ")":
			depth -= 1
		elif c == ";" and depth <= 0:
			return j
		j += 1
	return src.length()


static func _collect(nodes: Array, acc: Dictionary) -> void:
	for nd in nodes:
		if nd.has("if"):
			var t := empty()
			var e := empty()
			_collect(nd.then, t)
			_collect(nd["else"], e)
			(acc.cond as Array).append({"if": String(nd["if"]), "then": t, "else": e})
		else:
			_apply(String(nd.s), acc)


## Splits on commas outside quotes / brackets; quotes are dropped.
static func _args(s: String) -> Array:
	var out: Array = []
	var cur := ""
	var q := false
	var depth := 0
	for c in s:
		if q:
			if c == "\"":
				q = false
			else:
				cur += c
		elif c == "\"":
			q = true
		elif c == "(" or c == "{":
			depth += 1
			cur += c
		elif c == ")" or c == "}":
			depth -= 1
			cur += c
		elif c == "," and depth == 0:
			out.append(cur.strip_edges())
			cur = ""
		else:
			cur += c
	if cur.strip_edges() != "" or not out.is_empty():
		out.append(cur.strip_edges())
	return out


static func key(s: String) -> String:
	for p in PREFIXES:
		if s.begins_with(p):
			return s.substr(p.length())
	return s


## rAthena reads bonus names without case (`bAutoSpellwhenhit` is `bAutoSpellWhenHit`; owner 2026-11-17: the
## Musika, the Snowman Hat and a Krieger knuckle never autocast): each name is read as the spelling most
## scripts use (learn_names, given every item and combo script at start).
static var canon := {}


static func learn_names(scripts: Array) -> void:
	var rx := RegEx.create_from_string("(?i)\\b(?:bonus[2-5]?)\\s+b([A-Za-z0-9_]+)")
	var counts := {}
	for src in scripts:
		for m in rx.search_all(String(src)):
			var n := m.get_string(1)
			var lk := n.to_lower()
			if not counts.has(lk):
				counts[lk] = {}
			counts[lk][n] = int(counts[lk].get(n, 0)) + 1
	for lk in counts:
		var best := ""
		var most := -1
		for n in counts[lk]:
			if int(counts[lk][n]) > most:
				best = n
				most = int(counts[lk][n])
		canon[lk] = best


static func _name(raw: String) -> String:
	var k := raw.substr(1) if raw.begins_with("b") or raw.begins_with("B") else raw     # (one: bBaseAtk is BaseAtk)
	return String(canon.get(k.to_lower(), k))


static func _apply(text: String, acc: Dictionary) -> void:
	var sp := text.find(" ")
	var head := text if sp < 0 else text.substr(0, sp)
	var rest := "" if sp < 0 else text.substr(sp + 1).strip_edges()
	match head:
		"bonus":
			var a := _args(rest)
			if a.is_empty():
				return
			var k := _name(String(a[0]))
			if a.size() == 1:
				acc.flags[k] = 1
			elif String(a[1]).is_valid_int():
				acc.bonus[k] = int(acc.bonus.get(k, 0)) + int(a[1])
			else:
				acc.flags[k] = key(String(a[1]))
		"bonus2", "bonus3", "bonus4", "bonus5":
			var a := _args(rest)
			if a.size() < 2:
				return
			var k := _name(String(a[0]))
			var vals: Array = a.slice(1).map(func(x): return key(String(x)))
			(acc.fx as Array).append({"t": k, "a": vals})
			if head == "bonus2" and a.size() > 2 and String(a[2]).is_valid_int():
				if not acc.b2.has(k):
					acc.b2[k] = {}
				acc.b2[k][vals[0]] = int(acc.b2[k].get(vals[0], 0)) + int(a[2])
		"skill":
			var a := _args(rest)
			if a.size() >= 2:
				acc.grants[String(a[0])] = maxi(int(acc.grants.get(String(a[0]), 0)), int(a[1]))
		"autobonus", "autobonus2", "autobonus3":
			(acc.fx as Array).append({"t": head, "a": _args(rest)})


# ------------------------------------------------------------------ conditions

## ctx: {"refine": int, "job", "base_class": "Swordman", "base_job": "Knight",
##       "param": {str: 50...}, "worn": {item num: true}}
static func eval_cond(expr: String, ctx: Dictionary) -> bool:
	var e := expr
	e = e.replace("getrefine()", str(int(ctx.get("refine", 0))))
	for m in RegEx.create_from_string("readparam\\(\\s*b(\\w+)\\s*\\)").search_all(e):
		e = e.replace(m.get_string(0), str(int((ctx.get("param", {}) as Dictionary).get(m.get_string(1).to_lower(), 0))))
	for m in RegEx.create_from_string("isequipped\\(([^)]*)\\)").search_all(e):
		var all := true
		for x in m.get_string(1).split(","):
			if not (ctx.get("worn", {}) as Dictionary).has(int(x.strip_edges())):
				all = false
		e = e.replace(m.get_string(0), "true" if all else "false")
	for m in RegEx.create_from_string("Job_(\\w+)").search_all(e):
		e = e.replace(m.get_string(0), "\"%s\"" % _job_key(m.get_string(1)))
	e = RegEx.create_from_string("\\bBaseClass\\b").sub(e, "\"%s\"" % _job_key(String(ctx.get("base_class", ""))), true)
	e = RegEx.create_from_string("\\bBaseJob\\b").sub(e, "\"%s\"" % _job_key(String(ctx.get("base_job", ""))), true)
	e = RegEx.create_from_string("\\bClass\\b").sub(e, "\"%s\"" % _job_key(String(ctx.get("job", ""))), true)
	e = e.replace("&&", " and ").replace("||", " or ")
	e = RegEx.create_from_string("!(?!=)").sub(e, " not ", true)
	var ex := Expression.new()
	if ex.parse(e) != OK:
		return false
	var v = ex.execute([], null, false)
	return not ex.has_execute_failed() and bool(v)


static func _job_key(j: String) -> String:
	return j.to_lower().replace("_", "")


## The bonuses that apply in this context: the unconditional ones plus each condition's branch.
static func resolve(acc: Dictionary, ctx: Dictionary) -> Dictionary:
	if acc.has("dyn"):
		var out_d := empty()
		_run(acc.dyn, {}, ctx, out_d)
		return out_d
	if (acc.get("cond", []) as Array).is_empty():
		return acc
	var out := {"bonus": (acc.get("bonus", {}) as Dictionary).duplicate(), "flags": (acc.get("flags", {}) as Dictionary).duplicate(),
		"b2": (acc.get("b2", {}) as Dictionary).duplicate(true), "fx": (acc.get("fx", []) as Array).duplicate(),
		"grants": (acc.get("grants", {}) as Dictionary).duplicate(), "cond": []}
	for c in acc.cond:
		merge(out, resolve(c.then if eval_cond(String(c["if"]), ctx) else c["else"], ctx))
	return out


static func merge(into: Dictionary, add: Dictionary) -> void:
	for k in add.get("bonus", {}):
		into.bonus[k] = int(into.bonus.get(k, 0)) + int(add.bonus[k])
	for k in add.get("flags", {}):
		into.flags[k] = add.flags[k]
	for t in add.get("b2", {}):
		if not into.b2.has(t):
			into.b2[t] = {}
		for k in add.b2[t]:
			into.b2[t][k] = int(into.b2[t].get(k, 0)) + int(add.b2[t][k])
	(into.fx as Array).append_array(add.get("fx", []))
	for s in add.get("grants", {}):
		into.grants[s] = maxi(int(into.grants.get(s, 0)), int(add.grants[s]))


# ------------------------------------------------------------------ scripts that count

static var _RX_ASSIGN := RegEx.create_from_string("^(?:set\\s+)?\\.@(\\w+)\\s*(=|\\+=|-=|\\*=|/=|,)\\s*(.+)$")
static var _RX_VAR := RegEx.create_from_string("\\.@(\\w+)")
static var _RX_SKILL := RegEx.create_from_string("getskilllv\\(\\s*\"?(\\w+)\"?\\s*\\)")
static var _RX_PARAM := RegEx.create_from_string("readparam\\(\\s*b(\\w+)\\s*\\)")
static var _RX_EQUIPPED := RegEx.create_from_string("isequipped\\(([^)]*)\\)")
static var _RX_REFCNT := RegEx.create_from_string("getequiprefinerycnt\\([^)]*\\)")
static var _RX_ZERO := RegEx.create_from_string("\\b(getequipweaponlv|getequiparmorlv|getequipid|getiteminfo|eaclass|checkmadogear|checkfalcon|checkwug|ismounting|checkcart)\\([^)]*\\)")
static var _RX_GRADE_NAME := RegEx.create_from_string("\\bENCHANTGRADE_(NONE|D|C|B|A)\\b")
static var _RX_GRADE := RegEx.create_from_string("\\bgetenchantgrade\\(\\s*\\)")
static var _RX_NUM := RegEx.create_from_string("^-?\\d+$")


## A script run in its own order with its variables, as rAthena runs it when the gear goes on:
## assignments first, then every bonus with its value worked out (the refine, the wearer's skill
## and base levels, sums carried in variables).
static func _run(nodes: Array, env: Dictionary, ctx: Dictionary, out: Dictionary) -> void:
	for nd in nodes:
		if nd.has("if"):
			var v = value(String(nd["if"]), env, ctx)
			_run(nd.then if (v != null and bool(v)) else nd["else"], env, ctx, out)
			continue
		var text := String(nd.s)
		var m := _RX_ASSIGN.search(text)
		if m:
			var cur := int(env.get(m.get_string(1), 0))
			var v = value(m.get_string(3), env, ctx)
			var n := int(v) if (v is int or v is float or v is bool) else 0
			match m.get_string(2):
				"=", ",": cur = n
				"+=": cur += n
				"-=": cur -= n
				"*=": cur *= n
				"/=": cur = cur / n if n != 0 else 0
			env[m.get_string(1)] = cur
			continue
		var sp := text.find(" ")
		var head := text if sp < 0 else text.substr(0, sp)
		if head in ["bonus", "bonus2", "bonus3", "bonus4", "bonus5", "skill"]:
			# each value worked out; names (RC_All, "GN_CARTCANNON", Ele_Fire) stay as they are
			var parts := _split_args(text.substr(sp + 1))
			for i in range(1, parts.size()):
				var a := String(parts[i]).strip_edges()
				if _RX_NUM.search(a) == null and not a.begins_with("\""):
					var v = value(a, env, ctx)
					if v is int or v is float or v is bool:
						parts[i] = str(int(v))
			text = head + " " + ",".join(parts)
		_apply(text, out)


## Commas outside quotes and brackets (the pieces keep their quotes).
static func _split_args(s: String) -> Array:
	var out: Array = []
	var depth := 0
	var quoted := false
	var cur := ""
	for ch in s:
		if ch == "\"":
			quoted = not quoted
		elif not quoted and (ch == "(" or ch == "{" or ch == "["):
			depth += 1
		elif not quoted and (ch == ")" or ch == "}" or ch == "]"):
			depth -= 1
		if ch == "," and depth == 0 and not quoted:
			out.append(cur)
			cur = ""
		else:
			cur += ch
	out.append(cur)
	return out


## The value of a script expression, or null when it names something this reader does not know.
## ctx as eval_cond's, plus "base_level", "job_level" and "skill": Callable(id) -> level.
static func value(expr: String, env: Dictionary, ctx: Dictionary) -> Variant:
	var e := expr.strip_edges()
	# c ? a : b (rAthena's; the Expression class has none)
	var q := _top_level(e, "?")
	if q > 0:
		var c := _top_level(e.substr(q + 1), ":")
		if c >= 0:
			var cv = value(e.substr(0, q), env, ctx)
			return value(e.substr(q + 1, c) if (cv != null and bool(cv)) else e.substr(q + 2 + c), env, ctx)
	for m in _RX_VAR.search_all(e):
		e = e.replace(m.get_string(0), "(%d)" % int(env.get(m.get_string(1), 0)))
	for m in _RX_SKILL.search_all(e):
		var sk = ctx.get("skill")
		e = e.replace(m.get_string(0), "(%d)" % (int((sk as Callable).call(m.get_string(1))) if sk is Callable else 0))
	e = _RX_REFCNT.sub(e, "(%d)" % int(ctx.get("refine", 0)), true)
	e = _RX_GRADE.sub(e, "(%d)" % int(ctx.get("grade", 0)), true)       # the piece's enchant grade: 0, D 1 .. A 4
	for m in _RX_GRADE_NAME.search_all(e):                                  # ENCHANTGRADE_D .. _A
		e = e.replace(m.get_string(0), "(%d)" % ["NONE", "D", "C", "B", "A"].find(m.get_string(1)))
	e = _RX_ZERO.sub(e, "(0)", true)
	e = e.replace("getrefine()", "(%d)" % int(ctx.get("refine", 0)))
	e = RegEx.create_from_string("\\bBaseLevel\\b").sub(e, "(%d)" % int(ctx.get("base_level", 99)), true)
	e = RegEx.create_from_string("\\bJobLevel\\b").sub(e, "(%d)" % int(ctx.get("job_level", 50)), true)
	for m in _RX_PARAM.search_all(e):
		e = e.replace(m.get_string(0), "(%d)" % int((ctx.get("param", {}) as Dictionary).get(m.get_string(1).to_lower(), 0)))
	for m in _RX_EQUIPPED.search_all(e):
		var all := true
		for x in m.get_string(1).split(","):
			if not (ctx.get("worn", {}) as Dictionary).has(int(x.strip_edges())):
				all = false
		e = e.replace(m.get_string(0), "true" if all else "false")
	for m in RegEx.create_from_string("Job_(\\w+)").search_all(e):
		e = e.replace(m.get_string(0), "\"%s\"" % _job_key(m.get_string(1)))
	e = RegEx.create_from_string("\\bBaseClass\\b").sub(e, "\"%s\"" % _job_key(String(ctx.get("base_class", ""))), true)
	e = RegEx.create_from_string("\\bBaseJob\\b").sub(e, "\"%s\"" % _job_key(String(ctx.get("base_job", ""))), true)
	e = RegEx.create_from_string("\\bClass\\b").sub(e, "\"%s\"" % _job_key(String(ctx.get("job", ""))), true)
	e = e.replace("&&", " and ").replace("||", " or ")
	e = RegEx.create_from_string("!(?!=)").sub(e, " not ", true)
	var ex := Expression.new()
	if ex.parse(e) != OK:
		return null
	var v = ex.execute([], null, false)
	return null if ex.has_execute_failed() else v


## Where `ch` stands outside every bracket and quote, or -1.
static func _top_level(s: String, ch: String) -> int:
	var depth := 0
	var quoted := false
	for i in s.length():
		var c := s[i]
		if c == "\"":
			quoted = not quoted
		elif quoted:
			continue
		elif c == "(":
			depth += 1
		elif c == ")":
			depth -= 1
		elif c == ch and depth == 0:
			return i
	return -1
