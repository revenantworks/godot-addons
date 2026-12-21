extends GutTest
## The conflict rule: what happens when the player picks a key another action holds.

const PATH := "user://test_keybind_conflicts.cfg"
const MOVE := KeybindStore.ConflictRule.MOVE
const SWAP := KeybindStore.ConflictRule.SWAP
const REFUSE := KeybindStore.ConflictRule.REFUSE
const ALLOW_BOTH := KeybindStore.ConflictRule.ALLOW_BOTH

var SPACE := "key:-:%d" % KEY_SPACE
var E := "key:-:%d" % KEY_E
var F := "key:-:%d" % KEY_F
var PAD_A := "joy:-:%d" % JOY_BUTTON_A
var PAD_X := "joy:-:%d" % JOY_BUTTON_X

var _screen: KeybindControls


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindStore.conflict_rule = MOVE
	_clear()


func after_each() -> void:
	await wait_process_frames(1)
	KeybindStore.conflict_rule = MOVE
	KeybindControls.Saver.stop_trying(PATH)
	_clear()
	KeybindActions.reserved = []
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _defaults() -> Dictionary:
	return KeybindStore.reset_all()


func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func _screen_with(rule: KeybindStore.ConflictRule) -> KeybindControls:
	_screen = KeybindControls.new()
	_screen.save_path = PATH
	_screen.conflict_rule = rule
	add_child_autofree(_screen)
	return _screen


func test_move_is_the_default_and_moves_the_key() -> void:
	assert_eq(KeybindStore.conflict_rule, MOVE)
	var fresh := KeybindControls.new()
	assert_eq(fresh.conflict_rule, MOVE, "a new screen moves keys")
	fresh.free()
	var r := KeybindStore.rebind(_defaults(), "jump", 0, E)
	assert_true(r["ok"])
	assert_eq(r["displaced"], "interact")
	assert_eq(r["holder"], "interact")
	assert_eq(r["bindings"]["jump"], [E, PAD_A])
	assert_eq(r["bindings"]["interact"], [PAD_X], "interact lost E")


func test_swap_gives_the_other_action_the_old_key() -> void:
	var r := KeybindStore.rebind(_defaults(), "jump", 0, E, SWAP)
	assert_true(r["ok"])
	assert_eq(r["displaced"], "interact")
	assert_eq(r["bindings"]["jump"], [E, PAD_A])
	assert_eq(r["bindings"]["interact"], [SPACE, PAD_X], "Space takes the place of E")


func test_swap_into_a_new_slot_moves_the_key() -> void:
	var r := KeybindStore.rebind(_defaults(), "jump", 2, E, SWAP)
	assert_true(r["ok"])
	assert_eq(r["bindings"]["jump"], [SPACE, PAD_A, E])
	assert_eq(r["bindings"]["interact"], [PAD_X], "nothing to give back")


func test_swap_never_gives_a_key_the_other_action_holds_twice() -> void:
	var b := _defaults()
	b["interact"] = [E, F]
	b["jump"] = [F, PAD_A]
	var r := KeybindStore.rebind(b, "jump", 0, E, SWAP)
	assert_eq(r["bindings"]["jump"], [E, PAD_A])
	assert_eq(r["bindings"]["interact"], [F], "F once, not twice")


func test_refuse_keeps_every_key_and_names_the_holder() -> void:
	var before := _defaults()
	var r := KeybindStore.rebind(before, "jump", 0, E, REFUSE)
	assert_false(r["ok"])
	assert_eq(r["holder"], "interact")
	assert_eq(r["displaced"], "")
	assert_eq(r["bindings"], before, "nothing changed")


func test_refuse_still_takes_a_free_key() -> void:
	var r := KeybindStore.rebind(_defaults(), "jump", 0, F, REFUSE)
	assert_true(r["ok"])
	assert_eq(r["holder"], "")
	assert_eq(r["bindings"]["jump"], [F, PAD_A])


func test_allow_both_shares_the_key() -> void:
	var r := KeybindStore.rebind(_defaults(), "jump", 0, E, ALLOW_BOTH)
	assert_true(r["ok"])
	assert_eq(r["displaced"], "")
	assert_eq(r["holder"], "interact")
	assert_eq(r["bindings"]["jump"], [E, PAD_A])
	assert_eq(r["bindings"]["interact"], [E, PAD_X], "interact keeps E")


func test_reserved_keys_stay_refused_under_every_rule() -> void:
	KeybindActions.reserved = ["key:-:%d" % KEY_ESCAPE]
	for rule in [MOVE, SWAP, REFUSE, ALLOW_BOTH]:
		var r := KeybindStore.rebind(_defaults(), "jump", 0, "key:-:%d" % KEY_ESCAPE, rule)
		assert_false(r["ok"], "rule %d" % rule)
		assert_eq(r["bindings"]["jump"], [SPACE, PAD_A], "rule %d" % rule)


func test_shared_keys_survive_save_and_load_under_allow_both() -> void:
	KeybindStore.conflict_rule = ALLOW_BOTH
	var b: Dictionary = KeybindStore.rebind(_defaults(), "jump", 0, E, ALLOW_BOTH)["bindings"]
	assert_eq(KeybindStore.save(b, {}, PATH), OK)
	var got: Dictionary = KeybindStore.load(PATH, false)["bindings"]
	assert_eq(got["jump"], [E, PAD_A])
	assert_eq(got["interact"], [E, PAD_X], "both keep E")


func test_a_shared_key_loads_once_under_the_other_rules() -> void:
	var b: Dictionary = KeybindStore.rebind(_defaults(), "jump", 0, E, ALLOW_BOTH)["bindings"]
	assert_eq(KeybindStore.save(b, {}, PATH), OK)
	var got: Dictionary = KeybindStore.load(PATH, false)["bindings"]
	assert_eq(got["jump"], [E, PAD_A], "the first action in the table keeps it")
	assert_eq(got["interact"], [PAD_X])


func test_the_screen_sets_the_rule_for_the_store() -> void:
	_screen_with(SWAP)
	assert_eq(KeybindStore.conflict_rule, SWAP)
	_screen.conflict_rule = ALLOW_BOTH
	assert_eq(KeybindStore.conflict_rule, ALLOW_BOTH)


func test_the_screen_swaps_and_says_so() -> void:
	_screen_with(SWAP)
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_E))
	assert_eq(_screen.bindings["interact"], [SPACE, PAD_X])
	assert_eq(_screen.status_text, "Jump and Interact swapped E and Space.")


func test_the_screen_refuses_with_a_reason() -> void:
	_screen_with(REFUSE)
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_E))
	assert_false(_screen.is_capturing())
	assert_eq(_screen.bindings["jump"], [SPACE, PAD_A], "jump keeps Space")
	assert_eq(_screen.status_text, "E is already used for Interact.")


func test_the_screen_shares_and_says_so() -> void:
	_screen_with(ALLOW_BOTH)
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_E))
	assert_eq(_screen.bindings["interact"], [E, PAD_X])
	assert_eq(_screen.status_text, "E now works for Jump and Interact.")


func test_the_screen_still_refuses_a_reserved_key_under_allow_both() -> void:
	KeybindActions.reserved = ["key:-:%d" % KEY_F1]
	_screen_with(ALLOW_BOTH)
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_F1))
	assert_eq(_screen.bindings["jump"], [SPACE, PAD_A])
	assert_eq(_screen.status_text, "You can't use F1 here.")
