class_name KeybindFirstRun
extends Control
## The first-run setup: one screen a game shows at its first start, before the
## first menu, with the four choices a player most often needs before playing.
## A preset (keep the keys, or any of KeybindActions.preset_names()), the
## button prompts (KeybindSettings.PromptStyle), the text size, and whether "Map
## my buttons" (KeybindWizard) opens next. Done applies the choices and saves
## them with the keys; Skip changes nothing. Either way the save file remembers
## that the screen was shown (DONE_KEY), so show_once() shows it one time only,
## and open() shows it again from your own menu.
##
##     var setup := KeybindFirstRun.show_once(self)
##     if setup != null:
##         setup.finished.connect(func(map_buttons: bool) -> void: start_the_game())
##
## A pad's confirm and back buttons work it (KeybindSettings.confirm_button);
## back is Skip. Each choice is also a method (pick_preset(), pick_prompt_style(),
## pick_text_scale(), set_map_buttons(), done(), skip()), for a screen of your
## own.

## The player pressed Done (true when "Map my buttons" opens next) or Skip
## (false).
signal finished(map_buttons: bool)

const TITLE := "Set up your controls"  # i18n
## The setting of the save file that says the screen was shown.
const DONE_KEY := "first_run/done"
## The first preset choice: the keys stay as they are.
const KEEP_KEYS := "Keep my keys"  # i18n
const STYLE_NAMES := ["Auto", "Xbox", "PlayStation", "Switch", "Generic"]  # i18n
## The text sizes offered, inside KeybindSettings.TEXT_MIN and TEXT_MAX.
const TEXT_SIZES: Array[float] = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]

## The save file the choices go to. "" applies them and saves nothing.
@export var save_path: String = KeybindStore.DEFAULT_PATH
## Whether Done with "Map my buttons" ticked opens a KeybindWizard beside this
## screen (in its parent). Off: your own code opens it on `finished`.
@export var open_wizard: bool = true
## Whether the screen frees itself once it is done.
@export var close_on_finish: bool = true

## The keys as they stand; Done puts the preset's keys here.
var bindings: Dictionary = {}
## The picked preset; "" keeps the keys.
var preset_name: String = ""
var prompt_style: int = KeybindSettings.PromptStyle.AUTO
var text_scale: float = 1.0
var map_buttons: bool = false
## What the preset could not keep, one line each, after Done.
var warnings: Array = []
## The "Map my buttons" screen Done opened, or null.
var wizard: KeybindWizard
var speech: KeybindSpeech

var _title: Label
var _labels: Array[Label] = []
var _presets: OptionButton
var _styles: OptionButton
var _sizes: OptionButton
var _map: CheckBox
var _done: Button
var _skip: Button
var _sized := false  # `theme` is the one _apply_size made
var _box: VBoxContainer
var _base_theme: Theme  # your own, kept under the text size


## Whether the save file at `path` says the screen was shown.
static func seen(path: String = KeybindStore.DEFAULT_PATH) -> bool:
	return bool(KeybindStore.get_setting(DONE_KEY, false, path))


## Opens the screen in `parent` unless it was shown before; returns it, or null.
## `current` is the keys in use; {} reads them from the save file.
static func show_once(parent: Node, current: Dictionary = {},
		path: String = KeybindStore.DEFAULT_PATH) -> KeybindFirstRun:
	if seen(path):
		return null
	return open(parent, current, path)


## Opens the screen in `parent`, shown before or not (a "Setup" button of your
## own menu calls this).
static func open(parent: Node, current: Dictionary = {},
		path: String = KeybindStore.DEFAULT_PATH) -> KeybindFirstRun:
	var screen := KeybindFirstRun.new()
	screen.save_path = path
	parent.add_child(screen)
	if current.is_empty() and path != "":
		current = KeybindStore.load(path)["bindings"]
	screen.start(current)
	return screen


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	margin.add_child(_box)
	_title = Label.new()
	_title.name = "Title"
	_title.add_theme_font_size_override("font_size", 24)
	_box.add_child(_title)
	_presets = _choice("Controls preset")  # i18n
	_presets.item_selected.connect(func(i: int) -> void:
		pick_preset(_preset_choices()[i]))
	_styles = _choice("Button prompts")  # i18n
	_styles.item_selected.connect(func(i: int) -> void: pick_prompt_style(_styles.get_item_id(i)))
	_sizes = _choice("Text size")  # i18n
	_sizes.item_selected.connect(func(i: int) -> void: pick_text_scale(TEXT_SIZES[i]))
	_map = CheckBox.new()
	_map.name = "Map my buttons"
	_map.toggled.connect(func(on: bool) -> void: set_map_buttons(on))
	_box.add_child(_map)
	var bar := HBoxContainer.new()
	bar.name = "Choices"
	bar.add_theme_constant_override("separation", 8)
	_box.add_child(bar)
	_done = Button.new()
	_done.name = "Done"
	_done.custom_minimum_size = Vector2(80, 36)
	_done.pressed.connect(func() -> void: done())
	bar.add_child(_done)
	_skip = Button.new()
	_skip.name = "Skip"
	_skip.custom_minimum_size = Vector2(80, 36)
	_skip.pressed.connect(func() -> void: skip())
	bar.add_child(_skip)
	speech = KeybindSpeech.new()
	add_child(speech)
	_retext()


func _choice(words: String) -> OptionButton:
	var row := HBoxContainer.new()
	row.name = words + " row"
	_box.add_child(row)
	var label := Label.new()
	label.set_meta("words", words)
	label.custom_minimum_size.x = 200
	row.add_child(label)
	_labels.append(label)
	var pick := OptionButton.new()
	pick.name = words
	pick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	row.add_child(pick)
	return pick


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _title != null:
		_retext()


## Shows the screen with the keys in use, every choice at its present value.
func start(current: Dictionary) -> void:
	bindings = current.duplicate(true)
	preset_name = ""
	prompt_style = KeybindSettings.prompt_style()
	text_scale = KeybindSettings.text_scale()
	map_buttons = false
	warnings.clear()
	_retext()
	if not _sized:
		_base_theme = theme
	_apply_size()
	visible = true
	_presets.grab_focus.call_deferred()
	_say(tr(TITLE))


## Picks a preset by name; "" or a name KeybindActions does not know keeps the keys.
func pick_preset(name: String) -> void:
	preset_name = name if KeybindActions.preset_names().has(name) else ""
	_presets.select(_preset_choices().find(preset_name))


## Picks the button prompts, a KeybindSettings.PromptStyle; one out of range is AUTO.
func pick_prompt_style(style: int) -> void:
	prompt_style = style if KeybindSettings.PromptStyle.values().has(style) else KeybindSettings.PromptStyle.AUTO
	_styles.select(_styles.get_item_index(prompt_style))


## Picks the text size, pulled into KeybindSettings.TEXT_MIN and TEXT_MAX. The
## screen shows it at once.
func pick_text_scale(value: float) -> void:
	text_scale = clampf(value, KeybindSettings.TEXT_MIN, KeybindSettings.TEXT_MAX)
	_sizes.select(_nearest_size(text_scale))
	_apply_size()


## Whether "Map my buttons" opens after Done.
func set_map_buttons(on: bool) -> void:
	map_buttons = on
	_map.set_pressed_no_signal(on)


## Applies every choice, saves it with the keys and the shown mark, and emits
## `finished`. Returns KeybindStore.save()'s error (OK when save_path is "").
func done() -> Error:
	warnings.clear()
	if preset_name != "":
		var keys := KeybindActions.preset(preset_name, warnings)
		if not keys.is_empty():
			bindings = keys
			KeybindStore.apply(bindings)
	KeybindSettings.set_prompt_style(prompt_style)
	KeybindSettings.set_text_scale(text_scale)
	var err := OK
	if save_path != "":
		var values := KeybindSettings.settings()
		values[DONE_KEY] = true
		err = KeybindStore.save(bindings, values, save_path)
	if map_buttons and open_wizard:
		_open_wizard()
	_finish(map_buttons)
	return err


## Changes nothing but the shown mark, and emits `finished` with false.
func skip() -> Error:
	var err := OK
	if save_path != "":
		err = KeybindStore.set_setting(DONE_KEY, true, save_path)
	_finish(false)
	return err


func _finish(map_next: bool) -> void:
	finished.emit(map_next)
	if close_on_finish:
		queue_free()
	else:
		visible = false


func _open_wizard() -> void:
	var parent := get_parent()
	if parent == null:
		return
	wizard = KeybindWizard.new()
	wizard.save_path = save_path
	wizard.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var opened := wizard
	opened.finished.connect(func(_saved: bool) -> void: opened.queue_free())
	parent.add_child(opened)
	opened.start(bindings)


func _input(event: InputEvent) -> void:
	if not visible or not is_inside_tree():
		return
	if KeybindSettings.is_pad_back(event) or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		skip()


func _preset_choices() -> Array[String]:
	var out: Array[String] = [""]
	out.append_array(KeybindActions.preset_names())
	return out


func _nearest_size(value: float) -> int:
	var best := 0
	for i in TEXT_SIZES.size():
		if absf(TEXT_SIZES[i] - value) < absf(TEXT_SIZES[best] - value):
			best = i
	return best


func _apply_size() -> void:
	var t := (_base_theme.duplicate() as Theme if _base_theme != null else Theme.new())
	t.default_font_size = roundi(ThemeDB.fallback_font_size * text_scale)
	theme = t
	_sized = true


func _retext() -> void:
	_title.text = tr(TITLE)
	for label in _labels:
		label.text = tr(String(label.get_meta("words")))
	_presets.clear()
	for name in _preset_choices():
		_presets.add_item(tr(KEEP_KEYS) if name == "" else tr(name))
	_presets.select(_preset_choices().find(preset_name))
	_styles.clear()
	for style: int in KeybindSettings.PromptStyle.values():
		_styles.add_item(tr(STYLE_NAMES[style]), style)
	_styles.select(_styles.get_item_index(prompt_style))
	_sizes.clear()
	for size in TEXT_SIZES:
		_sizes.add_item("%d%%" % roundi(size * 100.0))
	_sizes.select(_nearest_size(text_scale))
	_map.text = tr(KeybindWizard.TITLE)
	_map.set_pressed_no_signal(map_buttons)
	_done.text = tr("Done")  # i18n
	_skip.text = tr("Skip")  # i18n


func _say(text: String) -> void:
	if speech != null and speech.is_inside_tree():
		speech.announce(text)
