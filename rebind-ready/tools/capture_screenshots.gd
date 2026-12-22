extends SceneTree
## Takes every store picture of Rebind Ready: the stills and the frames of the GIF from the real
## demo scene (no mock-ups, PLAN rule 5), and the cover and the icon, drawn with the addon's theme.
## Needs a real renderer, so do not pass --headless.
##
## build/releases/rebind-ready/make_pictures.py runs it and fills media/; that is the one command.
## By hand, from the project folder:
##   godot --path . -s res://tools/capture_screenshots.gd
## Output: tools/out/*.png and tools/out/gif/frame_*.png. Every picture renders in its own
## SubViewport, so the result does not depend on the window or the screen. The shots work on files
## of their own, so a player's saved demo bindings are neither shown nor changed.

const OUT_DIR := "res://tools/out"
const DEMO := "res://addons/rebind_ready/demo/demo.tscn"
const THEME := "res://addons/rebind_ready/keycaps_theme.tres"
const SCRATCH := "user://rebind_ready_pictures.cfg"
## The screen's own file while a picture is taken, so the profile picker shows "Default" as a
## player sees it. make_pictures.py gives Godot an empty user folder; _clean() removes the file.
const SCREEN := "user://rebind_ready_pictures_screen.cfg"
const FULL := Vector2i(1280, 720)  # the demo's own scale in a window of 1920 x 1080, with a mouse
const CLOSE := Vector2i(800, 450)
const SHOTS := [
	{"name": "01-controls", "step": "open", "layout": FULL, "size": Vector2i(1920, 1080)},
	{"name": "02-moved", "step": "moved", "layout": CLOSE, "size": Vector2i(1920, 1080)},
	{"name": "03-listening", "step": "listening", "layout": CLOSE, "size": Vector2i(1920, 1080), "row": "interact"},
	{"name": "04-last-good", "step": "restored", "layout": CLOSE, "size": Vector2i(1920, 1080)},
	{"name": "thumbnail", "step": "moved", "layout": CLOSE, "size": Vector2i(1280, 720)},
]
const GIF_SIZE := Vector2i(960, 540)
const GIF_FRAMES := 160
const FRAME_SECONDS := 0.05  # make_pictures.py plays the frames at this speed

const GROUND := Color8(30, 34, 40)
const SLOT := Color8(46, 52, 61)
const SLOT_EDGE := Color8(96, 106, 120)
const CAP := Color8(89, 166, 242)
const CAP_EDGE := Color8(42, 100, 160)
const INK := Color8(14, 24, 36)
const SAND := Color8(230, 217, 179)
const TEXT := Color8(240, 242, 247)

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR + "/gif"))
	for shot: Dictionary in SHOTS:
		await _still(shot)
	await _gif()
	await _drawn("cover", Vector2i(630, 500), _draw_cover)
	await _drawn("icon", Vector2i(256, 256), _draw_icon)
	_clean()
	quit(1 if _failed else 0)


func _stage(layout: Vector2i, size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.size_2d_override = layout
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	return vp


func _open_demo(vp: SubViewport) -> Node2D:
	_clean()
	KeybindActions.install()
	var demo: Node2D = load(DEMO).instantiate()
	vp.add_child(demo)
	await process_frame
	demo.controls.save_path = SCREEN  # never the demo's bindings file
	demo.controls.reset_all()
	demo.controls.refresh()  # fills the profile picker from SCREEN
	demo.controls._set_status("")
	demo._update_hint()
	return demo


func _save(vp: SubViewport, name: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [OUT_DIR, name]
	var err := vp.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		_failed += 1
	if not name.begins_with("gif/"):
		print("picture %s %s err=%d" % [path, vp.size, err])


func _still(shot: Dictionary) -> void:
	var vp := _stage(shot.layout, shot.size)
	var demo: Node2D = await _open_demo(vp)
	var c: KeybindControls = demo.controls
	c.refresh()
	c.visible = true
	match shot.step:
		"moved":
			c.begin_capture("jump", 0)
			c.capture_event(_key(KEY_E))
		"listening":
			c.binding_buttons("interact")[0].grab_focus()
			c.begin_capture("interact", 0)
		"restored":
			_show_the_last_good_keys(c)
	if shot.layout == CLOSE:
		await _scroll_to_row(c, shot.get("row", "jump"))
	await _save(vp, shot.name)
	vp.queue_free()
	await process_frame


## The real thing, not a text set by hand: two saves, the end of the file gone, a load.
func _show_the_last_good_keys(c: KeybindControls) -> void:
	var keys := KeybindStore.reset_all()
	keys["jump"] = ["key:-:%d" % KEY_F, "joy:-:%d" % JOY_BUTTON_A]
	KeybindStore.save(keys, {}, SCRATCH)
	KeybindStore.save(keys, {}, SCRATCH)
	var whole := FileAccess.get_file_as_string(SCRATCH)
	var f := FileAccess.open(SCRATCH, FileAccess.WRITE)
	f.store_string(whole.get_slice("[end]", 0))
	f.close()
	KeybindStore.apply(KeybindStore.load(SCRATCH)["bindings"])
	c.refresh()
	c.save_path = SCRATCH
	c._tell()  # what the screen does by itself when it is shown
	c.save_path = SCREEN
	if c.status_text != KeybindStore.LAST_GOOD_NOTICE or KeybindStore.from_input_map()["jump"] != keys["jump"]:
		push_error("the last good keys did not load; the picture would lie")
		_failed += 1


## Scrolls the list so `action`'s row is at its top: the row the picture is about.
func _scroll_to_row(c: KeybindControls, action: String) -> void:
	for i in 3:
		await process_frame
	# The list's own scroll: other ScrollContainers (the settings pane) come first in the tree.
	var scroll := c._scroll
	var row: Control = c.binding_buttons(action)[0]
	scroll.scroll_vertical += int(row.global_position.y - scroll.global_position.y - 6.0)
	await process_frame


func _gif() -> void:
	var vp := _stage(CLOSE, GIF_SIZE)
	var demo: Node2D = await _open_demo(vp)
	var c: KeybindControls = demo.controls
	demo.set_process(false)  # the frames drive it, so the speed is the same on any machine
	var pressed := _pressed_key(vp)
	c.refresh()
	c.visible = true
	await _scroll_to_row(c, "jump")
	c.binding_buttons("jump")[0].grab_focus()
	for i in GIF_FRAMES:
		match i:
			20:
				c.begin_capture("jump", 0)
				c._countdown.stop()
			40:
				c._countdown.timeout.emit()  # one second later
			44, 116, 134:
				pressed.visible = true
				if i == 44:
					c.capture_event(_key(KEY_E))
				else:
					demo._unhandled_input(_key(KEY_E))
			50, 122, 140:
				pressed.visible = false
			84:
				demo._close_controls()
			88:  # in a window this small a hop from the start goes behind the hints: walk clear first
				Input.action_press("move_right")
		if demo.player.get_global_transform_with_canvas().origin.x > CLOSE.x * 0.82:
			Input.action_release("move_right")
		demo._process(FRAME_SECONDS)
		await _save(vp, "gif/frame_%03d" % i)
	if KeybindStore.from_input_map()["jump"][0] == "key:-:%d" % KEY_E:
		print("gif frames %d" % GIF_FRAMES)
	else:
		push_error("E did not move to Jump; the GIF would lie")
		_failed += 1
	vp.queue_free()
	await process_frame


## The keycap in the corner that shows when a key goes down. It is not part of the demo.
func _pressed_key(vp: SubViewport) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 10
	vp.add_child(layer)
	var cap := _cap("E", Rect2(716, 366, 64, 64), CAP, CAP_EDGE, INK, 36)
	cap.visible = false
	layer.add_child(cap)
	return cap


## Four times as large and scaled down: smoother edges than the renderer gives at this size.
func _drawn(name: String, size: Vector2i, draw: Callable) -> void:
	var vp := _stage(size, size * 4)
	var ground := ColorRect.new()
	ground.color = GROUND
	ground.size = size
	ground.theme = load(THEME)
	vp.add_child(ground)
	draw.call(ground)
	await _save(vp, name)
	var path := ProjectSettings.globalize_path("%s/%s.png" % [OUT_DIR, name])
	var img := Image.load_from_file(path)
	img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	img.save_png(path)
	vp.queue_free()
	await process_frame


func _draw_cover(on: Control) -> void:
	on.add_child(_text("Rebind Ready", Rect2(0, 26, 630, 110), 90, TEXT))
	on.add_child(_cap("", Rect2(84, 222, 150, 150), SLOT, SLOT_EDGE, TEXT, 10))
	on.add_child(_cap("E", Rect2(396, 222, 150, 150), CAP, CAP_EDGE, INK, 100))
	on.add_child(_text("Interact", Rect2(59, 376, 200, 44), 34, SLOT_EDGE.lightened(0.35)))
	on.add_child(_text("Jump", Rect2(371, 376, 200, 44), 34, TEXT))
	_arrow(on, Vector2(159, 250), Vector2(315, 80), Vector2(400, 224), 13.0)
	on.add_child(_text("Key rebinding for Godot 4", Rect2(0, 432, 630, 50), 38, SAND))


func _draw_icon(on: Control) -> void:
	on.add_child(_cap("", Rect2(14, 132, 98, 98), SLOT, SLOT_EDGE, TEXT, 10))
	on.add_child(_cap("E", Rect2(112, 84, 132, 146), CAP, CAP_EDGE, INK, 100))
	_arrow(on, Vector2(56, 150), Vector2(70, 14), Vector2(160, 74), 15.0)


func _text(words: String, box: Rect2, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = box.position
	l.size = box.size
	return l


func _cap(letter: String, box: Rect2, top: Color, edge: Color, ink: Color, size: int) -> Panel:
	var p := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = top
	style.border_color = edge
	style.set_corner_radius_all(int(box.size.x * 0.14))
	style.corner_detail = 12
	if letter == "":
		style.set_border_width_all(4)
	style.border_width_bottom = int(box.size.y * 0.11)
	p.add_theme_stylebox_override("panel", style)
	p.position = box.position
	p.size = box.size
	if letter != "":
		p.add_child(_text(letter, Rect2(0, 0, box.size.x, box.size.y * 0.89), size, ink))
	return p


## A bent arrow from `a` over `over` to `b`.
func _arrow(on: Control, a: Vector2, over: Vector2, b: Vector2, width: float) -> void:
	var line := Line2D.new()
	line.width = width
	line.default_color = SAND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	var way := (b - over).normalized()
	var neck := b - way * width * 2.4
	for i in 33:
		var t := i / 32.0
		line.add_point(a.lerp(over, t).lerp(over.lerp(neck, t), t))
	on.add_child(line)
	var head := Polygon2D.new()
	head.color = SAND
	var side := way.orthogonal() * width * 1.7
	head.polygon = PackedVector2Array([b, neck + side - way * 2.0, neck - side - way * 2.0])
	on.add_child(head)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e


func _clean() -> void:
	for file in [SCRATCH, SCREEN]:
		for end in ["", ".tmp", ".new", ".bak", ".bad"]:
			if FileAccess.file_exists(file + end):
				DirAccess.remove_absolute(file + end)
