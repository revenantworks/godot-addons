extends GutTest
## Every word the addon shows goes through tr(). A fake translation turns each
## text of translations/rebind_ready.pot into «text»; every word on the screen,
## in a prompt and in the demo must then carry the marks. A word missing from
## the template, or shown without tr(), stays bare and fails.

const POT := "res://addons/rebind_ready/translations/rebind_ready.pot"
const DEMO := "res://addons/rebind_ready/demo/demo.tscn"
const PAD := KeybindDevices.Kind.PAD
const KBM := KeybindDevices.Kind.KEYBOARD_MOUSE
const XBOX := KeybindActions.PadStyle.XBOX
const PLAYSTATION := KeybindActions.PadStyle.PLAYSTATION
const SWITCH := KeybindActions.PadStyle.SWITCH
const TABLE := [
	{"name": "jump", "label": "Jump", "group": "Actions", "defaults": ["joy:-:0", "mouse:-:1"]},
	{"name": "look", "label": "Interact", "group": "Camera", "defaults": ["joy:-:3", "axis-:-:3"]},
]

var _fake: Translation
var _locale_was := ""


## The texts of the template, unescaped.
static func pot_texts() -> Array[String]:
	var out: Array[String] = []
	for line in FileAccess.get_file_as_string(POT).split("\n"):
		if line.begins_with('msgid "') and line != 'msgid ""':
			out.append(line.substr(7, line.length() - 8).replace('\\"', '"').replace("\\\\", "\\"))
	return out


func before_all() -> void:
	_locale_was = TranslationServer.get_locale()
	_fake = Translation.new()
	_fake.locale = "eo"
	for text in pot_texts():
		_fake.add_message(text, "«%s»" % text)
	_fake.add_message("Space", "«Space»")  # a name Godot gives a key, from your own translation
	_fake.add_message("Master", "«Master»")  # a bus name, from your own translation
	TranslationServer.add_translation(_fake)
	TranslationServer.set_locale("eo")


func after_all() -> void:
	TranslationServer.remove_translation(_fake)
	TranslationServer.set_locale(_locale_was)


func before_each() -> void:
	KeybindDevices.reset()
	KeybindDevices.use(KBM, XBOX)
	KeybindActions.pad_style = XBOX


func after_each() -> void:
	await wait_process_frames(1)
	KeybindDevices.reset()
	KeybindActions.pad_style = XBOX
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	InputMap.load_from_project_settings()
	KeybindActions.install()
	for p in ["user://rebind_ready_demo.cfg", "user://rebind_ready_demo.cfg.bak", "user://rebind_ready_demo.cfg.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## Every text a player can see under `root`: labels, buttons, tooltips and the
## items of a picker.
static func shown_words(root: Node) -> Array[String]:
	var out: Array[String] = []
	for c: Control in root.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree():
			continue
		if c is Label or c is Button:
			out.append(c.get("text"))
		out.append(c.tooltip_text)
		if c is OptionButton:
			for i in (c as OptionButton).item_count:
				out.append((c as OptionButton).get_item_text(i))
	return out.filter(func(t: String) -> bool: return t.strip_edges() != "")


func _assert_all_marked(root: Node, when: String) -> void:
	var words := shown_words(root)
	assert_gt(words.size(), 3, "%s: there are words to see" % when)
	for w in words:
		assert_string_contains(w, "«", "%s: '%s' is translated" % [when, w])


func _screen() -> KeybindControls:
	KeybindActions.configure(TABLE)
	KeybindActions.install()
	var s := KeybindControls.new()
	s.save_path = ""
	add_child_autofree(s)
	return s


func test_the_template_has_the_words_of_the_screen() -> void:
	var texts := pot_texts()
	assert_gt(texts.size(), 100)
	for t in ["Controls", "Reset all", "Keep my keys", "Yes, reset all", "Close", "Reset", "Add a binding",
			"Press a key or button...", "%s moved from %s to %s.", KeybindStore.LAST_GOOD_NOTICE, "Left Stick Up"]:
		assert_has(texts, t)


func test_every_word_on_the_screen_changes_with_the_language() -> void:
	var s := _screen()
	await wait_process_frames(2)
	_assert_all_marked(s, "open")
	s.begin_capture("jump", 0)
	assert_string_contains((s.binding_buttons("jump")[0] as Button).text, "«Press a key")
	assert_string_contains(s._status.text, "«Press the new key")
	_assert_all_marked(s, "waiting")
	var y := InputEventJoypadButton.new()
	y.button_index = JOY_BUTTON_Y
	y.pressed = true
	assert_true(s.capture_event(y))
	assert_eq(s._status.text, "««Y» moved from «Interact» to «Jump».»")
	await wait_process_frames(1)
	_assert_all_marked(s, "after a move")
	(s.find_child("ResetAll", true, false) as Button).pressed.emit()
	assert_eq(s._status.text, "«Reset all your controls? This replaces every key you picked.»")
	_assert_all_marked(s, "asking")
	s.reset_all()
	await wait_process_frames(1)
	assert_eq(s._status.text, "«All your controls are back to their defaults.»")
	s.menu_style = KeybindControls.Style.KEYCAPS
	await wait_process_frames(1)
	_assert_all_marked(s, "keycaps")
	for p: KeybindPrompt in s.find_children("*", "KeybindPrompt", true, false):
		var text: String = p.glyph()["text"]
		assert_true(text == "" or text.contains("«"), "the glyph says %s" % text)


func test_what_the_screen_reader_hears_changes_with_the_language() -> void:
	KeybindSettings.set_screen_reader(true)
	var s := _screen()
	await wait_process_frames(1)
	s.speech.route = "accesskit"
	s.begin_capture("jump", 0)
	assert_string_contains(String(s.speech.said.back()["text"]), "«Press the new key")
	s.cancel_capture()
	s.reset_action("jump")
	var said := String(s.speech.said.back()["text"])
	assert_true(said.begins_with("«") and said.ends_with("is back to its default key.»"), said)
	if "accessibility_name" in s:
		var b := s.binding_buttons("jump")[0] as Button
		assert_string_contains(String(b.get("accessibility_name")), "«")
	KeybindSettings.reset()


func test_the_context_headings_change_with_the_language() -> void:
	KeybindActions.configure([
		{"name": "jump", "label": "Jump", "group": "Actions", "defaults": ["joy:-:0"]},
		{"name": "ui_rr_back", "label": "Interact", "context": "menu", "defaults": ["joy:-:1"]},
		{"name": "shot", "label": "Jump", "context": "global", "defaults": ["joy:-:3"]},
	])
	KeybindActions.install()
	var s := KeybindControls.new()
	s.save_path = ""
	add_child_autofree(s)
	await wait_process_frames(2)
	var heads := []
	for c in s.find_children("Context_*", "Label", true, false):
		heads.append((c as Label).text)
	assert_eq(heads, ["«Gameplay»", "«Menu»", "«Everywhere»"])
	_assert_all_marked(s, "contexts")
	for name in ["ui_rr_back", "shot"]:
		if InputMap.has_action(name):
			InputMap.erase_action(name)


func test_a_change_of_language_reaches_an_open_screen() -> void:
	var s := _screen()
	await wait_process_frames(1)
	TranslationServer.set_locale("en")
	await wait_process_frames(2)
	assert_eq((s.find_child("Close", true, false) as Button).text, "Close")
	assert_eq(s._heading.text, "Controls")
	TranslationServer.set_locale("eo")
	await wait_process_frames(2)
	assert_eq((s.find_child("Close", true, false) as Button).text, "«Close»")
	assert_eq(s._heading.text, "«Controls»")
	_assert_all_marked(s, "back")


func test_the_names_of_keys_and_buttons_change_with_the_language() -> void:
	var tokens := ["joy:-:0", "joy:-:4", "joy:-:6", "joy:-:9", "joy:-:11", "joy:-:30", "axis-:-:1",
		"axis+:-:5", "axis+:-:9", "mouse:-:1", "mouse:-:4", "mouse:-:9", "mouse:CS:1",
		"modL:-:%d" % KEY_SHIFT, "key:-:%d" % KEY_KP_ADD, "key:-:%d" % KEY_SPACE]
	for style in [XBOX, PLAYSTATION, SWITCH]:
		KeybindActions.pad_style = style
		for t in tokens:
			assert_string_contains(KeybindActions.label(t), "«", "%s on pad style %d" % [t, style])
	KeybindActions.pad_style = XBOX
	assert_eq(KeybindActions.label("mouse:CS:1"), "«Ctrl+»«Shift+»«Left Mouse»")
	assert_eq(KeybindActions.label("joy:-:30"), "«Button 30»")


func test_the_words_in_the_glyphs_change_with_the_language() -> void:
	assert_eq(KeybindPrompt.glyph_for("joy:-:0", XBOX)["text"], "«A»")
	assert_eq(KeybindPrompt.glyph_for("joy:-:0", XBOX)["accent"], KeybindPrompt.ACCENTS["A"], "A stays green")
	assert_eq(KeybindPrompt.glyph_for("joy:-:0", SWITCH)["text"], "«B»")
	assert_eq(KeybindPrompt.glyph_for("joy:-:9", XBOX)["text"], "«LB»")
	assert_eq(KeybindPrompt.glyph_for("joy:-:7", PLAYSTATION)["text"], "«L3»")
	assert_eq(KeybindPrompt.glyph_for("axis+:-:5", SWITCH)["text"], "«ZR»")
	assert_eq(KeybindPrompt.glyph_for("axis-:-:1", XBOX)["text"], "«L»")
	assert_eq(KeybindPrompt.glyph_for("joy:-:6", PLAYSTATION)["text"], "«Options»")
	assert_eq(KeybindPrompt.glyph_for("key:-:%d" % KEY_SPACE, XBOX)["text"], "«Space»")


func test_the_notices_of_the_save_file_change_with_the_language() -> void:
	var s := _screen()
	for notice in [KeybindStore._UNREADABLE_NOTICE, KeybindStore.LAST_GOOD_NOTICE, KeybindStore.UNFINISHED_NOTICE,
			KeybindStore.OTHER_GAME_NOTICE, KeybindStore.CHANGED_NOTICE, KeybindStore.HELD_NOTICE,
			KeybindStore.NEWER_NOTICE, KeybindControls.SAVE_FAILED_TEXT, KeybindControls.NOT_SAVED_TEXT,
			KeybindControls.SAVED_TEXT]:
		assert_eq(s.shown_text(notice), "«%s»" % notice)


func test_the_gyro_words_change_with_the_language() -> void:
	KeybindGyro.preview = true
	var s := KeybindControls.new()
	s.save_path = ""
	s.show_axes = true
	KeybindActions.configure(TABLE)
	KeybindActions.install()
	add_child_autofree(s)
	await wait_process_frames(2)
	var gyro := s.find_child("axes_gyro", true, false)
	assert_not_null(gyro, "the gyro rows are shown")
	if gyro != null:
		_assert_all_marked(gyro.get_parent(), "gyro")
		(s.axes_control("gyro/calibrate") as Button).pressed.emit()
		assert_string_contains(s._status.text, "«Your gamepad has no motion sensors")
	KeybindGyro.preview = false


func test_every_word_of_the_demo_changes_with_the_language() -> void:
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	add_child_autofree(demo)
	await wait_process_frames(2)
	_assert_all_marked(demo.find_child("Pickers", true, false), "pickers")
	KeybindDevices.use(PAD, SWITCH, 0)
	assert_eq((demo.find_child("Device", true, false) as Label).text, "«Switch pad»")
	KeybindDevices.use(KBM, SWITCH, 0)
	assert_eq((demo.find_child("Device", true, false) as Label).text, "«Keyboard and mouse»")
	assert_string_contains(demo.hint_text(1), "«Move up»: «Left Stick Up»")
	for c: Label in demo.find_child("Prompts", true, false).find_children("*", "Label", true, false):
		assert_string_contains(c.text, "«")


func test_every_word_of_the_settings_menu_changes_with_the_language() -> void:
	KeybindActions.configure(TABLE)
	KeybindActions.install()
	var m := KeybindSettingsMenu.new()
	m.save_path = ""
	add_child_autofree(m)
	await wait_process_frames(2)
	var tabs: TabContainer = m._tabs
	for i in tabs.get_tab_count():
		assert_string_contains(tabs.get_tab_title(i), "«", "tab %d is translated" % i)
	for tab in m.shown_tabs():
		m.open_tab(tab)
		await wait_process_frames(1)
		_assert_all_marked(m, "tab %d" % tab)
	TranslationServer.set_locale("en")
	assert_eq(tabs.get_tab_title(0), "Video")
	TranslationServer.set_locale("eo")
	assert_eq(tabs.get_tab_title(0), "«Video»")
