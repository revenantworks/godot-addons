extends GutTest
## KeybindPadModels: a profile tied to a pad's model comes back when that model
## connects, the link lives in the save file, "Map my buttons" makes one, and
## each pad family can have its own Reset defaults.

const PATH := "user://test_keybind_pad_models.cfg"
const STICK := "030000001234abcd0000000000000000"
const OTHER := "03000000ffff00000000000000000000"
const Family := KeybindActions.PadStyle

var _models := {}


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindPadModels.reset()
	KeybindDevices.family = Family.XBOX
	_models = {0: STICK, 1: OTHER}
	KeybindPadModels.model_probe = func(device: int) -> String: return _models.get(device, "")
	_clear()


func after_each() -> void:
	await wait_process_frames(1)
	KeybindPadModels.reset()
	KeybindDevices.family = Family.XBOX
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	_clear()


func _clear() -> void:
	for suffix in ["", ".bak", ".tmp", ".bad", ".lock"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))


## A save file with a second profile, "Stick", whose jump is the pad's Y.
func _two_profiles() -> Dictionary:
	var keys := KeybindStore.reset_all()
	assert_eq(KeybindStore.save(keys, {}, PATH), OK)
	var stick := keys.duplicate(true)
	stick["jump"] = ["key:-:32", "joy:-:%d" % JOY_BUTTON_Y]
	assert_eq(KeybindStore.save_as_profile(keys, stick, "Stick", PATH), OK)
	var back := KeybindStore.switch_profile(stick, "Default", PATH)
	assert_eq(back["error"], OK)
	return back["bindings"]


# --- links ---------------------------------------------------------------------

func test_a_link_goes_through_the_save_file() -> void:
	_two_profiles()
	assert_eq(KeybindPadModels.link(STICK, "Stick", PATH), OK)
	assert_eq(KeybindPadModels.profile_for(STICK), "Stick")
	assert_eq(KeybindPadModels.settings(), {KeybindPadModels.KEY + STICK: "Stick"})
	KeybindPadModels.reset()
	assert_eq(KeybindPadModels.profile_for(STICK), "", "forgotten in memory")
	KeybindPadModels.read_settings(KeybindStore.load(PATH, false)["settings"])
	assert_eq(KeybindPadModels.links(), {STICK: "Stick"}, "and read back from the file")
	assert_eq(KeybindPadModels.unlink(STICK, PATH), OK)
	KeybindPadModels.read_settings(KeybindStore.load(PATH, false)["settings"])
	assert_eq(KeybindPadModels.links(), {}, "an unlink is written too")


func test_a_link_needs_a_model_and_a_profile() -> void:
	_two_profiles()
	assert_eq(KeybindPadModels.link("  ", "Stick", PATH), ERR_INVALID_PARAMETER)
	assert_eq(KeybindPadModels.link(STICK, "Nobody", PATH), ERR_DOES_NOT_EXIST)
	assert_eq(KeybindPadModels.links(), {}, "nothing was tied")
	KeybindPadModels.read_settings({KeybindPadModels.KEY + STICK: 7, "other/key": "Stick",
			KeybindPadModels.KEY: "Stick"})
	assert_eq(KeybindPadModels.links(), {}, "a wrong type, another key and a blank model are left out")


# --- following a pad -------------------------------------------------------------

func test_the_tied_profile_comes_back_when_its_pad_connects() -> void:
	var keys := _two_profiles()
	assert_eq(KeybindPadModels.link(STICK, "Stick", PATH), OK)
	var r := KeybindPadModels.follow(keys, 0, PATH)
	assert_eq(r["error"], OK)
	assert_eq(r["profile"], "Stick")
	assert_eq(r["bindings"]["jump"][1], "joy:-:%d" % JOY_BUTTON_Y, "its keys")
	assert_eq(KeybindStore.active_profile(PATH), "Stick", "and it is in use")
	var again := KeybindPadModels.follow(r["bindings"], 0, PATH)
	assert_eq(again["profile"], "", "already in use: nothing to do")
	var other := KeybindPadModels.follow(r["bindings"], 1, PATH)
	assert_eq(other["profile"], "", "a pad of another model changes nothing")
	assert_eq(other["bindings"], r["bindings"])
	assert_eq(KeybindPadModels.follow(keys, 5, PATH)["profile"], "", "no pad, no model")


func test_a_deleted_profile_is_not_followed() -> void:
	var keys := _two_profiles()
	assert_eq(KeybindPadModels.link(STICK, "Stick", PATH), OK)
	assert_eq(KeybindStore.delete_profile(keys, "Stick", PATH)["error"], OK)
	var r := KeybindPadModels.follow(keys, 0, PATH)
	assert_eq(r["error"], ERR_DOES_NOT_EXIST)
	assert_eq(r["profile"], "")
	assert_eq(r["bindings"], keys, "the keys stay")
	assert_eq(KeybindStore.active_profile(PATH), "Default")


func test_watch_applies_the_keys_and_says_so() -> void:
	_two_profiles()
	assert_eq(KeybindPadModels.link(STICK, "Stick", PATH), OK)
	watch_signals(KeybindPadModels.events())
	KeybindPadModels.watch(PATH)
	assert_true(KeybindPadModels.watching())
	KeybindPadModels._on_joy_connection_changed(0, false)
	assert_signal_not_emitted(KeybindPadModels.events(), "switched", "a pad that leaves changes nothing")
	KeybindPadModels._on_joy_connection_changed(1, true)
	assert_signal_not_emitted(KeybindPadModels.events(), "switched", "nor does a pad with no link")
	KeybindPadModels._on_joy_connection_changed(0, true)
	assert_signal_emitted_with_parameters(KeybindPadModels.events(), "switched", ["Stick", 0])
	assert_true(KeybindActions.tokens_in_map("jump").has("joy:-:%d" % JOY_BUTTON_Y), "applied")
	assert_eq(KeybindStore.active_profile(PATH), "Stick")
	KeybindPadModels.unwatch()
	assert_false(KeybindPadModels.watching())


# --- Reset per family --------------------------------------------------------------

func test_each_family_can_have_its_own_reset_defaults() -> void:
	KeybindPadModels.family_defaults = {Family.SWITCH: {"jump": ["joy:-:1", "key:-:75", "nonsense"]}}
	assert_eq(KeybindPadModels.reset_defaults("jump", Family.XBOX), ["key:-:32", "joy:-:0"],
			"a family with none: the table's")
	assert_eq(KeybindPadModels.reset_defaults("jump", Family.SWITCH), ["key:-:32", "joy:-:1"],
			"the table's keys, the family's pad keys; a key or a bad token in the family's list is left out")
	assert_eq(KeybindPadModels.reset_defaults("crouch", Family.SWITCH), ["key:-:67", "joy:-:1"],
			"an action the family leaves alone keeps the table's")
	var all := KeybindPadModels.reset_all(Family.SWITCH)
	assert_eq(all["jump"], ["key:-:32", "joy:-:1"])
	assert_eq(all["crouch"], ["key:-:67"], "the action that held the button by default gives it up")
	assert_eq(KeybindPadModels.reset_all(Family.XBOX), KeybindStore._defaults_map(KeybindActions.actions))


func test_reset_follows_the_family_in_use() -> void:
	KeybindPadModels.family_defaults = {Family.SWITCH: {"jump": ["joy:-:1"]}}
	assert_eq(KeybindStore.reset_all()["jump"], ["key:-:32", "joy:-:0"], "an Xbox pad: the table's")
	KeybindDevices.family = Family.SWITCH
	assert_eq(KeybindStore.reset_all()["jump"], ["key:-:32", "joy:-:1"], "a Switch pad: its own")
	var mine := KeybindStore.reset_all()
	mine["jump"] = ["key:-:32", "joy:-:3"]
	mine["crouch"] = ["key:-:67", "joy:-:1"]
	var one := KeybindStore.reset_action(mine, "jump")
	assert_eq(one["jump"], ["key:-:32", "joy:-:1"], "one action's Reset too")
	assert_eq(one["crouch"], ["key:-:67"], "and the other action gives the button up")
	assert_eq(KeybindControls.row_state(one, "jump"), "", "the row shows its defaults")
	KeybindPadModels.family_defaults = {}
	assert_eq(KeybindStore.reset_all()["jump"], ["key:-:32", "joy:-:0"], "with none set: as before")


# --- Map my buttons -----------------------------------------------------------------

func _wizard(tie := true) -> KeybindWizard:
	var keys := KeybindStore.reset_all()
	assert_eq(KeybindStore.save(keys, {}, PATH), OK)
	var wiz := KeybindWizard.new()
	wiz.device = KeybindWizard.Device.PAD
	wiz.save_path = PATH
	wiz.tie_to_pad_model = tie
	add_child_autofree(wiz)
	wiz.size = Vector2(800, 600)
	wiz.start(keys)
	await wait_process_frames(1)
	while wiz.action() != "jump":
		wiz.skip()
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = JOY_BUTTON_Y
	ev.pressed = true
	wiz.get_viewport().push_input(ev, true)
	await wait_process_frames(1)
	while wiz.phase == KeybindWizard.Phase.LISTEN:
		wiz.skip()
	wiz.keep()
	wiz.confirm_name()
	return wiz


func test_map_my_buttons_ties_the_profile_to_the_pad_that_mapped_it() -> void:
	var wiz: KeybindWizard = await _wizard()
	assert_eq(KeybindStore.active_profile(PATH), "My pad")
	assert_eq(KeybindPadModels.links(), {STICK: "My pad"}, "tied to the model of pad 0")
	assert_string_contains(wiz.status_text, "switches on by itself")
	KeybindPadModels.reset()
	KeybindPadModels.read_settings(KeybindStore.load(PATH, false)["settings"])
	assert_eq(KeybindPadModels.profile_for(STICK), "My pad", "and the link is in the file")


func test_map_my_buttons_can_leave_the_pad_untied() -> void:
	var wiz: KeybindWizard = await _wizard(false)
	assert_eq(KeybindStore.active_profile(PATH), "My pad")
	assert_eq(KeybindPadModels.links(), {}, "tie_to_pad_model off")
	assert_false(wiz.status_text.contains("comes back"))
