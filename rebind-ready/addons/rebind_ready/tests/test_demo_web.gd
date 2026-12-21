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


func test_the_touch_pause_button_opens_the_controls() -> void:
	var demo := await _demo()
	KeybindDevices.use(TOUCH, XBOX)
	var pause := demo.find_child("TouchPause", true, false) as KeybindTouch
	pause.handle(_touch_on(pause))
	await wait_process_frames(2)
	var controls := demo.find_child("Controls", true, false) as KeybindControls
	assert_true(controls.visible, "the pause button opens the Controls screen")
	pause.handle(_touch_on(pause, false))


## At the size the demo is drawn for (and so at any window it scales up to, a
## full HD one too) the pickers' bar is one row, so the Controls screen above it
## keeps its room.
func test_the_pickers_bar_is_one_row_where_the_demo_is_drawn_for() -> void:
	var vp := SubViewport.new()
	add_child_autofree(vp)
	var demo: Node = (load(DEMO) as PackedScene).instantiate()
	vp.size = Vector2i(demo.DRAWN_FOR)
	vp.add_child(demo)
	await wait_process_frames(3)
	var flow := demo.find_child("Pickers", true, false) as Control
	for item: Control in flow.get_children():
		assert_lt(item.position.y, 12.0, "%s sits on the first row" % item.name)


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
		for i in NAMES.size():
			var r := (demo.find_child(NAMES[i], true, false) as Control).get_global_rect()
			assert_true(screen.encloses(r), "%s on screen at %s: %s" % [NAMES[i], room, r])
			assert_false(r.intersects(bar), "%s stays off the pickers' bar at %s" % [NAMES[i], room])
			assert_false(r.intersects(hints), "%s stays off the hints at %s" % [NAMES[i], room])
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
