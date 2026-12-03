class_name PatchNotesWindow
extends GameWindow
## Every update, newest first (owner 2026-10-22: "constantly update patch notes and allow player
## to click and read them all if they want to"). From data/patch_notes.json, the same notes the
## launcher shows; opened from the login screen, the Alt+V menu and Settings > Tools. The login
## button says "new" until the latest update has been read (Settings "patch_notes_seen").

const PATH := "res://data/patch_notes.json"
const GOLD := "#e8c060"

var _text: RichTextLabel

static var _data := {}


func _init() -> void:
	super("Patch Notes", Vector2(640, 520))
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.custom_minimum_size = Vector2(620, 470)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("bold_font_size", 16)
	body.add_child(_text)


func open() -> void:
	super()
	if position == Vector2.ZERO:
		position = ((get_viewport_rect().size - get_combined_minimum_size()) * 0.5).max(Vector2.ZERO)
	_text.text = bbcode()
	_text.scroll_to_line(0)
	Settings.set_value("patch_notes_seen", latest_date())


static func data() -> Dictionary:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_data = d if d is Dictionary else {"notes": []}
	return _data


static func latest_date() -> String:
	var n: Array = data().get("notes", [])
	return String(n[0].date) if n.size() else ""


## True while the newest update hasn't been opened on this computer.
static func unread() -> bool:
	return latest_date() != "" and String(Settings.get_value("patch_notes_seen")) != latest_date()


static func bbcode() -> String:
	var out: PackedStringArray = []
	for e in data().get("notes", []):
		out.append("[color=%s]%s[/color]  [b]%s[/b]" % [GOLD, String(e.date), String(e.title).replace("[", "[lb]")])
		for n in e.get("notes", []):
			out.append("  · " + String(n).replace("[", "[lb]"))
		out.append("")
	return "\n".join(out)


## The one window, under `parent` (the login screen or the in-world UI).
static func open_in(parent: Node) -> PatchNotesWindow:
	var w: PatchNotesWindow = null
	for c in parent.get_children():
		if c is PatchNotesWindow:
			w = c
	if w == null:
		w = PatchNotesWindow.new()
		parent.add_child(w)
	w.open()
	w.move_to_front()
	return w
