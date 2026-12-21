extends GutTest
## Rows a player can read: a changed binding says so to a screen reader, a row
## can carry a description, and a row can be locked (its keys shown, never changed).

const PATH := "user://test_keybind_row_clarity.cfg"

var _screen: KeybindControls


func _rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = [
		{"name": "jump", "group": "Actions", "label": "Jump", "defaults": ["key:-:32"],
			"description": "Jump over gaps and onto ledges."},
		{"name": "interact", "group": "Actions", "label": "Interact", "defaults": ["key:-:69"]},
		{"name": "pause", "group": "Game", "label": "Pause menu", "defaults": ["key:-:4194305"],
			"locked": true},
	]
	return rows


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindActions.presets = {}
	assert_eq(KeybindActions.configure(_rows()), OK)
	KeybindActions.install()
	_clear()


func after_each() -> void:
	if _screen != null:
		await wait_process_frames(1)
		KeybindControls.Saver.stop_trying(PATH)
		_screen = null
	KeybindActions.reserved = []
	KeybindActions.presets = {}
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_clear()


func _clear() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with(PATH.get_file()):
			DirAccess.remove_absolute("user://" + f)


func _open() -> KeybindControls:
	_screen = KeybindControls.new()
	_screen.save_path = PATH
	add_child_autofree(_screen)
	return _screen


func _row(action: String) -> HBoxContainer:
	return _screen.find_child(action, true, false) as HBoxContainer


func _key_button(action: String, slot: int) -> Button:
	return _screen._buttons[action][slot] as Button


# the table

func test_a_row_keeps_its_description_and_lock() -> void:
	assert_eq(KeybindActions.row_of("jump")["description"], "Jump over gaps and onto ledges.")
	assert_true(KeybindActions.is_locked("pause"))
	assert_false(KeybindActions.is_locked("jump"))
	assert_false(KeybindActions.row_of("interact").has("description"))


func test_a_locked_row_must_be_true_or_false() -> void:
	var rows := _rows()
	rows[2]["locked"] = "yes"
	assert_false(KeybindActions.validate(rows).is_empty())


# the rules

func test_a_locked_action_refuses_a_rebind() -> void:
	var done := KeybindStore.rebind(KeybindStore.reset_all(), "pause", 0, "key:-:80")
	assert_false(done["ok"])
	assert_eq(done["reason"], KeybindStore.Refusal.LOCKED)
	assert_ne(KeybindStore.refusal_text(KeybindStore.Refusal.LOCKED), "")


func test_a_locked_actions_key_cannot_be_taken() -> void:
	var done := KeybindStore.rebind(KeybindStore.reset_all(), "jump", 0, "key:-:4194305")
	assert_false(done["ok"])
	assert_eq(done["holder"], "pause")
	assert_eq(done["reason"], KeybindStore.Refusal.LOCKED)


func test_a_locked_action_keeps_its_slots() -> void:
	var keys := KeybindStore.reset_all()
	assert_eq(KeybindStore.remove_slot(keys, "pause", 0)["pause"], ["key:-:4194305"])


func test_a_file_cannot_change_a_locked_action() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", KeybindStore.VERSION)
	cfg.set_value("bindings", "pause", ["key:-:80"])
	cfg.set_value("bindings", "jump", ["key:-:4194305", "key:-:74"])
	var got: Dictionary = KeybindStore.parse(cfg, KeybindActions.actions)["bindings"]
	assert_eq(got["pause"], ["key:-:4194305"])
	assert_eq(got["jump"], ["key:-:74"])


func test_a_share_code_cannot_change_a_locked_action() -> void:
	var keys := KeybindStore.reset_all()
	keys["pause"] = ["key:-:80"]
	var code := KeybindStore.share_code(keys)
	var got := KeybindStore.from_share_code(code)
	assert_true(got["ok"])
	assert_eq(got["bindings"]["pause"], ["key:-:4194305"])


func test_a_preset_cannot_change_a_locked_action() -> void:
	KeybindActions.presets = {"Mine": {"pause": ["key:-:80"], "jump": ["key:-:4194305"]}}
	var got := KeybindActions.preset("Mine")
	assert_eq(got["pause"], ["key:-:4194305"])
	assert_false(KeybindActions.holds(got["jump"], "key:-:4194305"))


# the screen

func test_a_locked_row_shows_its_keys_but_never_changes_them() -> void:
	_open()
	var b := _key_button("pause", 0)
	assert_true(b.disabled)
	assert_eq(_screen._buttons["pause"].size(), 1, "no Add button on a locked row")
	assert_string_contains(String(b.get("accessibility_name")), "locked")
	var label := _row("pause").get_child(0) as Label
	assert_string_contains(label.text, "locked")


func test_removing_from_a_locked_row_changes_nothing() -> void:
	_open()
	_screen.remove_binding("pause", 0)
	assert_eq(_screen.bindings["pause"], ["key:-:4194305"])


func test_a_changed_binding_says_so_to_a_screen_reader() -> void:
	_open()
	assert_false(String(_key_button("interact", 0).get("accessibility_name")).contains("changed"))
	_screen.begin_capture("interact", 0)
	_screen._take("key:-:70")
	assert_eq(_screen.bindings["interact"], ["key:-:70"])
	assert_string_contains(String(_key_button("interact", 0).get("accessibility_name")), "changed")


func test_a_description_is_the_rows_tooltip_and_spoken() -> void:
	_open()
	var label := _row("jump").get_child(0) as Label
	assert_eq(label.tooltip_text, "Jump over gaps and onto ledges.")
	assert_ne(label.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_string_contains(String(_key_button("jump", 0).get("accessibility_description")),
		"Jump over gaps and onto ledges.")


func test_a_row_without_a_description_has_no_tooltip() -> void:
	_open()
	assert_eq((_row("interact").get_child(0) as Label).tooltip_text, "")


func test_map_my_buttons_skips_a_locked_row() -> void:
	var wiz := KeybindWizard.new()
	add_child_autofree(wiz)
	wiz.start(KeybindStore.reset_all())
	assert_eq(wiz.steps(), ["jump", "interact"] as Array[String])
