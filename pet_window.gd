class_name PetWindow
extends GameWindow
## Alt+J: the pet: name, intimacy, hunger; feed, rename, return to egg.

const Ro3Art := preload("res://scripts/ui/ro3_art.gd")

var _face: TextureRect                 ## the pet's portrait (RO3's, or the owner's)
var _info: Label
var _rename: LineEdit


func _init() -> void:
	super("Pet", Vector2(280, 200))
	_face = TextureRect.new()
	_face.custom_minimum_size = Vector2(0, 112)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_face)
	_info = GameWindow.label("", true)
	body.add_child(_info)
	_rename = LineEdit.new()
	_rename.placeholder_text = "New name"
	_rename.text_submitted.connect(func(t):
		if not Pets.pet.is_empty() and t.strip_edges() != "":
			Pets.pet.name = t.strip_edges().left(24)
		refresh())
	body.add_child(_rename)
	var row := HBoxContainer.new()
	row.add_child(GameWindow.button("Feed", func():
		Game.message(Pets.feed())
		refresh()))
	row.add_child(GameWindow.button("Return to egg", func():
		Pets.return_to_egg()
		refresh()))
	body.add_child(row)
	var af := CheckBox.new()
	af.text = "Auto-feed (when hungry)"
	af.button_pressed = Pets.autofeed
	af.toggled.connect(func(on): Pets.autofeed = on)
	body.add_child(af)


func refresh() -> void:
	_face.texture = null if Pets.pet.is_empty() else Ro3Art.monster(String(Pets.pet.mob))
	_face.visible = _face.texture != null
	if Pets.pet.is_empty():
		_info.text = "No pet out. Tame a monster with its taming item, then hatch the egg with a Pet Incubator."
		return
	var h := int(Pets.pet.hunger)
	_info.text = "%s (%s)\nIntimacy: %s\nHunger: %s (%d/100)\nFood: %s%s" % [Pets.pet.name, GameDB.monster(Pets.pet.mob).get("name", Pets.pet.mob),
		Pets.intimacy_text(), "Very hungry" if h <= 10 else ("Hungry" if h <= 25 else ("Neutral" if h <= 75 else "Satisfied")), h,
		GameDB.item_name(String(Pets.db()[Pets.pet.mob].food)), "\nLoyal bonus active" if not Pets.loyal_bonus().is_empty() else ""]


func open() -> void:
	super()
	refresh()


func _process(_d: float) -> void:
	if visible and Engine.get_process_frames() % 30 == 0:
		refresh()
