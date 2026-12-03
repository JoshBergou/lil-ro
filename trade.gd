extends Node
## Trading between players (owner 2026-11-11: "players can trade amongst themselves, bots cannot").
##
## Two players online on the same map, standing near each other: one asks, the other accepts, and
## both get the trade table (TradeWindow). Each lays out up to ten kinds of item and some Zeny,
## presses OK to fix their side, and once both sides are fixed each presses Trade; when both have,
## the goods change hands. Either may cancel until they have pressed Trade themselves.
##
## Fake players, mercenaries and the host's bots seen from a friend's game are not players: they
## are never asked, and refusal() says why.
##
## What lies on the table is out of the bag (it cannot be used, sold or dropped meanwhile) but still
## the character's own: a save made during a trade writes it back among their things (add_held),
## and a cancelled trade, a friend who leaves or walks off hands it all back. Goods that no longer
## fit when they arrive lie at the player's feet rather than vanish.

signal changed                       ## asked / opened / an offer or a lock changed / ended

const SLOTS := 10                    ## kinds of item one side can lay out (RO's table)
const REACH := 6.0                   ## m: how near the two stand to start a trade
const AWAY_SECONDS := 4.0            ## off the map or out of sight this long: the trade is off
const ASK_SECONDS := 30.0
const MAX_ZENY := 2000000000

var partner := 0                     ## the friend's peer id (0: no trade open)
var partner_name := ""
var mine: Array = []                 ## this side of the table: [{id, amount, refine, cards / enchant / opts}]
var my_zeny := 0
var theirs: Array = []
var their_zeny := 0
var my_lock := false                 ## OK pressed: this side is fixed
var their_lock := false
var my_ok := false                   ## Trade pressed
var their_ok := false
var asked := 0                       ## who asked this player and waits for the answer
var asking := 0                      ## who this player asked
var auto_accept := false             ## tests: say yes to whoever asks
var last_result := ""                ## how the last trade ended: "done" / "cancelled" (tests)
var _ask_t := 0.0
var _away_t := 0.0


func active() -> bool:
	return partner != 0


func asked_name() -> String:
	return Net._name_of(asked) if asked != 0 else ""


## Why this player cannot trade with `who` now ("" when they can). Only another person's character
## trades: a RemotePlayer with a peer behind it.
func refusal(who: Node) -> String:
	var nm := String(who.get("display_name")) if who and who.get("display_name") != null else "That"
	if not (who is RemotePlayer) or (who as RemotePlayer).peer_id == 0:
		return "%s is not a player: only players trade." % nm
	if not Net.connected() or not Net.peers.has((who as RemotePlayer).peer_id):
		return "%s is not online." % nm
	if partner != 0 or asking != 0 or asked != 0:
		return "You are already trading."
	var p: Player = Game.main.player if Game.main else null
	if p == null or p.dead:
		return "You cannot trade now."
	if p.global_position.distance_to((who as Node3D).global_position) > REACH:
		return "Get closer to %s to trade." % nm
	return ""


## Asks `who` to trade; the line to show.
func request(who: Node) -> String:
	var why := refusal(who)
	if why != "":
		return why
	asking = (who as RemotePlayer).peer_id
	_ask_t = ASK_SECONDS
	_ask.rpc_id(asking)
	return "You asked %s to trade." % Net._name_of(asking)


## The answer to whoever asked.
func answer(yes: bool) -> void:
	if asked == 0:
		return
	var from := asked
	asked = 0
	if not Net.peers.has(from):
		changed.emit()
		return
	_answer.rpc_id(from, yes, "")
	if yes:
		_begin(from)
	else:
		changed.emit()


# ------------------------------------------------------------------ this side of the table

## An item of the bag onto the table ("" when it went, else why not).
func offer(uid: int, amount: int) -> String:
	if partner == 0:
		return "You are not trading."
	if my_lock:
		return "You pressed OK: your side is fixed."
	var e := PlayerData.entry(uid)
	if e.is_empty():
		return "Item not found."
	if PlayerData.is_uid_equipped(uid):
		return "Unequip it first."
	var id := String(e.id)
	amount = clampi(amount, 1, int(e.amount))
	var at := -1
	if GameDB.is_stackable(id):
		for i in mine.size():
			if String(mine[i].id) == id:
				at = i
	if at < 0 and mine.size() >= SLOTS:
		return "The table holds %d kinds of item." % SLOTS
	var put := {"id": id, "amount": amount, "refine": int(e.get("refine", 0))}
	put.merge(PlayerData._mods(e))
	if not PlayerData.remove_uid(uid, amount):
		return "Item not found."
	if at >= 0:
		mine[at].amount = int(mine[at].amount) + amount
	else:
		mine.append(put)
	_send_offer()
	return ""


## An item of this side back into the bag.
func take_back(index: int) -> String:
	if partner == 0 or index < 0 or index >= mine.size():
		return ""
	if my_lock:
		return "You pressed OK: your side is fixed."
	var e: Dictionary = mine[index]
	mine.remove_at(index)
	_give([e])
	_send_offer()
	return ""


func set_zeny(n: int) -> void:
	if partner == 0 or my_lock:
		return
	PlayerData.zeny += my_zeny
	my_zeny = clampi(n, 0, PlayerData.zeny)
	PlayerData.zeny -= my_zeny
	PlayerData.changed.emit()
	_send_offer()


## OK: this side is fixed.
func lock() -> void:
	if partner == 0 or my_lock:
		return
	my_lock = true
	_lock.rpc_id(partner)
	changed.emit()


## Trade: with both sides fixed, this player agrees ("" or why not yet).
func confirm() -> String:
	if partner == 0:
		return "You are not trading."
	if not (my_lock and their_lock):
		return "Both of you press OK first."
	if my_ok:
		return ""
	var why := _cannot_take()
	if why != "":
		return why
	my_ok = true
	_ok.rpc_id(partner)
	if their_ok:
		_commit()
	else:
		changed.emit()
	return ""


## Calls the trade off (or the question, asked or received). Not once Trade is pressed: the other
## side may already be handing its goods over.
func cancel() -> String:
	if asked != 0:
		answer(false)
		return ""
	if asking != 0:
		if Net.peers.has(asking):
			_cancelled.rpc_id(asking)
		asking = 0
		changed.emit()
		return ""
	if partner == 0:
		return ""
	if my_ok:
		return "You pressed Trade: it is up to %s now." % partner_name
	if Net.peers.has(partner):
		_cancelled.rpc_id(partner)
	_abort("You cancelled the trade.")
	return ""


## Leaving the world: whatever is open is off, this side's goods back in the bag.
func quit() -> void:
	if asked != 0 or asking != 0:
		cancel()
	if partner != 0:
		if Net.peers.has(partner):
			_cancelled.rpc_id(partner)
		_abort("")


## Why the other side's goods cannot be taken ("" when they can): weight, room, the Zeny cap.
func _cannot_take() -> String:
	var w := 0
	var kinds := 0
	for e in theirs:
		var id := String(e.id)
		w += int(GameDB.item(id).get("weight", 0)) * int(e.amount)
		if not GameDB.is_stackable(id):
			kinds += int(e.amount)
		elif not PlayerData.inventory.any(func(s): return String(s.id) == id):
			kinds += 1
	if PlayerData.weight() + w > PlayerData.max_weight():
		return "That is more than you can carry."
	if PlayerData.inventory.size() + kinds > PlayerData.MAX_INVENTORY:
		return "Your bag has no room for it all."
	if PlayerData.zeny + their_zeny > MAX_ZENY:
		return "You cannot hold that much Zeny."
	return ""


# ------------------------------------------------------------------ how a trade starts and ends

func _begin(peer: int) -> void:
	_clear()
	partner = peer
	partner_name = Net._name_of(peer)
	last_result = ""
	changed.emit()


func _clear() -> void:
	partner = 0
	partner_name = ""
	mine = []
	my_zeny = 0
	theirs = []
	their_zeny = 0
	my_lock = false
	their_lock = false
	my_ok = false
	their_ok = false
	asked = 0
	asking = 0
	_away_t = 0.0


## Both pressed Trade: the other side's goods are this player's now, this side's theirs.
func _commit() -> void:
	var who := partner_name
	_give(theirs)
	PlayerData.zeny += their_zeny
	_clear()
	last_result = "done"
	PlayerData.changed.emit()
	Game.message("The trade with %s is done." % who, Game.COLOR_GOOD)
	changed.emit()
	Game.save_game()


## The trade is off: this side of the table goes back in the bag.
func _abort(text: String) -> void:
	_give(mine)
	PlayerData.zeny += my_zeny
	_clear()
	last_result = "cancelled"
	PlayerData.changed.emit()
	if text != "":
		Game.message(text, Game.COLOR_WARN)
	changed.emit()


## Goods into the bag; what does not fit lies at the player's feet.
func _give(list: Array) -> void:
	for e in list:
		var id := String(e.id)
		if not GameDB.has_item(id):
			continue
		var mods := PlayerData._mods(e)
		var n := int(e.amount)
		if PlayerData.can_carry(id, n) and PlayerData.add_item(id, n, false, int(e.get("refine", 0)), mods):
			continue
		if Game.main and Game.main.map and Game.main.player:
			Game.main.map.drop_item(id, n, Game.main.player.global_position, int(e.get("refine", 0)), mods)
			Game.message("%s does not fit: it lies at your feet." % GameDB.item_name(id), Game.COLOR_WARN)


## A save made while a trade is open: the table's goods and Zeny are written among the
## character's own (`d` is PlayerData.to_dict(); its inventory is copied, never the live one).
func add_held(d: Dictionary) -> void:
	if mine.is_empty() and my_zeny == 0:
		return
	var inv: Array = (d.get("inventory", []) as Array).duplicate(true)
	for e in mine:
		var id := String(e.id)
		var stacked := false
		if GameDB.is_stackable(id):
			for s in inv:
				if String(s.id) == id:
					s.amount = int(s.amount) + int(e.amount)
					stacked = true
					break
		if not stacked:
			var ne: Dictionary = (e as Dictionary).duplicate(true)
			ne["uid"] = PlayerData._new_uid()
			inv.append(ne)
	d["inventory"] = inv
	d["zeny"] = int(d.get("zeny", 0)) + my_zeny
	d["next_uid"] = PlayerData._next_uid


func _process(delta: float) -> void:
	if asked != 0 or asking != 0:
		_ask_t -= delta
		if _ask_t <= 0.0 or not Net.connected():
			if asking != 0:
				Game.message("%s did not answer." % Net._name_of(asking), Game.COLOR_WARN)
			cancel()
	if partner == 0:
		return
	if not Net.connected() or not Net.peers.has(partner):
		_abort("%s left: the trade is off." % partner_name)
		return
	# walked off or changed maps (not once Trade is pressed: then only their answer ends it)
	var a = Net.avatars.get(partner)
	var p: Player = Game.main.player if Game.main else null
	var near: bool = a != null and is_instance_valid(a) and p != null and p.global_position.distance_to((a as Node3D).global_position) <= REACH * 2.5
	_away_t = 0.0 if near or my_ok else _away_t + delta
	if _away_t >= AWAY_SECONDS:
		_cancelled.rpc_id(partner)
		_abort("%s is too far away: the trade is off." % partner_name)


func _send_offer() -> void:
	if partner != 0:
		_offer.rpc_id(partner, mine, my_zeny)
	changed.emit()


# ------------------------------------------------------------------ what the other game says

@rpc("any_peer", "call_remote", "reliable")
func _ask() -> void:
	var from := multiplayer.get_remote_sender_id()
	if not Net.peers.has(from):
		return
	var p: Player = Game.main.player if Game.main else null
	if partner != 0 or asked != 0 or asking != 0 or not Game.in_world or p == null or p.dead:
		_answer.rpc_id(from, false, "busy")
		return
	asked = from
	_ask_t = ASK_SECONDS
	if auto_accept:
		answer(true)
		return
	Game.message("%s wants to trade with you." % Net._name_of(from), Game.COLOR_GOOD)
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _answer(yes: bool, why: String) -> void:
	var from := multiplayer.get_remote_sender_id()
	if from != asking:
		return
	asking = 0
	if yes:
		_begin(from)
		return
	Game.message(("%s is busy." if why == "busy" else "%s declined the trade.") % Net._name_of(from), Game.COLOR_WARN)
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _offer(list: Array, zeny: int) -> void:
	if multiplayer.get_remote_sender_id() != partner or their_lock:
		return
	var clean: Array = []
	for e in list:
		if clean.size() >= SLOTS or not (e is Dictionary) or not GameDB.has_item(String(e.get("id", ""))):
			continue
		var id := String(e.id)
		var c := {"id": id, "amount": maxi(1, int(e.get("amount", 1))) if GameDB.is_stackable(id) else 1, "refine": clampi(int(e.get("refine", 0)), 0, 20)}
		c.merge(PlayerData._mods(e))
		clean.append(c)
	theirs = clean
	their_zeny = clampi(zeny, 0, MAX_ZENY)
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _lock() -> void:
	if multiplayer.get_remote_sender_id() != partner:
		return
	their_lock = true
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _ok() -> void:
	if multiplayer.get_remote_sender_id() != partner or not (my_lock and their_lock):
		return
	their_ok = true
	if my_ok:
		_commit()
	else:
		changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _cancelled() -> void:
	var from := multiplayer.get_remote_sender_id()
	if from == asked and asked != 0:           # they withdrew the question
		asked = 0
		changed.emit()
	elif from == partner and partner != 0:
		_abort("%s cancelled the trade." % partner_name)
