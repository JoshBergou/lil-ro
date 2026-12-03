class_name GameMenu
extends GameWindow
## Esc menu: settings, the Game Database, playing online, back to character select, log out, or
## quit (progress is saved first). The map tools are in Settings > Tools.

func _init() -> void:
	super("Menu", Vector2(260, 280))
	for pair in [["Resume", func(): close()],
			["Settings", func():
				close()
				Game.main.ui.settings.open()],
			# (owner 2026-11-11: "the map customizer option shall stay inside settings, while database
			# tool shall be in esc along with settings and character selection")
			["Game Database", func():
				close()
				SettingsPages.open_game_db_in(get_parent())],
			["Play Online", func():
				close()
				Game.main.ui.online.open()],
			["Character Select", func():
				close()
				Game.main.leave_world("char_select")],
			["Log Out", func():
				close()
				Game.main.leave_world("login")],
			["Exit Game", func():
				Game.save_game()
				Settings.flush()
				Game.main.get_tree().quit()]]:
		var b := GameWindow.button(pair[0], pair[1])
		b.custom_minimum_size = Vector2(220, 34)
		body.add_child(b)


func open() -> void:
	super()
	position = (get_viewport_rect().size - custom_minimum_size) / 2
