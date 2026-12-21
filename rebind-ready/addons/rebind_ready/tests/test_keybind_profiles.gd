extends GutTest
## Profiles and presets: named sets of keys in one save file, the shipped
## one-hand presets, and the picker on the Controls screen.

const PATH := "user://test_keybind_profiles.cfg"
const OLD := ["key:-:70"]
const NEW := ["key:-:71"]

var _screen: KeybindControls


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindActions.presets = {}
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_clear()


func after_each() -> void:
	if _screen != null:
		await wait_process_frames(1)
		KeybindControls.Saver.stop_trying(PATH)
		_screen = null
	KeybindActions.reserved = []
	KeybindActions.presets = {}
	_clear()


func _clear() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with(PATH.get_file()):
			DirAccess.remove_absolute("user://" + f)


func _keys(jump: Array) -> Dictionary:
	var out := KeybindStore.reset_all()
	out["jump"] = jump
	return out


func _text() -> String:
	return FileAccess.get_file_as_string(PATH)


func _write(text: String) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


# --- the version bump --------------------------------------------------------

func test_the_store_is_version_4() -> void:
	# Version 2 added profiles, version 3 combos, version 4 the Nintendo swap.
	assert_eq(KeybindStore.VERSION, 4)
	assert_eq(KeybindStore.save(_keys(NEW), {}, PATH), OK)
	assert_string_contains(_text(), "version=4")


func test_a_version_1_file_keeps_its_keys_and_settings() -> void:
	_write("[meta]\n\nversion=1\n\n[bindings]\n\njump=[\"key:-:71\"]\n\n[settings]\n\nvolume=2\n")
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], NEW, "the keys of version 1 carry over")
	assert_eq(r["settings"], {"volume": 2})
	assert_eq(r["warnings"], [], "nothing to tell the player")
	assert_eq(KeybindStore.active_profile(PATH), KeybindStore.DEFAULT_PROFILE)
	assert_eq(KeybindStore.save(r["bindings"], {}, PATH), OK)
	assert_string_contains(_text(), "version=4", "the next save writes version 4")


func test_migrate_lifts_a_version_1_file() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 1)
	var out := KeybindStore.migrate(1, cfg)
	assert_eq(out, cfg)
	assert_eq(out.get_value("meta", "version"), KeybindStore.VERSION)


# --- profiles ----------------------------------------------------------------

func test_a_new_file_has_one_profile() -> void:
	assert_eq(KeybindStore.profile_names(PATH), ["Default"])
	assert_eq(KeybindStore.active_profile(PATH), "Default")


func test_copy_and_switch_keep_each_profile_its_keys() -> void:
	var b := _keys(OLD)
	assert_eq(KeybindStore.save(b, {}, PATH), OK)
	assert_eq(KeybindStore.copy_profile(b, "Default", "Mine", PATH), OK)
	assert_eq(KeybindStore.profile_names(PATH), ["Default", "Mine"])
	var r := KeybindStore.switch_profile(b, "Mine", PATH)
	assert_eq(r["error"], OK)
	assert_eq(r["bindings"]["jump"], OLD, "a copy starts with the keys it came from")
	assert_eq(KeybindStore.active_profile(PATH), "Mine")
	assert_eq(KeybindStore.save(_keys(NEW), {}, PATH), OK)
	r = KeybindStore.switch_profile(_keys(NEW), "Default", PATH)
	assert_eq(r["bindings"]["jump"], OLD, "Default kept its own keys")
	assert_eq(KeybindStore.load(PATH)["bindings"]["jump"], OLD, "and loads with them")
	r = KeybindStore.switch_profile(r["bindings"], "Mine", PATH)
	assert_eq(r["bindings"]["jump"], NEW, "Mine kept its own keys")


func test_switching_to_an_unknown_profile_changes_nothing() -> void:
	var b := _keys(OLD)
	var r := KeybindStore.switch_profile(b, "Nobody", PATH)
	assert_eq(r["error"], ERR_DOES_NOT_EXIST)
	assert_eq(r["bindings"], b)
	assert_eq(KeybindStore.active_profile(PATH), "Default")


func test_profiles_survive_saves_and_settings() -> void:
	var b := _keys(OLD)
	assert_eq(KeybindStore.copy_profile(b, "Default", "Mine", PATH), OK)
	assert_eq(KeybindStore.save(_keys(NEW), {"volume": 3}, PATH), OK)
	assert_eq(KeybindStore.set_setting("music", 4, PATH), OK)
	assert_eq(KeybindStore.profile_names(PATH), ["Default", "Mine"])
	var r := KeybindStore.load(PATH)
	assert_eq(r["warnings"], [])
	assert_eq(r["settings"], {"volume": 3, "music": 4})


func test_copy_refuses_bad_names() -> void:
	var b := _keys(OLD)
	assert_eq(KeybindStore.copy_profile(b, "Default", "  ", PATH), ERR_INVALID_PARAMETER)
	assert_eq(KeybindStore.copy_profile(b, "Default", "Default", PATH), ERR_ALREADY_EXISTS)
	assert_eq(KeybindStore.copy_profile(b, "Nobody", "Mine", PATH), ERR_DOES_NOT_EXIST)
	assert_eq(KeybindStore.copy_profile(b, "Default", " Mine ", PATH), OK)
	assert_eq(KeybindStore.profile_names(PATH), ["Default", "Mine"], "the name is trimmed")


func test_rename_a_saved_and_the_active_profile() -> void:
	var b := _keys(OLD)
	assert_eq(KeybindStore.copy_profile(b, "Default", "Mine", PATH), OK)
	assert_eq(KeybindStore.rename_profile(b, "Mine", "Travel", PATH), OK)
	assert_eq(KeybindStore.profile_names(PATH), ["Default", "Travel"])
	assert_eq(KeybindStore.rename_profile(b, "Default", "Home", PATH), OK)
	assert_eq(KeybindStore.active_profile(PATH), "Home")
	assert_eq(KeybindStore.profile_names(PATH), ["Home", "Travel"])
	assert_eq(KeybindStore.rename_profile(b, "Home", "Travel", PATH), ERR_ALREADY_EXISTS)
	assert_eq(KeybindStore.rename_profile(b, "Home", "", PATH), ERR_INVALID_PARAMETER)
	assert_eq(KeybindStore.rename_profile(b, "Nobody", "X", PATH), ERR_DOES_NOT_EXIST)


func test_delete_keeps_the_last_profile() -> void:
	var b := _keys(OLD)
	var r := KeybindStore.delete_profile(b, "Default", PATH)
	assert_eq(r["error"], ERR_LOCKED, "the last profile stays")
	assert_eq(KeybindStore.copy_profile(b, "Default", "Mine", PATH), OK)
	r = KeybindStore.switch_profile(b, "Mine", PATH)
	r = KeybindStore.switch_profile(_keys(NEW), "Default", PATH)
	assert_eq(KeybindStore.delete_profile(r["bindings"], "Nobody", PATH)["error"], ERR_DOES_NOT_EXIST)
	r = KeybindStore.delete_profile(r["bindings"], "Default", PATH)
	assert_eq(r["error"], OK)
	assert_eq(KeybindStore.profile_names(PATH), ["Mine"])
	assert_eq(KeybindStore.active_profile(PATH), "Mine", "deleting the one in use moves to another")
	assert_eq(r["bindings"]["jump"], NEW)


func test_a_malformed_profiles_section_counts_as_damage() -> void:
	var b := _keys(OLD)
	assert_eq(KeybindStore.save(b, {}, PATH), OK)
	assert_eq(KeybindStore.copy_profile(b, "Default", "Mine", PATH), OK)
	assert_eq(KeybindStore.save(_keys(NEW), {}, PATH), OK)
	var text := _text()
	var at := text.find("[profiles]")
	assert_true(at >= 0, "the file holds the profiles")
	var end := text.find("\n[", at + 1)
	_write(text.substr(0, at) + "[profiles]\n\nsaved=\"junk\"\n" + (text.substr(end) if end >= 0 else ""))
	var r := KeybindStore.load(PATH)
	assert_eq((r["warnings"] as Array).size(), 1, "the player hears once: %s" % [r["warnings"]])
	assert_eq(r["bindings"]["jump"], OLD, "the last good save comes back")
	assert_true(KeybindStore.profile_names(PATH).has("Default"))


# --- presets -----------------------------------------------------------------

func test_the_shipped_presets() -> void:
	assert_eq(KeybindActions.preset_names(), ["Default", "Left hand", "Right hand", "Left-hand pad", "Right-hand pad", "Southpaw"])
	assert_eq(KeybindActions.preset("Default"), KeybindStore.reset_all())
	assert_eq(KeybindActions.preset("Nobody"), {})


func test_left_hand_keeps_every_key_on_the_left() -> void:
	var p := KeybindActions.preset("Left hand")
	assert_eq(p["move_up"], ["key:-:87", "axis-:-:1"])
	assert_eq(p["move_down"], ["key:-:83", "axis+:-:1"])
	assert_eq(p["move_left"], ["key:-:65", "axis-:-:0"])
	assert_eq(p["move_right"], ["key:-:68", "axis+:-:0"])
	assert_eq(p["jump"], ["key:-:32", "joy:-:0"])
	assert_eq(p["interact"], ["key:-:69", "joy:-:2"])
	assert_eq(p["attack"], ["axis+:-:5", "key:-:81"], "the mouse button gives way to Q")
	assert_eq(p["crouch"], ["key:-:67", "joy:-:1"])
	assert_eq(p["zoom_in"], ["key:-:82"])
	assert_eq(p["zoom_out"], ["key:-:70"])
	assert_eq(p["quick_save"], ["key:-:4194336"])
	assert_eq(p["quick_load"], ["key:-:71"])
	assert_eq(p["pause"], ["key:-:4194305", "joy:-:6"])
	assert_eq(p["fullscreen_toggle"], ["key:-:84"])
	assert_eq(p["debug_overlay"], ["key:-:4194334"])


func test_right_hand_keeps_every_key_on_the_right() -> void:
	var p := KeybindActions.preset("Right hand")
	assert_eq(p["move_up"], ["key:-:4194320", "axis-:-:1"])
	assert_eq(p["move_left"], ["key:-:4194319", "axis-:-:0"])
	assert_eq(p["jump"], ["joy:-:0", "modR:-:4194326"])
	assert_eq(p["interact"], ["joy:-:2", "modR:-:4194325"])
	assert_eq(p["attack"], ["axis+:-:5", "key:-:4194309"])
	assert_eq(p["crouch"], ["joy:-:1", "key:-:4194312"])
	assert_eq(p["zoom_in"], ["key:-:61", "key:S:61", "key:-:4194437"])
	assert_eq(p["zoom_out"], ["key:-:45", "key:-:4194435"])
	assert_eq(p["quick_save"], ["key:-:4194318"])
	assert_eq(p["quick_load"], ["key:-:4194340"])
	assert_eq(p["pause"], ["joy:-:6", "key:-:4194324"])
	assert_eq(p["fullscreen_toggle"], ["key:-:4194342", "key:A:4194309", "key:A:4194310"])
	assert_eq(p["debug_overlay"], ["key:-:4194311"])


func test_a_preset_never_takes_a_reserved_key() -> void:
	KeybindActions.reserved = ["key:-:4194340"]
	var warnings := []
	var p := KeybindActions.preset("Right hand", warnings)
	assert_false(KeybindActions.holds(p["quick_load"], "key:-:4194340"))
	assert_eq((p["quick_load"] as Array).size(), 1, "a spare key instead")
	assert_eq(warnings.size(), 1)
	assert_string_contains(str(warnings), "F9")


func test_a_game_adds_its_own_preset() -> void:
	KeybindActions.presets = {"Speedrun": {"jump": ["key:-:4194309"]}}
	assert_eq(KeybindActions.preset_names(), ["Default", "Left hand", "Right hand", "Left-hand pad", "Right-hand pad", "Southpaw", "Speedrun"])
	var p := KeybindActions.preset("Speedrun")
	assert_eq(p["jump"], ["key:-:4194309"])
	assert_eq(p["move_up"], KeybindActions.defaults_for("move_up"))


func test_copy_a_preset_into_a_profile() -> void:
	var b := _keys(OLD)
	assert_eq(KeybindStore.copy_profile(b, "Left hand", "Lefty", PATH), OK)
	var r := KeybindStore.switch_profile(b, "Lefty", PATH)
	assert_eq(r["bindings"], KeybindActions.preset("Left hand"))


# --- the picker on the Controls screen ---------------------------------------

func _open_screen() -> void:
	_screen = KeybindControls.new()
	_screen.save_path = PATH
	add_child_autofree(_screen)


func test_the_screen_shows_the_profiles() -> void:
	_open_screen()
	var picker := _screen.find_child("Profiles", true, false) as OptionButton
	assert_not_null(picker, "a profile picker")
	assert_eq(picker.get_item_text(picker.selected), "Default")
	assert_eq(_screen.profile_names(), ["Default"])


func test_the_screen_starts_a_profile_from_a_preset_and_switches_back() -> void:
	_open_screen()
	watch_signals(_screen)
	assert_eq(_screen.profile_from_preset("Left hand"), OK)
	assert_eq(KeybindStore.active_profile(PATH), "Left hand")
	assert_eq((_screen.binding_buttons("zoom_in")[0] as Button).text, "R")
	assert_eq(_screen.binding_buttons("zoom_in").size(), 1)
	assert_signal_emitted(_screen, "bindings_changed")
	assert_eq(_screen.profile_switch("Default"), OK)
	assert_eq(_screen.binding_buttons("zoom_in").size(), 4, "Default's keys are back")
	assert_eq(_screen.profile_names(), ["Default", "Left hand"])


func test_the_screen_copies_renames_and_deletes() -> void:
	_open_screen()
	assert_eq(_screen.profile_copy(), OK)
	assert_eq(_screen.profile_names(), ["Default", "Default copy"])
	assert_eq(KeybindStore.active_profile(PATH), "Default copy")
	assert_eq(_screen.profile_rename("Couch"), OK)
	assert_eq(_screen.profile_names(), ["Couch", "Default"])
	assert_eq(_screen.profile_delete(), OK)
	assert_eq(_screen.profile_names(), ["Default"])
	assert_eq(_screen.profile_delete(), ERR_LOCKED, "the last one stays")


func test_save_as_profile_puts_new_keys_in_use_and_keeps_the_old_under_their_name() -> void:
	assert_eq(KeybindStore.save(_keys(OLD), {}, PATH), OK)
	assert_eq(KeybindStore.save_as_profile(_keys(OLD), _keys(NEW), "  ", PATH), ERR_INVALID_PARAMETER, "a blank name")
	assert_eq(KeybindStore.save_as_profile(_keys(OLD), _keys(NEW), "Default", PATH), ERR_ALREADY_EXISTS,
			"a taken name needs replace")
	assert_eq(KeybindStore.save_as_profile(_keys(OLD), _keys(NEW), " Mapped ", PATH), OK)
	assert_eq(KeybindStore.active_profile(PATH), "Mapped", "the new profile is in use")
	assert_eq(KeybindStore.load(PATH, false)["bindings"]["jump"], NEW)
	var back := KeybindStore.switch_profile(_keys(NEW), "Default", PATH)
	assert_eq(back["bindings"]["jump"], OLD, "the old keys wait under their own name")
	assert_eq(KeybindStore.save_as_profile(_keys(OLD), _keys(NEW), "Mapped", PATH), ERR_ALREADY_EXISTS)
	assert_eq(KeybindStore.save_as_profile(_keys(OLD), _keys(NEW), "Mapped", PATH, true), OK, "replace says yes")
	assert_eq(KeybindStore.profile_names(PATH), ["Default", "Mapped"] as Array[String], "replaced, not added")
	assert_eq(KeybindStore.active_profile(PATH), "Mapped")
	assert_eq(KeybindStore.save_as_profile(_keys(NEW), _keys(OLD), "Mapped", PATH, true), OK, "the one in use too")
	assert_eq(KeybindStore.load(PATH, false)["bindings"]["jump"], OLD)
