extends GutTest
## The browser demo: the demo's touch controls (a stick and three buttons that show
## on a touch screen) and the probe that tells a browser test what the demo shows.

const DEMO := "res://addons/rebind_ready/demo/demo.tscn"
const PROBE := preload("res://addons/rebind_ready/demo/web_probe.gd")
const KBM := KeybindDevices.Kind.KEYBOARD_MOUSE
const TOUCH := KeybindDevices.Kind.TOUCH
const XBOX := KeybindActions.PadStyle.XBOX


func before_each() -> void:
	_clear_save()
	KeybindDevices.reset()
	KeybindTouch.reset()
	KeybindDevices.use(KBM, XBOX)
	KeybindActions.pad_style = XBOX


func after_each() -> void:
	await wait_process_frames(1)
	for a in ["move_left", "move_right", "move_up", "move_down", "jump", "interact", "pause"]:
		if InputMap.has_action(a):
			Input.action_release(a)
	get_tree().paused = false
	KeybindDevices.reset()
	KeybindTouch.reset()
	KeybindActions.pad_style = XBOX
	KeybindActions.keep_space_out_of_accept = false
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	InputMap.load_from_project_settings()
	KeybindActions.install()
	_clear_save()


static func _clear_save() -> void:
	for p in ["user://rebind_ready_demo.cfg", "user://rebind_ready_demo.cfg.bak", "user://rebind_ready_demo.cfg.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _demo() -> Node:
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	add_child_autofree(demo)
	await wait_process_frames(2)
	return demo


## A finger on a control's middle, in the viewport's coordinates.
func _touch_on(c: Control, pressed := true, offset := Vector2.ZERO) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = c.get_global_transform_with_canvas() * (c.size * 0.5) + offset
	e.pressed = pressed
	return e


func test_the_demo_has_touch_controls_that_show_on_a_touch_screen() -> void:
	var demo := await _demo()
	var stick := demo.find_child("TouchStick", true, false) as KeybindTouch
	assert_not_null(stick, "a stick")
	assert_eq(stick.mode, KeybindTouch.Mode.STICK)
	assert_eq([stick.left_action, stick.right_action, stick.up_action, stick.down_action],
			["move_left", "move_right", "move_up", "move_down"])
	var actions: Array[String] = []
	for name in ["TouchJump", "TouchInteract", "TouchPause"]:
		var b := demo.find_child(name, true, false) as KeybindTouch
		assert_not_null(b, name)
		if b:
			actions.append(b.action)
	assert_eq(actions, ["jump", "interact", "pause"])
	if not DisplayServer.is_touchscreen_available():
		assert_false(stick.visible, "hidden while the keyboard is in use")
	KeybindDevices.use(TOUCH, XBOX)
	assert_true(stick.is_visible_in_tree(), "shown once the touch screen is in use")


## The key list and Map my buttons are a keyboard's and a pad's; on a touch
## screen the hints keep to the prompts, and they come back with the keyboard.
func test_the_hints_keep_to_the_touch_screen() -> void:
	var demo := await _demo()
	var hint := demo.find_child("Hint", true, false) as Control
	var map := demo.find_child("MapButton", true, false) as Control
	KeybindDevices.use(KBM, XBOX)
	assert_true(hint.visible and map.visible, "the keys and Map my buttons on the keyboard")
	KeybindDevices.use(TOUCH, XBOX)
	assert_false(hint.visible, "no key list on a touch screen")
	assert_false(map.visible, "no Map my buttons on a touch screen")
	assert_true(demo.find_child("Prompts", true, false).visible, "the prompts stay")
	KeybindDevices.use(KBM, XBOX)
	assert_true(hint.visible and map.visible, "back with the keyboard")


func test_a_touch_on_jump_makes_the_square_hop() -> void:
	var demo := await _demo()
	KeybindDevices.use(TOUCH, XBOX)
	var jump := demo.find_child("TouchJump", true, false) as KeybindTouch
	assert_true(jump.handle(_touch_on(jump)), "the button takes the touch")
	await wait_process_frames(2)
	assert_gt(demo._hop, 0.0, "the square hops")
	jump.handle(_touch_on(jump, false))


func test_the_touch_stick_moves_the_square() -> void:
	var demo := await _demo()
	KeybindDevices.use(TOUCH, XBOX)
	var stick := demo.find_child("TouchStick", true, false) as KeybindTouch
	var start: Vector2 = demo.player.position
	stick.handle(_touch_on(stick, true, Vector2(stick.size.x * 0.4, 0) * stick.get_global_transform_with_canvas().get_scale()))
	await wait_process_frames(5)
	assert_gt(demo.player.position.x, start.x, "pushed right, the square goes right")
	stick.handle(_touch_on(stick, false))


func test_the_touch_pause_button_opens_the_settings_menu() -> void:
	var demo := await _demo()
	KeybindDevices.use(TOUCH, XBOX)
	var pause := demo.find_child("TouchPause", true, false) as KeybindTouch
	pause.handle(_touch_on(pause))
	await wait_process_frames(2)
	assert_not_null(demo.settings_menu, "the pause button opens the Settings menu")
	pause.handle(_touch_on(pause, false))
	(demo.settings_menu.find_child("ToControls", true, false) as Button).pressed.emit()
	var controls := demo.find_child("Controls", true, false) as KeybindControls
	assert_true(controls.visible, "and its Controls button the Controls screen")


## At the size the demo is drawn for (and so at any window it scales up to, a
## full HD one too) the bar's options are one row, so the Controls screen above
## it keeps its room.
func test_the_pickers_bar_is_one_row_where_the_demo_is_drawn_for() -> void:
	# The Theme caption is on the row at both sizes.
	for mouse: bool in [false, true]:
		var vp := SubViewport.new()
		add_child_autofree(vp)
		var demo: Node = (load(DEMO) as PackedScene).instantiate()
		vp.size = Vector2i(demo.DRAWN_FOR_MOUSE if mouse else demo.DRAWN_FOR)
		vp.add_child(demo)
		await wait_process_frames(3)
		var flow := demo.find_child("Pickers", true, false) as Control
		for item: Control in flow.get_children():
			assert_lt(item.position.y, 12.0, "%s sits on the first row at %s" % [item.name, vp.size])
		# The demo keeps the bar on screen with a screen open while this holds (_fit_controls).
		assert_gte(float(vp.size.y) - 48.0 - float(demo._bar_room_shown()), float(demo.CONTROLS_SMALLEST.y),
				"a screen keeps its room above the bar at %s" % vp.size)
		var caption := (demo.find_child("ThemePicker", true, false) as Control).get_parent().get_child(0) as Label
		assert_eq(caption.text, "Theme")
		assert_true(caption.is_visible_in_tree(), "the Theme caption shows at %s" % vp.size)


## Every option on the bar says in a tooltip what it does and how to try it, on
## its caption too, and every caption shows in a window of any size: a narrow
## one wraps the bar, it never drops a word.
func test_every_option_on_the_bar_has_a_tooltip_and_keeps_its_caption() -> void:
	for room: Vector2i in [Vector2i(800, 450), Vector2i(1024, 576), Vector2i(1920, 1080)]:
		var vp := SubViewport.new()
		add_child_autofree(vp)
		var demo: Node = (load(DEMO) as PackedScene).instantiate()
		vp.size = room
		vp.add_child(demo)
		await wait_process_frames(3)
		var flow := demo.find_child("Pickers", true, false) as Control
		assert_null(flow.find_child("BarTitle", true, false), "the bar has no title of its own")
		var options := 0
		for item: Control in flow.get_children():
			assert_true(item.is_visible_in_tree(), "%s shows at %s" % [item.name, room])
			var parts: Array[Node] = item.find_children("*", "Control", true, false)
			parts.push_front(item)
			for c: Control in parts:
				if c is Label:
					assert_true(c.is_visible_in_tree(), "the caption %s shows at %s" % [c.text, room])
					assert_string_contains(item.tooltip_text, "To try it", "hovering %s explains it" % c.text)
				elif c is BaseButton:
					options += 1
					assert_gt(c.tooltip_text.length(), 40, "%s explains itself" % c.name)
		assert_eq(options, 6, "three pickers, the Apply box and the two theme pickers")
		# The demo's one link, in the top right corner beside "Demo mode". No test
		# presses it: it opens a browser.
		var support := demo.find_child("SupportLink", true, false) as Button
		assert_null(flow.find_child("SupportLink", true, false), "not on the bar")
		assert_eq(support.text, "Support Me")
		assert_true(support.pressed.is_connected(demo.open_support))
		assert_eq(demo.SUPPORT_URL, "https://buymeacoffee.com/revenantworks")
		var corner := demo.find_child("DemoCard", true, false) as Control
		assert_true(corner.is_ancestor_of(support))
		assert_eq((corner.find_child("DemoMode", true, false) as Label).text, "Demo mode")
		var at := corner.get_global_rect()
		assert_almost_eq(at.end.x, float(room.x) - demo.EDGE, 0.5, "against the right edge at %s" % room)
		assert_almost_eq(at.position.y, float(demo.EDGE), 0.5, "at the top at %s" % room)
		for other: String in ["TopCard", "ReadoutsCard", "BarCard"]:
			var card := demo.find_child(other, true, false) as Control
			assert_false(card.visible and at.intersects(card.get_global_rect()),
					"clear of %s at %s" % [other, room])
		assert_lt(demo.GRID_LINE, 0.0, "the ground's lines are one pixel at any zoom, so none drops out")
		for picker: String in ["StylePicker", "RulePicker", "PicturePicker", "ApplyToggle", "ThemePicker"]:
			var tip := (demo.find_child(picker, true, false) as Control).tooltip_text
			assert_string_contains(tip, "To try it", "%s says how to try it" % picker)
		var caption := (demo.find_child("RulePicker", true, false) as Control).get_parent().get_child(0) as Label
		assert_eq(caption.text, "Key in use")


## A phone held sideways (a small one too), one held upright, a laptop and a
## desktop window: each touch control stays on screen and off the pickers' bar,
## the hints and the other touch controls.
func test_the_touch_controls_stay_clear_of_the_pickers() -> void:
	const NAMES := ["TouchStick", "TouchJump", "TouchInteract", "TouchPause"]
	for room: Vector2i in [Vector2i(844, 390), Vector2i(640, 360), Vector2i(390, 844),
			Vector2i(800, 500), Vector2i(1280, 720)]:
		var vp := SubViewport.new()
		vp.size = room
		add_child_autofree(vp)
		var demo: Node = (load(DEMO) as PackedScene).instantiate()
		vp.add_child(demo)
		await wait_process_frames(2)
		KeybindDevices.use(TOUCH, XBOX)
		await wait_process_frames(3)
		var screen := Rect2(Vector2.ZERO, room)
		var bar := (demo.find_child("BarCard", true, false) as Control).get_global_rect()
		var hints := (demo.find_child("TopCard", true, false) as Control).get_global_rect()
		assert_true(screen.encloses(hints), "the hints fit %s: %s" % [room, hints])
		var corner := (demo.find_child("DemoCard", true, false) as Control).get_global_rect()
		assert_true(screen.encloses(corner), "Demo mode and Support Me fit %s: %s" % [room, corner])
		assert_false(corner.intersects(hints), "and stay off the hints at %s" % room)
		for i in NAMES.size():
			var r := (demo.find_child(NAMES[i], true, false) as Control).get_global_rect()
			assert_true(screen.encloses(r), "%s on screen at %s: %s" % [NAMES[i], room, r])
			assert_false(r.intersects(bar), "%s stays off the pickers' bar at %s" % [NAMES[i], room])
			assert_false(r.intersects(hints), "%s stays off the hints at %s" % [NAMES[i], room])
			assert_false(r.intersects(corner), "%s stays off the corner panel at %s" % [NAMES[i], room])
			assert_gte(r.size.x, demo.BUTTON_SMALLEST, "%s big enough for a thumb at %s" % [NAMES[i], room])
			for j in range(i + 1, NAMES.size()):
				var other := (demo.find_child(NAMES[j], true, false) as Control).get_global_rect()
				assert_false(r.intersects(other), "%s and %s apart at %s" % [NAMES[i], NAMES[j], room])
		vp.queue_free()
		KeybindDevices.use(KBM, XBOX)
		await wait_process_frames(1)


func test_a_menu_on_a_short_screen_keeps_its_buttons_on_it() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(844, 390)  # a phone held sideways
	add_child_autofree(vp)
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	vp.add_child(demo)
	await wait_process_frames(2)
	KeybindDevices.use(TOUCH, XBOX)
	await wait_process_frames(2)
	var bar := demo.find_child("BarCard", true, false) as Control
	assert_true(bar.visible, "the pickers' bar shows over the game")
	demo._open_controls()
	await wait_process_frames(4)
	assert_false(bar.visible, "a short screen hides it while a menu is open")
	var screen := Rect2(Vector2.ZERO, Vector2(vp.size))
	for n in ["Close", "ResetAll", "CopyCode", "PasteCode", "DeleteProfile"]:
		var r := (demo.controls.find_child(n, true, false) as Control).get_global_rect()
		assert_true(screen.encloses(r), "%s on the screen: %s" % [n, r])
	demo.controls.visible = false
	get_tree().paused = false
	await wait_process_frames(2)
	assert_true(bar.visible, "the bar is back when the menu closes")
	vp.queue_free()


func test_the_probe_reads_what_the_demo_shows() -> void:
	var demo := await _demo()
	var probe := demo.find_child("WebProbe", true, false)
	assert_not_null(probe, "the demo carries the probe")
	var snap: Dictionary = PROBE.snapshot(demo)
	assert_eq(snap["device"], "Keyboard and mouse")
	assert_eq(snap["kind"], "keyboard")
	assert_false(snap["controls_open"])
	assert_false(snap["hopping"])
	assert_false(snap["touch_controls"], "no touch controls before a touch")
	assert_typeof(snap["x"], TYPE_FLOAT)
	assert_string_contains(snap["hint"], "Jump: Space")
	demo.player.position = Vector2(12, -7)
	demo._hop = 0.2
	KeybindDevices.use(TOUCH, XBOX)
	snap = PROBE.snapshot(demo)
	assert_eq([snap["x"], snap["y"]], [12.0, -7.0])
	assert_true(snap["hopping"])
	assert_eq(snap["kind"], "touch")
	assert_eq(snap["device"], "Touch screen")
	assert_true(snap["touch_controls"])


func test_the_probe_says_where_the_touch_controls_are_on_screen() -> void:
	var demo := await _demo()
	KeybindDevices.use(TOUCH, XBOX)
	await wait_process_frames(1)
	var spots: Dictionary = PROBE.snapshot(demo)["touch_at"]
	var to_screen := demo.get_viewport().get_final_transform()
	for pair in [["stick", "TouchStick"], ["jump", "TouchJump"], ["interact", "TouchInteract"],
			["pause", "TouchPause"]]:
		var c := demo.find_child(pair[1], true, false) as Control
		var at := to_screen * c.get_global_rect().get_center()
		assert_eq(spots.get(pair[0]), [at.x, at.y], "%s centre in window pixels" % pair[0])


func test_the_probe_publishes_only_in_a_browser() -> void:
	var demo := await _demo()
	var probe := demo.find_child("WebProbe", true, false)
	assert_eq(probe.publish(), OS.has_feature("web"), "off the web there is no page to tell")
