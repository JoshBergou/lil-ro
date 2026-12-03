class_name BankWindow
extends GameWindow
## The Bank (owner 2026-11-11: in the Alt+V menu, where the patch notes were; "Bank zeny shall be
## shared amongst all characters in the same account"): Zeny put by for the whole account
## (Account.bank). Any character deposits from its purse and withdraws into it; they all see the
## same balance.

var _bank: Label
var _purse: Label
var _amount: SpinBox


func _init() -> void:
	super("Bank", Vector2(330, 210))
	_bank = GameWindow.label("")
	_bank.add_theme_font_size_override("font_size", 17)
	body.add_child(_bank)
	_purse = GameWindow.label("")
	body.add_child(_purse)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(GameWindow.label("Amount"))
	_amount = SpinBox.new()
	_amount.min_value = 0
	_amount.max_value = Account.BANK_MAX
	_amount.step = 1
	_amount.custom_minimum_size.x = 170
	row.add_child(_amount)
	body.add_child(row)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 6)
	btns.add_child(GameWindow.button("Deposit", func(): _move(int(_amount.value))))
	btns.add_child(GameWindow.button("Withdraw", func(): _move(-int(_amount.value))))
	body.add_child(btns)
	var all := HBoxContainer.new()
	all.add_theme_constant_override("separation", 6)
	all.add_child(GameWindow.button("Deposit all", func(): _move(PlayerData.zeny)))
	all.add_child(GameWindow.button("Withdraw all", func(): _move(-Account.bank())))
	body.add_child(all)
	body.add_child(GameWindow.label("Shared by every character on this account.", true))


func _ready() -> void:
	PlayerData.changed.connect(func(): if visible: _refresh())


func open() -> void:
	super()
	_refresh()


func _refresh() -> void:
	_bank.text = "In the bank:  %s z" % Hud.commas(Account.bank())
	_purse.text = "On you:  %s z" % Hud.commas(PlayerData.zeny)


## Zeny into the bank (n > 0) or out of it (n < 0).
func _move(n: int) -> void:
	var why := Account.bank_move(n)
	if why != "":
		Game.message(why, Game.COLOR_WARN)
	_amount.value = 0
	_refresh()
