class_name KeybindLetters
extends PanelContainer
## Letters on the screen for a text box, so a player with only a pad can type.
## KeybindControls opens it by itself for its own boxes. For a box of your own:
##
##     var letters := KeybindLetters.new()
##     add_child(letters)
##     letters.open(my_line_edit)
##
## Every letter goes into the box at once, and the box's text_changed goes out as
## if it was typed. It binds nothing. Its keys are Buttons; while it is open the
## pad's confirm button presses the one with the focus and its back button closes it.

## The player picked Done: `field` holds the text.
signal done(field: LineEdit)
## The letters went away without Done; what was typed stays in `field`.
signal closed(field: LineEdit)

## How many keys a row of letters has.
const COLUMNS := 10
const GAP := 6

const _WORDS: Array[String] = ["Space", "Delete", "Done"]  # i18n

## The box the letters go to while this is open.
var field: LineEdit = null
var _keys: VBoxContainer


func _init() -> void:
	name = "Letters"
	visible = false


func _ready() -> void:
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, GAP)
	add_child(margin)
	_keys = lay_out("Letter", type_text, erase, finish)
	margin.add_child(_keys)
	for word in _WORDS:
		_button(word).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _keys != null:
		for word in _WORDS:
			_button(word).text = tr(word)


## Godot's own ui_accept has no pad button, so without this a pad could reach every
## letter and press none. A project that gave it one keeps its own choice.
func _input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if not is_open() or pad == null or not pad.pressed:
		return
	if KeybindSettings.is_pad_back(event) and not event.is_action("ui_accept"):
		get_viewport().set_input_as_handled()
		KeybindDevices.feed(event)
		close()
		return
	var button := get_viewport().gui_get_focus_owner() as Button
	if pad.button_index != KeybindSettings.confirm_button() or button == null or not is_ancestor_of(button):
		return
	for e in InputMap.action_get_events("ui_accept"):
		if e is InputEventJoypadButton:
			return
	get_viewport().set_input_as_handled()
	if not KeybindAssist.filtered(event):  # a shake
		KeybindDevices.feed(event)
		button.pressed.emit()


func _button(called: String) -> Button:
	return _keys.find_child("Letter" + called, true, false) as Button


## The keys in rows: the letters and digits, all as wide as each other, then Space,
## Delete and Done. Each Button is named `prefix` and what it says.
static func lay_out(prefix: String, type: Callable, erase_one: Callable, done_typing: Callable) -> VBoxContainer:
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", GAP)
	var row: HBoxContainer
	for i in KeybindWizard.LETTERS.length():
		if i % COLUMNS == 0:
			row = _row(all)
		var ch := KeybindWizard.LETTERS[i]
		_key(row, prefix + ch, ch, type.bind(ch))
	_key(row, prefix + "Space", TranslationServer.translate("Space"), type.bind(" ")).size_flags_stretch_ratio = 1.5
	_key(row, prefix + "Delete", TranslationServer.translate("Delete"), erase_one).size_flags_stretch_ratio = 1.5
	_key(row, prefix + "Done", TranslationServer.translate("Done"), done_typing).size_flags_stretch_ratio = 1.5
	return all


static func _row(all: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	all.add_child(row)
	return row


static func _key(row: HBoxContainer, called: String, text: String, does: Callable) -> Button:
	var b := Button.new()
	b.name = called
	b.text = text
	b.custom_minimum_size = Vector2(40, 40)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(does)
	row.add_child(b)
	return b


## Shows the letters for `for_field` and puts the focus on the first one.
func open(for_field: LineEdit) -> void:
	field = for_field
	show()
	_button(KeybindWizard.LETTERS[0]).grab_focus()


func is_open() -> bool:
	return field != null


func type_text(text: String) -> void:
	if field == null or (field.max_length > 0 and field.text.length() + text.length() > field.max_length):
		return
	_put(field.text + text)


func erase() -> void:
	if field != null:
		_put(field.text.left(-1) if field.text != "" else "")


func _put(text: String) -> void:
	if text == field.text:
		return
	field.text = text
	field.caret_column = text.length()
	field.text_changed.emit(text)  # a text set by code says nothing by itself


func finish() -> void:
	_leave(done)


func close() -> void:
	_leave(closed)


func _leave(say: Signal) -> void:
	if field == null:
		return
	var was := field
	field = null
	hide()
	say.emit(was)
