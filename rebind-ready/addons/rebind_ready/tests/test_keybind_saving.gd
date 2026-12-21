extends GutTest
## What happens to the player's keys when the file is damaged, held by another
## program, edited by hand or from another version. Every cut and every flipped
## bit of a whole file, and a real Windows lock, are in check.py; these are the
## single cases, each with the sentence a player sees.

const PATH := "user://test_keybind_saving.cfg"
const OLD := ["key:-:70"]
const NEW := ["key:-:71"]


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_clear()


func after_each() -> void:
	KeybindAtomicFile.held_seam = Callable()
	KeybindAtomicFile.rename_seam = Callable()
	_stable()
	_clear()


func _clear() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with(PATH.get_file()):
			if FileAccess.get_read_only_attribute("user://" + f):
				FileAccess.set_read_only_attribute("user://" + f, false)
			DirAccess.remove_absolute("user://" + f)


func _keys(jump: Array) -> Dictionary:
	var out := KeybindStore.reset_all()
	out["jump"] = jump
	return out


func _text() -> String:
	return FileAccess.get_file_as_string(PATH)


func _write(text: String, path: String = PATH) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _warned(r: Dictionary, part: String) -> void:
	assert_eq((r["warnings"] as Array).size(), 1, "one sentence for the player: %s" % [r["warnings"]])
	assert_string_contains(str(r["warnings"]), part)


## Two saves, so the file holds NEW and the last good save holds OLD.
func _two_saves() -> void:
	assert_eq(KeybindStore.save(_keys(OLD), {"volume": 1}, PATH), OK)
	assert_eq(KeybindStore.save(_keys(NEW), {"volume": 2}, PATH), OK)


# --- a damaged file ----------------------------------------------------------

func test_a_damaged_file_loads_the_last_good_keys_and_says_so() -> void:
	_two_saves()
	_write("[meta]\n\nversion=1\n\n[bindings]\n\njump=[\"key:-")
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], OLD, "the last good save, not the defaults")
	assert_eq(r["settings"].get("volume"), 1, "its settings too")
	_warned(r, "last good")
	assert_true(FileAccess.file_exists(PATH + ".bad"), "the damaged file is kept to look at")
	var again := KeybindStore.load(PATH)
	assert_eq(again["bindings"]["jump"], OLD, "the next start reads them as well")
	_warned(again, "latest change may be missing")
	assert_string_contains(KeybindStore.take_notice(PATH), "last good", "a player reads it")
	var after := KeybindStore.load(PATH)
	assert_eq(after["warnings"], [], "and then it is gone")
	assert_eq(after["bindings"]["jump"], OLD)
	assert_eq(after["settings"].get("volume"), 1)
	assert_engine_error_count(1, "the engine names the damaged line once")


func test_damage_without_a_last_good_save_is_said_until_a_player_read_it() -> void:
	_write("[meta]\n\nversion=\"x\"\n")
	_warned(KeybindStore.load(PATH), "back to the defaults")
	_warned(KeybindStore.load(PATH), "back to the defaults")
	assert_eq(KeybindStore.save(_keys(NEW), {}, PATH), OK)
	_warned(KeybindStore.load(PATH), "back to the defaults")
	assert_string_contains(KeybindStore.take_notice(PATH), "back to the defaults")
	var after := KeybindStore.load(PATH)
	assert_eq(after["warnings"], [])
	assert_eq(after["bindings"]["jump"], NEW, "the keys stay")


func test_the_player_is_told_of_a_save_that_was_cut_short() -> void:
	_two_saves()
	_write("[meta]\n\nchecksum=\"1", PATH + ".tmp")
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], NEW, "the whole file counts")
	_warned(r, "t finish. Have a quick look")
	_warned(KeybindStore.load(PATH), "t finish. Have a quick look")
	KeybindStore.take_notice(PATH)
	assert_eq(KeybindStore.load(PATH)["warnings"], [])
	assert_engine_error_count(1, "the engine names the cut line once")


func test_a_whole_save_that_never_got_its_name_is_used_and_told() -> void:
	_two_saves()
	var newest := _text().replace("key:-:71", "key:-:72")
	DirAccess.remove_absolute(PATH + ".bak")
	assert_eq(KeybindStore.save(_keys(["key:-:72"]), {}, PATH + "2"), OK)
	newest = FileAccess.get_file_as_string(PATH + "2")
	_write(newest, PATH + ".tmp")
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], ["key:-:72"], "the player's last change")
	_warned(r, "t finish. Have a quick look")
	assert_eq(KeybindStore.load(PATH)["bindings"]["jump"], ["key:-:72"], "it is in the file now")


func test_a_refused_save_is_told_at_the_next_start() -> void:
	_two_saves()
	KeybindStore.load(PATH)
	KeybindAtomicFile.held_seam = func(p: String) -> bool: return p == PATH
	assert_eq(KeybindStore.save(_keys(OLD), {}, PATH), ERR_BUSY)
	KeybindAtomicFile.held_seam = Callable()
	_warned(KeybindStore.load(PATH), "t finish. Have a quick look")


func test_a_refused_save_that_worked_later_is_not_told() -> void:
	_two_saves()
	KeybindStore.load(PATH)
	KeybindAtomicFile.held_seam = func(p: String) -> bool: return p == PATH
	assert_eq(KeybindStore.save(_keys(OLD), {}, PATH), ERR_BUSY)
	KeybindAtomicFile.held_seam = Callable()
	assert_eq(KeybindStore.save(_keys(OLD), {}, PATH), OK)
	var r := KeybindStore.load(PATH)
	assert_eq(r["warnings"], [])
	assert_eq(r["bindings"]["jump"], OLD)


func test_a_repair_that_was_cut_short_is_finished_at_the_next_start() -> void:
	_two_saves()
	_write("[meta]\n\nversion=\"x\"\n")
	KeybindStore.load(PATH)
	DirAccess.remove_absolute(PATH + ".bak")
	DirAccess.rename_absolute(PATH, PATH + ".new")
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], OLD)
	_warned(r, "last good")
	assert_false(FileAccess.file_exists(PATH + ".new"))


## What a second copy of the game would write, without this one knowing.
func _other_game_saves(jump: Array, settings: Dictionary) -> void:
	assert_eq(KeybindStore.save(_keys(jump), settings, PATH + "2"), OK)
	_write(FileAccess.get_file_as_string(PATH + "2"))


func test_a_save_over_the_keys_of_another_copy_of_the_game_is_told() -> void:
	_two_saves()
	KeybindStore.load(PATH)
	_other_game_saves(["key:-:74"], {})
	assert_eq(KeybindStore.save(_keys(["key:-:75"]), {}, PATH), OK)
	assert_string_contains(KeybindStore.last_notice(PATH), "Another copy of the game", "at once")
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], ["key:-:75"], "the last one to save wins")
	_warned(r, "Another copy of the game")
	KeybindStore.take_notice(PATH)
	assert_eq(KeybindStore.save(_keys(["key:-:76"]), {}, PATH), OK)
	assert_eq(KeybindStore.last_notice(PATH), "", "its own saves are not another game's")


func test_another_copy_of_the_game_that_changed_no_key_is_not_told() -> void:
	_two_saves()
	KeybindStore.load(PATH)
	_other_game_saves(NEW, {"volume": 3})
	assert_eq(KeybindStore.save(_keys(OLD), {}, PATH), OK)
	assert_eq(KeybindStore.last_notice(PATH), "")
	_other_game_saves(["key:-:75"], {})
	assert_eq(KeybindStore.save(_keys(["key:-:75"]), {}, PATH), OK)
	assert_eq(KeybindStore.last_notice(PATH), "", "both want the same keys")


func test_a_file_cut_at_the_end_of_a_line_is_noticed() -> void:
	assert_eq(KeybindStore.save(_keys(NEW), {"volume": 2}, PATH), OK)
	var whole := _text()
	_write(whole.substr(0, whole.find("[bindings]")))
	_warned(KeybindStore.load(PATH), "t read your saved keys")


func test_one_changed_digit_is_noticed() -> void:
	assert_eq(KeybindStore.save(_keys(NEW), {}, PATH), OK)
	_write(_text().replace("key:-:71", "key:-:79"))
	_warned(KeybindStore.load(PATH), "changed")


func test_a_missing_file_with_a_last_good_save_loads_it() -> void:
	_two_saves()
	DirAccess.remove_absolute(PATH)
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], OLD)
	_warned(r, "last good")


func test_three_damaged_files_are_all_kept() -> void:
	for n in 3:
		_write("[meta]\n\nversion=\"%d\"\n" % n)
		KeybindStore.load(PATH)
	for n in 3:
		var name: String = PATH + [".bad", ".bad2", ".bad3"][n]
		assert_true(FileAccess.file_exists(name), name)
		assert_string_contains(FileAccess.get_file_as_string(name), "version=\"%d\"" % n)


# --- other versions ----------------------------------------------------------

func test_a_file_from_a_newer_version_stays_and_is_never_overwritten() -> void:
	var newer := "[meta]\n\nversion=5\n\n[bindings]\n\njump=[\"gesture:-:3\"]\n"
	_write(newer)
	_warned(KeybindStore.load(PATH), "newer version")
	assert_ne(KeybindStore.save(_keys(NEW), {}, PATH), OK, "a save is refused")
	assert_ne(KeybindStore.set_setting("volume", 3, PATH), OK, "a setting too")
	assert_eq(_text(), newer, "the file is untouched")
	assert_false(FileAccess.file_exists(PATH + ".bad"), "and is not called damaged")


func test_a_newer_file_with_another_checksum_stays_as_it_is() -> void:
	var newer := "[meta]\n\nchecksum=\"crc32:deadbeef\"\nversion=5\n\n[bindings]\n\njump=[\"key:-:71\"]\n\n[end]\n\nwhole=true\n"
	for with_backup in [false, true]:
		if with_backup:
			_two_saves()
		_write(newer)
		var r := KeybindStore.load(PATH)
		_warned(r, "newer version")
		assert_eq(r["bindings"]["jump"], OLD if with_backup else KeybindActions.defaults_for("jump"))
		assert_eq(KeybindStore.save(_keys(["key:-:72"]), {}, PATH), ERR_FILE_UNRECOGNIZED)
		assert_eq(KeybindStore.set_setting("volume", 3, PATH), ERR_FILE_UNRECOGNIZED)
		KeybindStore.take_notice(PATH)
		assert_eq(_text(), newer, "not one byte changed")
		assert_false(FileAccess.file_exists(PATH + ".bad"), "and it is not called damaged")
		_clear()


func test_one_wrong_digit_in_the_version_is_damage_and_no_newer_file() -> void:
	# Every digit but VERSION's own (3): below, older, newer.
	for digit in ["0", "1", "2", "5", "9"]:
		_two_saves()
		_write(_text().replace("\nversion=%d\n" % KeybindStore.VERSION, "\nversion=%s\n" % digit))
		var r := KeybindStore.load(PATH)
		assert_eq(r["bindings"]["jump"], OLD, "version " + digit)
		_warned(r, "last good")
		_clear()


func test_a_file_of_version_1_0_0_loads_as_before() -> void:
	_write("[meta]\n\nversion=1\n\n[bindings]\n\njump=[\"key:-:71\", \"nonsense\"]\n\n[settings]\n\nvolume=2\n")
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], NEW)
	assert_eq(r["settings"], {"volume": 2})
	assert_eq(r["warnings"], [])


# --- an action that only another version of the game has ---------------------

## The game's beta: one more action, with H as its default.
func _beta() -> void:
	var rows: Array = KeybindActions.DEFAULT_ACTIONS.duplicate(true)
	rows.append({"name": "grapple", "group": "Actions", "label": "Grapple", "kind": KeybindActions.PRESSED,
			"defaults": ["key:-:72"]})
	assert_eq(KeybindActions.configure(rows), OK)


func _stable() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)


## A beta player puts Grapple on `grapple`, then starts the stable version.
func _beta_then_stable(grapple: Array) -> Dictionary:
	_beta()
	var keys := _keys(OLD)
	keys["grapple"] = grapple
	assert_eq(KeybindStore.save(keys, {}, PATH), OK)
	_stable()
	return KeybindStore.load(PATH)


func test_the_keys_of_a_beta_come_back_after_a_change_in_the_stable_version() -> void:
	var r := _beta_then_stable(["key:-:86", "joy:-:9"])
	assert_eq(r["warnings"], [], "nothing is wrong")
	assert_false(r["bindings"].has("grapple"))
	assert_eq(KeybindStore.save(_keys(NEW), {}, PATH), OK)
	assert_eq(KeybindStore.save(_keys(["key:-:74"]), {}, PATH), OK, "and once more")
	assert_eq(KeybindStore.last_notice(PATH), "")
	_beta()
	r = KeybindStore.load(PATH)
	assert_eq(r["bindings"]["grapple"], ["key:-:86", "joy:-:9"], "the beta's own keys")
	assert_eq(r["bindings"]["jump"], ["key:-:74"], "with the change made in the stable version")
	assert_eq(r["warnings"], [])


func test_reset_all_leaves_the_keys_of_an_action_this_version_does_not_have() -> void:
	_beta_then_stable(["key:-:86"])
	assert_eq(KeybindStore.save(KeybindStore.reset_all(), {}, PATH), OK)
	assert_eq(KeybindStore.load(PATH)["bindings"], KeybindStore.reset_all())
	_beta()
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["grapple"], ["key:-:86"])
	assert_eq(r["bindings"]["jump"], KeybindActions.defaults_for("jump"))
	assert_eq(KeybindStore.save(KeybindStore.reset_all(), {}, PATH), OK)
	assert_eq(KeybindStore.load(PATH)["bindings"]["grapple"], ["key:-:72"], "the beta's own Reset all clears it")
	assert_false(_text().contains("grapple"))


func test_a_key_of_an_unknown_action_is_free_and_the_beta_then_says_who_has_it() -> void:
	var r := _beta_then_stable(["key:-:86"])
	var moved := KeybindStore.rebind(r["bindings"], "jump", 0, "key:-:86")
	assert_eq(moved["displaced"], "", "nobody lost it")
	assert_eq(KeybindStore.save(moved["bindings"], {}, PATH), OK)
	assert_eq(KeybindStore.load(PATH)["bindings"]["jump"], ["key:-:86"])
	assert_eq(KeybindStore.load(PATH)["warnings"], [])
	_beta()
	r = KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], ["key:-:86"], "the newer choice")
	assert_eq(r["bindings"]["grapple"], [], "never two actions on one key")
	_warned(r, "Grapple has no key yet, because V is used for Jump")


func test_an_action_that_is_back_and_stands_earlier_in_the_table_takes_its_key() -> void:
	for jump: Array in [["key:-:71"], ["key:-:71", "joy:-:9"]]:
		_beta_then_stable(["key:-:71"])
		assert_eq(KeybindStore.save(_keys(jump), {}, PATH), OK, "the player puts Jump on G")
		_beta()
		var rows: Array = KeybindActions.actions.duplicate(true)
		rows.push_front(rows.pop_back())
		assert_eq(KeybindActions.configure(rows), OK)
		var r := KeybindStore.load(PATH)
		assert_eq(r["bindings"]["grapple"], ["key:-:71"])
		if jump.size() == 1:
			assert_eq(r["bindings"]["jump"], [])
			_warned(r, "Jump has no key yet, because G is used for Grapple")
		else:
			assert_eq(r["bindings"]["jump"], ["joy:-:9"])
			assert_eq(r["warnings"], [], "Jump still has one")
		_clear()


func test_an_action_that_is_back_takes_its_key_from_one_that_is_on_its_defaults() -> void:
	var of_interact := KeybindActions.defaults_for("interact")
	for grapple: Array in [of_interact, of_interact.slice(0, 1)]:
		_beta_then_stable(grapple)
		assert_eq(KeybindStore.save(KeybindStore.reset_all(), {}, PATH), OK)
		assert_eq(KeybindStore.load(PATH)["bindings"]["interact"], of_interact)
		_beta()
		var r := KeybindStore.load(PATH)
		assert_eq(r["bindings"]["grapple"], grapple)
		assert_eq(r["bindings"]["interact"], of_interact.slice(grapple.size()))
		if grapple.size() == of_interact.size():
			_warned(r, "Interact has no key yet, because E is used for Grapple")
		else:
			assert_eq(r["warnings"], [], "Interact still has one")
		_clear()


func test_after_damage_the_unknown_action_comes_from_the_last_good_save() -> void:
	_beta_then_stable(["key:-:86"])
	assert_eq(KeybindStore.save(_keys(NEW), {}, PATH), OK)
	_write("[meta]\n\nversion=\"x\"\n")
	assert_eq(KeybindStore.save(_keys(NEW), {}, PATH), OK)
	_beta()
	assert_eq(KeybindStore.load(PATH)["bindings"]["grapple"], ["key:-:86"])


func test_an_edit_beside_an_unknown_action_is_an_edit_and_no_damage() -> void:
	_beta_then_stable(["key:-:86"])
	assert_eq(KeybindStore.save(_keys(NEW), {}, PATH), OK)
	_write(_text().replace("key:-:71", "key:-:74"))
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], ["key:-:74"])
	_warned(r, "changed outside the game")
	_write(_text().replace("grapple", "grapplf"))
	_warned(KeybindStore.load(PATH), "last good")


func test_a_beta_that_changed_only_its_own_action_is_not_another_copy() -> void:
	_beta_then_stable(["key:-:86"])
	_beta()
	var keys := _keys(OLD)
	keys["grapple"] = ["key:-:66"]
	assert_eq(KeybindStore.save(keys, {}, PATH + "2"), OK)
	_stable()
	_write(FileAccess.get_file_as_string(PATH + "2"))
	assert_eq(KeybindStore.save(_keys(NEW), {}, PATH), OK)
	assert_eq(KeybindStore.last_notice(PATH), "", "no key of this version changed")
	_beta()
	assert_eq(KeybindStore.load(PATH)["bindings"]["grapple"], ["key:-:66"], "the newest one stays")


# --- what is written ---------------------------------------------------------

func test_the_file_names_its_checksum_before_its_version_and_ends_with_its_end() -> void:
	assert_eq(KeybindStore.save(_keys(NEW), {"note": "checksum=\"\"\nline"}, PATH), OK)
	var text := _text()
	assert_true(text.find("checksum=") < text.find("version=%d" % KeybindStore.VERSION), "so no cut reads as a file of 1.0.0")
	assert_true(text.strip_edges().ends_with("whole=true"))
	var r := KeybindStore.load(PATH)
	assert_eq(r["warnings"], [])
	assert_eq(r["settings"]["note"], "checksum=\"\"\nline")


func test_a_write_that_reads_back_wrong_keeps_the_old_file() -> void:
	assert_eq(KeybindStore.save(_keys(OLD), {}, PATH), OK)
	var before := _text()
	var cfg := ConfigFile.new()
	cfg.set_value("a", "b", 1)
	assert_ne(KeybindAtomicFile.save_config(cfg, PATH, false, 4), OK, "a config cut after the write is refused")
	assert_eq(_text(), before)
	assert_false(FileAccess.file_exists(PATH + ".tmp"))


func test_the_save_before_this_one_stays_beside_the_file() -> void:
	_two_saves()
	assert_eq(KeybindStore.load(PATH)["bindings"]["jump"], NEW)
	assert_eq(KeybindStore.load(PATH + ".bak", false)["bindings"]["jump"], OLD)


# --- edited by hand ----------------------------------------------------------

func test_an_edited_file_loads_with_a_warning_until_a_player_read_it() -> void:
	_two_saves()
	_write(_text().replace("key:-:71", "key:-:72"))
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], ["key:-:72"], "the edit counts")
	_warned(r, "changed outside")
	assert_eq(KeybindStore.save(r["bindings"], {}, PATH), OK)
	_warned(KeybindStore.load(PATH), "changed outside")
	_write(_text().replace("key:-:72", "key:-:73"))
	assert_eq(KeybindStore.load(PATH)["bindings"]["jump"], ["key:-:73"])
	KeybindStore.take_notice(PATH)
	var after := KeybindStore.load(PATH)
	assert_eq(after["warnings"], [], "taken without a save")
	assert_eq(after["bindings"]["jump"], ["key:-:73"])


func test_an_edit_with_a_broken_key_falls_back_to_the_last_good_save() -> void:
	_two_saves()
	_write(_text().replace("key:-:71", "kay:-:71"))
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], OLD)
	_warned(r, "last good")


func test_other_line_ends_are_not_an_edit() -> void:
	assert_eq(KeybindStore.save(_keys(NEW), {}, PATH), OK)
	_write(char(0xFEFF) + _text().replace("\n", "\r\n") + "\r\n")
	assert_eq(KeybindStore.load(PATH)["warnings"], [])


func test_a_setting_written_before_the_first_load_does_not_hide_the_damage() -> void:
	_two_saves()
	_write("[meta]\n\nversion=\"x\"\n")
	assert_eq(KeybindStore.get_setting("volume", 0, PATH), 1, "read from the last good save")
	assert_eq(KeybindStore.set_setting("volume", 5, PATH), OK)
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], OLD, "the last good keys are in the new file")
	assert_eq(r["settings"]["volume"], 5)
	_warned(r, "last good")


# --- a file that cannot be replaced ------------------------------------------

func test_a_read_only_file_is_saved_like_any_other() -> void:
	_two_saves()
	if OS.get_name() != "Windows":
		pass_test("only Windows refuses to replace a read-only file")
		return
	FileAccess.set_read_only_attribute(PATH, true)
	assert_true(FileAccess.get_read_only_attribute(PATH))
	for code in [72, 74, 75, 76]:
		var keys: Dictionary = KeybindStore.load(PATH)["bindings"]
		keys["jump"] = ["key:-:%d" % code]
		assert_eq(KeybindStore.save(keys, {}, PATH), OK, "change %d" % code)
		assert_eq(KeybindStore.last_notice(PATH), "")
		var r := KeybindStore.load(PATH)
		assert_eq(r["bindings"]["jump"], ["key:-:%d" % code])
		assert_eq(r["warnings"], [], "nothing is wrong")


func test_a_read_only_backup_does_not_stop_a_save() -> void:
	_two_saves()
	if OS.get_name() != "Windows":
		pass_test("only Windows refuses to replace a read-only file")
		return
	for code in [72, 74]:
		FileAccess.set_read_only_attribute(PATH + ".bak", true)
		assert_true(FileAccess.get_read_only_attribute(PATH + ".bak"))
		assert_eq(KeybindStore.save(_keys(["key:-:%d" % code]), {}, PATH), OK)
		assert_eq(KeybindStore.load(PATH)["bindings"]["jump"], ["key:-:%d" % code])
		assert_eq(KeybindStore.load(PATH)["warnings"], [])


func _leave_a_read_only_tmp(path: String) -> void:
	_write("[meta]\n\nchecksum=\"1", path + ".tmp")
	FileAccess.set_read_only_attribute(path + ".tmp", true)
	assert_true(FileAccess.get_read_only_attribute(path + ".tmp"))


func test_a_read_only_rest_of_a_save_does_not_stop_the_next_ones() -> void:
	if OS.get_name() != "Windows":
		pass_test("only Windows refuses to delete a read-only file")
		return
	_two_saves()
	for code in [72, 74]:
		_leave_a_read_only_tmp(PATH)
		assert_eq(KeybindStore.save(_keys(["key:-:%d" % code]), {}, PATH), OK)
		assert_false(FileAccess.file_exists(PATH + ".tmp"))
		KeybindStore.take_notice(PATH)
		var r := KeybindStore.load(PATH)
		assert_eq(r["bindings"]["jump"], ["key:-:%d" % code])
		assert_eq(r["warnings"], [])
	var own := PATH + "2"
	assert_eq(KeybindAtomicFile.store_var(own, {"day": 1}), OK)
	_leave_a_read_only_tmp(own)
	assert_eq(KeybindAtomicFile.store_var(own, {"day": 2}), OK, "your own save files too")
	assert_eq(FileAccess.open(own, FileAccess.READ).get_var(), {"day": 2})
	assert_engine_error_count(2, "the engine names the cut line once for each save")


func test_a_read_only_rest_of_a_save_is_told_once_and_not_at_every_start() -> void:
	if OS.get_name() != "Windows":
		pass_test("only Windows refuses to delete a read-only file")
		return
	_two_saves()
	_leave_a_read_only_tmp(PATH)
	_warned(KeybindStore.load(PATH), "t finish. Have a quick look")
	assert_string_contains(KeybindStore.take_notice(PATH), "t finish. Have a quick look")
	assert_eq(KeybindStore.load(PATH)["warnings"], [])
	assert_engine_error_count(1, "the engine names the cut line once")


func test_a_read_only_copy_of_a_damaged_file_is_replaced_too() -> void:
	_two_saves()
	for n in KeybindStore.MAX_BAD_FILES + 2:
		_write("[meta]\n\nversion=\"%d\"\n" % n)
		FileAccess.set_read_only_attribute(PATH, true)
		assert_eq(KeybindStore.load(PATH)["bindings"]["jump"], OLD)
		assert_true(_text().contains("checksum"), "the last good keys are in the file's place, time %d" % n)


func test_a_save_that_could_not_be_put_in_place_is_not_another_copy_of_the_game() -> void:
	_two_saves()
	KeybindStore.load(PATH)
	KeybindAtomicFile.rename_seam = func(_from: String, _to: String) -> Error: return FAILED
	assert_eq(KeybindStore.save(_keys(["key:-:72"]), {}, PATH), FAILED)
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], ["key:-:72"], "the next start reads the unfinished save")
	_warned(r, "t finish. Have a quick look")
	KeybindStore.take_notice(PATH)
	assert_eq(KeybindStore.save(_keys(["key:-:74"]), {}, PATH), FAILED)
	KeybindAtomicFile.rename_seam = Callable()
	assert_eq(KeybindStore.save(_keys(["key:-:75"]), {}, PATH), OK)
	assert_false(KeybindStore.last_notice(PATH).contains("Another copy"), KeybindStore.last_notice(PATH))
	r = KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], ["key:-:75"])
	assert_false(str(r["warnings"]).contains("Another copy"), str(r["warnings"]))


# --- a file another program holds --------------------------------------------

func _hold(on: bool) -> void:
	KeybindAtomicFile.held_seam = (func(p: String) -> bool: return p == PATH) if on else Callable()


func test_a_held_file_is_not_called_damaged_and_is_never_overwritten() -> void:
	_two_saves()
	var before := _text()
	_hold(true)
	var r := KeybindStore.load(PATH)
	_warned(r, "Another program")
	assert_eq(r["bindings"]["jump"], OLD, "the last good keys meanwhile")
	assert_eq(KeybindStore.save(_keys(["key:-:80"]), {}, PATH), ERR_BUSY)
	assert_eq(KeybindStore.set_setting("volume", 9, PATH), ERR_BUSY)
	_hold(false)
	assert_eq(_text(), before, "not one byte changed")
	assert_false(FileAccess.file_exists(PATH + ".bad"))


func test_once_the_held_file_is_free_only_the_players_changes_go_into_it() -> void:
	var in_file := _keys(NEW)
	in_file["interact"] = ["key:-:72"]
	assert_eq(KeybindStore.save(in_file, {"volume": 2}, PATH), OK)
	_hold(true)
	var keys: Dictionary = KeybindStore.load(PATH)["bindings"]
	assert_eq(keys["interact"], KeybindActions.defaults_for("interact"), "no backup yet: defaults")
	keys = KeybindStore.rebind(keys, "attack", 0, "key:-:73")["bindings"]
	assert_eq(KeybindStore.save(keys, {}, PATH), ERR_BUSY)
	_hold(false)
	assert_eq(KeybindStore.save(keys, {}, PATH), OK)
	var r := KeybindStore.load(PATH)
	assert_eq(r["bindings"]["jump"], NEW, "the file's own key")
	assert_eq(r["bindings"]["interact"], ["key:-:72"], "and this one")
	assert_eq(r["bindings"]["attack"][0], "key:-:73", "with the player's change")
	assert_eq(r["settings"], {"volume": 2})
