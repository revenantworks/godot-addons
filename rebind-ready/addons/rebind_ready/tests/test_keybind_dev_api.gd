extends GutTest
## The small developer calls: the profile_changed signal, actions_using(), the
## reason a rebind was refused, and turning the camera with look actions.

const PATH := "user://test_keybind_dev_api.cfg"


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindActions.presets = {}
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindAxes.reset()
	_clear()


func after_each() -> void:
	KeybindActions.reserved = []
	KeybindAxes.reset()
	for a in ["look_left", "look_right", "look_up", "look_down"]:
		if InputMap.has_action(a):
			Input.action_release(a)
			InputMap.erase_action(a)
	_clear()


func _clear() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with(PATH.get_file()):
			DirAccess.remove_absolute("user://" + f)


func _keys(jump: Array) -> Dictionary:
	var out := KeybindStore.reset_all()
	out["jump"] = jump
	return out


# profile_changed

func test_events_is_one_object() -> void:
	assert_same(KeybindStore.events(), KeybindStore.events())


func test_switching_profiles_says_which_one_is_in_use() -> void:
	var keys := _keys(["key:-:70"])
	assert_eq(KeybindStore.copy_profile(keys, KeybindStore.DEFAULT_PROFILE, "Left hand", PATH), OK)
	watch_signals(KeybindStore.events())
	var done := KeybindStore.switch_profile(keys, "Left hand", PATH)
	assert_eq(done["error"], OK)
	assert_signal_emitted_with_parameters(KeybindStore.events(), "profile_changed",
		["Left hand", done["bindings"]])


func test_switching_to_the_one_in_use_or_a_missing_one_says_nothing() -> void:
	var keys := _keys(["key:-:70"])
	assert_eq(KeybindStore.save(keys, {}, PATH), OK)
	watch_signals(KeybindStore.events())
	KeybindStore.switch_profile(keys, KeybindStore.active_profile(PATH), PATH)
	KeybindStore.switch_profile(keys, "Nobody", PATH)
	assert_signal_not_emitted(KeybindStore.events(), "profile_changed")


func test_copying_a_profile_says_nothing() -> void:
	var keys := _keys(["key:-:70"])
	watch_signals(KeybindStore.events())
	assert_eq(KeybindStore.copy_profile(keys, KeybindStore.DEFAULT_PROFILE, "Spare", PATH), OK)
	assert_signal_not_emitted(KeybindStore.events(), "profile_changed")


func test_save_as_profile_says_the_new_one_is_in_use() -> void:
	var keys := _keys(["key:-:70"])
	var mapped := _keys(["key:-:71"])
	watch_signals(KeybindStore.events())
	assert_eq(KeybindStore.save_as_profile(keys, mapped, "Mapped", PATH), OK)
	assert_signal_emitted_with_parameters(KeybindStore.events(), "profile_changed", ["Mapped", mapped])


func test_renaming_the_one_in_use_says_its_new_name() -> void:
	var keys := _keys(["key:-:70"])
	assert_eq(KeybindStore.save(keys, {}, PATH), OK)
	var old := KeybindStore.active_profile(PATH)
	watch_signals(KeybindStore.events())
	assert_eq(KeybindStore.rename_profile(keys, old, "Mine", PATH), OK)
	assert_signal_emitted_with_parameters(KeybindStore.events(), "profile_changed", ["Mine", keys])


func test_renaming_another_profile_says_nothing() -> void:
	var keys := _keys(["key:-:70"])
	assert_eq(KeybindStore.copy_profile(keys, KeybindStore.DEFAULT_PROFILE, "Spare", PATH), OK)
	watch_signals(KeybindStore.events())
	assert_eq(KeybindStore.rename_profile(keys, "Spare", "Other", PATH), OK)
	assert_signal_not_emitted(KeybindStore.events(), "profile_changed")


func test_deleting_the_one_in_use_says_which_took_its_place() -> void:
	var keys := _keys(["key:-:70"])
	assert_eq(KeybindStore.copy_profile(keys, KeybindStore.DEFAULT_PROFILE, "Spare", PATH), OK)
	var active := KeybindStore.active_profile(PATH)
	watch_signals(KeybindStore.events())
	var done := KeybindStore.delete_profile(keys, active, PATH)
	assert_eq(done["error"], OK)
	assert_signal_emitted_with_parameters(KeybindStore.events(), "profile_changed",
		["Spare", done["bindings"]])


func test_deleting_another_profile_says_nothing() -> void:
	var keys := _keys(["key:-:70"])
	assert_eq(KeybindStore.copy_profile(keys, KeybindStore.DEFAULT_PROFILE, "Spare", PATH), OK)
	watch_signals(KeybindStore.events())
	assert_eq(KeybindStore.delete_profile(keys, "Spare", PATH)["error"], OK)
	assert_signal_not_emitted(KeybindStore.events(), "profile_changed")


# actions_using

func test_actions_using_lists_every_holder() -> void:
	var keys := KeybindStore.reset_all()
	keys["crouch"] = ["key:-:32"]
	assert_eq(KeybindStore.actions_using(keys, "key:-:32"), ["jump", "crouch"])


func test_actions_using_counts_shift_and_left_shift_as_one_key() -> void:
	var keys := KeybindStore.reset_all()
	keys["jump"] = ["mod:-:4194325"]
	assert_eq(KeybindStore.actions_using(keys, "modL:-:4194325"), ["jump"])
	assert_eq(KeybindStore.actions_using(keys, "mod:-:4194325"), ["jump"])
	assert_eq(KeybindStore.actions_using({"jump": ["modL:-:4194325"]}, "modR:-:4194325"), [])


func test_actions_using_a_free_key_is_empty() -> void:
	assert_eq(KeybindStore.actions_using(KeybindStore.reset_all(), "key:-:81"), [])


# rebind reasons

func test_a_rebind_that_works_has_no_reason() -> void:
	var done := KeybindStore.rebind(KeybindStore.reset_all(), "jump", 0, "key:-:81")
	assert_true(done["ok"])
	assert_eq(done["reason"], KeybindStore.Refusal.NONE)


func test_a_reserved_key_is_refused_as_reserved() -> void:
	KeybindActions.reserved = ["key:-:81"]
	var done := KeybindStore.rebind(KeybindStore.reset_all(), "jump", 0, "key:-:81")
	assert_false(done["ok"])
	assert_eq(done["reason"], KeybindStore.Refusal.RESERVED)


func test_a_full_action_is_refused_as_full() -> void:
	var keys := KeybindStore.reset_all()
	assert_eq((keys["zoom_in"] as Array).size(), KeybindStore.MAX_BINDINGS)
	var done := KeybindStore.rebind(keys, "zoom_in", KeybindStore.MAX_BINDINGS, "key:-:81")
	assert_false(done["ok"])
	assert_eq(done["reason"], KeybindStore.Refusal.FULL)


func test_a_held_key_under_refuse_is_refused_as_taken() -> void:
	var done := KeybindStore.rebind(KeybindStore.reset_all(), "crouch", 0, "key:-:32",
		KeybindStore.ConflictRule.REFUSE)
	assert_false(done["ok"])
	assert_eq(done["holder"], "jump")
	assert_eq(done["reason"], KeybindStore.Refusal.TAKEN)


func test_a_key_the_action_holds_is_no_refusal() -> void:
	var done := KeybindStore.rebind(KeybindStore.reset_all(), "jump", 0, "key:-:32")
	assert_true(done["ok"])
	assert_eq(done["reason"], KeybindStore.Refusal.NONE)


func test_reason_text_names_each_refusal() -> void:
	for r in KeybindStore.Refusal.values():
		if r == KeybindStore.Refusal.NONE:
			assert_eq(KeybindStore.refusal_text(r), "")
		else:
			assert_ne(KeybindStore.refusal_text(r), "")


# look_from_actions

func _look_actions() -> void:
	for a in ["look_left", "look_right", "look_up", "look_down"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)


func test_look_from_actions_is_zero_at_rest() -> void:
	_look_actions()
	assert_eq(KeybindAxes.look_from_actions("look_left", "look_right", "look_up", "look_down"),
		Vector2.ZERO)


func test_look_from_actions_follows_the_held_action() -> void:
	_look_actions()
	Input.action_press("look_right", 1.0)
	var v := KeybindAxes.look_from_actions("look_left", "look_right", "look_up", "look_down")
	assert_almost_eq(v.x, 1.0, 0.001)
	assert_almost_eq(v.y, 0.0, 0.001)


func test_look_from_actions_keeps_the_players_invert_and_speed() -> void:
	_look_actions()
	KeybindAxes.set_inverted("stick_y", true)
	KeybindAxes.set_sensitivity("stick_x", 2.0)
	Input.action_press("look_right", 1.0)
	Input.action_press("look_down", 1.0)
	var v := KeybindAxes.look_from_actions("look_left", "look_right", "look_up", "look_down")
	assert_almost_eq(v.x, 2.0 * sqrt(0.5), 0.001)
	assert_almost_eq(v.y, -sqrt(0.5), 0.001)


func test_look_from_actions_with_a_missing_action_is_zero() -> void:
	assert_eq(KeybindAxes.look_from_actions("no_a", "no_b", "no_c", "no_d"), Vector2.ZERO)
