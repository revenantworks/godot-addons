extends Node2D
## Rebind Ready demo. Move the square with the move keys or the left stick,
## turn it with the look keys or the right stick, jump, interact, zoom, and press the pause key (Esc or Start by default) to
## pause the game and open the Controls screen and rebind any of them, from the keyboard, the
## mouse or a gamepad. The bindings are saved to SAVE_PATH, so they come back
## the next time the demo runs. Every feature of the guide has something to try
## here: tests/demo_coverage.json says what, and its test keeps it so.

const SAVE_PATH := "user://rebind_ready_demo.cfg"
const SPEED := 260.0
const ZOOM_STEP := 1.1
const HOP_SECONDS := 0.45
const HOP_HEIGHT := 70.0
const TILE := 80
## How large the Controls screen gets in a large window.
const CONTROLS_SIZE := Vector2(1024, 900)  # wide enough for the notice in its bottom bar
const PANEL_WIDTH := 800.0  # Map my buttons and the setup screen
const CONTROLS_SMALLEST := Vector2(560, 360)
## A window larger than this is drawn larger. On a touch screen that is 1066 x 600,
## large for fingers: the 16 pixels of text become 19 at 720p, 28 at 1080p and 57 at 4K.
const DRAWN_FOR := Vector2(1066, 600)
## With a mouse the demo is drawn for this: 16 pixels of text at 720p, 24 at 1080p and
## 48 at 4K, and the Controls screen has room for its list.
const DRAWN_FOR_MOUSE := Vector2(1280, 720)
## Room kept free along the bottom for the pickers' bar at the start; the bar
## wraps to more rows in a narrow window, and the room follows it (_bar_room).
const BAR := 64.0
## The margin between the demo's panels and the window's edge.
const EDGE := 16.0
## The ground's grid is drawn in thin lines (a negative width): one pixel each at
## any zoom and window size. A line one unit wide gets thinner than a pixel when
## the view zooms out or the window scales by a fraction, and some then vanish.
const GRID_LINE := -1.0
## The width the panel of hints never goes under or over.
const TOP_NARROWEST := 280.0
const TOP_WIDEST := 520.0
## How long the hints take to come back after a screen closes.
const FADE_SECONDS := 0.2
## The actions shown as button prompts under the hint.
const PROMPTED: Array[String] = ["jump", "interact", "pause"]
## The on-screen controls a touch screen gets: a stick and these buttons.
const TOUCH_BUTTONS: Array[String] = ["jump", "interact", "pause"]
const STICK_SIZE := 168.0
const BUTTON_SIZE := 88.0
const TOUCH_MARGIN := 24.0
## A short window (a phone held sideways) shrinks them to fit between the hints
## and the bar, never below these: a thumb still finds a 56-pixel button.
const STICK_SMALLEST := 96.0
const BUTTON_SMALLEST := 56.0
## The demo's own rows on top of the addon's table: the right stick (and I J K L)
## turns the square to face where it points. The ints are JOY_AXIS_RIGHT_X (2),
## JOY_AXIS_RIGHT_Y (3) and KEY_I, KEY_J, KEY_K, KEY_L.
const LOOK_ACTIONS: Array[Dictionary] = [
	{"name": "look_up", "group": "Camera", "label": "Look up", "kind": KeybindActions.HELD, "can_toggle": false,
		"defaults": ["key:-:73", "axis-:-:3"]},
	{"name": "look_down", "group": "Camera", "label": "Look down", "kind": KeybindActions.HELD, "can_toggle": false,
		"defaults": ["key:-:75", "axis+:-:3"]},
	{"name": "look_left", "group": "Camera", "label": "Look left", "kind": KeybindActions.HELD, "can_toggle": false,
		"defaults": ["key:-:74", "axis-:-:2"]},
	{"name": "look_right", "group": "Camera", "label": "Look right", "kind": KeybindActions.HELD, "can_toggle": false,
		"defaults": ["key:-:76", "axis+:-:2"]},
]
## The demo's menu row: Esc and the pad's B close the Settings menu. Esc also
## pauses the game and opens that menu: one key in two contexts, so the two never
## clash. F1 opens it too. The ints are KEY_ESCAPE, JOY_BUTTON_B and KEY_F1.
const MENU_ACTIONS: Array[Dictionary] = [
	{"name": "menu_back", "group": "Menu", "label": "Back", "kind": KeybindActions.PRESSED,
		"context": KeybindActions.CONTEXT_MENU, "defaults": ["key:-:4194305", "joy:-:1"]},
	{"name": "open_settings", "group": "Game", "label": "Settings", "kind": KeybindActions.PRESSED,
		"defaults": ["key:-:4194332"]},
]
## A combo: Q and Space held together, or the pad's two bumpers, spin the
## square. The ints are KEY_Q, KEY_SPACE and the bumpers' JoyButtons (9, 10).
const COMBO_ACTIONS: Array[Dictionary] = [
	{"name": "spin", "group": "Actions", "label": "Spin", "kind": KeybindActions.PRESSED,
		"defaults": ["combo:key:-:81&key:-:32", "combo:joy:-:9&joy:-:10", "modL:-:4194326"]},
]
const SPIN_SECONDS := 0.5
## One demo action for each kind of input the table can hold, on top of the
## addon's own (keys, the wheel, pad buttons, sticks, the right trigger, Shift+=):
## dash on either Shift alone ("mod"), the right mouse button, the left trigger
## and the left stick's press; mark on M where the layout prints it ("keycode"),
## the mouse's back button, the pad's Y and right Ctrl alone ("modR"); spin also
## on left Ctrl alone ("modL"). The ints are KEY_SHIFT, MOUSE_BUTTON_RIGHT,
## JOY_AXIS_TRIGGER_LEFT, JOY_BUTTON_LEFT_STICK, KEY_M, MOUSE_BUTTON_XBUTTON1,
## JOY_BUTTON_Y and KEY_CTRL.
const KIND_ACTIONS: Array[Dictionary] = [
	{"name": "dash", "group": "Movement", "label": "Dash", "kind": KeybindActions.HELD,
		"defaults": ["mod:-:4194325", "mouse:-:2", "axis+:-:4", "joy:-:7"]},
	{"name": "mark", "group": "Actions", "label": "Drop a mark", "kind": KeybindActions.PRESSED,
		"defaults": ["keycode:-:77", "mouse:-:8", "joy:-:3", "modR:-:4194326"]},
]
## How much faster the square goes while Dash is held.
const DASH := 2.0
const ATTACK_SECONDS := 0.25
const TOAST_SECONDS := 1.5
## How long the line that names the last press stays up.
const LAST_PRESS_SECONDS := 3.0
## What each action does in the demo, for the line that names the last press:
## "E: Interact. Changes the square's colour."
const DOES := {
	"move_up": "Moves the square up.",  # i18n
	"move_down": "Moves the square down.",  # i18n
	"move_left": "Moves the square left.",  # i18n
	"move_right": "Moves the square right.",  # i18n
	"look_up": "Turns the square to face up.",  # i18n
	"look_down": "Turns the square to face down.",  # i18n
	"look_left": "Turns the square to face left.",  # i18n
	"look_right": "Turns the square to face right.",  # i18n
	"jump": "Makes the square hop.",  # i18n
	"interact": "Changes the square's colour.",  # i18n
	"attack": "Swings at the air beside the square.",  # i18n
	"crouch": "Squashes the square low.",  # i18n
	"dash": "Makes the square go faster while held.",  # i18n
	"spin": "Spins the square.",  # i18n
	"mark": "Drops a mark on the ground.",  # i18n
	"zoom_in": "Zooms the camera in.",  # i18n
	"zoom_out": "Zooms the camera out.",  # i18n
	"quick_save": "Saves where the square is.",  # i18n
	"quick_load": "Puts the square back where it was saved.",  # i18n
	"pause": "Pauses the game and opens the Settings menu.",  # i18n
	"open_settings": "Opens the Settings menu.",  # i18n
	"menu_back": "Closes the menu you are in.",  # i18n
	"fullscreen_toggle": "Turns fullscreen on or off.",  # i18n
	"debug_overlay": "Shows or hides the developer's overlay.",  # i18n
}
## The most marks on the ground; the oldest goes first.
const MARKS_MAX := 12
## F12 stays the screenshot key of the game: the Controls screen refuses it.
const RESERVED: Array[String] = ["key:-:4194343"]
## The token the "own picture" choice draws a picture of its own for (Space).
const OWN_PICTURE_TOKEN := "key:-:32"
## The donation page the Support Me button opens: the one link the demo has.
## A game ships the addon, not this demo, so its players never see it.
const SUPPORT_URL := "https://buymeacoffee.com/revenantworks"
const WebProbe := preload("web_probe.gd")
const DemoLook := preload("demo_look.gd")
const DemoReadouts := preload("demo_readouts.gd")
# i18n: begin
const PAD_NAMES := ["Xbox pad", "PlayStation pad", "Switch pad", "Steam Deck", "Generic pad"]
const STYLE_NAMES := {
	KeybindControls.Style.TEXT: "Text",
	KeybindControls.Style.KEYCAPS: "Keycaps",
	KeybindControls.Style.COMPACT: "Compact",
	KeybindControls.Style.PAPER: "Paper",
}
const RULE_NAMES := {
	KeybindStore.ConflictRule.MOVE: "Move it",
	KeybindStore.ConflictRule.SWAP: "Swap",
	KeybindStore.ConflictRule.REFUSE: "Refuse",
	KeybindStore.ConflictRule.ALLOW_BOTH: "Allow both",
}
const PICTURE_NAMES := {0: "Drawn", 1: "Kenney", 2: "Own"}
const THEME_NAMES := {
	DemoLook.Scheme.STANDARD: "Standard",
	DemoLook.Scheme.CONTRAST: "Low vision (high contrast)",
	DemoLook.Scheme.COLOUR_SAFE: "Colour blindness (safe colours)",
	DemoLook.Scheme.LOW_STIMULUS: "Sensory sensitivity (low stimulus)",
	DemoLook.Scheme.GREYSCALE: "No colour vision (greyscale)",
}
const LOOK_NAMES := {
	DemoLook.Mode.AUTO: "Auto",
	DemoLook.Mode.LIGHT: "Light",
	DemoLook.Mode.DARK: "Dark",
}
const TIP := "Try [action=jump] to jump and [action=interact] to change colour."
const NET_LINE := "Online, this frame would send %d bytes."
const SAVED := "Position saved"
const LOADED := "Position loaded"
const NOTHING_SAVED := "Nothing saved yet"
const FULLSCREEN := "Fullscreen"
const WINDOWED := "Windowed"
const DEBUG_LINE := "Debug: position %s, zoom %.2f"
# i18n: end

var player: Node2D
var body: ColorRect
var camera: Camera2D
var hint: Label
var device_label: Label
var controls: KeybindControls
## The Settings menu while it is open, else null.
var settings_menu: KeybindSettingsMenu
var live_view: KeybindLiveView  # what each action does right now (F3, dev_only)
## "Map my buttons" while it runs (open_wizard).
var wizard: KeybindWizard
## The first-run setup while it is open (open_setup).
var setup: KeybindFirstRun
## The command line the panic reset reads; empty is the real one. A test sets it
## before the demo enters the tree.
var panic_args := PackedStringArray()
## Whether this machine has a touch screen: -1 asks the system, 0 or 1 says it (a test).
var touch_screen := -1
var _hop := 0.0
var _spin := 0.0
var _spin_was := false
var _tick := 0
var _net: Label
var _dim: ColorRect
var _top: VBoxContainer
var _middle: CenterContainer
var _reserved_before: Array[String] = []
## The squares of players 2 to 4, by player.
var _others := {}
## The marks Drop a mark leaves on the ground.
var marks: Node2D
var _attack := 0.0
var _slash: ColorRect
var _toast: Label
var _toast_left := 0.0
var _last_press: Label  # "E: Interact. Changes the square's colour."
var _last_press_left := 0.0
var _debug: Label
var _saved_at: Variant = null
var _touch: Control
var _list_button: Button
var _map_button: Button
var _setup_button: Button
var _tip: Control
var _prompts: Control
## Whether each touch button's action was held last frame, to see a new press.
var _touch_held := {}
## The demo's look: Auto follows the system, else Dark or Light (set_look).
var look_mode: DemoLook.Mode = DemoLook.Mode.AUTO
## The demo's theme: Standard or an access theme (set_theme).
var look_theme: DemoLook.Scheme = DemoLook.Scheme.STANDARD
var _motion_by_look := false  # Reduced motion went on with the low-stimulus look
## Whether the demo wears its dark look now.
var dark := true
## The input readouts, top right.
var readouts: Control
## The ring that breathes under the square; still with reduced motion.
var halo: Node2D
## The demo's own panels, the only nodes its theme is set on.
var _cards: Array[PanelContainer] = []
var _top_card: PanelContainer
var _readouts_card: PanelContainer
var _bar_card: PanelContainer
var _demo_card: PanelContainer
## Where the top right column starts, under the demo's own line, and where the hints start.
var _right_top := EDGE
var _hints_top := EDGE
var _recolored := false
var _fade: Tween
var _shadow: ColorRect


## A ring on the ground under the square that grows and fades, slowly. It holds
## still while the player asks for reduced motion (KeybindSettings).
class Halo extends Node2D:
	const PERIOD := 2.4
	var color := Color.WHITE
	var _t := 0.0

	func _process(delta: float) -> void:
		_t = 0.0 if KeybindSettings.reduced_motion() else fmod(_t + delta, PERIOD)
		queue_redraw()

	## 0 to 1 and back over PERIOD seconds; 0 with reduced motion.
	func pulse() -> float:
		if KeybindSettings.reduced_motion():
			return 0.0
		return 0.5 - 0.5 * cos(_t / PERIOD * TAU)

	func _draw() -> void:
		var p := pulse()
		draw_arc(Vector2.ZERO, 30.0 + 5.0 * p, 0.0, TAU, 48, Color(color, 0.45 - 0.25 * p), 2.0, true)


func _ready() -> void:
	# The pause key pauses the game (get_tree().paused) while the Controls screen is
	# open. This node reads that key, so it runs while paused; the screen does by itself.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Space is the jump key here, so a focused button must not take it as a press.
	KeybindActions.keep_space_out_of_accept = true
	_reserved_before = KeybindActions.reserved.duplicate()
	KeybindActions.reserved = RESERVED.duplicate()
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS + LOOK_ACTIONS + MENU_ACTIONS + COMBO_ACTIONS + KIND_ACTIONS)
	KeybindActions.install()
	var loaded := KeybindStore.load(SAVE_PATH)
	KeybindStore.apply(loaded["bindings"])
	# --reset-controls, or Ctrl+Shift+Backspace or a pad's Back and Start held at
	# the start: the default keys come back, and the old file stays as a backup.
	KeybindStore.panic_reset_if_asked(SAVE_PATH, panic_args)
	KeybindAxes.read_settings(loaded["settings"])  # invert, speed and dead zones
	KeybindLookFeel.read_settings(loaded["settings"])  # turn boost and scope speed
	KeybindLayout.read_settings(loaded["settings"])  # stick, trigger and bumper swaps
	KeybindGyro.read_settings(loaded["settings"])  # gyro on or off, speed, invert
	KeybindSettings.read_settings(loaded["settings"])  # the Settings menu's choices
	KeybindAssist.read_settings(loaded["settings"])  # mash mode, repeat filter, rumble strength
	KeybindIntents.setup()  # every action of the table goes in a network message
	# Local multiplayer: player 1 has the keyboard and mouse and the first pad;
	# a press on another pad seats the next player.
	KeybindPlayers.first_path = SAVE_PATH
	KeybindPlayers.join_keyboard()

	camera = Camera2D.new()
	camera.name = "Camera"
	add_child(camera)

	marks = Node2D.new()
	marks.name = "Marks"
	add_child(marks)
	player = Node2D.new()
	player.name = "Player"
	add_child(player)
	halo = Halo.new()
	halo.name = "Halo"
	player.add_child(halo)
	_shadow = ColorRect.new()
	var shadow := _shadow
	shadow.name = "Shadow"
	shadow.size = Vector2(40, 12)
	shadow.position = Vector2(-20, 14)
	player.add_child(shadow)
	body = ColorRect.new()
	body.name = "Body"
	body.size = Vector2(40, 40)
	body.position = Vector2(-20, -20)
	body.pivot_offset = body.size / 2.0  # it turns about its middle
	player.add_child(body)
	var nose := ColorRect.new()  # shows which way the square faces
	nose.name = "Nose"
	nose.color = Color(1, 1, 1, 0.85)
	nose.size = Vector2(10, 10)
	nose.position = Vector2(28, 15)
	nose.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(nose)
	_slash = ColorRect.new()  # the attack: a bar in front of the nose
	_slash.name = "Slash"
	_slash.color = Color(1, 0.95, 0.6)
	_slash.size = Vector2(26, 6)
	_slash.position = Vector2(46, 17)
	_slash.visible = false
	_slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_slash)

	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	# The hints in a panel top left, the readouts in one top right.
	_top_card = _card(ui, "TopCard")
	var top := VBoxContainer.new()
	top.name = "Top"
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", DemoLook.SPACE[1])
	_top_card.add_child(top)
	hint = Label.new()
	hint.name = "Hint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(hint)
	# A sentence with the player's keys in it, that follows a rebind.
	var tip := KeybindRichText.new()
	tip.name = "Tip"
	tip.source_text = TIP
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(tip)
	# Button prompts that follow the device in use: a keycap on the keyboard,
	# the pad's own face button once a pad is touched.
	# A narrow window (a phone held upright) wraps them, each prompt with its word.
	var prompts := HFlowContainer.new()
	prompts.name = "Prompts"
	prompts.add_theme_constant_override("h_separation", DemoLook.SPACE[3])
	prompts.add_theme_constant_override("v_separation", DemoLook.SPACE[1])
	top.add_child(prompts)
	_tip = tip
	_prompts = prompts
	for action in PROMPTED:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", DemoLook.SPACE[1])
		prompts.add_child(pair)
		var prompt := KeybindPrompt.new()
		prompt.action = action
		prompt.glyph_size = 28
		pair.add_child(prompt)
		var label := Label.new()
		label.text = tr(KeybindActions.row_of(action).get("label", action))
		pair.add_child(label)
	device_label = Label.new()
	device_label.name = "Device"
	device_label.theme_type_variation = &"MutedLabel"
	top.add_child(device_label)
	var map_row := HFlowContainer.new()  # wraps on a narrow window
	map_row.name = "MapRow"
	map_row.add_theme_constant_override("h_separation", DemoLook.SPACE[2])
	map_row.add_theme_constant_override("v_separation", DemoLook.SPACE[1])
	top.add_child(map_row)
	var list := Button.new()  # the Controls screen: every action in one list (Esc too)
	list.name = "ControlsButton"
	list.text = tr("Controls")
	list.focus_mode = Control.FOCUS_CLICK
	list.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	list.pressed.connect(_open_controls)
	map_row.add_child(list)
	_list_button = list
	var settings := Button.new()
	settings.name = "SettingsButton"
	settings.text = tr("Settings")
	settings.focus_mode = Control.FOCUS_CLICK
	settings.pressed.connect(open_settings)
	settings.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	map_row.add_child(settings)
	var map := Button.new()  # "Map my buttons": a guided setup, one action at a time
	map.name = "MapButton"
	map.text = tr("Map my buttons")
	map.focus_mode = Control.FOCUS_CLICK
	map.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	map.pressed.connect(open_wizard)
	map_row.add_child(map)
	var setup_button := Button.new()  # the first-run setup screen, opened again
	setup_button.name = "SetupButton"
	setup_button.text = tr("First setup")
	setup_button.focus_mode = Control.FOCUS_CLICK
	setup_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	setup_button.pressed.connect(open_setup)
	map_row.add_child(setup_button)
	_map_button = map
	_setup_button = setup_button
	_net = Label.new()
	_net.name = "Net"
	_net.theme_type_variation = &"MutedLabel"
	_net.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(_net)
	_toast = Label.new()  # what quick save, quick load and fullscreen did
	_toast.name = "Toast"
	_toast.visible = false
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(_toast)
	_last_press = Label.new()  # the last mapped press: its input, its action, what it does
	_last_press.name = "LastPress"
	_last_press.visible = false
	_last_press.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(_last_press)
	_debug = Label.new()  # the developer's overlay (F3, dev_only)
	_debug.name = "Debug"
	_debug.visible = false
	top.add_child(_debug)
	live_view = KeybindLiveView.new()
	live_view.name = "LiveView"
	live_view.only = ["move_left", "move_right", "move_up", "move_down", "jump", "interact"]
	live_view.visible = false
	top.add_child(live_view)
	_top = top
	_readouts_card = _card(ui, "ReadoutsCard")
	readouts = DemoReadouts.new()
	readouts.name = "Readouts"
	_readouts_card.add_child(readouts)
	_add_demo_card(ui)

	# The Controls screen stands in the middle, over a dimmed game.
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.visible = false
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)
	_dim = dim
	var middle := CenterContainer.new()
	middle.name = "Middle"
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.offset_bottom = -BAR  # the pickers' bar stays clear
	ui.add_child(middle)
	_middle = middle

	controls = KeybindControls.new()
	controls.name = "Controls"
	controls.save_path = SAVE_PATH
	controls.show_axes = true
	controls.show_tiers = true  # the Controls view: Basic, Moderate or Advanced
	controls.visible = false
	controls.menu_style = KeybindControls.Style.KEYCAPS
	controls.show_profiles = true  # profiles and the one-hand presets
	controls.show_share_codes = true  # Copy code and Paste code
	controls.show_search = true  # a search box above the rows
	_add_touch(ui)
	controls.visibility_changed.connect(_overlay_changed)
	controls.closed.connect(_close_controls)
	controls.bindings_changed.connect(func(_b: Dictionary) -> void: _update_hint())
	middle.add_child(controls)
	_add_pickers(ui)
	set_look(look_mode)
	var probe := WebProbe.new()
	probe.name = "WebProbe"
	add_child(probe)
	get_viewport().size_changed.connect(_fit_controls)
	_fit_controls()

	KeybindDevices.events().changed.connect(_on_device_changed)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		KeybindDevices.use(KeybindDevices.Kind.PAD, KeybindDevices.family_of(pads[0]), pads[0])
	_on_device_changed(KeybindDevices.kind, KeybindDevices.family)


## The bar along the bottom: which menu style the Controls screen wears and what
## happens when a new key is already taken. It stays usable while the screen is
## open, so a change shows at once.
func _add_pickers(ui: CanvasLayer) -> void:
	var card := _card(ui, "BarCard")
	_bar_card = card
	# A narrow window wraps the bar to a second row; a caption stays with its picker.
	var bar := HFlowContainer.new()
	bar.name = "Pickers"
	bar.add_theme_constant_override("h_separation", DemoLook.SPACE[2])
	bar.add_theme_constant_override("v_separation", DemoLook.SPACE[1])
	card.add_child(bar)
	# What a developer sets in code. The bar stays while a menu is open, so a change shows at once.
	# Each option's tooltip says what it does and how to try it.
	var style := _picker(bar, "StylePicker", tr("Menu style"), STYLE_NAMES, controls.menu_style, "\n".join([
			tr("The look of the Controls screen: Text, Keycaps, Compact or Paper."),
			tr("To try it: open Controls, then pick a look here. The screen changes at once.")]))
	style.item_selected.connect(func(i: int) -> void:
		controls.menu_style = style.get_item_id(i) as KeybindControls.Style
		_dress_the_menus()
		style.release_focus())
	var rule := _picker(bar, "RulePicker", tr("Key in use"), RULE_NAMES, controls.conflict_rule, "\n".join([
			tr("What happens when you pick a key that another action already has."),
			tr("Move it: the new action takes the key. Swap: the two actions trade keys."),
			tr("Refuse: nothing changes, and the screen names the action that has the key."),
			tr("Allow both: both actions get the key."),
			tr("To try it: open Controls, click Jump's key, then press the key Move up uses.")]))
	rule.item_selected.connect(func(i: int) -> void:
		controls.conflict_rule = rule.get_item_id(i) as KeybindStore.ConflictRule
		rule.release_focus())
	var pictures := _picker(bar, "PicturePicker", tr("Pictures"), PICTURE_NAMES, 0, "\n".join([
			tr("The pictures of keys and buttons. Drawn: the addon draws them, with no image files."),
			tr("Kenney: the pictures of Kenney's Input Prompts."),
			tr("Own: a picture from the game. Here Space gets a gold diamond."),
			tr("To try it: pick one and watch Jump in the hints.")]))
	pictures.item_selected.connect(func(i: int) -> void:
		use_pictures(pictures.get_item_id(i))
		pictures.release_focus())
	# Changes on the Controls screen wait for its Apply button while this is on.
	var staged := CheckBox.new()
	staged.name = "ApplyToggle"
	staged.text = tr("Wait for Apply")
	staged.tooltip_text = "\n".join([
			tr("Off: a new key works at once. On: changes wait until you press Apply, and Discard drops them."),
			tr("To try it: tick it, open Controls and change a key.")])
	staged.focus_mode = Control.FOCUS_CLICK
	staged.toggled.connect(func(on: bool) -> void: controls.staged = on)
	bar.add_child(staged)
	# One caption for the two pickers: the theme, then its light or dark.
	var theme_picker := _picker(bar, "ThemePicker", tr("Theme"), THEME_NAMES, look_theme, "\n".join([
			tr("The colours of every screen: Standard, or a set made for an eyesight or sensory need."),
			tr("To try it: pick one. The demo changes at once.")]))
	theme_picker.fit_to_longest_item = false  # a long name widens it only when chosen
	theme_picker.item_selected.connect(func(i: int) -> void:
		set_theme(theme_picker.get_item_id(i) as DemoLook.Scheme)
		theme_picker.release_focus())
	# Light or dark, beside the theme: every theme has both.
	var look := _picker(bar, "LookPicker", "", LOOK_NAMES, look_mode)
	look.tooltip_text = tr("Light or dark colours for the theme. Auto follows your system.")
	var own := look.get_parent()
	look.reparent(theme_picker.get_parent())
	own.queue_free()
	look.item_selected.connect(func(i: int) -> void:
		set_look(look.get_item_id(i) as DemoLook.Mode)
		look.release_focus())
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN  # it grows up from the bottom edge
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, EDGE)


## The top right corner: a line that says this is the addon's demo, and the
## demo's one link, the donation page. A pad's readouts and the touch Pause
## button stand under it.
func _add_demo_card(ui: CanvasLayer) -> void:
	_demo_card = _card(ui, "DemoCard")
	var row := HBoxContainer.new()
	row.name = "DemoRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", DemoLook.SPACE[2])
	_demo_card.add_child(row)
	var mode := Label.new()
	mode.name = "DemoMode"
	mode.text = tr("Demo mode")
	mode.theme_type_variation = &"MutedLabel"
	mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # the button keeps to the right edge
	row.add_child(mode)
	var support := Button.new()
	support.name = "SupportLink"
	support.text = tr("Support Me")
	support.tooltip_text = "\n".join([
			tr("Opens the Buy Me a Coffee page in your browser."),
			tr("A donation buys nothing extra: every release, fix and line of source is the same for everyone.")])
	support.focus_mode = Control.FOCUS_CLICK
	support.pressed.connect(open_support)
	row.add_child(support)


## One of the demo's panels on the UI layer: its theme comes from set_look, and
## it keeps to its contents' size as they change.
func _card(ui: CanvasLayer, card_name: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = card_name
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(card)
	_cards.append(card)
	return card


## Light or dark for the theme: Auto (the system's), Light or Dark.
func set_look(mode: DemoLook.Mode) -> void:
	look_mode = mode
	_dress()


## The theme: Standard, or an access theme named for the players it serves
## (DemoLook.Scheme), each in light and dark. It themes the demo's own panels, the
## ground, the grid, the square and the readouts; the Controls screen, the
## Settings menu and Map my buttons keep their menu style (the Style picker's).
## Low vision also turns on the addon's High contrast, which every menu then
## wears, and low stimulus Reduced motion; another theme turns them off again.
func set_theme(theme: DemoLook.Scheme) -> void:
	look_theme = theme
	_dress()


func _dress() -> void:
	dark = DemoLook.is_dark(look_mode)
	var p := DemoLook.palette_for(look_theme, dark)
	var t := DemoLook.theme_of(p)
	var contrast := look_theme == DemoLook.Scheme.CONTRAST
	if KeybindSettings.high_contrast() != contrast:
		KeybindSettings.set_high_contrast(contrast)
	# Low stimulus holds the motion still; leaving it gives back the player's own choice.
	var calm := look_theme == DemoLook.Scheme.LOW_STIMULUS
	if calm and not KeybindSettings.reduced_motion():
		KeybindSettings.set_reduced_motion(true)
		_motion_by_look = true
	elif not calm and _motion_by_look:
		KeybindSettings.set_reduced_motion(false)
		_motion_by_look = false
	_dress_the_menus()
	for pair in [["ThemePicker", look_theme], ["LookPicker", look_mode]]:
		var picker := find_child(pair[0], true, false) as OptionButton
		if picker != null and picker.get_selected_id() != pair[1]:
			picker.select(picker.get_item_index(pair[1]))
	for card in _cards:
		card.theme = t
	RenderingServer.set_default_clear_color(p.ground)
	_dim.color = Color(p.ground, 0.78)
	if not _recolored:
		body.color = p.mark
	halo.color = p.mark
	_shadow.color = Color(p.text, 0.2)
	(readouts as DemoReadouts).look = p
	queue_redraw()


## The touch controls: a stick bottom left and Jump and Interact bottom right,
## above the pickers' bar, and Pause top right, where a pad's readouts would be.
## They show while the touch screen is in use (and on a touch screen before a pad
## is used) and hide while the Controls screen is open. `_place_touch` sizes them.
func _add_touch(ui: CanvasLayer) -> void:
	_touch = Control.new()
	_touch.name = "Touch"
	_touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch.offset_bottom = -BAR
	ui.add_child(_touch)
	var stick := KeybindTouch.new()
	stick.name = "TouchStick"
	stick.mode = KeybindTouch.Mode.STICK
	stick.left_action = "move_left"
	stick.right_action = "move_right"
	stick.up_action = "move_up"
	stick.down_action = "move_down"
	_place(stick, 0.0, Vector2(TOUCH_MARGIN, -TOUCH_MARGIN - STICK_SIZE), STICK_SIZE)
	_touch.add_child(stick)
	for action in TOUCH_BUTTONS:
		var b := KeybindTouch.new()
		b.name = "Touch" + action.capitalize()
		b.action = action
		_touch.add_child(b)
	_place_touch(STICK_SIZE, BUTTON_SIZE)


## Lays the touch controls out at these sizes: the stick bottom left, Jump in the
## bottom right corner with Interact beside or above it, Pause in the top right corner.
func _place_touch(stick_side: float, button_side: float) -> void:
	var m := TOUCH_MARGIN
	_place(_touch.get_node("TouchStick"), 0.0, Vector2(m, -m - stick_side), stick_side)
	_place(_touch.get_node("TouchJump"), 1.0, Vector2(-m - button_side, -m - button_side), button_side)
	# Interact to Jump's left, or above it where an upright phone leaves no room
	# beside the stick.
	var row := m * 3.5 + stick_side + button_side * 2.0 <= get_viewport().get_visible_rect().size.x
	var interact := Vector2(-m * 1.5 - button_side * 2.0, -m - button_side) if row \
			else Vector2(-m - button_side, -m * 1.5 - button_side * 2.0)
	_place(_touch.get_node("TouchInteract"), 1.0, interact, button_side)
	var pause := _touch.get_node("TouchPause") as Control
	pause.anchor_left = 1.0
	pause.anchor_right = 1.0
	pause.anchor_top = 0.0
	pause.anchor_bottom = 0.0
	pause.offset_left = -EDGE - button_side
	pause.offset_right = -EDGE
	pause.offset_top = _right_top  # under the demo's own line
	pause.offset_bottom = _right_top + button_side


## Pins `c` to the bottom left (anchor_x 0) or bottom right (1) of its parent, at
## `at` from that corner, `side` pixels square.
func _place(c: Control, anchor_x: float, at: Vector2, side: float) -> void:
	c.anchor_left = anchor_x
	c.anchor_right = anchor_x
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = at.x
	c.offset_top = at.y
	c.offset_right = at.x + side
	c.offset_bottom = at.y + side


## Opens the donation page in the player's browser.
func open_support() -> void:
	OS.shell_open(SUPPORT_URL)


## A picker on the bar with its caption before it. The tip shows on both.
func _picker(bar: Container, picker_name: String, caption: String, names: Dictionary, chosen: int,
		tip := "") -> OptionButton:
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", DemoLook.SPACE[1])
	group.tooltip_text = tip  # a Label lets the mouse through, so the caption shows it too
	bar.add_child(group)
	if caption != "":
		var label := Label.new()
		label.text = caption
		label.theme_type_variation = &"CaptionLabel"
		group.add_child(label)
	var picker := OptionButton.new()
	picker.name = picker_name
	picker.tooltip_text = tip
	picker.focus_mode = Control.FOCUS_CLICK
	for id: int in names:
		picker.add_item(tr(names[id]), id)
	picker.select(picker.get_item_index(chosen))
	group.add_child(picker)
	return picker


func _exit_tree() -> void:
	if KeybindDevices.events().changed.is_connected(_on_device_changed):
		KeybindDevices.events().changed.disconnect(_on_device_changed)
	get_viewport().size_changed.disconnect(_fit_controls)
	if _is_open():
		get_tree().paused = false
	use_pictures(0)
	KeybindPlayers.reset()
	KeybindActions.reserved = _reserved_before
	if _scales():
		get_window().content_scale_factor = 1.0


## A project with a stretch mode of its own keeps it.
func _scales() -> bool:
	return get_viewport() is Window and get_window().content_scale_mode == Window.CONTENT_SCALE_MODE_DISABLED


## The size the demo is drawn for on this machine: DRAWN_FOR with a touch screen,
## DRAWN_FOR_MOUSE without one.
func drawn_for() -> Vector2:
	var touch := DisplayServer.is_touchscreen_available() if touch_screen < 0 else touch_screen == 1
	return DRAWN_FOR if touch else DRAWN_FOR_MOUSE


## The window's scale for `window_size`: the fit to the size the demo is drawn for
## (never below 1), so menus and text follow the resolution, times `ui_size`, the
## player's UI size (Settings, Video).
func fit_factor(window_size: Vector2, ui_size: float) -> float:
	var larger := window_size / drawn_for()
	return maxf(1.0, minf(larger.x, larger.y)) * ui_size


## A large window gets larger texts and a larger Controls screen, a small one a
## screen that fits. A menu open on a screen too short for it above the pickers'
## bar (a phone held sideways) hides the bar, and a window smaller than the
## menu's smallest size (an upright phone) shows everything smaller while it is
## open, so Close and every button stay on the screen.
func _fit_controls() -> void:
	var open := _is_open()
	var view := get_viewport().get_visible_rect().size
	if _scales():
		var window := get_window()
		var factor := fit_factor(Vector2(window.size), KeybindSettings.chosen_scale())
		view = Vector2(window.size) / factor
		_bar_card.visible = not open or view.y - 48.0 - _bar_room_shown() >= CONTROLS_SMALLEST.y
		if open:
			var need := CONTROLS_SMALLEST + Vector2(48, 48 + _bar_room())
			factor = minf(factor, minf(window.size.x / need.x, window.size.y / need.y))
		if not is_equal_approx(window.content_scale_factor, factor):
			window.content_scale_factor = factor  # this calls _fit_controls again
		view = get_viewport().get_visible_rect().size
	else:
		_bar_card.visible = not open or view.y - 48.0 - _bar_room_shown() >= CONTROLS_SMALLEST.y
	_place_cards()
	var room := view - Vector2(48, 48 + _bar_room())
	controls.custom_minimum_size = Vector2(
			maxf(CONTROLS_SMALLEST.x, minf(CONTROLS_SIZE.x, room.x)),
			maxf(CONTROLS_SMALLEST.y, minf(CONTROLS_SIZE.y, room.y)))
	if settings_menu != null:
		settings_menu.custom_minimum_size = controls.custom_minimum_size
	if wizard != null:
		# Lower than the other screens: it asks one thing at a time.
		wizard.custom_minimum_size = controls.custom_minimum_size.min(Vector2(PANEL_WIDTH, 420))
	if setup != null:
		setup.custom_minimum_size = controls.custom_minimum_size.min(Vector2(PANEL_WIDTH, 420))


## The hints top left, as wide as the room beside the readouts allows; the
## readouts top right. Each keeps to its contents' height.
func _place_cards() -> void:
	var view := get_viewport().get_visible_rect().size
	# The bar keeps to the bottom edge at its contents' height, and the screens
	# and the touch controls keep above it.
	_bar_card.offset_top = _bar_card.offset_bottom - _bar_card.get_combined_minimum_size().y
	_middle.offset_bottom = -_bar_room()
	_touch.offset_bottom = -_bar_room()
	_readouts_card.reset_size()
	# The demo's own line holds the top right corner; a pad's readouts and the
	# touch Pause button keep under it.
	# As wide as the readouts under it, so the two panels share their edges.
	_demo_card.custom_minimum_size.x = _readouts_card.size.x if _readouts_card.visible else 0.0
	_demo_card.reset_size()
	var line := _demo_card.size if _demo_card.visible else Vector2.ZERO
	_demo_card.position = Vector2(view.x - EDGE - line.x, EDGE)
	_right_top = EDGE + (line.y + EDGE * 0.5 if _demo_card.visible else 0.0)
	var touch := KeybindDevices.is_touch()
	var side := 0.0
	if _readouts_card.visible:
		side = _readouts_card.size.x
	elif touch:
		side = BUTTON_SIZE  # Pause, at most this wide
	# The hints stand beside that line, or under it where the window is too
	# narrow for both (an upright phone).
	var beside := view.x - EDGE * 3.0 - maxf(side, line.x)
	var under := _demo_card.visible and beside < TOP_NARROWEST
	_hints_top = _right_top if under else EDGE
	var room := view.x - EDGE * 3.0 - side if under else beside
	# An upright phone may be narrower than the narrowest hints: they wrap to fit.
	_top_card.custom_minimum_size.x = clampf(room, minf(TOP_NARROWEST, room), TOP_WIDEST)
	_top_card.position = Vector2(EDGE, _hints_top)
	# The stick and the buttons fill the room between the hints and the bar, as
	# large as they are drawn when it allows. A touch screen too short for the
	# smallest stick (a small phone held sideways) keeps the hints to a line: its
	# buttons carry the same words the prompts would.
	var high := _touch_room(view)
	var short := touch and high < STICK_SMALLEST
	if _tip.visible == short:
		_tip.visible = not short
		_prompts.visible = not short
		high = _touch_room(view)
	var stick_side := clampf(high, STICK_SMALLEST, STICK_SIZE)
	var button_side := clampf(minf(high, _button_room(view, stick_side)), BUTTON_SMALLEST, BUTTON_SIZE)
	_place_touch(stick_side, button_side)
	_readouts_card.position = Vector2(view.x - EDGE - _readouts_card.size.x, _right_top)
	_frame_camera()


## The height between the hints and the touch controls' bottom margin.
func _touch_room(view: Vector2) -> float:
	_top_card.reset_size()
	var hints := _hints_top + EDGE + _top_card.size.y if _top_card.visible else EDGE
	return view.y - _bar_room() - hints - TOUCH_MARGIN


## The side a touch button may have, so that Pause, under the demo's line,
## stays clear of Jump and Interact in the bottom right corner.
func _button_room(view: Vector2, stick_side: float) -> float:
	var m := TOUCH_MARGIN
	var column := view.y - _bar_room() - _right_top - m * 2.0
	# Interact stands above Jump where the window has no room beside the stick.
	var beside := m * 3.5 + stick_side + BUTTON_SMALLEST * 2.0 <= view.x
	return column / (2.0 if beside else 3.0)


## The camera puts the square's start in the middle of the open ground between
## the hints and the bar, not under a panel.
func _frame_camera() -> void:
	var view := get_viewport().get_visible_rect().size
	var top := _hints_top + EDGE + _top_card.size.y if _top_card.visible else EDGE * 2.0
	var bottom := view.y - _bar_room()
	var below := ((top + bottom) / 2.0 - view.y / 2.0) if bottom > top else 0.0
	camera.offset = Vector2(0.0, -below / camera.zoom.y)


## The room along the bottom the pickers' bar takes, with a margin above it.
func _bar_room() -> float:
	if _bar_card != null and not _bar_card.visible:
		return EDGE
	return _bar_room_shown()


## The room the bar takes when it shows.
func _bar_room_shown() -> float:
	if _bar_card == null:
		return BAR
	return maxf(BAR, _bar_card.get_combined_minimum_size().y + EDGE * 1.5)


func _draw() -> void:
	var grid: Color = DemoLook.palette_for(look_theme, dark).border
	for i in range(-50, 51):
		draw_line(Vector2(i, -50) * TILE, Vector2(i, 50) * TILE, grid, GRID_LINE)
		draw_line(Vector2(-50, i) * TILE, Vector2(50, i) * TILE, grid, GRID_LINE)


## A pad plugged in becomes the device in use; when that pad goes, the keyboard
## and mouse take over again.
func _on_joy_connection_changed(pad: int, connected: bool) -> void:
	if connected:
		KeybindDevices.use(KeybindDevices.Kind.PAD, KeybindDevices.family_of(pad), pad)
	elif KeybindDevices.is_pad() and KeybindDevices.device == pad:
		KeybindDevices.use(KeybindDevices.Kind.KEYBOARD_MOUSE, KeybindDevices.family)


## The device changed: pad buttons take that pad's names (Cross on a
## PlayStation pad), and the hint, the device line and the screen follow.
func _on_device_changed(kind: KeybindDevices.Kind, family: KeybindActions.PadStyle) -> void:
	# The pad's own family, unless the player picked one in the Settings menu.
	KeybindActions.pad_style = KeybindDevices.shown_family()
	match kind:
		KeybindDevices.Kind.KEYBOARD_MOUSE:
			device_label.text = tr("Keyboard and mouse")
		KeybindDevices.Kind.TOUCH:
			device_label.text = tr("Touch screen")
		_:
			device_label.text = tr(PAD_NAMES[family])
	if controls.visible and not controls.is_capturing():
		controls.refresh_view()  # only the pictures change: the keys and Undo stay
	_update_hint()
	# The readouts are a pad's: a touch screen's own controls stand there instead.
	_readouts_card.visible = not _is_open() and kind != KeybindDevices.Kind.TOUCH
	_show_for_device()
	_place_cards.call_deferred()


## The key list and Map my buttons are a keyboard's and a pad's: a touch screen
## has its own controls on screen, so the hints keep to its prompts.
func _show_for_device() -> void:
	var shown := not _is_open() and not KeybindDevices.is_touch()
	hint.visible = shown
	_list_button.visible = shown
	_net.visible = shown
	_map_button.visible = shown
	_setup_button.visible = shown


func _process(delta: float) -> void:
	_read_touch_buttons()
	_keep_cards_fitted()
	_send_the_frame()
	KeybindLayout.update()  # "Swap sticks: While aiming" follows the aim action
	if _is_open():
		return
	if _toast_left > 0.0:
		_toast_left = maxf(0.0, _toast_left - delta)
		_toast.visible = _toast_left > 0.0
	if _last_press_left > 0.0:
		_last_press_left = maxf(0.0, _last_press_left - delta)
		_last_press.visible = _last_press_left > 0.0
	if _attack > 0.0:
		_attack = maxf(0.0, _attack - delta)
	_slash.visible = _attack > 0.0
	if _debug.visible:
		_debug.text = tr(DEBUG_LINE) % [player.position.round(), camera.zoom.x]
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	player.position += dir * speed() * delta
	_face_the_look(delta)
	if _hop > 0.0:
		_hop = maxf(0.0, _hop - delta)
	body.position.y = -20.0 - HOP_HEIGHT * sin(_hop / HOP_SECONDS * PI)
	# Hold or toggle: in toggle mode one press crouches and the next stands up.
	body.scale = Vector2(1.15, 0.6) if KeybindActions.is_active("crouch") else Vector2.ONE
	# A combo is on while all its inputs are held; it spins once per press.
	var spin_on := KeybindActions.is_active("spin")
	if spin_on and not _spin_was:
		_spin = SPIN_SECONDS
	_spin_was = spin_on
	if _spin > 0.0:
		_spin = maxf(0.0, _spin - delta)
	player.rotation = TAU * (1.0 - _spin / SPIN_SECONDS) if _spin > 0.0 else 0.0
	for p: int in _others:
		(_others[p] as Node2D).position += KeybindPlayers.vector(p, "move_left", "move_right", "move_up", "move_down") * SPEED * delta
	if Input.is_action_pressed("zoom_in"):
		_zoom_by(1.0 + delta)
	if Input.is_action_pressed("zoom_out"):
		_zoom_by(1.0 / (1.0 + delta))


## The look actions turn the square to face where they point, through the look
## stick's dead zone and the player's invert and sensitivity for the stick. Inside
## the dead zone, or let go, it keeps the way it faces.
func _face_the_look(delta: float) -> void:
	# Gyro aim (Godot 4.7, a pad with motion sensors, gyro on): the pad's turn
	# turns the square.
	if KeybindGyro.enabled and KeybindGyro.available():
		body.rotation += KeybindGyro.aim(KeybindGyro.sensor_device()).x * delta
	var raw := KeybindAxes.action_vector(&"look_left", &"look_right", &"look_up", &"look_down",
			KeybindAxes.look_stick)
	if raw == Vector2.ZERO:
		return
	var look := Vector2(KeybindAxes.apply("stick_x", raw.x), KeybindAxes.apply("stick_y", raw.y))
	if look != Vector2.ZERO:
		body.rotation = look.angle()


## Every event tells the hub which device is in use; a touch on a pad or a key
## switches the prompts.
func _input(event: InputEvent) -> void:
	KeybindDevices.feed(event)


func _unhandled_input(event: InputEvent) -> void:
	if controls.is_capturing() or wizard != null or setup != null:
		return
	if settings_menu != null:
		# Esc closes it in the menu itself; the pad's Back and its Start do here.
		if event.is_action_pressed("menu_back", false, true) or KeybindSettings.is_pad_back(event) \
				or event.is_action_pressed("pause", false, true):
			close_settings()
			get_viewport().set_input_as_handled()
		return
	_join(event)
	if event.is_action_pressed("open_settings", false, true) and not controls.visible:
		open_settings()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause", false, true):
		if controls.visible:
			_close_controls()
		else:
			open_settings()
		get_viewport().set_input_as_handled()
		return
	if controls.visible:
		return
	_show_press(event)
	# pressed_only: the keys inside a held combo (Space in Q and Space) stay quiet.
	if KeybindActions.pressed_only(event, &"jump"):
		_hop = HOP_SECONDS
	elif KeybindActions.pressed_only(event, &"interact"):
		_recolor()
	elif KeybindActions.pressed_only(event, &"attack"):
		_attack = ATTACK_SECONDS
	elif KeybindActions.pressed_only(event, &"mark"):
		_drop_mark()
	elif KeybindActions.pressed_only(event, &"quick_save"):
		_saved_at = player.position
		_say(SAVED)
	elif KeybindActions.pressed_only(event, &"quick_load"):
		if _saved_at == null:
			_say(NOTHING_SAVED)
		else:
			player.position = _saved_at
			_say(LOADED)
	elif KeybindActions.pressed_only(event, &"fullscreen_toggle"):
		_toggle_fullscreen()
	elif KeybindActions.pressed_only(event, &"debug_overlay"):
		_debug.visible = not _debug.visible
		if is_instance_valid(live_view):  # a release build has none
			live_view.visible = _debug.visible
	elif event.is_action_pressed("zoom_in") and _is_wheel(event):
		_zoom_by(ZOOM_STEP)
	elif event.is_action_pressed("zoom_out") and _is_wheel(event):
		_zoom_by(1.0 / ZOOM_STEP)


## A touch button holds its action (Input.action_press) and sends no event, so
## the demo watches the touch buttons' actions for a new press while the touch
## screen is in use. A key or pad press arrives as an event in _unhandled_input.
func _read_touch_buttons() -> void:
	for action in TOUCH_BUTTONS:
		var now := Input.is_action_pressed(action)
		var fresh: bool = now and not _touch_held.get(action, false)
		_touch_held[action] = now
		if not fresh or not KeybindDevices.is_touch() or controls.is_capturing():
			continue
		match action:
			"pause":
				if not _is_open():
					open_settings()
			"jump":
				if not _is_open():
					_hop = HOP_SECONDS
			"interact":
				if not _is_open():
					_recolor()


func _open_controls() -> void:
	if _is_open():
		return
	controls.refresh()
	controls.visible = true
	get_tree().paused = true  # the screen works in a paused game


## The theme of the addon's screens: the Style picker's, with the addon's text
## size and high contrast on it while the low-vision look is on.
func menu_theme() -> Theme:
	var base: Theme = KeybindControls.STYLE_THEMES.get(controls.menu_style)
	if not KeybindSettings.high_contrast():
		return base
	var size := base.default_font_size if base != null and base.has_default_font_size() else ThemeDB.fallback_font_size
	return KeybindSettingsMenu.access_theme(base, size)


## Puts menu_theme() on the Controls screen (the Settings menu builds its own).
func _dress_the_menus() -> void:
	controls.theme = menu_theme()


## Whether the Settings menu offers Quit: where the demo has a window of its own
## to close, so not in a browser tab and not on a phone or a tablet.
var offers_quit := not (OS.has_feature("web") or OS.has_feature("mobile"))


## The Settings menu, the demo's pause menu: Video, Audio and Accessibility,
## saved in the demo's file. The Controls screen is a screen of its own here, so
## the menu leaves its tab out and has a button that leads there.
func open_settings() -> void:
	if settings_menu != null or controls.visible:
		return
	settings_menu = KeybindSettingsMenu.new()
	settings_menu.name = "Settings"
	settings_menu.save_path = SAVE_PATH
	settings_menu.show_controls = false
	settings_menu.show_subtitles = true
	settings_menu.game_fits_window = true  # _fit_controls multiplies the fit by the UI size
	# The menu wears the Controls screen's style, so the two read as one game's.
	settings_menu.theme = KeybindControls.STYLE_THEMES.get(controls.menu_style)
	settings_menu.closed.connect(close_settings)
	_middle.add_child(settings_menu)
	# The game's own buttons on the menu's bottom row (add_button).
	var to_controls := settings_menu.add_button("Controls")  # i18n: a Button translates its own text
	to_controls.name = "ToControls"
	to_controls.pressed.connect(func() -> void:
		close_settings()
		_open_controls())
	if offers_quit:
		var quit := settings_menu.add_button("Quit")  # i18n
		quit.name = "Quit"
		quit.tooltip_text = tr("Closes the demo.")
		quit.pressed.connect(quit_demo)
	_fit_controls()
	get_tree().paused = true
	_overlay_changed()
	# A pad or the keys move a focus only once something has it (the README's own example).
	if not KeybindDevices.is_touch():
		settings_menu.grab_first_focus()


## Quits the demo. Its screens leave the tree on the way out, so a UI size that
## still waits for Keep goes back first.
func quit_demo() -> void:
	get_tree().quit()


func close_settings() -> void:
	if settings_menu == null:
		return
	settings_menu.queue_free()
	settings_menu = null
	get_tree().paused = false
	_overlay_changed()
	# High contrast turned on or off in Settings moves the Theme picker with it.
	var contrast := KeybindSettings.high_contrast()
	if contrast != (look_theme == DemoLook.Scheme.CONTRAST):
		set_theme(DemoLook.Scheme.CONTRAST if contrast else DemoLook.Scheme.STANDARD)


func _is_open() -> bool:
	return controls.visible or settings_menu != null or wizard != null or setup != null


## Opens the first-run setup again (KeybindFirstRun.open): a preset, the button
## prompts, the text size and whether Map my buttons opens next. The demo's
## first start shows nothing of it, so its tests start on the game itself.
func open_setup() -> void:
	if _is_open():
		return
	setup = KeybindFirstRun.new()
	setup.name = "FirstRun"
	setup.save_path = SAVE_PATH
	setup.theme = menu_theme()
	setup.open_wizard = false  # the demo opens Map my buttons itself, sized to fit
	setup.finished.connect(close_setup)
	_middle.add_child(setup)
	_fit_controls()
	setup.start(controls.bindings)
	get_tree().paused = true
	_overlay_changed()


func close_setup(map_buttons := false) -> void:
	if setup == null:
		return
	setup = null  # it frees itself
	controls.refresh()
	get_tree().paused = false
	_overlay_changed()
	if map_buttons:
		open_wizard()


## Opens "Map my buttons" over the paused game: the pad's buttons when a pad is
## in use, else the keys and the mouse. It ends by saving a profile the player
## names, which the Controls screen then shows.
func open_wizard() -> void:
	if _is_open():
		return
	wizard = KeybindWizard.new()
	wizard.name = "MapMyButtons"
	wizard.save_path = SAVE_PATH
	wizard.theme = menu_theme()
	wizard.device = KeybindWizard.Device.PAD if KeybindDevices.is_pad() else KeybindWizard.Device.KEYS
	wizard.finished.connect(close_wizard)
	_middle.add_child(wizard)
	_fit_controls()
	wizard.start(controls.bindings)
	get_tree().paused = true
	_overlay_changed()


func close_wizard(_saved := false) -> void:
	if wizard == null:
		return
	wizard.queue_free()
	wizard = null
	controls.refresh()
	get_tree().paused = false
	_overlay_changed()


## The game dims and its texts and touch controls hide while a screen is open.
## They come back with a short fade, at once with reduced motion.
func _overlay_changed() -> void:
	var open := _is_open()
	_dim.visible = open
	_top.visible = not open
	_top_card.visible = not open
	_demo_card.visible = not open
	_readouts_card.visible = not open and not KeybindDevices.is_touch()
	_show_for_device()
	_touch.visible = not open
	if is_inside_tree() and _bar_card != null:
		_fit_controls()
	if _fade != null:
		_fade.kill()
		_fade = null
	for card in [_top_card, _readouts_card, _demo_card]:
		card.modulate.a = 1.0
	if open or KeybindSettings.reduced_motion() or not is_inside_tree():
		return
	_fade = create_tween().set_parallel()
	for card in [_top_card, _readouts_card, _demo_card]:
		card.modulate.a = 0.0
		_fade.tween_property(card, "modulate:a", 1.0, FADE_SECONDS)


## A panel's contents grew or shrank (a toast, the readouts' pad state): it
## takes their size again.
func _keep_cards_fitted() -> void:
	for card: PanelContainer in [_top_card, _readouts_card, _bar_card, _demo_card]:
		if card.visible and card.size.y != card.get_combined_minimum_size().y:
			_fit_controls()
			return


## Local multiplayer: the first pad pressed is player 1's, as are the keyboard
## and mouse; each other pad seats the next player, up to four, with a square
## of their own that only their pad moves.
func _join(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if pad == null or not pad.pressed or KeybindPlayers.player_of(pad.device) > 0:
		return
	if KeybindPlayers.device_of(1) < 0:
		KeybindPlayers.join(pad.device, 1)
		return
	var seat := KeybindPlayers.join(pad.device)
	if seat > 1 and not _others.has(seat):
		var square := Node2D.new()
		square.name = "Player%d" % seat
		square.position = player.position + Vector2(60 * (seat - 1), 0)
		var look := ColorRect.new()
		look.color = Color.from_hsv(0.15 * seat, 0.6, 0.95)
		look.size = Vector2(32, 32)
		look.position = Vector2(-16, -16)
		square.add_child(look)
		var number := Label.new()
		number.text = "P%d" % seat
		number.position = Vector2(-12, -40)
		square.add_child(number)
		add_child(square)
		_others[seat] = square


## What this frame's input takes as a network message (KeybindIntents): the
## bytes your netcode would send. The line shows the size.
func _send_the_frame() -> void:
	_tick += 1
	var bytes := KeybindIntents.encode(KeybindIntents.capture(_tick))
	_net.text = tr(NET_LINE) % bytes.size()


## The pictures of the prompts: 0 drawn, 1 Kenney's CC0 pictures, 2 a picture of
## the demo's own for Space (any key or button can have one).
func use_pictures(which: int) -> void:
	KeybindKenney.stop()
	KeybindPrompt.set_texture(OWN_PICTURE_TOKEN, null)
	match which:
		1:
			KeybindKenney.use()
		2:
			KeybindPrompt.set_texture(OWN_PICTURE_TOKEN, _own_picture())


## A gold diamond, drawn here so the demo ships no picture file for it.
static func _own_picture() -> Texture2D:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			if absi(x - 24) + absi(y - 24) <= 22:
				img.set_pixel(x, y, Color(0.95, 0.75, 0.2))
	return ImageTexture.create_from_image(img)


## How fast the square goes now: faster while Dash is held (hold or toggle).
func speed() -> float:
	return SPEED * (DASH if KeybindActions.is_active("dash") else 1.0)


func _drop_mark() -> void:
	var dot := ColorRect.new()
	dot.color = Color(body.color, 0.6)
	dot.size = Vector2(12, 12)
	dot.position = player.position - dot.size / 2.0
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.add_child(dot)
	if marks.get_child_count() > MARKS_MAX:
		marks.get_child(0).free()


## Names the key, mouse button or pad button just pressed, the action it is
## bound to and what that action does, for a moment: "E: Interact. Changes
## the square's colour." A press bound to nothing leaves the line as it is.
func _show_press(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return
	if not event.is_pressed() or event.is_echo():
		return
	for action: String in DOES:
		if InputMap.has_action(action) and event.is_action_pressed(action, false, true):
			var input := KeybindActions.label(KeybindActions.encode(event))
			var called := tr(String(KeybindActions.row_of(action).get("label", action)))
			_last_press.text = "%s: %s. %s" % [input, called, tr(String(DOES[action]))]
			_last_press.visible = true
			_last_press_left = LAST_PRESS_SECONDS
			return


## A line under the prompts for a moment.
func _say(text: String) -> void:
	_toast.text = tr(text)
	_toast.visible = true
	_toast_left = TOAST_SECONDS


## Fullscreen on and off. A run with no screen (a headless test) only says so.
func _toggle_fullscreen() -> void:
	var full := not (DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,
			DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN])
	if DisplayServer.get_name() != "headless" and get_viewport() == get_tree().root:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)
	_say(FULLSCREEN if full else WINDOWED)


func _recolor() -> void:
	_recolored = true
	body.color = Color.from_hsv(randf(), 0.55, 0.95)


func _close_controls() -> void:
	controls.cancel_capture()
	controls.visible = false
	get_tree().paused = false
	_update_hint()


func _zoom_by(f: float) -> void:
	var z := clampf(camera.zoom.x * f, 0.25, 4.0)
	camera.zoom = Vector2(z, z)
	_frame_camera()


func _is_wheel(event: InputEvent) -> bool:
	return event is InputEventMouseButton and (event as InputEventMouseButton).button_index in [
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]


## The controls the player has now, read from the live InputMap: the first
## gamepad binding of each action when `pad` is 1, the first key or mouse
## binding when it is 0, and when it is -1 (the default) the bindings of the
## device in use (KeybindDevices).
func hint_text(pad_mode: int = -1) -> String:
	var pad := pad_mode == 1 or (pad_mode == -1 and KeybindDevices.is_pad())
	var b := KeybindStore.from_input_map()
	var parts: Array[String] = []
	for action in ["move_up", "move_left", "move_down", "move_right", "jump", "interact", "pause"]:
		var first := tr("unbound")
		for token in b.get(action, []):
			if KeybindActions.is_pad_token(token) == pad:
				first = KeybindActions.label(token)
				break
		parts.append("%s: %s" % [tr(KeybindActions.row_of(action).get("label", action)), first])
	# Moving on a line of its own, so no pair breaks in the middle.
	return "  ".join(parts.slice(0, 4)) + "\n" + "  ".join(parts.slice(4))


func _update_hint() -> void:
	hint.text = hint_text()
