extends Node
## Play with friends (owner 2026-11-09: "add the possibility for player to host a local server and
## share a link with friends, like it happens on Ragnarok Offline"): one player hosts from inside
## the game; the game asks the router to open the port (UPnP) and hands out an invite link
## (rnd://<address>:<port>, copied to the clipboard); friends paste it in /join, in the Play Online
## window (Esc menu) or start the game with --join=<link>, and stand in the host's world. Shared
## everyone sees everyone (look, moves, animations, mounts, sitting, name with party / guild on
## mouse-over), chat and emotes, who is on which map; on the host's map its monsters, drops and
## bots are everyone's; parties across players (invites, HP bars, shared EXP, party buffs and
## heals, party chat). Quests and inventories stay each character's own, as in RO.

const PORT := 7777
const SCHEME := "rnd://"
const TICK := 0.1                   ## s between a player's position updates
const MAX_PEERS := 16

signal changed                      ## hosting / joined / left / a friend came or went

var peers := {}                     ## peer id -> profile {name, job, level, look, map, guild, party}
var avatars := {}                   ## peer id -> RemotePlayer on this map
var link := ""                      ## the invite link to share (the internet one once the router is open)
var lan_link := ""                  ## the link for friends on the same network
var status := "Not online."
var last_chat := ""                 ## the last chat line from a friend (tests)
var _t := 0.0
var _upnp = null                    ## UPNP (made by name: not every build has the class)
var _upnp_thread: Thread
var _join_arg := ""
var _last_profile := {}


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--join="):
			_join_arg = a.substr(7)


func is_online() -> bool:
	return multiplayer.multiplayer_peer is ENetMultiplayerPeer


func is_host() -> bool:
	return is_online() and multiplayer.is_server()


func connected() -> bool:
	return is_online() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Open a game for friends: the port on this machine, the router asked to forward it (in the
## background), the invite link copied to the clipboard.
func host() -> String:
	if is_online():
		leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_PEERS)
	if err != OK:
		status = "Couldn't open port %d (%s)." % [PORT, error_string(err)]
		changed.emit()
		return status
	multiplayer.multiplayer_peer = peer
	if Party.active():                      # the host's party (its bots in it) is the first on the table
		parties[1] = {"name": Party.party_name, "peers": [1], "bots": Party.members.map(func(m): return String(m.name)),
			"exp": Party.exp_share, "items": Party.item_share}
	lan_link = "%s%s:%d" % [SCHEME, _lan_ip(), PORT]
	link = lan_link
	DisplayServer.clipboard_set(link)
	status = "Hosting. Asking the router to open port %d..." % PORT
	if ClassDB.class_exists("UPNP"):
		_upnp_thread = Thread.new()
		_upnp_thread.start(_map_port)
	else:
		_port_mapped(false, "")
	changed.emit()
	return "Hosting on port %d. Invite link copied: %s" % [PORT, link]


func _map_port() -> void:
	var u = ClassDB.instantiate("UPNP")
	var ok: bool = false
	var ip: String = ""
	if int(u.discover(2000, 2)) == 0 and u.get_gateway() != null and u.get_gateway().is_valid_gateway():
		ok = int(u.add_port_mapping(PORT, PORT, "Ragnarok New Dimensions", "UDP")) == 0
		ip = str(u.query_external_address())
	_upnp = u
	_port_mapped.call_deferred(ok, ip)


func _port_mapped(ok: bool, ip: String) -> void:
	if _upnp_thread:
		_upnp_thread.wait_to_finish()
		_upnp_thread = null
	if not is_host():
		return
	if ok and ip != "":
		link = "%s%s:%d" % [SCHEME, ip, PORT]
		DisplayServer.clipboard_set(link)
		status = "Hosting. Invite link (copied): %s\nFriends on your network: %s" % [link, lan_link]
		Game.message("Your invite link is copied: %s (friends on your own network can use %s)." % [link, lan_link], Game.COLOR_GOOD)
	else:
		status = "Hosting on your network: %s\n(the router didn't open port %d: friends elsewhere need it forwarded by hand, or a VPN like Hamachi)" % [lan_link, PORT]
		Game.message("Hosting on your network: %s. The router didn't open port %d, so friends elsewhere need it forwarded by hand (or a VPN like Hamachi)." % [lan_link, PORT], Game.COLOR_WARN)
	changed.emit()


## Join a friend's game with their link (rnd://address:port, or just the address).
func join(what: String) -> String:
	var s := what.strip_edges()
	if s == "":
		return "Paste a friend's invite link: /join rnd://address:%d" % PORT
	if s.begins_with(SCHEME):
		s = s.substr(SCHEME.length())
	s = s.trim_suffix("/")
	var host_ := s
	var port := PORT
	if ":" in s and not s.begins_with("["):
		host_ = s.get_slice(":", 0)
		port = int(s.get_slice(":", 1))
	if not host_.is_valid_ip_address():
		var ip := IP.resolve_hostname(host_)
		if ip == "":
			status = "Can't find %s." % host_
			changed.emit()
			return status
		host_ = ip
	if is_online():
		leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(host_, port)
	if err != OK:
		status = "Couldn't connect to %s:%d (%s)." % [host_, port, error_string(err)]
		changed.emit()
		return status
	multiplayer.multiplayer_peer = peer
	status = "Connecting to %s:%d..." % [host_, port]
	changed.emit()
	return status


## Leave the online game (a host stops hosting: everyone is dropped).
func leave() -> String:
	if not is_online():
		return "Not online."
	var was_host := multiplayer.is_server()
	for id in avatars.keys():
		_drop_avatar(id)
	if _mobs_from_host and Game.main and Game.main.map is WorldMap:
		_release_puppets(Game.main.map as WorldMap)       # back to this game's own monsters
	puppets.clear()
	drops.clear()
	bot_puppets.clear()
	parties.clear()
	_apply_parties()
	peers.clear()
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if _upnp and was_host:
		_upnp.delete_port_mapping(PORT, "UDP")
	_upnp = null
	link = ""
	lan_link = ""
	status = "Not online."
	changed.emit()
	return "Stopped hosting." if was_host else "Left the online game."


## Everything a friend needs to show this character: looks, map, labels.
## This copy's version: what the launcher installed (version.txt it writes beside the game), "dev" for a copy run from
## its sources.
static func game_version() -> String:
	if FileAccess.file_exists("res://version.txt"):
		var v := FileAccess.get_file_as_string("res://version.txt").strip_edges()
		if v != "":
			return v
	return "dev"


func my_profile() -> Dictionary:
	var p: Player = Game.main.player if Game.main else null
	return {"name": PlayerData.char_name, "ver": game_version(), "job": PlayerData.job, "level": PlayerData.base_level,
		"look": p.net_look() if p else {}, "map": Game.current_map_id, "guild": Guild.guild_name,
		"party": Party.party_name if Party.active() else "", "autoloot": PlayerData.autoloot,
		"drop_rate": int(PlayerData.st.get("drop_rate", 0)), "mount": PlayerData.mount_model if PlayerData.mount_model != "" else Player.MOUNT, "mount_dye": PlayerData.mount_dye(),
		# what walks with the character: its pet, its cart, its falcon
		"pet": {"mob": String(Pets.pet.get("mob", "")), "name": String(Pets.pet.get("name", ""))} if not Pets.pet.is_empty() else {},
		"cart": bool(PlayerData.cart), "falcon": bool(PlayerData.falcon)}


## After a map is built (Main.load_map): friends on this map get their bodies back, everyone hears
## where this player is; a game started with --join=<link> joins now.
func on_map_loaded() -> void:
	for id in avatars.keys():
		_drop_avatar(id)
	puppets.clear()                 # (the old map took them along)
	drops.clear()
	bot_puppets.clear()
	_bots_known.clear()
	comps.clear()
	_comps_known.clear()
	_mobs_from_host = false
	if _join_arg != "" and not is_online():
		var l := _join_arg
		_join_arg = ""
		Game.message(join(l))
	if is_online():
		_profile.rpc(my_profile())
		for id in peers:
			_sync_avatar(id)
		# (the host sends its monsters on seeing this profile's map)


## The look / party / guild changed (Player.refresh_look and friends).
func profile_changed() -> void:
	if connected() and Game.main and Game.main.player and Game.main.player.is_inside_tree():
		var p := my_profile()
		if p != _last_profile:
			_last_profile = p
			_profile.rpc(p)


func send_chat(text: String, kind := "say") -> void:
	if connected() and text.strip_edges() != "":
		_chat.rpc(text, kind)


func _process(delta: float) -> void:
	if not connected():
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK
	var p: Player = Game.main.player if Game.main else null
	if p == null or not p.is_inside_tree() or LoadingScreen.showing():
		return
	var clip: String = p.visual.anim.current_animation if p.visual and p.visual.anim else ""
	var apos: float = p.visual.anim.current_animation_position if clip != "" else 0.0
	var flags := (1 if p.sitting else 0) | (2 if p.dead else 0) | (4 if p.mounted else 0) | (8 if p.is_hidden() else 0)
	flags |= StatusFx.to_mask(StatusFx.active(PlayerData.buffs)) << 8        # its ailments, seen by friends too
	_state.rpc(p.global_position, p.visual.rotation.y if p.visual else 0.0, clip, apos, flags,
		float(PlayerData.hp) / maxf(PlayerData.max_hp(), 1.0), float(PlayerData.sp) / maxf(PlayerData.max_sp(), 1.0))
	if is_host():
		_mob_t -= TICK
		if _mob_t <= 0.0:
			_mob_t = MOB_TICK
			_stream_monsters()
	_comp_t -= TICK
	if _comp_t <= 0.0:
		_comp_t = MOB_TICK
		_stream_companions()


# ------------------------------------------------------------------ peers

func _on_peer_connected(id: int) -> void:
	if Game.main and Game.main.player and Game.main.player.is_inside_tree():
		_profile.rpc_id(id, my_profile())
	changed.emit()


func _on_peer_disconnected(id: int) -> void:
	if _refused.has(id):                    # (turned away for its name: it never joined)
		_refused.erase(id)
		peers.erase(id)
		_drop_avatar(id)
		changed.emit()
		return
	var prof: Dictionary = peers.get(id, {})
	var nm: String = str(prof.get("name", "A friend"))
	peers.erase(id)
	_drop_avatar(id)
	if is_host():
		_party_apply(id, "leave", null, null)
	Game.message("%s left." % nm)
	changed.emit()


# ------------------------------------------------------------------ one name, one character

var _refused := {}                    ## peers the host turned away for their name (they leave without a "left")


## Is `char_name` already playing here (this game's own character, or a friend's other than `except_id`)? Letter
## case doesn't count (owner 2026-12-01: two friends' characters both called Joker "cannot happen").
func name_clash(char_name: String, except_id := 0) -> bool:
	var n := char_name.strip_edges().to_lower()
	if n == PlayerData.char_name.strip_edges().to_lower():
		return true
	for id in peers:
		if int(id) != except_id and String((peers[id] as Dictionary).get("name", "")).strip_edges().to_lower() == n:
			return true
	return false


## (the host, to a friend whose character's name is already playing) Why, then the line closes.
@rpc("authority", "call_remote", "reliable")
func _name_refused(reason: String) -> void:
	status = reason
	Game.message(reason, Game.COLOR_WARN)
	changed.emit()
	leave.call_deferred()


func _on_connected() -> void:
	status = "Connected to the host."
	if Party.active():                      # a party made before joining comes along (its bots stay this game's)
		_party_cmd.rpc_id(1, "organize", Party.party_name, null)
	Game.message("Connected! Friends on your map show up beside you.", Game.COLOR_GOOD)
	_profile.rpc(my_profile())
	changed.emit()


func _on_failed() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	status = "Couldn't reach the host (is the link right, and their game open?)."
	Game.message(status, Game.COLOR_WARN)
	changed.emit()


func _on_server_gone() -> void:
	leave()
	status = "The host closed the game."
	Game.message(status, Game.COLOR_WARN)
	changed.emit()


## A letter for a player online (Mail): it lands in their mailbox.
func send_mail(peer: int, letter: Dictionary) -> void:
	if connected():
		_mail.rpc_id(peer, letter)


@rpc("any_peer", "call_remote", "reliable")
func _mail(letter: Dictionary) -> void:
	var l := letter.duplicate(true)
	l["from_local"] = false
	Mail.receive(l)


@rpc("any_peer", "call_remote", "reliable")
func _profile(p: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	var fresh := not peers.has(id)
	if _refused.has(id):
		return
	# (one version online: Mac, Windows and Linux copies play together, but the same game; owner 2026-12-02: "mac, windows
	# and linux shall be able to connect online between themselves". A copy run from its sources says "dev": never refused)
	var their_ver := String(p.get("ver", ""))
	if fresh and is_host() and game_version() != "dev" and their_ver != "dev" and their_ver != game_version():
		_refused[id] = true
		_name_refused.rpc_id(id, "The host plays version %s and you have %s. Close the game and start it again from the launcher: it updates you, then join again." % [game_version(), their_ver if their_ver != "" else "an older one"])
		Game.message("A friend on another version (%s) tried to join: they need to update from the launcher." % (their_ver if their_ver != "" else "older"), Game.COLOR_WARN)
		get_tree().create_timer(1.5).timeout.connect(func():
			if multiplayer.multiplayer_peer is ENetMultiplayerPeer and _refused.has(id):
				(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id))
		return
	if fresh and is_host() and name_clash(String(p.get("name", "")), id):
		# a character of that name is already here: the friend is told why and goes (they can rename it on the
		# character screen and join again)
		var nm := String(p.get("name", "?"))
		_refused[id] = true
		_name_refused.rpc_id(id, "A character named %s is already playing here. Rename yours on the character screen (or pick another), then join again." % nm)
		Game.message("A friend tried to join as %s, but a character with that name is already here." % nm, Game.COLOR_WARN)
		get_tree().create_timer(1.5).timeout.connect(func():
			if multiplayer.multiplayer_peer is ENetMultiplayerPeer and _refused.has(id):
				(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id))
		return
	if fresh:
		Account.remember_name(String(p.get("name", "")))       # (their name is theirs: no new character here takes it)
		Mail.on_player_seen.call_deferred(String(p.get("name", "")), id)
	var old_map := String((peers.get(id, {}) as Dictionary).get("map", ""))
	peers[id] = p
	if fresh:
		Game.message("%s joined (Lv %d %s)." % [String(p.get("name", "?")), int(p.get("level", 1)), String(p.get("job", ""))], Game.COLOR_GOOD)
	_sync_avatar(id)
	var map_now := String(p.get("map", ""))
	if is_host() and map_now == Game.current_map_id and (fresh or old_map != map_now):
		_send_mobs_full(id)                    # they arrived on my map: my monsters and drops
	elif id == 1 and not is_host() and (fresh or old_map != map_now):
		_host_map_changed()
	changed.emit()


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(pos: Vector3, yaw: float, clip: String, apos: float, flags: int, hp_r: float, sp_r: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if peers.has(id):
		peers[id]["hp"] = hp_r
	var a = avatars.get(id)
	if a and is_instance_valid(a):
		(a as RemotePlayer).apply_state(pos, yaw, clip, apos, flags, hp_r, sp_r)


@rpc("any_peer", "call_remote", "reliable")
func _chat(text: String, kind: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	var p: Dictionary = peers.get(id, {})
	var nm := String(p.get("name", "?"))
	last_chat = "%s : %s" % [nm, text]
	var a = avatars.get(id)
	if a and is_instance_valid(a) and kind != "party":
		if kind == "emote":
			Fx.bubble(a, text)
		else:
			(a as RemotePlayer).say(text)
	if kind == "emote":
		return
	if kind == "party":                    # party chat: only for the sender's party
		if (my_party().get("peers", []) as Array).has(id):
			Game.message("[Party] %s" % last_chat, Color(0.6, 1.0, 0.7))
		return
	if a:
		Game.message(last_chat, Color.WHITE)
	else:
		Game.message("[%s] %s" % [WorldMap.display_name(String(p.get("map", ""))).split(",")[0], last_chat], Color(0.7, 0.75, 0.85))


# ------------------------------------------------------------------ their bodies on this map

func _sync_avatar(id: int) -> void:
	var p: Dictionary = peers.get(id, {})
	var wm: WorldMap = Game.main.map as WorldMap if Game.main else null
	if wm == null or String(p.get("map", "")) != Game.current_map_id:
		_drop_avatar(id)
		return
	var a = avatars.get(id)
	if a and is_instance_valid(a):
		var r := a as RemotePlayer
		r.display_name = String(p.get("name", r.display_name))
		r.job = String(p.get("job", r.job))
		r.level = int(p.get("level", r.level))
		r.look = p.get("look", r.look)
		r.visual.apply(r.look)
		r.mount_id = String(p.get("mount", ""))
		r.set_mount_dye(int(p.get("mount_dye", 0)))
		r.set_guild(String(p.get("guild", "")))
		_sync_extras(r, p)
		return
	var r := RemotePlayer.new()
	r.peer_id = id
	r.setup(wm, String(p.get("name", "Friend")), String(p.get("job", "Novice")), int(p.get("level", 1)), p.get("look", {}), "remote")
	wm.add_child(r)
	r.mount_id = String(p.get("mount", ""))
	r.mount_dye = int(p.get("mount_dye", 0))
	r.set_guild(String(p.get("guild", "")))
	r.set_party((my_party().get("peers", []) as Array).has(id))
	avatars[id] = r
	_sync_extras(r, p)
	_comps_known.clear()            # someone new to see this game's mercenaries: announced again


## A friend's cart, falcon and pet beside their body, as their profile says.
func _sync_extras(r: RemotePlayer, p: Dictionary) -> void:
	var me: Player = Game.main.player if Game.main else null
	if me == null or r.visual == null:
		return
	for extra in [["cart", "net_cart"], ["falcon", "net_falcon"]]:
		var have = r.get_meta(extra[1]) if r.has_meta(extra[1]) else null
		var want := bool(p.get(extra[0], false))
		if want and (have == null or not is_instance_valid(have)):
			var n: Node3D = me._placeholder_cart() if extra[0] == "cart" else me._placeholder_falcon()
			r.visual.add_child(n)
			r.set_meta(extra[1], n)
		elif not want and have != null and is_instance_valid(have):
			(have as Node).queue_free()
			r.remove_meta(extra[1])
	var pet: Dictionary = p.get("pet", {})
	var cur = r.get_meta("net_pet") if r.has_meta("net_pet") else null
	var mob := String(pet.get("mob", ""))
	if cur != null and is_instance_valid(cur) and String((cur as PetNode).mob) != mob:
		(cur as Node).queue_free()
		cur = null
	if mob != "" and not GameDB.monster(mob).is_empty() and (cur == null or not is_instance_valid(cur)) and r.get_parent():
		var pn := PetNode.new()
		pn.mob = mob
		pn.leader = r
		pn.pet_name = String(pet.get("name", ""))
		r.get_parent().add_child(pn)
		pn.global_position = r.global_position
		r.set_meta("net_pet", pn)


func _drop_avatar(id: int) -> void:
	var a = avatars.get(id)
	if a and is_instance_valid(a):
		var pet = (a as Node).get_meta("net_pet") if (a as Node).has_meta("net_pet") else null
		if pet != null and is_instance_valid(pet):
			(pet as Node).queue_free()
		a.queue_free()
	avatars.erase(id)
	for key in comps.keys():                 # their mercenaries go with them
		if String(key).begins_with("%d:" % id):
			if is_instance_valid(comps[key]):
				(comps[key] as Node).queue_free()
			comps.erase(key)


func _lan_ip() -> String:
	var best := "127.0.0.1"
	for a in IP.get_local_addresses():
		var s := String(a)
		if s.begins_with("192.168.") or s.begins_with("10."):
			return s
		if s.begins_with("172.") and int(s.get_slice(".", 1)) >= 16 and int(s.get_slice(".", 1)) <= 31:
			best = s
	return best


# ------------------------------------------------------------------ the host's monsters and drops
## Monsters and drops on the host's map are the host's (owner 2026-11-09: "share monsters and drops
## with friends on the host's map too"): the host runs them and streams them; a friend there shows
## puppets (Monster.puppet), their hits and statuses go to the host, the host's monsters strike
## the friend's body here (RemotePlayer.on_monster_attack -> _mob_attack), a kill credits the
## friend (_kill_credit), drops are spawned by the host and handed over by it (_take_drop ->
## _drop_taken). Away from the host's map a friend's game runs its own monsters as before.

const MOB_TICK := 0.15                     ## s between monster updates
var puppets := {}                          ## guest: host monster uid -> Monster puppet on this map
var drops := {}                            ## host: drop uid -> DropItem; guest: uid -> its puppet
var last_taken_by := 0                     ## host: who took the last drop (tests)
var _mob_t := 0.0
var _mobs_from_host := false               ## guest: this map's monsters are the host's puppets


## Whether this game, a guest, stands on the host's map (its monsters are the host's then).
func on_host_map(map_id := "") -> bool:
	if map_id == "":
		map_id = Game.current_map_id
	return connected() and not is_host() and String((peers.get(1, {}) as Dictionary).get("map", "")) == map_id


func _peers_here() -> Array:
	var out: Array = []
	for id in peers:
		if String((peers[id] as Dictionary).get("map", "")) == Game.current_map_id:
			out.append(id)
	return out


## A friend online within `dist` of a spot (monsters stay awake for them).
func near_any_friend(at: Vector3, dist: float) -> bool:
	for a in avatars.values():
		if is_instance_valid(a) and (a as Node3D).is_inside_tree() and (a as Node3D).global_position.distance_to(at) < dist:
			return true
	return false


func _mob_entry(m: Monster) -> Dictionary:
	return {"uid": m.get_instance_id(), "id": m.monster_id, "pos": m.global_position, "hp": m.hp, "max_hp": m.max_hp,
		"alive": m.is_alive(), "yaw": m._model.rotation.y if m._model else 0.0}


func _send_mobs_full(id: int) -> void:
	if not is_host():
		return
	var list: Array = []
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m and m.is_inside_tree() and not m.puppet:
			list.append(_mob_entry(m))
	_mobs_full.rpc_id(id, list)
	for d in drops.values():
		if is_instance_valid(d):
			_drop_spawn.rpc_id(id, _drop_entry(d))
	var bots: Array = []
	for b in _host_bots():
		bots.append(_bot_entry(b))
	_bots_full.rpc_id(id, bots)
	_party_sync.rpc_id(id, parties)


func _stream_monsters() -> void:
	var here := _peers_here()
	if here.is_empty():
		return
	var batch: Array = []
	for n in get_tree().get_nodes_in_group("monsters"):
		var m := n as Monster
		if m == null or m.puppet or not m.is_inside_tree() or not m.is_alive() or m._dormant:
			continue
		batch.append([m.get_instance_id(), m.global_position, m._model.rotation.y if m._model else 0.0, m.hp,
			String(m._anim.current_animation) if m._anim else "", StatusFx.to_mask(StatusFx.active(m.statuses))])
		if batch.size() >= 24:
			for id in here:
				_mobs_state.rpc_id(id, batch)
			batch = []
	if not batch.is_empty():
		for id in here:
			_mobs_state.rpc_id(id, batch)
	# the host's bots: new ones announced, gone ones withdrawn, the rest where they are
	var seen := {}
	var bbatch: Array = []
	for hb in _host_bots():
		var b := hb as PopBot
		var uid: int = b.get_instance_id()
		seen[uid] = true
		if not _bots_known.has(uid):
			_bots_known[uid] = true
			for id in here:
				_bot_spawn.rpc_id(id, _bot_entry(b))
		if b.visible and b.is_physics_processing():
			var has_anim: bool = b.visual != null and b.visual.anim != null
			bbatch.append([uid, b.global_position, b.visual.rotation.y if b.visual else 0.0,
				String(b.visual.anim.current_animation) if has_anim else "",
				b.visual.anim.current_animation_position if has_anim and b.visual.anim.current_animation != "" else 0.0,
				(1 if b._sitting else 0) | (0 if b.is_alive() else 2) | (StatusFx.to_mask(b.ailments.keys()) << 8), float(b.hp) / maxf(b.max_hp, 1.0)])
			if bbatch.size() >= 24:
				for id in here:
					_bots_state.rpc_id(id, bbatch)
				bbatch = []
	if not bbatch.is_empty():
		for id in here:
			_bots_state.rpc_id(id, bbatch)
	for uid in _bots_known.keys():
		if not seen.has(uid):
			_bots_known.erase(uid)
			for id in here:
				_bot_remove.rpc_id(id, uid)


# --- host-side hooks (Monster / DropItem call these on every game; they act on the host only)

func on_monster_spawned(m: Monster) -> void:
	if is_host():
		for id in _peers_here():
			_mob_spawn.rpc_id(id, _mob_entry(m))


func on_monster_died(m: Monster) -> void:
	if is_host() and not m.puppet:
		for id in _peers_here():
			_mob_die.rpc_id(id, m.get_instance_id())


func on_monster_removed(m: Monster) -> void:
	if is_host() and not m.puppet and not LoadingScreen.showing():
		for id in _peers_here():
			_mob_remove.rpc_id(id, m.get_instance_id())


func kill_credit(killer: RemotePlayer, m: Monster) -> void:
	if not is_host() or killer == null or not peers.has(killer.peer_id):
		return
	var base := int(int(m.data.get("base_exp", 0)) * Game.rates.base)
	var job := int(int(m.data.get("job_exp", 0)) * Game.rates.job)
	var nm := String(m.data.get("name", m.monster_id))
	var pt := party_of(killer.peer_id)
	if not pt.is_empty() and String(pt.get("exp", "each")) == "even":
		var here := _party_players_here(pt)
		var n := maxi(1, here.size() + (pt.get("bots", []) as Array).size())
		for id in here:
			if id == my_id():
				_award_local(m.monster_id, nm, base / n, job / n)
			else:
				_kill_credit.rpc_id(id, m.get_instance_id(), m.monster_id, nm, base / n, job / n, id == killer.peer_id)
	else:
		_kill_credit.rpc_id(killer.peer_id, m.get_instance_id(), m.monster_id, nm, base, job, true)


## The host's own kill (or its party bot's) under Even Share: the other players of its party here
## get their part (Party.share_exp gives the host's).
func credit_party_others(m: Monster, base: int, job: int) -> void:
	if not is_host() or m == null:
		return
	var pt := my_party()
	for id in _party_players_here(pt):
		if id != my_id():
			_kill_credit.rpc_id(id, m.get_instance_id(), m.monster_id, String(m.data.get("name", m.monster_id)), base, job, false)


func _award_local(monster_id: String, nm: String, base: int, job: int) -> void:
	PlayerData.gain_exp(base, job)
	Quests.on_kill(monster_id)
	if bool(Settings.get_value("exp_messages")):
		Game.message("%s defeated! +%d base exp, +%d job exp (party share)" % [nm, base, job], Game.COLOR_EXP)


func monster_attacks(who: RemotePlayer, m: Monster) -> void:
	if is_host() and peers.has(who.peer_id):
		_mob_attack.rpc_id(who.peer_id, m.get_instance_id())


func _drop_entry(d: DropItem) -> Dictionary:
	return {"uid": d.net_uid, "id": d.item_id, "amount": d.amount, "refine": d.refine, "extra": d.extra, "pos": d.global_position}


func on_drop_added(d: DropItem) -> void:
	if d.puppet or not is_host() or not is_instance_valid(d) or not d.is_inside_tree():
		return
	d.net_uid = d.get_instance_id()
	drops[d.net_uid] = d
	for id in _peers_here():
		_drop_spawn.rpc_id(id, _drop_entry(d))


func on_drop_gone(d: DropItem, taker: int) -> void:
	if d.puppet or not is_host() or d.net_uid == 0:
		return
	drops.erase(d.net_uid)
	last_taken_by = taker
	for id in _peers_here():
		_drop_taken.rpc_id(id, d.net_uid, taker)


# --- guest-side calls

func hit_monster(m: Monster, damage: int, crit: bool, miss: bool, hits: int) -> void:
	if m.net_uid != 0 and connected() and not is_host():
		_hit.rpc_id(1, m.net_uid, damage, crit, miss, hits)


func status_monster(m: Monster, sc: String, value: int, seconds: float) -> void:
	if m.net_uid != 0 and connected() and not is_host():
		_mob_status.rpc_id(1, m.net_uid, sc, value, seconds)


func take_drop(d: DropItem) -> void:
	if d.puppet and connected() and not is_host():
		_take_drop.rpc_id(1, d.net_uid)


func _host_map_changed() -> void:
	var wm: WorldMap = Game.main.map as WorldMap if Game.main else null
	if wm == null:
		return
	if on_host_map():
		_want_mobs.rpc_id(1)
	elif _mobs_from_host:
		_release_puppets(wm)


func _release_puppets(wm: WorldMap) -> void:
	_clear_puppets()
	_mobs_from_host = false
	wm.spawn_local_monsters()
	Population.spawn_bots(wm)           # this game's own fake players again


func _clear_puppets() -> void:
	for m in puppets.values():
		if is_instance_valid(m):
			(m as Node).queue_free()
	puppets.clear()
	for d in drops.values():
		if is_instance_valid(d) and (d as DropItem).puppet:
			(d as Node).queue_free()
	drops.clear()
	for b in bot_puppets.values():
		if is_instance_valid(b):
			(b as Node).queue_free()
	bot_puppets.clear()


func _make_puppet(e: Dictionary, wm: WorldMap) -> void:
	var uid := int(e.uid)
	if puppets.has(uid) and is_instance_valid(puppets[uid]):
		return
	var m := Monster.new()
	m.puppet = true
	m.net_uid = uid
	m.setup(String(e.id), e.pos, 1.0, wm, false)
	m.position = e.pos
	wm.add_child(m)
	m.puppet_init(int(e.hp), int(e.max_hp), bool(e.alive), float(e.get("yaw", 0.0)))
	puppets[uid] = m


# --- RPCs: host -> guests

@rpc("authority", "call_remote", "reliable")
func _mobs_full(list: Array) -> void:
	var wm: WorldMap = Game.main.map as WorldMap if Game.main else null
	if wm == null or not on_host_map():
		return
	print("[net] the host's monsters: %d (%d puppets here already)" % [list.size(), puppets.size()])
	wm.clear_monsters()
	for n in get_tree().get_nodes_in_group("population"):      # this game's own fake players step aside
		if n is PopBot and not (n is RemotePlayer):
			n.queue_free()
	_mobs_from_host = true
	var keep := {}
	for e in list:                          # (sent twice on arrival at worst: puppets are kept, not remade)
		var uid := int(e.uid)
		keep[uid] = true
		var m = puppets.get(uid)
		if m and is_instance_valid(m):
			(m as Monster).puppet_update(e.pos, float(e.get("yaw", 0.0)), int(e.hp), "")
			if not bool(e.alive) and (m as Monster).is_alive():
				(m as Monster).puppet_die()
		else:
			_make_puppet(e, wm)
	for uid in puppets.keys():
		if not keep.has(uid):
			_mob_remove(uid)


@rpc("authority", "call_remote", "unreliable_ordered")
func _mobs_state(batch: Array) -> void:
	for e in batch:
		var m = puppets.get(int(e[0]))
		if m and is_instance_valid(m):
			(m as Monster).puppet_update(e[1], float(e[2]), int(e[3]), String(e[4]), int(e[5]) if e.size() > 5 else 0)


@rpc("authority", "call_remote", "reliable")
func _mob_spawn(e: Dictionary) -> void:
	var wm: WorldMap = Game.main.map as WorldMap if Game.main else null
	if wm == null or not _mobs_from_host:
		return
	var m = puppets.get(int(e.uid))
	if m and is_instance_valid(m):
		(m as Monster).puppet_spawn(e.pos, int(e.hp))
	else:
		_make_puppet(e, wm)


@rpc("authority", "call_remote", "reliable")
func _mob_die(uid: int) -> void:
	var m = puppets.get(uid)
	if m and is_instance_valid(m):
		(m as Monster).puppet_die()


@rpc("authority", "call_remote", "reliable")
func _mob_remove(uid: int) -> void:
	var m = puppets.get(uid)
	if m and is_instance_valid(m):
		(m as Node).queue_free()
	puppets.erase(uid)


@rpc("authority", "call_remote", "reliable")
func _mob_attack(uid: int) -> void:
	var m = puppets.get(uid)
	if m and is_instance_valid(m) and Game.main and Game.main.player:
		Game.main.player.on_monster_attack(m as Monster)


@rpc("authority", "call_remote", "reliable")
func _kill_credit(uid: int, monster_id: String, nm: String, base: int, job: int, mine: bool) -> void:
	var m = puppets.get(uid)
	var p: Player = Game.main.player if Game.main else null
	if mine and m and is_instance_valid(m) and p:      # the killer's cards: bonus EXP by race, drops, HP / SP on kill
		base = base * (100 + CardFx.exp_bonus(m as Monster)) / 100
		job = job * (100 + CardFx.exp_bonus(m as Monster)) / 100
		CardFx.on_kill(p, m as Monster)
	PlayerData.gain_exp(base, job)
	if mine:
		Account.on_monster_killed()
	Quests.on_kill(monster_id)
	if bool(Settings.get_value("exp_messages")):
		Game.message("%s defeated! +%d base exp, +%d job exp%s" % [nm, base, job, "" if mine else " (party share)"], Game.COLOR_EXP)


@rpc("authority", "call_remote", "reliable")
func _drop_spawn(e: Dictionary) -> void:
	var wm: WorldMap = Game.main.map as WorldMap if Game.main else null
	if wm == null or not _mobs_from_host:
		return
	var uid := int(e.uid)
	if drops.has(uid) and is_instance_valid(drops[uid]):
		return
	var d := DropItem.new()
	d.puppet = true
	d.net_uid = uid
	d.item_id = String(e.id)
	d.amount = int(e.amount)
	d.refine = int(e.refine)
	d.extra = e.get("extra", {})
	wm.add_child(d)
	d.global_position = e.pos
	drops[uid] = d


@rpc("authority", "call_remote", "reliable")
func _drop_taken(uid: int, taker: int) -> void:
	var d = drops.get(uid)
	drops.erase(uid)
	print("[net] drop %d taken by %d (me %d)" % [uid, taker, multiplayer.get_unique_id()])
	if d == null or not is_instance_valid(d):
		return
	var di := d as DropItem
	if taker == multiplayer.get_unique_id():
		PlayerData.add_item(di.item_id, di.amount, true, di.refine, di.extra)
	di.taken = true
	di.queue_free()


# --- RPCs: guests -> host

@rpc("any_peer", "call_remote", "reliable")
func _want_mobs() -> void:
	if multiplayer.is_server():
		var id := multiplayer.get_remote_sender_id()
		if String((peers.get(id, {}) as Dictionary).get("map", "")) == Game.current_map_id:
			_send_mobs_full(id)


@rpc("any_peer", "call_remote", "reliable")
func _hit(uid: int, damage: int, crit: bool, miss: bool, hits: int) -> void:
	if not multiplayer.is_server():
		return
	var m := instance_from_id(uid) as Monster
	var a = avatars.get(multiplayer.get_remote_sender_id())
	if m and is_instance_valid(m) and m.is_inside_tree() and a and is_instance_valid(a):
		m.take_hit(damage, crit, a as Node3D, miss, hits)


@rpc("any_peer", "call_remote", "reliable")
func _mob_status(uid: int, sc: String, value: int, seconds: float) -> void:
	if not multiplayer.is_server():
		return
	var m := instance_from_id(uid) as Monster
	if m and is_instance_valid(m) and m.is_inside_tree():
		m.apply_status(sc, value, seconds)


@rpc("any_peer", "call_remote", "reliable")
func _take_drop(uid: int) -> void:
	if not multiplayer.is_server():
		return
	var d = drops.get(uid)
	if d and is_instance_valid(d) and not (d as DropItem).taken:
		(d as DropItem).take_by(multiplayer.get_remote_sender_id())


# ------------------------------------------------------------------ the host's bots
## The host's fake players (Population, its party's bots) are everyone's on its map: a friend's game
## spawns none of its own there and shows the host's as RemotePlayer bodies (bot_uid), with their
## words; a friend can invite one to their party (the host makes it follow the friend's body).

var bot_puppets := {}                      ## guest: host bot uid -> RemotePlayer
var _bots_known := {}                      ## host: bot uids already announced


func _host_bots() -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("population"):
		if n is PopBot and not (n is RemotePlayer) and (n as Node).is_inside_tree() and not (n as PopBot).ghost:
			out.append(n)
	return out


func _bot_entry(b: PopBot) -> Dictionary:
	return {"uid": b.get_instance_id(), "name": b.display_name, "job": b.job, "level": b.level, "look": b.look,
		"pos": b.global_position, "guild": b.guild_tag}


func on_bot_say(b: PopBot, text: String) -> void:
	if is_host() and not (b is RemotePlayer):
		for id in _peers_here():
			_bot_say.rpc_id(id, b.get_instance_id(), text)


func _make_bot_puppet(e: Dictionary, wm: WorldMap) -> void:
	var uid := int(e.uid)
	if bot_puppets.has(uid) and is_instance_valid(bot_puppets[uid]):
		return
	var r := RemotePlayer.new()
	r.bot_uid = uid
	r.setup(wm, String(e.get("name", "Player")), String(e.get("job", "Novice")), int(e.get("level", 1)), e.get("look", {}), "remote")
	wm.add_child(r)
	r.set_guild(String(e.get("guild", "")))
	r.apply_state(e.pos, 0.0, "Idle", 0.0, 0)
	r.set_party((my_party().get("bots", []) as Array).has(r.display_name))
	bot_puppets[uid] = r


@rpc("authority", "call_remote", "reliable")
func _bots_full(list: Array) -> void:
	var wm: WorldMap = Game.main.map as WorldMap if Game.main else null
	if wm == null or not on_host_map():
		return
	var keep := {}
	for e in list:
		keep[int(e.uid)] = true
		_make_bot_puppet(e, wm)
	for uid in bot_puppets.keys():
		if not keep.has(uid):
			_bot_remove(uid)


@rpc("authority", "call_remote", "reliable")
func _bot_spawn(e: Dictionary) -> void:
	var wm: WorldMap = Game.main.map as WorldMap if Game.main else null
	if wm and _mobs_from_host:
		_make_bot_puppet(e, wm)


@rpc("authority", "call_remote", "reliable")
func _bot_remove(uid: int) -> void:
	var b = bot_puppets.get(uid)
	if b and is_instance_valid(b):
		(b as Node).queue_free()
	bot_puppets.erase(uid)


@rpc("authority", "call_remote", "unreliable_ordered")
func _bots_state(batch: Array) -> void:
	for e in batch:
		var b = bot_puppets.get(int(e[0]))
		if b and is_instance_valid(b):
			(b as RemotePlayer).apply_state(e[1], float(e[2]), String(e[3]), float(e[4]), int(e[5]), float(e[6]))


@rpc("authority", "call_remote", "reliable")
func _bot_say(uid: int, text: String) -> void:
	var b = bot_puppets.get(uid)
	if b and is_instance_valid(b):
		Speech.say(b as Node3D, text, 4.5, false, 2.25 * Game.CHAR_SCALE)


# ------------------------------------------------------------------ parties across players
## One table on every game, kept by the host: leader peer -> {"name", "peers": [ids, the leader
## first], "bots": [names of the host's bots in it], "exp": "each" | "even", "items"}. Anyone
## organizes, invites friends (they answer /accept or /decline) and the host's bots; the party's
## players see each other's HP / SP, share EXP when it is set to Even Share (the kills on the host's
## map, split over the party's players there and its bots), get each other's party buffs and
## heals, and talk in party chat (a line starting with %).

var parties := {}
var auto_accept_party := false             ## tests: say yes to invitations
var _invite_from := 0                      ## the leader who asked this player (pending /accept)


func my_id() -> int:
	return multiplayer.get_unique_id() if connected() else 0


func party_of(peer: int) -> Dictionary:
	for lead in parties:
		if ((parties[lead] as Dictionary).get("peers", []) as Array).has(peer):
			var d: Dictionary = (parties[lead] as Dictionary).duplicate()
			d["leader"] = lead
			return d
	return {}


func my_party() -> Dictionary:
	return party_of(my_id()) if connected() else {}


## The bodies of this player's party friends on this map.
func party_friends_here() -> Array:
	var out: Array = []
	for id in my_party().get("peers", []):
		var a = avatars.get(id)
		if a and is_instance_valid(a):
			out.append(a)
	return out


## Other players in this player's party (anywhere).
func party_friend_count() -> int:
	return maxi(0, (my_party().get("peers", []) as Array).size() - 1)


func _party_players_here(pt: Dictionary) -> Array:
	var out: Array = []
	for id in pt.get("peers", []):
		if id == my_id() or String((peers.get(id, {}) as Dictionary).get("map", "")) == Game.current_map_id:
			out.append(id)
	return out


## Players and bots of this player's party on this map (Even Share's divisor).
func party_headcount_here() -> int:
	var pt := my_party()
	return maxi(1, _party_players_here(pt).size() + (pt.get("bots", []) as Array).size())


func party_even() -> bool:
	return String(my_party().get("exp", "each")) == "even"


func party_cmd(cmd: String, a = null, b = null) -> void:
	if not connected():
		return
	if is_host():
		_party_apply(my_id(), cmd, a, b)
	else:
		_party_cmd.rpc_id(1, cmd, a, b)


func accept_invite(yes: bool) -> String:
	if _invite_from == 0:
		return "Nobody invited you."
	var lead := _invite_from
	_invite_from = 0
	party_cmd("answer", lead, yes)
	return "You joined the party." if yes else "Invitation declined."


func _name_of(peer: int) -> String:
	return PlayerData.char_name if peer == my_id() else String((peers.get(peer, {}) as Dictionary).get("name", "Someone"))


func _tell(peer: int, text: String) -> void:
	if peer == my_id():
		Game.message(text)
	elif peers.has(peer):
		_notice.rpc_id(peer, text)


func _new_party(lead: int, pname: String) -> void:
	parties[lead] = {"name": pname.strip_edges().left(24), "peers": [lead], "bots": [], "exp": "each", "items": "each"}


func _find_bot(pname: String) -> PopBot:
	for b in _host_bots():
		if (b as PopBot).display_name == pname:
			return b
	return null


## The host's side of every party command.
func _party_apply(from: int, cmd: String, a, b) -> void:
	if not is_host():
		return
	var mine := party_of(from)
	match cmd:
		"organize":
			if mine.is_empty() and String(a).strip_edges() != "":
				_new_party(from, String(a))
		"invite":
			var target := int(a)
			if not (peers.has(target) or target == my_id()) or target == from:
				return
			if not party_of(target).is_empty():
				_tell(from, "%s is already in a party." % _name_of(target))
				return
			if mine.is_empty():
				_new_party(from, "%s's Party" % _name_of(from))
				mine = party_of(from)
			if int(mine.leader) != from:
				_tell(from, "Only the party's leader invites.")
				return
			if target == my_id():
				_party_ask(from, _name_of(from), String(mine.name))
			else:
				_party_ask.rpc_id(target, from, _name_of(from), String(mine.name))
		"answer":
			var lead := int(a)
			if not parties.has(lead):
				return
			if bool(b) and mine.is_empty() and (parties[lead].peers as Array).size() < Party.MAX_MEMBERS:
				(parties[lead].peers as Array).append(from)
				for id in parties[lead].peers:
					_tell(id, "%s joined the party '%s'." % [_name_of(from), String(parties[lead].name)])
			else:
				_tell(lead, "%s declined the invitation." % _name_of(from))
		"leave":
			if mine.is_empty():
				return
			var lead2 := int(mine.leader)
			if lead2 == from:                  # the leader leaves: the party is over, its bots go their way
				for bn in (parties[lead2].get("bots", []) as Array).duplicate():
					_release_bot(String(bn))
				for id in parties[lead2].peers:
					if id != from:
						_tell(id, "The party '%s' was disbanded." % String(parties[lead2].name))
				parties.erase(lead2)
			else:
				(parties[lead2].peers as Array).erase(from)
				for id in parties[lead2].peers:
					_tell(id, "%s left the party." % _name_of(from))
		"expel":
			if not mine.is_empty() and int(mine.leader) == from and int(a) != from:
				(parties[from].peers as Array).erase(int(a))
				_tell(int(a), "You were removed from the party '%s'." % String(mine.name))
		"invite_bot":
			var bot := instance_from_id(int(a)) as PopBot
			if bot == null or not is_instance_valid(bot) or bot.in_party or bot is RemotePlayer:
				return
			if mine.is_empty():
				_new_party(from, "%s's Party" % _name_of(from))
				mine = party_of(from)
			if int(mine.leader) != from:
				return
			var lead_body = avatars.get(from)
			bot.leader = lead_body if lead_body and is_instance_valid(lead_body) else null
			bot.party_slot = (parties[from].bots as Array).size()
			bot.join_party()
			(parties[from].bots as Array).append(bot.display_name)
		"expel_bot":
			if not mine.is_empty() and int(mine.leader) == from and (parties[from].bots as Array).has(String(a)):
				_release_bot(String(a))
				(parties[from].bots as Array).erase(String(a))
		"note_bot":                           # the host's own party bots, for everyone's party window
			if from == my_id():
				if mine.is_empty():
					_new_party(from, Party.party_name if Party.party_name != "" else "%s's Party" % PlayerData.char_name)
				var list: Array = parties[from].bots
				if bool(b) and not list.has(String(a)):
					list.append(String(a))
				elif not bool(b):
					list.erase(String(a))
		"set":
			if not mine.is_empty() and int(mine.leader) == from:
				parties[from]["exp"] = String(a)
				parties[from]["items"] = String(b)
	_party_sync.rpc(parties)
	_apply_parties()


func _release_bot(pname: String) -> void:
	var bot := _find_bot(pname)
	if bot and bot.leader != null:
		bot.leader = null
		bot.party_slot = -1
		bot.leave_party()


## The table changed: this game's party name and settings, who wears the party's colour and bars.
func _apply_parties() -> void:
	var mp := my_party()
	if connected():
		if mp.is_empty():
			if Party.party_name != "" and Party.members.is_empty():
				Party.party_name = ""
		else:
			Party.party_name = String(mp.get("name", ""))
			Party.exp_share = String(mp.get("exp", "each"))
			Party.item_share = String(mp.get("items", "each"))
	var mates: Array = mp.get("peers", [])
	for id in avatars:
		if is_instance_valid(avatars[id]):
			(avatars[id] as RemotePlayer).set_party(mates.has(id))
	var bots: Array = mp.get("bots", [])
	for uid in bot_puppets:
		if is_instance_valid(bot_puppets[uid]):
			(bot_puppets[uid] as RemotePlayer).set_party(bots.has((bot_puppets[uid] as RemotePlayer).display_name))
	if Game.main and Game.main.ui and Game.main.ui.party_window:
		Game.main.ui.party_window.refresh()
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _party_cmd(cmd: String, a, b) -> void:
	if multiplayer.is_server():
		_party_apply(multiplayer.get_remote_sender_id(), cmd, a, b)


@rpc("authority", "call_remote", "reliable")
func _party_sync(table: Dictionary) -> void:
	parties = table
	_apply_parties()


@rpc("authority", "call_remote", "reliable")
func _party_ask(lead: int, lead_name: String, pname: String) -> void:
	_invite_from = lead
	if auto_accept_party:
		accept_invite(true)
		return
	Game.message("%s invites you to the party '%s'. Type /accept or /decline." % [lead_name, pname], Game.COLOR_GOOD)


@rpc("authority", "call_remote", "reliable")
func _notice(text: String) -> void:
	Game.message(text)


# ------------------------------------------------------------------ what one game does to another's player

func buff_friend(who: RemotePlayer, sc: String, value: int, seconds: float) -> void:
	if who.peer_id != 0 and connected():
		_buff.rpc_id(who.peer_id, sc, value, seconds)


func heal_friend(who: RemotePlayer, amount: int) -> void:
	if who.peer_id != 0 and connected():
		_heal.rpc_id(who.peer_id, amount)


func revive_friend(who: RemotePlayer) -> void:
	if who.peer_id != 0 and connected():
		_revive.rpc_id(who.peer_id)


func monster_skill_hits(who: RemotePlayer, m: Monster, dmg: int, hits: int, magic: bool) -> void:
	if is_host() and who.peer_id != 0 and peers.has(who.peer_id):
		_mob_skill.rpc_id(who.peer_id, m.get_instance_id(), dmg, hits, magic)


func ailment_friend(who: RemotePlayer, sc: String, chance: int, seconds: float) -> void:
	if is_host() and who.peer_id != 0 and peers.has(who.peer_id):
		_ailment.rpc_id(who.peer_id, sc, chance, seconds)


## A friend's kill dropped something their autoloot takes: straight to their bag.
func loot_to(who: RemotePlayer, id: String, amount: int, refine: int, extra: Dictionary) -> void:
	if is_host() and peers.has(who.peer_id):
		_loot_direct.rpc_id(who.peer_id, id, amount, refine, extra)


## A duel between friends (Duel): the challenge, its answer, every blow, the fall.
func duel_send(who: RemotePlayer, cmd: String, a = null, b = null) -> void:
	if who != null and is_instance_valid(who) and who.peer_id != 0 and connected():
		_duel.rpc_id(who.peer_id, cmd, a, b)


@rpc("any_peer", "call_remote", "reliable")
func _duel(cmd: String, a, b) -> void:
	var from = avatars.get(multiplayer.get_remote_sender_id())
	if from != null and is_instance_valid(from) and Game.main and Game.main.player:
		Duel.from_friend(from as RemotePlayer, cmd, a, b)


@rpc("any_peer", "call_remote", "reliable")
func _buff(sc: String, value: int, seconds: float) -> void:
	if Game.main and Game.main.player and avatars.has(multiplayer.get_remote_sender_id()):
		Game.main.player.add_buff(sc, value, seconds)
		PlayerData.recalc()
		PlayerData.changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _heal(amount: int) -> void:
	if Game.main and Game.main.player and not Game.main.player.dead and avatars.has(multiplayer.get_remote_sender_id()):
		Game.main.player.heal_unit(amount)


@rpc("any_peer", "call_remote", "reliable")
func _revive() -> void:
	var p: Player = Game.main.player if Game.main else null
	if p and p.dead and avatars.has(multiplayer.get_remote_sender_id()):
		p.revive_here()


@rpc("authority", "call_remote", "reliable")
func _mob_skill(uid: int, dmg: int, hits: int, magic: bool) -> void:
	var m = puppets.get(uid)
	if m and is_instance_valid(m) and Game.main and Game.main.player:
		Game.main.player.take_monster_skill(m as Monster, dmg, hits, magic)


@rpc("authority", "call_remote", "reliable")
func _ailment(sc: String, chance: int, seconds: float) -> void:
	if Game.main and Game.main.player:
		Game.main.player.suffer_status(sc, chance, seconds)


@rpc("authority", "call_remote", "reliable")
func _loot_direct(id: String, amount: int, refine: int, extra: Dictionary) -> void:
	if PlayerData.can_carry(id, amount) and PlayerData.add_item(id, amount, true, refine, extra):
		return
	_loot_back.rpc_id(1, id, amount, refine, extra)      # no room: it lies on the ground after all


@rpc("any_peer", "call_remote", "reliable")
func _loot_back(id: String, amount: int, refine: int, extra: Dictionary) -> void:
	var a = avatars.get(multiplayer.get_remote_sender_id())
	if not multiplayer.is_server() or a == null or not is_instance_valid(a) or not GameDB.has_item(id):
		return
	var d := DropItem.new()
	d.item_id = id
	d.amount = amount
	d.refine = refine
	d.extra = extra
	(a as Node3D).get_parent().add_child(d)
	d.global_position = (a as Node3D).global_position


# ------------------------------------------------------------------ what is seen is shared
# Owner 2026-11-10: "bots and friends should display ailments, everything that happens on the same
# screen shall be visually shared among participants". Besides the ailments (bits of the state
# flags above), each game tells the others what it shows of its own: the numbers over its
# character, its bots and its mercenaries, the skill effects they fire, a cast's circle, a level
# gained; the host also every blow a monster takes. Its mercenaries walk on the others' screens;
# pets, carts and falcons come with the profile.

var replaying := false          ## an effect from another game is being shown: not sent on again
var fx_seen := {}               ## how many shared effects of each kind this game has shown (tests)
var comps := {}                 ## "peer:uid" -> RemotePlayer: a friend's mercenary on this map
var _comps_known := {}          ## this game's mercenaries already announced: uid -> true
var _comp_t := 0.0


## How the other games know a body: ["p", peer] a character, ["b", uid] a host's bot, ["m", uid] a
## host's monster, ["c", peer, uid] someone's mercenary. [] when it isn't one they have.
func ref_of(n: Node) -> Array:
	if n == null or not is_instance_valid(n) or not connected():
		return []
	if Game.main and n == Game.main.player:
		return ["p", my_id()]
	if n is RemotePlayer:
		var r := n as RemotePlayer
		if r.comp_uid != 0:
			return ["c", r.owner_peer, r.comp_uid]
		return ["p", r.peer_id] if r.peer_id != 0 else ["b", r.bot_uid]
	if n is Monster:
		var m := n as Monster
		if m.puppet:
			return ["m", m.net_uid]
		return ["m", m.get_instance_id()] if is_host() else []
	if n is PopBot:
		return ["b", n.get_instance_id()] if is_host() else []
	if n is Mercenary:
		return ["c", my_id(), n.get_instance_id()]
	return []


func node_of(ref: Array) -> Node3D:
	if ref.is_empty():
		return null
	var found = null
	match String(ref[0]):
		"p":
			found = (Game.main.player if Game.main else null) if int(ref[1]) == my_id() else avatars.get(int(ref[1]))
		"b":
			found = instance_from_id(int(ref[1])) if is_host() else bot_puppets.get(int(ref[1]))
		"m":
			found = instance_from_id(int(ref[1])) if is_host() else puppets.get(int(ref[1]))
		"c":
			found = instance_from_id(int(ref[2])) if int(ref[1]) == my_id() else comps.get("%d:%d" % [int(ref[1]), int(ref[2])])
	if found == null or not is_instance_valid(found) or not (found is Node3D) or not (found as Node3D).is_inside_tree():
		return null
	return found as Node3D


## This game's own to tell about: its character and mercenaries; the host's bots and monsters.
func _mine(ref: Array) -> bool:
	match String(ref[0]):
		"p":
			return int(ref[1]) == my_id()
		"c":
			return int(ref[1]) == my_id()
	return is_host()


func _anchor(n: Node3D) -> Vector3:
	if n.has_method("number_anchor"):
		return n.number_anchor()
	return n.global_position + Vector3(0, 1.9 * Game.CHAR_SCALE, 0)


## A number or a word shown over one of this game's own (Fx.damage_number calls this).
func share_number(over: Node, text: String, color: Color, big: bool) -> void:
	if replaying or not connected():
		return
	var r := ref_of(over)
	if r.is_empty() or String(r[0]) == "m" or not _mine(r):
		return
	_fx_number.rpc(r, text, color, big)


@rpc("any_peer", "call_remote", "reliable")
func _fx_number(r: Array, text: String, color: Color, big: bool) -> void:
	var n := node_of(r)
	if n == null:
		return
	replaying = true
	Fx.damage_number(n, _anchor(n), text.left(24), color, big)
	replaying = false
	fx_seen["number"] = int(fx_seen.get("number", 0)) + 1


## A skill's effect fired by one of this game's own (SkillFx.play calls this).
func share_skill(id: String, caster: Node3D, target: Node3D, point: Vector3, lv: int) -> void:
	if replaying or not connected():
		return
	var c := ref_of(caster)
	if c.is_empty() or not _mine(c):
		return
	_fx_skill.rpc(c, id, lv, ref_of(target), point)


@rpc("any_peer", "call_remote", "reliable")
func _fx_skill(c: Array, id: String, lv: int, t: Array, point: Vector3) -> void:
	var caster := node_of(c)
	if caster == null or GameDB.skill(id).is_empty():
		return
	replaying = true
	SkillFx.play(id, caster, node_of(t), point, clampi(lv, 1, 100))
	replaying = false
	fx_seen["skill"] = int(fx_seen.get("skill", 0)) + 1


## The magic circle under a caster of this game's own, while the cast lasts.
func share_cast(caster: Node3D, id: String, on: bool) -> void:
	if replaying or not connected():
		return
	var c := ref_of(caster)
	if c.is_empty() or not _mine(c):
		return
	_fx_cast.rpc(c, id, on)


@rpc("any_peer", "call_remote", "reliable")
func _fx_cast(c: Array, id: String, on: bool) -> void:
	var n := node_of(c)
	if n == null:
		return
	if n.has_meta("net_cast"):
		var old = n.get_meta("net_cast")
		if old != null and is_instance_valid(old):
			SkillRecipes.end_cast_circle(old)
		n.remove_meta("net_cast")
	if on and not GameDB.skill(id).is_empty():
		n.set_meta("net_cast", SkillRecipes.cast_circle(n, id))
	fx_seen["cast"] = int(fx_seen.get("cast", 0)) + 1


## This character gained a level: the angel (base) or the job banner over it, on every screen.
func share_event(kind: String) -> void:
	if connected():
		_fx_event.rpc(kind)


@rpc("any_peer", "call_remote", "reliable")
func _fx_event(kind: String) -> void:
	var a = avatars.get(multiplayer.get_remote_sender_id())
	if a == null or not is_instance_valid(a):
		return
	if kind in ["base", "job"]:
		if StrEffect.play("angel" if kind == "base" else "joblvup", a, "levelup.wav" if kind == "base" else "st_job_level_up.wav") == null:
			Fx.sparkle(Game.main.map, (a as Node3D).global_position, Color(1.0, 0.95, 0.5), 1.6)
	elif kind in ["refine_ok", "refine_fail"]:        # the refiner's effect over a friend
		StrEffect.refine(a, kind == "refine_ok")
	fx_seen["event"] = int(fx_seen.get("event", 0)) + 1


## Host: a blow one of its monsters took, for everyone here but the one who dealt it (their game
## showed it as they struck).
func share_mob_hit(m: Monster, attacker: Node3D, damage: int, crit: bool, miss: bool, hits: int) -> void:
	if not is_host() or m.puppet or not connected():
		return
	var dealer := 0
	if attacker != null and is_instance_valid(attacker) and attacker is RemotePlayer:
		dealer = (attacker as RemotePlayer).peer_id if (attacker as RemotePlayer).comp_uid == 0 else (attacker as RemotePlayer).owner_peer
	for id in _peers_here():
		if id != dealer:
			_fx_mob_hit.rpc_id(id, m.get_instance_id(), damage, crit, miss, hits)


@rpc("authority", "call_remote", "reliable")
func _fx_mob_hit(uid: int, damage: int, crit: bool, miss: bool, hits: int) -> void:
	var m = puppets.get(uid)
	if m and is_instance_valid(m):
		(m as Monster).show_hit(damage, crit, miss, hits)
		fx_seen["mob_hit"] = int(fx_seen.get("mob_hit", 0)) + 1


# --- this game's mercenaries on the others' screens

func _own_comps() -> Array:
	var out: Array = []
	if Game.main:
		for m in Game.main.mercenaries:
			if is_instance_valid(m) and (m as Node).is_inside_tree():
				out.append(m)
	return out


func _stream_companions() -> void:
	if peers.is_empty() or _peers_here().is_empty():
		_comps_known.clear()
		return
	var seen := {}
	var batch: Array = []
	for c in _own_comps():
		var m := c as Mercenary
		var uid: int = m.get_instance_id()
		seen[uid] = true
		if not _comps_known.has(uid):
			_comps_known[uid] = true
			_comp_spawn.rpc({"uid": uid, "name": m.display_name, "job": m.class_id, "level": m.level, "look": m.look, "pos": m.global_position})
		var has_anim: bool = m.visual != null and m.visual.anim != null
		batch.append([uid, m.global_position, m.visual.rotation.y if m.visual else 0.0,
			String(m.visual.anim.current_animation) if has_anim else "",
			m.visual.anim.current_animation_position if has_anim and m.visual.anim.current_animation != "" else 0.0,
			(0 if m.is_alive() and m.visible else 2) | (StatusFx.to_mask(m.ailments.keys()) << 8), float(m.hp) / maxf(m.max_hp, 1.0)])
	if not batch.is_empty():
		_comps_state.rpc(batch)
	for uid in _comps_known.keys():
		if not seen.has(uid):
			_comps_known.erase(uid)
			_comp_remove.rpc(uid)


@rpc("any_peer", "call_remote", "reliable")
func _comp_spawn(e: Dictionary) -> void:
	var from := multiplayer.get_remote_sender_id()
	var wm: WorldMap = Game.main.map as WorldMap if Game.main else null
	if wm == null or not avatars.has(from):          # (their owner isn't on this map)
		return
	var key := "%d:%d" % [from, int(e.get("uid", 0))]
	if comps.has(key) and is_instance_valid(comps[key]):
		return
	var r := RemotePlayer.new()
	r.owner_peer = from
	r.comp_uid = int(e.get("uid", 0))
	r.setup(wm, String(e.get("name", "Mercenary")), String(e.get("job", "Novice")), int(e.get("level", 1)), e.get("look", {}), "remote")
	wm.add_child(r)
	r.apply_state(e.get("pos", Vector3.ZERO), 0.0, "Idle", 0.0, 0)
	comps[key] = r


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _comps_state(batch: Array) -> void:
	var from := multiplayer.get_remote_sender_id()
	for e in batch:
		var c = comps.get("%d:%d" % [from, int(e[0])])
		if c and is_instance_valid(c):
			(c as RemotePlayer).apply_state(e[1], float(e[2]), String(e[3]), float(e[4]), int(e[5]), float(e[6]))


@rpc("any_peer", "call_remote", "reliable")
func _comp_remove(uid: int) -> void:
	var key := "%d:%d" % [multiplayer.get_remote_sender_id(), uid]
	if comps.has(key) and is_instance_valid(comps[key]):
		(comps[key] as Node).queue_free()
	comps.erase(key)
