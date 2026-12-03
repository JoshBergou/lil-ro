extends Node
## `godot --path game -- --uishots`: screenshots of the login and character select screens.
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures/ui"))
	await get_tree().create_timer(1.5).timeout
	await _shot("login")
	Account.login(Account.DEFAULT_USER, Account.DEFAULT_PASS)
	Game.main.show_char_select()
	await get_tree().create_timer(1.5).timeout
	await _shot("char_select")
	var cs: CharSelect = Game.main._screen.get_child(0)
	cs._open_create()
	await get_tree().create_timer(0.8).timeout
	await _shot("char_create")
	get_tree().quit()

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://captures/ui/%s.png" % n))
