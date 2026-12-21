extends GutTest
## KeybindDevices: the one place that knows the device the player used last.

const PAD := KeybindDevices.Kind.PAD
const KBM := KeybindDevices.Kind.KEYBOARD_MOUSE
const XBOX := KeybindActions.PadStyle.XBOX
const PLAYSTATION := KeybindActions.PadStyle.PLAYSTATION
const SWITCH := KeybindActions.PadStyle.SWITCH
const STEAM_DECK := KeybindActions.PadStyle.STEAM_DECK
const GENERIC := KeybindActions.PadStyle.GENERIC

var _style_was: KeybindActions.PadStyle
var _deck_was: bool
var _safe_was: bool


func before_each() -> void:
	_style_was = KeybindActions.pad_style
	_deck_was = KeybindDevices.steam_deck
	_safe_was = KeybindDevices.deck_safe
	KeybindDevices.steam_deck = false
	KeybindDevices.deck_safe = false
	KeybindDevices.deadzone = KeybindDevices.DEADZONE
	KeybindDevices.mouse_slop = KeybindDevices.MOUSE_SLOP
	KeybindDevices.reset()


func after_each() -> void:
	KeybindActions.pad_style = _style_was
	KeybindDevices.steam_deck = _deck_was
	KeybindDevices.deck_safe = _safe_was
	KeybindDevices.deadzone = KeybindDevices.DEADZONE
	KeybindDevices.mouse_slop = KeybindDevices.MOUSE_SLOP
	KeybindDevices.reset()


func _key(code: Key, pressed := true) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = pressed
	return e


func _button(index: JoyButton, pressed := true, device := 0) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = index
	e.pressed = pressed
	e.device = device
	return e


func _stick(axis: JoyAxis, value: float, device := 0) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	e.device = device
	return e


func _click(index: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = true
	return e


func _move(by: Vector2) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.relative = by
	return e


func test_it_starts_on_the_keyboard_without_a_pad() -> void:
	assert_eq(KeybindDevices.kind, KBM)
	assert_eq(KeybindDevices.device, -1)
	assert_false(KeybindDevices.is_pad())


func test_a_pad_button_makes_the_pad_the_device_in_use() -> void:
	assert_true(KeybindDevices.feed(_button(JOY_BUTTON_A, true, 2)), "it changed")
	assert_eq(KeybindDevices.kind, PAD)
	assert_eq(KeybindDevices.device, 2)
	assert_true(KeybindDevices.is_pad())


func test_a_key_or_a_click_makes_the_keyboard_and_mouse_the_device_in_use() -> void:
	KeybindDevices.feed(_button(JOY_BUTTON_A))
	assert_true(KeybindDevices.feed(_key(KEY_W)))
	assert_eq(KeybindDevices.kind, KBM)
	KeybindDevices.feed(_button(JOY_BUTTON_A))
	assert_true(KeybindDevices.feed(_click(MOUSE_BUTTON_LEFT)))
	assert_eq(KeybindDevices.kind, KBM)


func test_a_release_or_an_echo_changes_nothing() -> void:
	KeybindDevices.feed(_button(JOY_BUTTON_A))
	assert_false(KeybindDevices.feed(_key(KEY_W, false)), "a key let go")
	var echo := _key(KEY_W)
	echo.echo = true
	assert_false(KeybindDevices.feed(echo), "a key held down")
	KeybindDevices.feed(_key(KEY_W))
	assert_false(KeybindDevices.feed(_button(JOY_BUTTON_A, false)), "a button let go")
	assert_eq(KeybindDevices.kind, KBM)


func test_a_stick_inside_the_deadzone_does_not_take_the_prompts() -> void:
	assert_false(KeybindDevices.feed(_stick(JOY_AXIS_LEFT_X, 0.1)), "a stick at rest drifts a little")
	assert_false(KeybindDevices.feed(_stick(JOY_AXIS_TRIGGER_RIGHT, -0.2)))
	assert_eq(KeybindDevices.kind, KBM)
	assert_true(KeybindDevices.feed(_stick(JOY_AXIS_LEFT_X, -0.6)), "a real push")
	assert_eq(KeybindDevices.kind, PAD)


func test_the_deadzone_can_be_changed() -> void:
	KeybindDevices.deadzone = 0.05
	assert_true(KeybindDevices.feed(_stick(JOY_AXIS_LEFT_Y, 0.1)))
	KeybindDevices.feed(_key(KEY_W))
	KeybindDevices.deadzone = 0.9
	assert_false(KeybindDevices.feed(_stick(JOY_AXIS_LEFT_Y, 0.8)))


func test_a_mouse_that_only_shakes_does_not_take_the_prompts() -> void:
	KeybindDevices.feed(_button(JOY_BUTTON_A))
	assert_false(KeybindDevices.feed(_move(Vector2(1, 1))), "a desk that shakes")
	assert_eq(KeybindDevices.kind, PAD)
	assert_true(KeybindDevices.feed(_move(Vector2(12, 0))), "a real move")
	assert_eq(KeybindDevices.kind, KBM)


func test_the_signal_comes_only_on_a_change() -> void:
	var hub := KeybindDevices.events()
	watch_signals(hub)
	KeybindDevices.feed(_key(KEY_W))
	KeybindDevices.feed(_key(KEY_A))
	assert_signal_emit_count(hub, "changed", 0, "still the keyboard")
	KeybindDevices.feed(_button(JOY_BUTTON_A))
	KeybindDevices.feed(_button(JOY_BUTTON_B))
	KeybindDevices.feed(_stick(JOY_AXIS_LEFT_X, 0.9))
	assert_signal_emit_count(hub, "changed", 1, "to the pad, once")
	assert_signal_emitted_with_parameters(hub, "changed", [PAD, XBOX])
	KeybindDevices.feed(_click(MOUSE_BUTTON_LEFT))
	assert_signal_emit_count(hub, "changed", 2, "and back")
	assert_same(KeybindDevices.events(), hub, "one hub for the whole game")


func test_another_family_of_pad_is_a_change_too() -> void:
	var hub := KeybindDevices.events()
	KeybindDevices.use(PAD, XBOX, 0)
	watch_signals(hub)
	assert_true(KeybindDevices.use(PAD, PLAYSTATION, 1))
	assert_false(KeybindDevices.use(PAD, PLAYSTATION, 1), "the same again")
	assert_signal_emit_count(hub, "changed", 1)
	assert_eq(KeybindDevices.family, PLAYSTATION)
	assert_eq(KeybindDevices.device, 1)


func test_it_never_changes_the_names_of_the_screen_by_itself() -> void:
	KeybindActions.pad_style = XBOX
	KeybindDevices.use(PAD, SWITCH, 0)
	assert_eq(KeybindActions.pad_style, XBOX, "the game decides that")


func test_the_family_of_a_pad_by_its_name() -> void:
	for n in ["Nintendo Switch Pro Controller", "Joy-Con (L/R)", "Switch Pro Controller", "PowerA Wired Controller for Nintendo Switch"]:
		assert_eq(KeybindDevices.family_for(n, ""), SWITCH, n)
	for n in ["PS5 Controller", "DualSense Wireless Controller", "Wireless Controller", "Sony Interactive Entertainment Controller"]:
		assert_eq(KeybindDevices.family_for(n, ""), PLAYSTATION, n)
	for n in ["Xbox Series X Controller", "XInput Gamepad (GLFW)", "8BitDo Pro 2", ""]:
		assert_eq(KeybindDevices.family_for(n, ""), XBOX, n)


func test_the_family_of_a_pad_by_its_guid() -> void:
	assert_eq(KeybindDevices.family_for("", "030000004c050000e60c000000000000"), PLAYSTATION, "Sony")
	assert_eq(KeybindDevices.family_for("", "050000007e0500000920000001000000"), SWITCH, "Nintendo")
	assert_eq(KeybindDevices.family_for("", "030000005e040000e002000000007801"), XBOX, "Microsoft")
	assert_eq(KeybindDevices.family_for("Gamepad", "03000000c82d00000631000000000000"), XBOX, "another maker")
	assert_eq(KeybindDevices.family_for("", "short"), XBOX, "a GUID it cannot read")
	assert_eq(KeybindDevices.family_for("Xbox Controller", "030000004c050000e60c000000000000"), XBOX, "the name wins")


func test_switch_names_follow_the_print_on_the_pad() -> void:
	KeybindActions.pad_style = SWITCH
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_A), "B", "the bottom button")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_B), "A", "the right button")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_X), "Y", "the left button")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_Y), "X", "the top button")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_LEFT_SHOULDER), "L")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_RIGHT_SHOULDER), "R")
	assert_eq(KeybindActions.label("axis+:-:%d" % JOY_AXIS_TRIGGER_LEFT), "ZL")
	assert_eq(KeybindActions.label("axis+:-:%d" % JOY_AXIS_TRIGGER_RIGHT), "ZR")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_START), "Plus")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_BACK), "Minus")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_GUIDE), "Home")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_MISC1), "Capture")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_DPAD_UP), "D-pad Up")
	assert_eq(KeybindActions.label("axis-:-:%d" % JOY_AXIS_LEFT_Y), "Left Stick Up")


func test_reset_goes_back_to_the_start() -> void:
	KeybindDevices.use(PAD, PLAYSTATION, 3)
	KeybindDevices.reset()
	assert_eq(KeybindDevices.kind, KBM)
	assert_eq(KeybindDevices.family, XBOX)
	assert_eq(KeybindDevices.device, -1)

func test_a_steam_deck_is_known_by_name_or_by_its_guid() -> void:
	assert_eq(KeybindDevices.family_for("Steam Deck", ""), STEAM_DECK)
	assert_eq(KeybindDevices.family_for("Steam Deck Controller", ""), STEAM_DECK)
	assert_eq(KeybindDevices.family_for("", "03000000de2800000512000011010000"), STEAM_DECK, "Valve, the Deck's own pad")


func test_the_new_steam_controller_shows_the_names_of_a_deck() -> void:
	for product: String in ["0213", "0313", "0413", "0513"]:
		assert_eq(KeybindDevices.family_for("Steam Controller", "03000000de280000%s000011010000" % product), STEAM_DECK, product)
	assert_eq(KeybindDevices.family_for("Steam Controller", "03000000de2800004211000011010000"), XBOX,
			"the first Steam Controller, by its dongle, keeps Xbox names")


func test_the_steam_virtual_pad_is_a_deck_only_on_a_deck() -> void:
	var guid := "03000000de280000ff11000001000000"
	assert_eq(KeybindDevices.family_for("Steam Virtual Gamepad", guid), XBOX, "Steam Input on a desktop shows Xbox names")
	KeybindDevices.steam_deck = true
	assert_eq(KeybindDevices.family_for("Steam Virtual Gamepad", guid), STEAM_DECK)
	assert_eq(KeybindDevices.family_for("Xbox 360 Controller", guid), STEAM_DECK,
			"Steam's pad calls itself Xbox on a Deck too")
	assert_eq(KeybindDevices.family_for("DualSense Wireless Controller", "030000004c050000e60c000000000000"), PLAYSTATION,
			"a real PlayStation pad on a docked Deck stays one")


func test_an_unknown_pad_is_generic() -> void:
	assert_eq(KeybindDevices.family_for("USB Gamepad", "03000000790000000600000000000000"), GENERIC, "by name")
	assert_eq(KeybindDevices.family_for("Generic   USB  Joystick", ""), GENERIC)
	assert_eq(KeybindDevices.family_for("Some Pad", "03000000c82d00000631000000000000", false), GENERIC,
			"a pad Godot has no mapping for")
	assert_eq(KeybindDevices.family_for("8BitDo Pro 2", "03000000c82d00000631000000000000", true), XBOX,
			"a mapped pad from another maker keeps Xbox names")
	assert_eq(KeybindDevices.family_for("DualSense Wireless Controller", "", false), PLAYSTATION, "the name still wins")


func test_on_a_deck_the_trackpad_does_not_take_the_prompts() -> void:
	KeybindDevices.deck_safe = true
	KeybindDevices.feed(_button(JOY_BUTTON_A))
	assert_false(KeybindDevices.feed(_move(Vector2(40, 0))), "a trackpad sweep")
	assert_false(KeybindDevices.feed(_click(MOUSE_BUTTON_LEFT)), "a trackpad click")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	assert_false(KeybindDevices.feed(touch), "a tap on the touch screen")
	var drag := InputEventScreenDrag.new()
	drag.relative = Vector2(40, 0)
	assert_false(KeybindDevices.feed(drag), "a swipe on the touch screen")
	assert_eq(KeybindDevices.kind, PAD)
	assert_true(KeybindDevices.feed(_key(KEY_W)), "a real keyboard still does")
	assert_eq(KeybindDevices.kind, KBM)


func test_deck_safe_follows_the_deck_and_can_be_switched() -> void:
	assert_false(KeybindDevices.deck_safe, "off a Deck the mouse takes the prompts as before")
	KeybindDevices.steam_deck = true
	KeybindDevices.deck_safe = true
	KeybindDevices.reset()
	assert_eq(KeybindDevices.family, STEAM_DECK, "a Deck starts on Deck prompts")
	KeybindDevices.deck_safe = false
	KeybindDevices.feed(_button(JOY_BUTTON_A))
	assert_true(KeybindDevices.feed(_move(Vector2(40, 0))), "switched off by the game")


func test_deck_and_generic_names() -> void:
	KeybindActions.pad_style = STEAM_DECK
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_A), "A")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_BACK), "View")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_GUIDE), "Steam")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_START), "Menu")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_LEFT_SHOULDER), "L1")
	assert_eq(KeybindActions.label("axis+:-:%d" % JOY_AXIS_TRIGGER_RIGHT), "R2")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_MISC1), "Quick Access")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_PADDLE1), "R4")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_PADDLE2), "L4")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_PADDLE3), "R5")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_PADDLE4), "L5")
	KeybindActions.pad_style = GENERIC
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_A), "Bottom Button")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_B), "Right Button")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_X), "Left Button")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_Y), "Top Button")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_LEFT_SHOULDER), "Left Shoulder")
	assert_eq(KeybindActions.label("axis+:-:%d" % JOY_AXIS_TRIGGER_LEFT), "Left Trigger")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_BACK), "Select")
	assert_eq(KeybindActions.label("joy:-:%d" % JOY_BUTTON_START), "Start")


func test_a_name_alone_picks_the_new_families_too() -> void:
	assert_eq(KeybindActions.pad_style_for_name("Steam Deck"), STEAM_DECK)
	assert_eq(KeybindActions.pad_style_for_name("USB Gamepad"), GENERIC)
	assert_eq(KeybindActions.pad_style_for_name("DragonRise Inc. Generic USB Joystick"), GENERIC)
