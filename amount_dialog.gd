class_name AmountDialog
extends GameWindow
## "How many?" prompt used when moving or dropping stacks. await ask(...) -> amount (0 = cancelled);
## await ask_text(...) -> a line of text ("" = cancelled: megaphones, the vending search).

signal _done(amount: int)

var _spin: SpinBox
var _label: Label
var _text: LineEdit
var _ok: Button


func _init() -> void:
	super("Amount", Vector2(280, 120))
	_label = GameWindow.label("")
	body.add_child(_label)
	_spin = SpinBox.new()
	_spin.min_value = 1
	_spin.get_line_edit().text_submitted.connect(func(_t): _done.emit(_typed()))
	body.add_child(_spin)
	_text = LineEdit.new()               # ask_text's line (hidden for amounts)
	_text.visible = false
	_text.text_submitted.connect(func(_t): _done.emit(1))
	body.add_child(_text)
	var row := HBoxContainer.new()
	_ok = GameWindow.button("OK", func(): _done.emit(_typed()))
	row.add_child(_ok)
	row.add_child(GameWindow.button("Cancel", func(): _done.emit(0)))
	body.add_child(row)
	closed.connect(func(): _done.emit(0))


## The amount as it stands in the box. A number typed into a SpinBox is only taken when Enter is pressed or the
## box loses the keyboard: clicking OK read the old value, the whole stack (owner 2026-11-29: "drag and dropping
## a specific amount of an item is not working, it's throwing away all of them instead").
func _typed() -> int:
	_spin.apply()
	return int(_spin.value)


func ask(text: String, max_amount: int) -> int:
	if max_amount <= 1:
		return max_amount
	_label.text = text
	_spin.max_value = max_amount
	_spin.value = max_amount
	set_title("Amount")
	_spin.visible = true
	_text.visible = false
	open()
	position = (get_viewport_rect().size - custom_minimum_size) / 2
	_spin.get_line_edit().grab_focus()
	_spin.get_line_edit().select_all()
	var n: int = await _done
	visible = false
	return n


func ask_text(title: String, text: String) -> String:
	set_title(title)
	_label.text = text
	_spin.visible = false
	_text.visible = true
	_text.text = ""
	open()
	position = (get_viewport_rect().size - custom_minimum_size) / 2
	_text.grab_focus()
	var n: int = await _done
	visible = false
	_spin.visible = true
	_text.visible = false
	return _text.text.strip_edges() if n > 0 else ""
