class_name SlashCommands
extends RefCounted
## The classic client "/" commands (typed in chat). GM / server commands stay "@" (Commands).
## Toggles are saved in Settings, so they survive logout like the real client's options.

## /emote -> bubble text (ASCII so every font shows it)
const EMOTES := {
	"!": "!", "?": "?", "ho": "~♪", "lv": "<3", "lv2": "<3 <3", "swt": "^^;", "ic": "(!)", "an": ">:(",
	"ag": "(#`Д´)", "$": "$", "...": "...", "thx": "Thanks!", "wah": "Waaah!", "sry": "Sorry!", "heh": "Heh",
	"kis": ":*", "kis2": ":* :*", "pif": "Pif!", "ok": "OK!", "no1": "No.1!", "hmm": "Hmm...", "sigh": "*sigh*",
	"dum": "-_-", "crwd": "*cries*", "desp": "T_T", "gg": "GG", "fsh": "*blush*", "spin": "@_@",
	"omg": "OMG!", "hum": "~hum~", "yawn": "*yawn*", "go": "Go! Go!", "sob": "*sob*", "panic": "!!!",
	"ene": "*energy*", "rice": "*rice*", "e1": "^_^", "e2": ";)", "e3": ":P", "e4": ":D", "e5": ":O",
}
const RPS := ["rock", "scissors", "paper"]

## command -> [setting key, label] for simple on/off toggles
const TOGGLES := {
	"nc": ["noctrl", "Continuous attack without Ctrl (/nc)"], "noctrl": ["noctrl", "Continuous attack without Ctrl (/nc)"],
	"ns": ["noshift", "Support skills without Shift (/ns)"], "noshift": ["noshift", "Support skills without Shift (/ns)"],
	"bgm": ["bgm_on", "Background music"], "music": ["bgm_on", "Background music"],
	"sound": ["sfx_on", "Sound effects"],
	"effect": ["effects", "Effects"], "mineffect": ["effects", "Effects (minimal mode is the opposite)"],
	"showname": ["show_monster_names", "Monster names"], "notalkmsg": ["show_bubbles", "Chat bubbles"],
	"damage": ["show_damage", "Damage numbers"], "exp": ["exp_messages", "EXP messages"],
	"camera": ["camera_follow", "Camera follows keyboard movement"], "tile": ["tile_cursor", "Tile cursor"],
	"itempop": ["show_item_popups", "Item pick-up popups"], "fps": ["show_fps", "FPS counter"],
	"weather": ["weather", "Weather"],
}


static func run(line: String) -> void:
	var parts := line.substr(1).strip_edges().split(" ", false)
	if parts.is_empty():
		return
	var cmd := String(parts[0]).to_lower()
	var args: Array = Array(parts.slice(1))
	var p: Player = Game.main.player
	if TOGGLES.has(cmd):
		var key: String = TOGGLES[cmd][0]
		var on := not bool(Settings.get_value(key))
		if args.size() > 0 and String(args[0]).to_lower() in ["on", "off"]:
			on = String(args[0]).to_lower() == "on"
		Settings.set_value(key, on)
		say("%s: %s" % [TOGGLES[cmd][1], "On" if on else "Off"])
		return
	if EMOTES.has(cmd):
		Fx.bubble(p, EMOTES[cmd])
		Net.send_chat(EMOTES[cmd], "emote")
		return
	match cmd:
		# playing with friends (owner 2026-11-09): host and share the link, join one, leave
		"host":
			say(Net.host())
			return
		"join":
			say(Net.join(" ".join(args)))
			return
		"leave":
			say(Net.leave())
			return
		"accept":
			say(Net.accept_invite(true))
			return
		"decline":
			say(Net.accept_invite(false))
			return
		"online", "invite":
			Game.main.ui.online.open()
			if Net.link != "":
				DisplayServer.clipboard_set(Net.link)
				say("Invite link copied: " + Net.link)
			return
		"guild":
			say(Guild.create(" ".join(args)))
			return
		"breakguild":
			Guild.disband()
			say("The guild was disbanded.")
			return
		"organize":
			say(Party.organize(" ".join(args)))
			return
		"leave":
			if Party.active():
				Party.leave()
				say("You left the party.")
			return
		"expel":
			Party.expel(" ".join(args))
			say("%s was expelled from the party." % " ".join(args))
			return
		"invite":
			var who := " ".join(args)
			for b in Game.main.get_tree().get_nodes_in_group("population"):
				if b is PopBot and (b as PopBot).display_name.to_lower() == who.to_lower():
					say(Party.invite(b))
					return
			say("%s isn't around." % who)
			return
		"h", "help", "?help", "commands":
			_help()
		"w", "whisper", "pm", "tell":
			BotChat.whisper(" ".join(args))       # (bots on this map or in your party; owner 2026-11-19)
		"where":
			say(Commands._where())
		"mail", "rodex":
			Game.main.ui.mail.open()
		"sit":
			if not p.sitting:
				p._toggle_sit()
		"stand":
			if p.sitting:
				p._toggle_sit()
		"bangbang", "bingbing":
			# turn the character 45 degrees (bangbang clockwise, bingbing counter-clockwise)
			p.visual.rotation.y += deg_to_rad(-45.0 if cmd == "bangbang" else 45.0)
		"rock", "scissors", "paper":
			Fx.bubble(p, cmd.capitalize() + "!")
		"dice":
			Fx.bubble(p, "Dice: %d" % randi_range(1, 6))
		"navi", "navigation":
			NavGuide.command(" ".join(args))
		"savechat":
			var path := "user://chat_%s.txt" % Time.get_datetime_string_from_system().replace(":", "-")
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f:
				f.store_string(Game.main.ui.hud.chat.log.get_parsed_text())
				say("Chat saved to " + ProjectSettings.globalize_path(path))
		"q", "quit", "exit":
			Settings.flush()
			Game.main.get_tree().quit()
		"emotion", "emotions", "emote":
			say("Emotions: /" + " /".join(EMOTES.keys()) + "  ·  /rock /scissors /paper /dice")
		_:
			if Commands.NETWORK_ONLY.has(cmd) or cmd in ["ex", "exall", "in", "inall", "organize", "guild", "hi", "memo", "friend"]:
				say("/%s needs other players; it isn't part of this single-player build." % cmd, Game.COLOR_WARN)
			else:
				say("Unknown command /%s. Type /h for the list (GM commands start with @)." % cmd, Game.COLOR_WARN)


static func say(text: String, color := Color(0.75, 0.95, 0.75)) -> void:
	Game.main.ui.hud.chat.add_line(text, color)


static func _help() -> void:
	say("/where  /sit /stand  /w <name> <message>  /bangbang /bingbing  /navi <name or map x y>  /savechat  /quit")
	say("Toggles (add on/off to force): /nc continuous attack · /ns no-shift support · /bgm · /sound · /effect · /mineffect · /showname · /notalkmsg · /damage · /exp · /camera · /tile · /itempop · /fps")
	say("Emotions: /! /? /ho /lv /swt /ic /an /$ /... /thx /sry /heh /ok /gg /omg ... (/emotion lists all)  ·  GM commands: @help")
