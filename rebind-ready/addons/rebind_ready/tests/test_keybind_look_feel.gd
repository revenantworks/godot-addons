extends GutTest
## KeybindLookFeel: the turn boost at full tilt (its ramp and wait) and the
## scope speed, on top of KeybindAxes, saved under "look_feel/".

const PATH := "user://test_keybind_look_feel.cfg"
const FULL_RIGHT := Vector2(1.0, 0.0)


func before_each() -> void:
	KeybindAxes.reset()
	KeybindLookFeel.reset()
	KeybindTiers.set_tier(KeybindTiers.Tier.ADVANCED)


func after_each() -> void:
	await wait_process_frames(1)
	KeybindAxes.reset()
	KeybindLookFeel.reset()
	KeybindSettings.reset()
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## The left and right turn of `frames` frames of `delta` at `raw`, one a frame.
func _turns(raw: Vector2, frames: int, delta := 0.1) -> Array:
	var out := []
	for i in frames:
		out.append(snappedf(KeybindLookFeel.look_from_stick_value(raw, delta).x, 0.001))
	return out


func test_off_by_default_the_look_is_the_axes_own() -> void:
	assert_eq(KeybindLookFeel.boost, 0.0)
	assert_eq(KeybindLookFeel.scope, 1.0)
	assert_eq(_turns(FULL_RIGHT, 5), [1.0, 1.0, 1.0, 1.0, 1.0], "no boost however long it is held")
	assert_eq(KeybindLookFeel.look_from_mouse(Vector2(10, -4)), KeybindAxes.look_from_mouse(Vector2(10, -4)))


func test_the_boost_ramps_up_at_full_tilt_and_only_to_the_side() -> void:
	KeybindLookFeel.set_boost(1.0)
	KeybindLookFeel.set_ramp_time(0.4)
	assert_eq(_turns(FULL_RIGHT, 6), [1.0, 1.25, 1.5, 1.75, 2.0, 2.0], "a 0.4 s ramp to twice the speed")
	var raw := Vector2(0.95, 0.3)  # full tilt to the side with a little up
	var v := KeybindLookFeel.look_from_stick_value(raw, 0.1)
	assert_almost_eq(v.y, KeybindAxes.look_from_stick_value(raw).y, 0.0001, "up and down never gets the boost")
	assert_almost_eq(v.x, KeybindAxes.look_from_stick_value(raw).x * 2.0, 0.0001)


func test_the_wait_comes_before_the_boost() -> void:
	KeybindLookFeel.set_boost(0.5)
	KeybindLookFeel.set_ramp_time(0.0)
	KeybindLookFeel.set_delay(0.3)
	assert_eq(_turns(FULL_RIGHT, 5), [1.0, 1.0, 1.0, 1.5, 1.5], "no ramp: the whole boost once the wait is over")


func test_letting_go_or_the_other_side_starts_again() -> void:
	KeybindLookFeel.set_boost(1.0)
	KeybindLookFeel.set_ramp_time(0.2)
	assert_eq(_turns(FULL_RIGHT, 3), [1.0, 1.5, 2.0])
	assert_eq(_turns(Vector2(0.6, 0.0), 1), [0.5], "back from full tilt: no boost (0.6 past a 0.2 dead zone is 0.5)")
	assert_eq(_turns(FULL_RIGHT, 2), [1.0, 1.5], "the ramp starts again")
	assert_eq(_turns(-FULL_RIGHT, 2), [-1.0, -1.5], "straight to the other side starts it again too")
	var near := _turns(Vector2(0.95, 0.0), 2)  # 0.9375 past the dead zone: over 0.9, so full tilt
	assert_almost_eq(float(near[0]), 0.9375, 0.001)
	assert_almost_eq(float(near[1]), 0.9375 * 1.5, 0.001, "full tilt starts at 0.9 past the dead zone, not only at the edge")


func test_the_scope_speed_slows_the_stick_and_the_mouse_and_stops_the_boost() -> void:
	KeybindLookFeel.set_scope(0.5)
	assert_eq(KeybindLookFeel.look_from_mouse(Vector2(10, 4)), Vector2(10, 4), "only while the scope is up")
	KeybindLookFeel.scoped = true
	assert_eq(KeybindLookFeel.look_from_mouse(Vector2(10, 4)), Vector2(5, 2))
	KeybindLookFeel.set_boost(1.0)
	KeybindLookFeel.set_ramp_time(0.0)
	assert_eq(_turns(FULL_RIGHT, 3), [0.5, 0.5, 0.5], "half speed and no boost under the scope")
	KeybindLookFeel.scoped = false
	assert_eq(_turns(FULL_RIGHT, 1), [2.0], "the boost is back once the scope is down")


func test_the_choices_are_saved_and_read_back_and_held_in_range() -> void:
	KeybindLookFeel.set_boost(1.5)
	KeybindLookFeel.set_ramp_time(0.6)
	KeybindLookFeel.set_delay(0.2)
	KeybindLookFeel.set_scope(0.7)
	assert_eq(KeybindStore.write_settings(KeybindLookFeel.settings(), PATH), OK)
	KeybindLookFeel.reset()
	KeybindLookFeel.read_settings(KeybindStore.load(PATH)["settings"])
	assert_eq([KeybindLookFeel.boost, KeybindLookFeel.ramp_time, KeybindLookFeel.delay, KeybindLookFeel.scope],
			[1.5, 0.6, 0.2, 0.7])
	KeybindLookFeel.read_settings({"look_feel/boost": 99, "look_feel/ramp": -1.0, "look_feel/delay": "soon",
			"look_feel/scope": 0.0})
	assert_eq(KeybindLookFeel.boost, KeybindLookFeel.BOOST_MAX, "too much is held in range")
	assert_eq(KeybindLookFeel.ramp_time, 0.0)
	assert_eq(KeybindLookFeel.delay, 0.2, "not a number: left as it was")
	assert_eq(KeybindLookFeel.scope, KeybindLookFeel.SCOPE_MIN)


func test_the_controls_screen_sets_and_saves_them_by_view() -> void:
	var s := KeybindControls.new()
	s.save_path = PATH
	s.show_axes = true
	add_child_autofree(s)
	await wait_process_frames(2)
	var boost := s.axes_control("turn_boost/boost") as HSlider
	var scope := s.axes_control("scope/speed") as HSlider
	assert_not_null(boost)
	assert_not_null(scope)
	boost.value = 1.0
	scope.value = 0.5
	assert_eq(KeybindLookFeel.boost, 1.0)
	assert_eq(KeybindLookFeel.scope, 0.5)
	var saved: Dictionary = KeybindStore.load(PATH)["settings"]
	assert_eq(saved.get("look_feel/boost"), 1.0, "the screen saved it")
	assert_eq(saved.get("look_feel/scope"), 0.5)
	KeybindTiers.set_tier(KeybindTiers.Tier.MODERATE)
	s.refresh_view()
	await wait_process_frames(1)
	assert_true(s.axes_control("scope/speed").is_visible_in_tree(), "the scope speed is a Moderate setting")
	assert_false(s.axes_control("turn_boost/boost").is_visible_in_tree(), "the turn boost is Advanced")
