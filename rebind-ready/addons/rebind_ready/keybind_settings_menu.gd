class_name KeybindSettingsMenu
extends PanelContainer
## A whole settings screen in tabs: Audio (a volume and a mute per bus), Video
## (window mode, window size, vsync, scale, frame cap), Accessibility (text
## size, reduced motion, high contrast, screen reader, language) and Controls (the
## KeybindControls screen). Each change takes effect at once and is saved to the
## same file as the keys. A new window size asks first: Keep saves it, and with
## no answer the old size comes back after keep_seconds. A new UI size asks the
## same way and waits scale_keep_seconds; the screen eases to it.
##
## Every tab is optional: a game that wants only Controls turns the other three
## off, and the tab bar goes away when one tab is left. The window size, high
## contrast and language rows can be turned off one by one. The language row
## shows only when your game loads two languages or more.
##     var menu := KeybindSettingsMenu.new()
##     menu.show_video = false
##     menu.closed.connect(menu.queue_free)
##     add_child(menu)
## The choices live in KeybindSettings; read them at startup (see there).

## Sent after a change of an audio, video or accessibility choice was applied
## and saved.
signal settings_changed
## Sent when the player closes the menu, with its Close button or the one of
## the Controls tab.
signal closed

## The tabs, in the order they stand: Video first.
enum Tab { VIDEO, AUDIO, ACCESSIBILITY, CONTROLS }

const SMALLEST := Vector2(600, 400)

## The save file, shared with the Controls tab.
@export var save_path: String = KeybindStore.DEFAULT_PATH
@export var show_audio: bool = true:
	set(on):
		show_audio = on
		_show_tabs()
@export var show_video: bool = true:
	set(on):
		show_video = on
		_show_tabs()
@export var show_accessibility: bool = true:
	set(on):
		show_accessibility = on
		_show_tabs()
@export var show_controls: bool = true:
	set(on):
		show_controls = on
		_show_tabs()
## Whether Esc closes the menu, as Close does, so a player always has a way out
## whatever key Pause is on. A wait for a key on the Controls tab answers Esc
## first. False: Esc does nothing here.
@export var esc_closes: bool = true
## The window size row of the Video tab.
@export var show_resolution: bool = true:
	set(on):
		show_resolution = on
		_show_rows()
## The high contrast row of the Accessibility tab.
@export var show_high_contrast: bool = true:
	set(on):
		show_high_contrast = on
		_show_rows()
## The subtitle rows of the Accessibility tab: on or off, the size, the box
## behind the words, and a line that shows them. Off until you turn it on,
## because a game without speech has no use for them.
@export var show_subtitles: bool = false:
	set(on):
		show_subtitles = on
		_show_rows()
## The language row of the Accessibility tab; it needs two languages or more.
@export var show_language: bool = true:
	set(on):
		show_language = on
		_show_rows()
## The Controls view picker (KeybindTiers) of the Accessibility tab, and the
## Controls tab's own. Off: every controls setting shows and there is no picker.
@export var show_tiers: bool = true:
	set(on):
		show_tiers = on
		if _controls != null:
			_controls.show_tiers = on
		_show_rows()
## The seconds a new window size waits for Keep before the old one comes back.
@export_range(1, 60) var keep_seconds: int = 10
## The seconds a new UI size waits for Keep before the old one comes back.
@export_range(1, 120) var scale_keep_seconds: int = 30
## The seconds the screen takes to reach a new UI size. 0 changes it at once, and
## so does Reduced motion.
@export_range(0.0, 1.0, 0.05) var scale_ease_seconds: float = 0.25
## On when your game already fits its screens to the window and multiplies that
## fit by KeybindSettings.chosen_scale(), as the demo does. The UI size row then
## starts at the player's own choice (100% until they make one), where it would
## start at the window's scale. Set it before the menu enters the tree.
@export var game_fits_window: bool = false
## The buses the Audio tab shows; empty is every bus of your layout.
@export var buses: PackedStringArray = []
## The words shown for a bus, by bus name ({"Master": "Main volume"}); a bus
## not here shows its name. Both go through your translations.
@export var bus_words: Dictionary = {}
@export var title: String = "Settings"  # i18n

var _tabs: TabContainer
var _heading: Label
var _close: Button
var _own_buttons: Array[Button] = []
var _own_gap: Control
var _controls: KeybindControls
var _base_font_size := 0
## Each label to retext, with its words: [[Label or Button, words], ...].
var _texts: Array = []
var _window_mode: OptionButton
var _fps: OptionButton
var _vsync: CheckButton
var _scale: HSlider
var _text_size: HSlider
var _motion: CheckButton
var _reader: CheckButton
var _contrast: CheckButton
var _resolution: OptionButton
var _language: OptionButton
var _prompts: OptionButton
var _view: OptionButton  # the Controls view, KeybindTiers
var _swap: CheckButton
var _motor: OptionButton  # KeybindMotor's level
var _mash: OptionButton  # KeybindAssist's mash mode
var _repeat: HSlider  # KeybindAssist's repeat window, in milliseconds
var _rumble: HSlider  # KeybindAssist's rumble strength of player 0
var _hold: HSlider  # KeybindPress's hold time, in milliseconds
var _double: HSlider  # KeybindPress's double tap window, in milliseconds
var _fast_menu: CheckButton  # KeybindPress's fast menu holds
var _timed: CheckButton  # KeybindPress's long presses and double taps
var _turbo_rate: HSlider  # KeybindTurbo's rate, in presses a second
var _turbo_box: VBoxContainer  # one mode choice per action KeybindTurbo offers
var _turbo_shown: Array[StringName] = []  # the actions _turbo_box was built for
## The nodes of each row that can be hidden: name, control and filler.
var _rows := {"resolution": [], "contrast": [], "language": [], "view": [], "motor": [], "mash": [], "repeat_filter": [], "rumble": [], "press_timing": [], "turbo": []}
var _keep_box: HBoxContainer
var _keep_question: Label
var _keep: Button
var _revert: Button
## The seconds left before a new window size goes back.
var _keep_left := 0.0
## Whether the near-the-end reminder of the keep question was said.
var _keep_warned := false
## What the menu says to a screen reader: the keep-size question and its last
## seconds (KeybindSpeech). It speaks only while KeybindSettings.screen_reader()
## is on.
var speech: KeybindSpeech
## The settings, the list item and the window size from before the new size.
var _keep_settings := {}
var _kept_item := -1
var _keep_window := Vector2i()
## The window's scale from before the first try, and the UI size last kept.
var _keep_factor := 1.0
var _kept_scale := 1.0
## The UI size on the screen, kept or still waiting for Keep.
var _tried_scale := 1.0
## Whether a window size is among what waits for Keep.
var _size_tried := false
## The row that asked last; the focus goes back to it.
var _keep_from: Control
## A slider under the pointer holds its change until it is let go.
var _scale_dragging := false
## The ease to a new UI size: where it runs from and to, the seconds left, and
## what follows when it arrives.
var _easing := false
var _ease_from := 1.0
var _ease_to := 1.0
var _ease_left := 0.0
var _ease_done := Callable()
## Your own theme, kept so the text size and high contrast build on it.
var _base_theme: Theme
var _volume := {}
var _mute := {}
var _values := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = SMALLEST
	set_process(false)
	if save_path != "":
		var stored: Dictionary = KeybindStore.load(save_path)["settings"]
		KeybindSettings.read_settings(stored)
		KeybindMotor.read_settings(stored)
	_base_theme = theme
	_base_font_size = get_theme_default_font_size()
	if speech == null:
		speech = KeybindSpeech.new()
		add_child(speech, false, Node.INTERNAL_MODE_BACK)
	_build()
	_retext()
	_show_tabs()
	_show_rows()
	_show_motor()
	_apply_theme()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _tabs != null:
		_retext()
	elif what == NOTIFICATION_PREDELETE:
		# A button asked for before the menu entered the tree has no parent yet:
		# a menu dropped unshown takes it along.
		for b in _own_buttons:
			if is_instance_valid(b) and b.get_parent() == null:
				b.free()


func _process(delta: float) -> void:
	_tick_keep(delta)
	_tick_ease(delta)


func _exit_tree() -> void:
	_scale_dragging = false
	_finish_ease()
	if _keep_box != null and _keep_box.visible:
		_revert_size(false, true)


## Godot's own ui_accept has no pad button, so the pad's confirm button (the
## bottom one, A or Cross; the right one under the Nintendo swap) presses the
## menu's button with the focus, as it does on the Controls screen. A project
## that gave ui_accept a pad button keeps its own choice.
func _input(event: InputEvent) -> void:
	# Esc closes the menu as Close does, on every tab and whatever key Pause is
	# on. The Controls tab sees it first: a wait or a question there takes it.
	if esc_closes and is_visible_in_tree() and _close != null and KeybindActions.is_cancel_key(event) \
			and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_close.pressed.emit()
		return
	var pad := event as InputEventJoypadButton
	if pad == null or pad.button_index != KeybindSettings.confirm_button() or not pad.pressed:
		return
	var button := get_viewport().gui_get_focus_owner() as BaseButton
	if button == null or button.disabled or not is_ancestor_of(button) \
			or not button.is_visible_in_tree() or _controls.is_ancestor_of(button):
		return
	for e in InputMap.action_get_events("ui_accept"):
		if e is InputEventJoypadButton:
			return
	get_viewport().set_input_as_handled()
	if button is OptionButton:
		(button as OptionButton).show_popup()
	elif button.toggle_mode:
		button.button_pressed = not button.button_pressed
	else:
		button.pressed.emit()


## The Controls screen inside the Controls tab.
func controls() -> KeybindControls:
	return _controls


## Opens tab `tab` (a Tab) if it is shown.
func open_tab(tab: Tab) -> void:
	if not _tabs.is_tab_hidden(tab):
		_tabs.current_tab = tab


## The tabs the player can open, as Tab values.
func shown_tabs() -> Array[Tab]:
	var out: Array[Tab] = []
	for t: Tab in [Tab.VIDEO, Tab.AUDIO, Tab.ACCESSIBILITY, Tab.CONTROLS]:
		if _tabs != null and not _tabs.is_tab_hidden(t):
			out.append(t)
	return out


## A button of your own on the bottom row: Quit game, Credits, Main menu. Yours
## stand on the left in the order you add them; Close keeps the right corner,
## clear of them. Returns the button, so you connect its `pressed`; what it does
## is yours. Its text goes through your translation, as any Button's does.
func add_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	_own_buttons.append(b)
	if _close != null:
		_place_own(b)
	return b


func _place_own(b: Button) -> void:
	var row := _close.get_parent()
	if _own_gap == null:
		# The room between the game's buttons and Close: a press meant for Close
		# never lands on Quit.
		_own_gap = Control.new()
		_own_gap.name = "OwnGap"
		_own_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_own_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_own_gap)
		row.move_child(_own_gap, _close.get_index())
	row.add_child(b)
	row.move_child(b, _own_gap.get_index())


## Puts the focus on the first control of the open tab, for a pad or the keys.
func grab_first_focus() -> void:
	var page := _tabs.get_current_tab_control()
	for c: Control in page.find_children("*", "Control", true, false):
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree():
			c.grab_focus()
			return


func _build() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	margin.add_child(box)
	_heading = _label(box, title)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_tabs)

	var video := _page("Video")  # the pages in Tab's order; each is filled below
	var audio := _page("Audio", 4)
	var names: Array = KeybindSettings.bus_names()
	if not buses.is_empty():
		names = Array(buses)
	for bus: String in names:
		if AudioServer.get_bus_index(bus) < 0:
			continue
		var name_label := Label.new()
		name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		audio.add_child(name_label)
		_texts.append([name_label, str(bus_words.get(bus, bus))])
		var s := _slider(audio, 0.0, 1.0, 0.05, KeybindSettings.volume(bus))
		s.name = "Volume " + bus
		_volume[bus] = s
		s.value_changed.connect(func(v: float) -> void:
			KeybindSettings.set_volume(bus, v)
			_changed())
		var m := CheckBox.new()
		m.name = "Mute " + bus
		m.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		m.button_pressed = KeybindSettings.is_muted(bus)
		audio.add_child(m)
		_texts.append([m, "Mute"])  # i18n
		_mute[bus] = m
		m.toggled.connect(func(on: bool) -> void:
			KeybindSettings.set_muted(bus, on)
			_changed())

	_label(video, "Window mode")  # i18n
	_window_mode = OptionButton.new()
	_window_mode.name = "Window mode"
	_window_mode.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for i in 3:
		_window_mode.add_item("", i)
	_window_mode.selected = KeybindSettings.window_mode()
	_window_mode.item_selected.connect(func(i: int) -> void:
		KeybindSettings.set_window_mode(i)
		_changed())
	video.add_child(_window_mode)
	video.add_child(Control.new())
	var size_label := _label(video, "Resolution")  # i18n
	_resolution = OptionButton.new()
	_resolution.name = "Resolution"
	_resolution.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for size: Vector2i in KeybindSettings.resolutions():
		_resolution.add_item("")
		_resolution.set_item_metadata(_resolution.item_count - 1, size)
		if size == KeybindSettings.resolution():
			_resolution.selected = _resolution.item_count - 1
	_kept_item = _resolution.selected
	_resolution.item_selected.connect(_try_size)
	video.add_child(_resolution)
	_rows["resolution"] = [size_label, _resolution, _filler(video)]
	_label(video, "Vsync")  # i18n
	_vsync = _toggle(video, "Vsync", KeybindSettings.vsync(), func(on: bool) -> void: KeybindSettings.set_vsync(on))
	_label(video, "UI size")  # i18n
	_scale = _slider(video, KeybindSettings.SCALE_MIN, KeybindSettings.SCALE_MAX, 0.25,
			KeybindSettings.chosen_scale() if game_fits_window else KeybindSettings.scale())
	_scale.name = "Scale"
	_kept_scale = _scale.value
	_tried_scale = _scale.value
	# The screen holds still while the slider is under the pointer: a size that
	# changed mid-drag would move the slider away from it.
	_scale.drag_started.connect(func() -> void: _scale_dragging = true)
	_scale.drag_ended.connect(func(_moved: bool) -> void:
		_scale_dragging = false
		_try_scale(_scale.value))
	_scale.value_changed.connect(func(v: float) -> void:
		if not _scale_dragging:
			_try_scale(v))
	_label(video, "Frame cap")  # i18n
	_fps = OptionButton.new()
	_fps.name = "Frame cap"
	_fps.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var cap := KeybindSettings.max_fps()
	var choices := KeybindSettings.FPS_CHOICES.duplicate()
	if not choices.has(cap):
		choices.append(cap)
	for n: int in choices:
		_fps.add_item("", n)
		if n == cap:
			_fps.selected = _fps.item_count - 1
	_fps.item_selected.connect(func(i: int) -> void:
		KeybindSettings.set_max_fps(_fps.get_item_id(i))
		_changed())
	video.add_child(_fps)
	video.add_child(Control.new())

	var access := _page("Accessibility")
	_label(access, "Text size")  # i18n
	_text_size = _slider(access, KeybindSettings.TEXT_MIN, KeybindSettings.TEXT_MAX, 0.25, KeybindSettings.text_scale())
	_text_size.name = "Text size"
	_text_size.value_changed.connect(func(v: float) -> void:
		KeybindSettings.set_text_scale(v)
		_apply_theme()
		_changed())
	_label(access, "Reduced motion")  # i18n
	_motion = _toggle(access, "Reduced motion", KeybindSettings.reduced_motion(), func(on: bool) -> void: KeybindSettings.set_reduced_motion(on))
	_label(access, "Screen reader")  # i18n
	_reader = _toggle(access, "Screen reader", KeybindSettings.screen_reader(), func(on: bool) -> void: KeybindSettings.set_screen_reader(on))
	var contrast_label := _label(access, "High contrast")  # i18n
	_contrast = _toggle(access, "High contrast", KeybindSettings.high_contrast(), func(on: bool) -> void:
		KeybindSettings.set_high_contrast(on)
		_apply_theme())
	_rows["contrast"] = [contrast_label, _contrast, access.get_child(-1)]
	_build_subtitles(access)
	var view_label := _label(access, "Controls view")  # i18n
	_view = OptionButton.new()
	_view.name = "Controls view"
	_view.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for t: int in KeybindTiers.Tier.values():
		_view.add_item("", t)
	_view.select(_view.get_item_index(KeybindTiers.tier()))
	_view.item_selected.connect(func(i: int) -> void:
		KeybindTiers.set_tier(_view.get_item_id(i))
		_show_rows()
		if _controls != null:
			_controls.refresh_view()
		_changed())
	access.add_child(_view)
	_rows["view"] = [view_label, _view, _filler(access)]
	_label(access, "Button prompts")  # i18n
	_prompts = OptionButton.new()
	_prompts.name = "Button prompts"
	_prompts.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for style: int in KeybindSettings.PromptStyle.values():
		_prompts.add_item("", style)
	_prompts.select(_prompts.get_item_index(KeybindSettings.prompt_style()))
	_prompts.item_selected.connect(func(i: int) -> void:
		KeybindSettings.set_prompt_style(_prompts.get_item_id(i))
		_changed())
	access.add_child(_prompts)
	access.add_child(Control.new())
	var motor_label := _label(access, "Motor assists")  # i18n
	_motor = OptionButton.new()
	_motor.name = "Motor assists"
	_motor.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for level: int in KeybindMotor.Level.values():
		_motor.add_item("", level)
	_motor.item_selected.connect(func(i: int) -> void:
		_pick_motor(_motor.get_item_id(i)))
	access.add_child(_motor)
	_rows["motor"] = [motor_label, _motor, _filler(access)]
	var mash_label := _label(access, "Mash events")  # i18n
	_mash = OptionButton.new()
	_mash.name = "Mash events"
	_mash.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for mode: int in KeybindAssist.Mash.values():
		_mash.add_item("", mode)
	_mash.select(_mash.get_item_index(KeybindAssist.mash()))
	_mash.item_selected.connect(func(i: int) -> void:
		KeybindAssist.set_mash(_mash.get_item_id(i))
		_changed())
	access.add_child(_mash)
	_rows["mash"] = [mash_label, _mash, _filler(access)]
	var repeat_label := _label(access, "Repeat filter")  # i18n
	_repeat = _slider(access, 0, KeybindAssist.REPEAT_MAX, 50, KeybindAssist.repeat_window())
	_repeat.name = "Repeat filter"
	_repeat.set_meta("msec", true)
	_rows["repeat_filter"] = [repeat_label, _repeat, _values[_repeat]]
	_show_value(_repeat)
	_repeat.value_changed.connect(func(v: float) -> void:
		KeybindAssist.set_repeat_window(roundi(v))
		_changed())
	var rumble_label := _label(access, "Rumble")  # i18n
	_rumble = _slider(access, 0.0, 1.0, 0.1, KeybindAssist.rumble_strength())
	_rumble.name = "Rumble"
	_rumble.value_changed.connect(func(v: float) -> void:
		KeybindAssist.set_rumble_strength(v)
		_changed())
	var before_buzz := _filler(access)
	var buzz := _button(access, "Test rumble")  # i18n
	buzz.pressed.connect(func() -> void:
		KeybindAssist.rumble(maxi(KeybindDevices.device, 0), 0.5, 1.0, 0.4))
	_rows["rumble"] = [rumble_label, _rumble, _values[_rumble], before_buzz, buzz, _filler(access)]
	var hold_label := _label(access, "Hold time")  # i18n
	_hold = _slider(access, KeybindPress.HOLD_MIN, KeybindPress.HOLD_MAX, 50, KeybindPress.hold_time())
	_hold.name = "Hold time"
	_hold.set_meta("msec", true)
	_show_value(_hold)
	_hold.value_changed.connect(func(v: float) -> void:
		KeybindPress.set_hold_time(roundi(v))
		_changed())
	var double_label := _label(access, "Double tap window")  # i18n
	_double = _slider(access, KeybindPress.DOUBLE_MIN, KeybindPress.DOUBLE_MAX, 50, KeybindPress.double_window())
	_double.name = "Double tap window"
	_double.set_meta("msec", true)
	_show_value(_double)
	_double.value_changed.connect(func(v: float) -> void:
		KeybindPress.set_double_window(roundi(v))
		_changed())
	var fast_label := _label(access, "Fast menu holds")  # i18n
	_fast_menu = _toggle(access, "Fast menu holds", KeybindPress.fast_menu_holds(), func(on: bool) -> void: KeybindPress.set_fast_menu_holds(on))
	var fast_filler: Control = access.get_child(access.get_child_count() - 1)
	var timed_label := _label(access, "Long presses and double taps")  # i18n
	_timed = _toggle(access, "Long presses and double taps", KeybindPress.timed_presses(), func(on: bool) -> void: KeybindPress.set_timed_presses(on))
	var timed_filler: Control = access.get_child(access.get_child_count() - 1)
	_rows["press_timing"] = [hold_label, _hold, _values[_hold], double_label, _double, _values[_double],
			fast_label, _fast_menu, fast_filler, timed_label, _timed, timed_filler]
	var rate_label := _label(access, "Turbo rate")  # i18n
	_turbo_rate = _slider(access, KeybindTurbo.RATE_MIN, KeybindTurbo.RATE_MAX, 1, KeybindTurbo.rate())
	_turbo_rate.name = "Turbo rate"
	_turbo_rate.set_meta("per_second", true)
	_show_value(_turbo_rate)
	_turbo_rate.value_changed.connect(func(v: float) -> void:
		KeybindTurbo.set_rate(roundi(v))
		_changed())
	var turbo_label := _label(access, "Turbo")  # i18n
	_turbo_box = VBoxContainer.new()
	_turbo_box.name = "Turbo"
	_turbo_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	access.add_child(_turbo_box)
	var turbo_filler := _filler(access)
	_rows["turbo"] = [rate_label, _turbo_rate, _values[_turbo_rate], turbo_label, _turbo_box, turbo_filler]
	_label(access, "Swap confirm and back")  # i18n
	_swap = _toggle(access, "Swap confirm and back", KeybindSettings.swap_confirm(), func(on: bool) -> void: KeybindSettings.set_swap_confirm(on))
	var language_label := _label(access, "Language")  # i18n
	_language = OptionButton.new()
	_language.name = "Language"
	_language.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for locale in KeybindSettings.locales():
		_language.add_item(TranslationServer.get_locale_name(locale))
		_language.set_item_metadata(_language.item_count - 1, locale)
		if locale == KeybindSettings.language():
			_language.selected = _language.item_count - 1
	_language.item_selected.connect(func(i: int) -> void:
		KeybindSettings.set_language(_language.get_item_metadata(i))
		_changed())
	access.add_child(_language)
	_rows["language"] = [language_label, _language, _filler(access)]

	_controls = KeybindControls.new()
	_controls.add_theme_stylebox_override("panel", StyleBoxEmpty.new())  # the tab has a frame already
	_controls.name = "Controls"
	_controls.save_path = save_path
	_controls.show_tiers = show_tiers
	_controls.view_changed.connect(func(_tier: int) -> void: _show_rows())
	_controls.closed.connect(_close_now)
	_tabs.add_child(_controls)

	_keep_box = HBoxContainer.new()
	_keep_box.name = "Keep resolution"
	_keep_box.alignment = BoxContainer.ALIGNMENT_END
	_keep_box.visible = false
	box.add_child(_keep_box)
	_keep_question = Label.new()
	_keep_question.name = "Keep question"
	_keep_question.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_keep_box.add_child(_keep_question)
	_keep = _button(_keep_box, "Keep")  # i18n
	_keep.pressed.connect(_keep_size)
	_revert = _button(_keep_box, "Revert")  # i18n
	_revert.pressed.connect(_revert_size)

	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(bar)
	_close = _button(bar, "Close")  # i18n
	_controls.close_with(_close)  # one Close, not two
	_close.pressed.connect(_close_now)
	for b in _own_buttons:  # asked for before the menu was in the tree
		_place_own(b)


## Close, Esc, or the Controls tab closing: a size that waits goes back at once,
## and one on its way arrives first, so `closed` never sees a size half way.
func _close_now() -> void:
	_scale_dragging = false
	_finish_ease()
	if _keep_box.visible:
		_revert_size(true, true)
	closed.emit()


## A tab page: a grid of name, control and value.
func _page(tab_name: String, columns := 3) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	scroll.add_child(margin)
	margin.add_child(grid)
	return grid


func _label(parent: Node, words: String) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	parent.add_child(l)
	_texts.append([l, words])
	return l


## A button named and worded `words`.
func _button(parent: Node, words: String) -> Button:
	var b := Button.new()
	b.name = words
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	parent.add_child(b)
	_texts.append([b, words])
	return b


## An empty cell that keeps a row of the grid in its columns.
func _filler(parent: Node) -> Control:
	var c := Control.new()
	parent.add_child(c)
	return c


func _slider(parent: Node, low: float, high: float, step: float, now: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = now
	s.custom_minimum_size.x = 200
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(s)
	var shown := Label.new()
	shown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	shown.custom_minimum_size.x = 64
	parent.add_child(shown)
	_values[s] = shown
	s.value_changed.connect(func(_v: float) -> void: _show_value(s))
	return s


func _toggle(parent: Node, node_name: String, now: bool, store: Callable) -> CheckButton:
	var t := CheckButton.new()
	t.name = node_name
	t.button_pressed = now
	t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(t)
	parent.add_child(Control.new())
	t.toggled.connect(func(on: bool) -> void:
		store.call(on)
		_changed())
	return t


## One mode choice per action KeybindTurbo offers, built again when the offer
## changes.
func _build_turbo() -> void:
	var now := KeybindTurbo.offered()
	if now == _turbo_shown and _turbo_box.get_child_count() == now.size():
		for line: Node in _turbo_box.get_children():
			var pick := line.get_child(1) as OptionButton
			pick.select(pick.get_item_index(KeybindTurbo.mode(StringName(pick.get_meta("action")))))
		return
	_turbo_shown = now
	for line: Node in _turbo_box.get_children():
		_turbo_box.remove_child(line)
		line.queue_free()
	for action: StringName in now:
		var line := HBoxContainer.new()
		line.name = String(action).validate_node_name()
		var name_label := Label.new()
		name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		name_label.text = tr(KeybindTurbo.label_of(action))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		var pick := OptionButton.new()
		pick.name = "Mode"
		pick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		pick.set_meta("action", action)
		pick.add_item(tr("Off"), KeybindTurbo.Mode.OFF)
		pick.add_item(tr("While held"), KeybindTurbo.Mode.WHILE_HELD)
		pick.add_item(tr("Auto"), KeybindTurbo.Mode.AUTO)
		pick.select(pick.get_item_index(KeybindTurbo.mode(action)))
		pick.tooltip_text = tr("While held: it repeats as long as you hold the button. Auto: press once to start, press again to stop.")
		pick.item_selected.connect(func(i: int) -> void:
			KeybindTurbo.set_mode(action, pick.get_item_id(i) as KeybindTurbo.Mode)
			_changed())
		line.add_child(pick)
		_turbo_box.add_child(line)


## The mode choice of `action` in the turbo rows, or null when it has none.
func turbo_control(action: StringName) -> OptionButton:
	if _turbo_box == null:
		return null
	for line: Node in _turbo_box.get_children():
		var pick := line.get_child(1) as OptionButton
		if pick != null and StringName(pick.get_meta("action")) == action and not line.is_queued_for_deletion():
			return pick
	return null


func _show_value(s: HSlider) -> void:
	if s.has_meta("per_second"):
		(_values[s] as Label).text = tr("%d a second") % roundi(s.value)
		return
	if s.has_meta("msec"):
		(_values[s] as Label).text = tr("Off") if s.value <= 0.0 else tr("%d ms") % roundi(s.value)
		return
	(_values[s] as Label).text = tr("%d%%") % roundi(s.value * 100.0)


func _retext() -> void:
	_heading.text = tr(title)
	if _turbo_box != null:
		_turbo_shown = []  # the action names and modes are worded again
		_build_turbo()
	for pair: Array in _texts:
		pair[0].text = tr(pair[1])
	for i in [Tab.VIDEO, Tab.AUDIO, Tab.ACCESSIBILITY, Tab.CONTROLS]:
		_tabs.set_tab_title(i, tr(["Video", "Audio", "Accessibility", "Controls"][i]))  # i18n
	var modes := ["Windowed", "Borderless fullscreen", "Exclusive fullscreen"]  # i18n
	for i in modes.size():
		_window_mode.set_item_text(i, tr(modes[i]))
	var styles := ["Auto", "Xbox", "PlayStation", "Switch", "Generic"]  # i18n
	for i in styles.size():
		_prompts.set_item_text(i, tr(styles[i]))
	for t: int in KeybindTiers.Tier.values():
		_view.set_item_text(_view.get_item_index(t), tr(KeybindTiers.NAMES[t]))
	_view.tooltip_text = tr("Basic has what most players need. Moderate adds speed, dead zones, rumble and gyro. Advanced shows everything.")
	var mashes := ["Tap", "Hold", "Auto"]  # i18n
	for i in mashes.size():
		_mash.set_item_text(i, tr(mashes[i]))
	for level: int in KeybindMotor.Level.values():
		_motor.set_item_text(_motor.get_item_index(level), tr(KeybindMotor.NAMES[level]))
	_motor.tooltip_text = tr("For when fast presses, held buttons or fine stick moves are hard. Some and Full make button mashing, holding, dead zones and triggers easier. Off puts them back.")
	_mash.tooltip_text = tr("Tap: press again and again. Hold: just hold the button. Auto: it does it for you.")
	_repeat.tooltip_text = tr("Ignores a second press that comes this soon after the first. Good for shaky hands.")
	_hold.tooltip_text = tr("How long you hold a button before it counts as a long press.")
	_double.tooltip_text = tr("How quickly you press again for it to count as a double tap.")
	_fast_menu.tooltip_text = tr("You only need a short hold in menus, like crafting or buying.")
	_timed.tooltip_text = tr("Off: one normal press does it instead, for buttons that have no other job.")
	_show_value(_hold)
	_show_value(_double)
	_show_value(_repeat)
	for i in _fps.item_count:
		var n := _fps.get_item_id(i)
		_fps.set_item_text(i, tr("No cap") if n == 0 else tr("%d frames a second") % n)
	for i in _resolution.item_count:
		var size: Vector2i = _resolution.get_item_metadata(i)
		_resolution.set_item_text(i, tr("%d x %d") % [size.x, size.y])
	_show_keep_left()
	for s: HSlider in _values:
		_show_value(s)


func _show_tabs() -> void:
	if _tabs == null:
		return
	var want := [show_video, show_audio, show_accessibility, show_controls]  # in Tab's order
	var first := -1
	for i in want.size():
		_tabs.set_tab_hidden(i, not want[i])
		if want[i] and first < 0:
			first = i
	if first >= 0 and _tabs.is_tab_hidden(_tabs.current_tab):
		_tabs.current_tab = first
	_tabs.tabs_visible = want.count(true) > 1
	# Godot 4.5 shows a new TabContainer's open page a frame after it is built.
	# A game that asks for the focus as it adds the menu needs the page now.
	var page := _tabs.get_current_tab_control()
	if first >= 0 and page != null:
		page.show()


func _show_rows() -> void:
	if _resolution == null:
		return
	if not show_resolution and _keep_box.visible and _size_tried:
		_revert_size()
	var many := KeybindSettings.locales().size() > 1
	var want := {"resolution": show_resolution, "contrast": show_high_contrast, "language": show_language and many,
			"subtitles": show_subtitles,
			"view": show_tiers}
	for row: String in ["motor", "mash", "repeat_filter", "rumble", "press_timing"]:
		want[row] = not show_tiers or KeybindTiers.shows(row)
	want["press_timing"] = want["press_timing"] and not KeybindPress.declared_actions().is_empty()
	want["turbo"] = (not show_tiers or KeybindTiers.shows("turbo")) and not KeybindTurbo.offered().is_empty()
	_build_turbo()
	_view.select(_view.get_item_index(KeybindTiers.tier()))
	for row: String in want:
		for c: Control in _rows[row]:
			c.visible = want[row] and (c.name != "Subtitle sample" or KeybindSettings.subtitles())


## The three subtitle choices and a line that wears them.
func _build_subtitles(access: Node) -> void:
	var sample := Label.new()
	sample.name = "Subtitle sample"
	sample.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	sample.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sample.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sample.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var restyle := func() -> void:
		KeybindSettings.style_subtitle(sample, _base_font_size)
		sample.visible = show_subtitles and KeybindSettings.subtitles()
	var on_label := _label(access, "Subtitles")  # i18n
	var on := _toggle(access, "Subtitles", KeybindSettings.subtitles(), func(now: bool) -> void:
		KeybindSettings.set_subtitles(now)
		restyle.call())
	var on_filler: Control = access.get_child(-1)
	var size_label := _label(access, "Subtitle size")  # i18n
	var size := _slider(access, KeybindSettings.SUBTITLE_MIN, KeybindSettings.SUBTITLE_MAX, 0.25, KeybindSettings.subtitle_scale())
	size.name = "Subtitle size"
	size.value_changed.connect(func(v: float) -> void:
		KeybindSettings.set_subtitle_scale(v)
		restyle.call()
		_changed())
	var back_label := _label(access, "Subtitle background")  # i18n
	var back := _slider(access, 0.0, 1.0, 0.1, KeybindSettings.subtitle_background())
	back.name = "Subtitle background"
	back.value_changed.connect(func(v: float) -> void:
		KeybindSettings.set_subtitle_background(v)
		restyle.call()
		_changed())
	var before := _filler(access)
	access.add_child(sample)
	_texts.append([sample, "This is what a subtitle looks like."])  # i18n
	_show_value(size)
	_show_value(back)
	_rows["subtitles"] = [on_label, on, on_filler, size_label, size, _values[size], back_label, back, _values[back],
			before, sample, _filler(access)]
	restyle.call()


## High contrast's ink: near-white, not pure white, which blurs on black for a
## reader with astigmatism; 17:1 on its black ground (WCAG 1.4.6 asks 7:1).
const CONTRAST_INK := Color("#EEECEB")
## High contrast's focus ring and ticks: yellow, 19:1 on black (WCAG 1.4.11 asks 3:1).
const CONTRAST_FOCUS := Color.YELLOW


## The text size and high contrast reach every word of the menu, the Controls
## tab too. Both build on your own theme.
func _apply_theme() -> void:
	var t := access_theme(_base_theme, _base_font_size)
	theme = t
	_heading.add_theme_font_size_override("font_size", roundi(t.default_font_size * 1.375))


## Your theme `base` (or none) with the player's text size and, when it is on,
## high contrast: white words on black, yellow focus rings and ticks. One call
## gives any screen of yours the menu's access look, a Controls screen of its
## own too. `base_font_size` is the size the text size scales.
static func access_theme(base: Theme, base_font_size: int) -> Theme:
	var t: Theme = base.duplicate() if base != null else Theme.new()
	t.default_font_size = roundi(base_font_size * KeybindSettings.text_scale())
	if KeybindSettings.high_contrast():
		for type in ["Label", "Button", "CheckButton", "CheckBox", "OptionButton", "TabBar"]:
			for color in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
				t.set_color(color, type, CONTRAST_INK)
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color.BLACK
		panel.border_color = CONTRAST_INK
		panel.set_border_width_all(2)
		panel.set_content_margin_all(8)
		t.set_stylebox("panel", "PanelContainer", panel)
		t.set_stylebox("panel", "TabContainer", panel)
		# White words need a dark box on every look, the light one too.
		var box := StyleBoxFlat.new()
		box.bg_color = Color.BLACK
		box.border_color = CONTRAST_INK
		box.set_border_width_all(1)
		box.set_content_margin_all(6)
		var lit := box.duplicate() as StyleBoxFlat
		lit.bg_color = Color(0.09, 0.09, 0.09)
		lit.border_width_bottom = 4
		for type in ["Button", "OptionButton", "KeybindKey"]:
			t.set_stylebox("normal", type, box)
			t.set_stylebox("hover", type, lit)
			t.set_stylebox("pressed", type, lit)
		t.set_stylebox("normal", "LineEdit", box)
		for type in ["CheckBox", "CheckButton"]:
			t.set_icon("unchecked", type, _square(Color.BLACK))
			t.set_icon("checked", type, _square(CONTRAST_FOCUS))
		for color in ["font_color", "font_placeholder_color", "caret_color", "clear_button_color"]:
			t.set_color(color, "LineEdit", CONTRAST_INK)
		t.set_stylebox("tab_selected", "TabContainer", lit)
		for part in ["tab_unselected", "tab_hovered"]:
			t.set_stylebox(part, "TabContainer", box)
		for color in ["font_selected_color", "font_unselected_color", "font_hovered_color"]:
			t.set_color(color, "TabContainer", CONTRAST_INK)
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = CONTRAST_FOCUS
		ring.set_border_width_all(3)
		ring.set_expand_margin_all(2)
		for type in ["Button", "CheckButton", "CheckBox", "OptionButton", "HSlider", "TabBar"]:
			t.set_stylebox("focus", type, ring)
	return t


## A tick box of high contrast: a white edge around `inside`.
static func _square(inside: Color) -> Texture2D:
	var image := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	image.fill(CONTRAST_INK)
	image.fill_rect(Rect2i(2, 2, 14, 14), Color.BLACK)
	image.fill_rect(Rect2i(4, 4, 10, 10), inside)
	return ImageTexture.create_from_image(image)


## A new window size from the list: it shows at once and waits for Keep.
func _try_size(item: int) -> void:
	_finish_ease()
	_begin_keep(_resolution)
	_size_tried = true
	KeybindSettings.set_resolution(_resolution.get_item_metadata(item))
	KeybindSettings.apply()
	_wait_for_keep(float(keep_seconds))
	_keep.grab_focus()
	speech.announce(_keep_question.text, true)


## A new UI size from the slider: the screen eases to it and it waits for Keep,
## as a new window size does. The slider keeps the focus, so a player can go on
## stepping; each step starts the wait again.
func _try_scale(v: float) -> void:
	if is_equal_approx(v, _tried_scale) or not is_inside_tree():
		return
	_finish_ease()
	var asked := _keep_box.visible
	_begin_keep(_scale)
	var root := get_tree().root
	var before := root.content_scale_factor
	_tried_scale = v
	_show_scale(v)  # a game that fits its own screens does so now, so `after` is where it ends
	var after := root.content_scale_factor
	if _moves() and after > 0.0 and not is_equal_approx(before, after):
		_ease_scale(v * before / after, v)
	_wait_for_keep(float(scale_keep_seconds))
	if not asked:
		speech.announce(_keep_question.text, true)


## What is on the screen before the first try, so Revert has it to go back to.
func _begin_keep(from: Control) -> void:
	_keep_from = from
	if _keep_box.visible:
		return
	_keep_settings = KeybindSettings.settings()
	_keep_window = get_tree().root.size
	_keep_factor = get_tree().root.content_scale_factor


## Starts the wait. A window size and a UI size that wait together share the
## question and the longer wait of the two.
func _wait_for_keep(seconds: float) -> void:
	_keep_left = maxf(seconds, _keep_left) if _keep_box.visible else seconds
	_keep_warned = _keep_left <= 3.0
	_keep_box.visible = true
	_show_keep_left()
	_tick()


## The menu runs each frame only while it counts down or eases.
func _tick() -> void:
	set_process(_easing or (_keep_box != null and _keep_box.visible))


func _moves() -> bool:
	return scale_ease_seconds > 0.0 and not KeybindSettings.reduced_motion()


## Puts a UI size on the screen, as KeybindSettings.apply() does, and nothing else.
func _show_scale(v: float) -> void:
	KeybindSettings.set_scale(v)
	var root := get_tree().root if is_inside_tree() else null
	if root != null:
		root.content_scale_factor = KeybindSettings.chosen_scale()


## Eases the UI size from one value to another; `done` runs when it arrives.
func _ease_scale(from: float, to: float, done := Callable()) -> void:
	_easing = true
	_ease_from = from
	_ease_to = to
	_ease_left = scale_ease_seconds
	_ease_done = done
	_show_scale(from)
	_tick()


func _tick_ease(delta: float) -> void:
	if not _easing:
		return
	_ease_left -= delta
	if _ease_left <= 0.0:
		_finish_ease()
		return
	var gone := 1.0 - _ease_left / scale_ease_seconds
	_show_scale(lerpf(_ease_from, _ease_to, 1.0 - pow(1.0 - gone, 3.0)))  # fast first, then settling


## Ends an ease where it was going, now.
func _finish_ease() -> void:
	if not _easing:
		return
	_easing = false
	_ease_left = 0.0
	_show_scale(_ease_to)
	var done := _ease_done
	_ease_done = Callable()
	if done.is_valid():
		done.call()
	_tick()


## Counts down the wait for Keep; at zero the old size comes back. The wait
## holds while the slider is under the pointer.
func _tick_keep(delta: float) -> void:
	if not _keep_box.visible or _scale_dragging:
		return
	_keep_left -= delta
	if _keep_left <= 0.0:
		_revert_size()
	else:
		_show_keep_left()
		if not _keep_warned and ceili(_keep_left) <= 3:
			_keep_warned = true
			speech.announce(_keep_question.text)


func _show_keep_left() -> void:
	_keep_question.text = tr("Keep this size? It changes back in %d seconds.") % ceili(_keep_left)


func _keep_size() -> void:
	_finish_ease()
	_kept_item = _resolution.selected
	_kept_scale = _tried_scale
	_end_keep()
	_changed()


## Brings back what was on the screen before the first try. A tried UI size eases
## back as it came, unless `at_once` (the menu is closing), Reduced motion, or a
## window size goes back with it (the old window never showed the tried size).
func _revert_size(focus := true, at_once := false) -> void:
	_finish_ease()
	var root := get_tree().root if is_inside_tree() else null
	var tried := _tried_scale
	var with_window := _size_tried
	var shown := root.content_scale_factor if root != null else _keep_factor
	var all := _without_tries(KeybindSettings.settings())
	KeybindSettings.reset()
	KeybindSettings.read_settings(all)
	KeybindSettings.apply()
	# Only a tried window size is taken back: a window the player dragged to a new
	# size while a UI size waited stays as they left it.
	if with_window and root != null and DisplayServer.get_name() != "headless" \
			and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED \
			and root.size != _keep_window:
		root.size = _keep_window
		root.move_to_center()
	_resolution.select(_kept_item)
	_scale.set_value_no_signal(_kept_scale)
	_show_value(_scale)
	_tried_scale = _kept_scale
	_end_keep(focus)
	if root == null:
		return
	if not at_once and not with_window and _moves() and shown > 0.0 and not is_equal_approx(tried, _kept_scale) \
			and not is_equal_approx(shown, _keep_factor):
		# The tried size stays in the settings only for as long as the way back takes.
		_ease_scale(tried, tried * _keep_factor / shown, _put_kept_scale_back)
	else:
		_put_kept_scale_back()


## The UI size from before the try, and nothing else: a choice made on another
## row while the screen eased back stays.
func _put_kept_scale_back() -> void:
	var all := _kept(KeybindSettings.settings(), ["video/scale"])
	KeybindSettings.reset()
	KeybindSettings.read_settings(all)
	var root := get_tree().root if is_inside_tree() else null
	if root != null and not is_equal_approx(root.content_scale_factor, _keep_factor):
		root.content_scale_factor = _keep_factor


## `all` with a size that still waits for Keep taken out, so a change on another
## row never saves it and Revert takes back nothing else.
func _without_tries(all: Dictionary) -> Dictionary:
	return _kept(all, ["video/resolution", "video/scale"]) if _keep_box.visible else all


## `all` with these settings as they were before the first try.
func _kept(all: Dictionary, names: Array) -> Dictionary:
	for rest: String in names:
		var key := KeybindSettings.KEY + rest
		if _keep_settings.has(key):
			all[key] = _keep_settings[key]
		else:
			all.erase(key)
	return all


## Hides the question. The focus goes back to the row that asked when the
## question had it, or nothing did; a player who moved on is left where they are.
func _end_keep(focus := true) -> void:
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var loose := focused == null or _keep_box.is_ancestor_of(focused)
	_keep_box.visible = false
	_size_tried = false
	_tick()
	if not (focus and loose):
		return
	if _keep_from != null and _keep_from.is_visible_in_tree():
		_keep_from.grab_focus()
	elif focused != null and _tabs != null and is_visible_in_tree():
		# The row the size came from is on another tab now: a pad or the keys
		# keep a place to stand, the open tab's first control.
		grab_first_focus()


func _changed() -> void:
	_finish_ease()  # a size on its way is never what gets saved
	KeybindSettings.apply()
	if save_path != "":
		var all := _without_tries(KeybindSettings.settings())
		all.merge(KeybindAssist.settings())
		all.merge(KeybindPress.settings())
		all.merge(KeybindTurbo.settings())
		all.merge(KeybindMotor.settings())
		KeybindStore.write_settings(all, save_path)
	_show_motor()
	settings_changed.emit()


## A motor assist level: every setting it holds applies at once, the rows that
## show them move to the new values, and all of it is saved.
func _pick_motor(level: int) -> void:
	var all := KeybindMotor.apply(level, _controls)
	if save_path != "":
		KeybindStore.write_settings(all, save_path)
	_mash.select(_mash.get_item_index(KeybindAssist.mash()))
	_repeat.set_value_no_signal(KeybindAssist.repeat_window())
	_show_value(_repeat)
	_rumble.set_value_no_signal(KeybindAssist.rumble_strength())
	_show_value(_rumble)
	_hold.set_value_no_signal(KeybindPress.hold_time())
	_show_value(_hold)
	_double.set_value_no_signal(KeybindPress.double_window())
	_show_value(_double)
	_fast_menu.set_pressed_no_signal(KeybindPress.fast_menu_holds())
	_timed.set_pressed_no_signal(KeybindPress.timed_presses())
	_changed()


## The motor picker shows the level whose settings hold now, and none when the
## player has changed one of them by hand since.
func _show_motor() -> void:
	if _motor != null:
		_motor.select(_motor.get_item_index(KeybindMotor.current()))
