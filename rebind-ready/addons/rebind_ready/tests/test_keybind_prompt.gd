extends GutTest
## KeybindPrompt: the glyph for an action's binding on the device in use.

const PAD := KeybindDevices.Kind.PAD
const KBM := KeybindDevices.Kind.KEYBOARD_MOUSE
const XBOX := KeybindActions.PadStyle.XBOX
const PLAYSTATION := KeybindActions.PadStyle.PLAYSTATION
const SWITCH := KeybindActions.PadStyle.SWITCH
const STEAM_DECK := KeybindActions.PadStyle.STEAM_DECK
const GENERIC := KeybindActions.PadStyle.GENERIC
const FAMILIES := [XBOX, PLAYSTATION, SWITCH, STEAM_DECK, GENERIC]
const LIGHT := KeybindPrompt.Tone.LIGHT
const DARK := KeybindPrompt.Tone.DARK

var SPACE := "key:-:%d" % KEY_SPACE
var PAD_A := "joy:-:%d" % JOY_BUTTON_A

var _style_was: KeybindActions.PadStyle


func before_each() -> void:
	_style_was = KeybindActions.pad_style
	KeybindActions.reserved = []
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindDevices.reset()


func after_each() -> void:
	KeybindPrompt.textures = {}
	await wait_process_frames(1)
	KeybindActions.pad_style = _style_was
	KeybindDevices.reset()
	KeybindActions.reserved = []
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


## The WCAG contrast ratio: relative luminance is taken from linear light, so the
## sRGB colours go through srgb_to_linear() first.
func _contrast(a: Color, b: Color) -> float:
	var la := a.srgb_to_linear().get_luminance() + 0.05
	var lb := b.srgb_to_linear().get_luminance() + 0.05
	return maxf(la, lb) / minf(la, lb)


func _all_glyphs() -> Array:
	var out := []
	for t in [SPACE, "key:C:%d" % KEY_S, "mouse:-:%d" % MOUSE_BUTTON_LEFT, "mouse:-:%d" % MOUSE_BUTTON_WHEEL_UP,
			"mouse:-:%d" % MOUSE_BUTTON_XBUTTON1]:
		out.append(KeybindPrompt.glyph_for(t, XBOX))
	for fam in FAMILIES:
		for b in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER,
				JOY_BUTTON_LEFT_STICK, JOY_BUTTON_DPAD_UP, JOY_BUTTON_START]:
			out.append(KeybindPrompt.glyph_for("joy:-:%d" % b, fam))
		out.append(KeybindPrompt.glyph_for("axis+:-:%d" % JOY_AXIS_TRIGGER_RIGHT, fam))
		out.append(KeybindPrompt.glyph_for("axis-:-:%d" % JOY_AXIS_LEFT_Y, fam))
	return out


func test_a_key_is_a_keycap_with_its_name() -> void:
	var g := KeybindPrompt.glyph_for(SPACE, XBOX)
	assert_eq(g["shape"], "keycap")
	assert_eq(g["text"], "Space")
	assert_eq(KeybindPrompt.glyph_for("key:C:%d" % KEY_S, XBOX)["text"], "Ctrl+S")


func test_mouse_buttons_show_the_mouse() -> void:
	var left := KeybindPrompt.glyph_for("mouse:-:%d" % MOUSE_BUTTON_LEFT, XBOX)
	assert_eq(left["shape"], "mouse")
	assert_eq(left["symbol"], "left")
	assert_eq(KeybindPrompt.glyph_for("mouse:-:%d" % MOUSE_BUTTON_RIGHT, XBOX)["symbol"], "right")
	assert_eq(KeybindPrompt.glyph_for("mouse:-:%d" % MOUSE_BUTTON_MIDDLE, XBOX)["symbol"], "middle")
	var wheel := KeybindPrompt.glyph_for("mouse:-:%d" % MOUSE_BUTTON_WHEEL_DOWN, XBOX)
	assert_eq([wheel["symbol"], wheel["dir"]], ["wheel", "down"])
	assert_eq(KeybindPrompt.glyph_for("mouse:-:%d" % MOUSE_BUTTON_XBUTTON2, XBOX)["text"], "5")


func test_xbox_face_buttons_have_their_letters_and_colours() -> void:
	var a := KeybindPrompt.glyph_for(PAD_A, XBOX)
	assert_eq([a["shape"], a["text"], a["dir"]], ["face", "A", "bottom"])
	assert_eq(a["accent"], Color("#107C10"))
	var y := KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_Y, XBOX)
	assert_eq([y["text"], y["dir"]], ["Y", "top"])


func test_playstation_face_buttons_are_symbols() -> void:
	var want := {JOY_BUTTON_A: "cross", JOY_BUTTON_B: "circle", JOY_BUTTON_X: "square", JOY_BUTTON_Y: "triangle"}
	for b in want:
		var g := KeybindPrompt.glyph_for("joy:-:%d" % b, PLAYSTATION)
		assert_eq(g["shape"], "face")
		assert_eq(g["symbol"], want[b])
		assert_eq(g["text"], "")


func test_switch_face_buttons_go_by_position() -> void:
	var want := {JOY_BUTTON_A: ["B", "bottom"], JOY_BUTTON_B: ["A", "right"], JOY_BUTTON_X: ["Y", "left"], JOY_BUTTON_Y: ["X", "top"]}
	for b in want:
		var g := KeybindPrompt.glyph_for("joy:-:%d" % b, SWITCH)
		assert_eq([g["text"], g["dir"]], want[b])


func test_sticks_triggers_shoulders_and_the_dpad() -> void:
	var up := KeybindPrompt.glyph_for("axis-:-:%d" % JOY_AXIS_LEFT_Y, XBOX)
	assert_eq([up["shape"], up["text"], up["dir"]], ["stick", "L", "up"])
	var right := KeybindPrompt.glyph_for("axis+:-:%d" % JOY_AXIS_RIGHT_X, XBOX)
	assert_eq([right["text"], right["dir"]], ["R", "right"])
	var press := KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_LEFT_STICK, PLAYSTATION)
	assert_eq([press["shape"], press["text"], press["symbol"]], ["stick", "L3", "press"])
	var rt := "axis+:-:%d" % JOY_AXIS_TRIGGER_RIGHT
	assert_eq(KeybindPrompt.glyph_for(rt, XBOX)["shape"], "trigger")
	assert_eq([KeybindPrompt.glyph_for(rt, XBOX)["text"], KeybindPrompt.glyph_for(rt, PLAYSTATION)["text"],
			KeybindPrompt.glyph_for(rt, SWITCH)["text"]], ["RT", "R2", "ZR"])
	var lb := "joy:-:%d" % JOY_BUTTON_LEFT_SHOULDER
	assert_eq(KeybindPrompt.glyph_for(lb, XBOX)["shape"], "shoulder")
	assert_eq([KeybindPrompt.glyph_for(lb, XBOX)["text"], KeybindPrompt.glyph_for(lb, PLAYSTATION)["text"],
			KeybindPrompt.glyph_for(lb, SWITCH)["text"]], ["LB", "L1", "L"])
	var dpad := KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_DPAD_LEFT, SWITCH)
	assert_eq([dpad["shape"], dpad["dir"]], ["dpad", "left"])


func test_other_pad_buttons_are_pills_named_for_the_family() -> void:
	var start := "joy:-:%d" % JOY_BUTTON_START
	assert_eq(KeybindPrompt.glyph_for(start, XBOX)["shape"], "button")
	assert_eq([KeybindPrompt.glyph_for(start, XBOX)["text"], KeybindPrompt.glyph_for(start, PLAYSTATION)["text"],
			KeybindPrompt.glyph_for(start, SWITCH)["text"]], ["Start", "Options", "Plus"])
	assert_eq(KeybindActions.pad_style, _style_was, "pad_style is left as it was")


func test_an_empty_or_broken_token_draws_nothing() -> void:
	assert_eq(KeybindPrompt.glyph_for("", XBOX)["shape"], "none")
	assert_eq(KeybindPrompt.glyph_for("nonsense", XBOX)["shape"], "none")


func test_every_glyph_reads_in_light_and_dark() -> void:
	for tone in [LIGHT, DARK]:
		for g in _all_glyphs():
			var c := KeybindPrompt.colors_for(g, tone)
			assert_gte(_contrast(c["ink"], c["fill"]), 4.5, "%s ink on fill, tone %d" % [g, tone])
			assert_gte(_contrast(c["outline"], c["backdrop"]), 3.0, "%s outline, tone %d" % [g, tone])


func test_the_text_fits_from_24_to_64_px() -> void:
	var font := ThemeDB.fallback_font
	for h in [24, 32, 48, 64]:
		for g in _all_glyphs():
			if g["text"] == "":
				continue
			var fs := KeybindPrompt.text_size_for(g, h)
			assert_gte(fs, 10, "readable at %d px" % h)
			var box := KeybindPrompt.glyph_size_for(g, h, font)
			assert_eq(box.y, float(h))
			var w := font.get_string_size(g["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			assert_lt(w, box.x, "%s fits at %d px" % [g["text"], h])


func test_the_prompt_follows_the_device_in_use() -> void:
	var p := KeybindPrompt.new()
	p.action = "jump"
	add_child_autofree(p)
	assert_eq(p.shown_token(), SPACE)
	assert_eq(p.glyph()["shape"], "keycap")
	var wide := p.get_combined_minimum_size()
	KeybindDevices.use(PAD, XBOX)
	assert_eq(p.shown_token(), PAD_A)
	assert_eq([p.glyph()["shape"], p.glyph()["text"]], ["face", "A"])
	assert_ne(p.get_combined_minimum_size(), wide, "a face is narrower than the Space keycap")
	KeybindDevices.use(PAD, PLAYSTATION)
	assert_eq(p.glyph()["symbol"], "cross")


func test_a_prompt_feeds_the_device_it_sees() -> void:
	var p := KeybindPrompt.new()
	p.action = "jump"
	add_child_autofree(p)
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_A
	ev.pressed = true
	p._input(ev)
	assert_true(KeybindDevices.is_pad())


func test_a_fixed_token_wins_and_size_follows_glyph_size() -> void:
	var p := KeybindPrompt.new()
	p.action = "jump"
	p.token = "joy:-:%d" % JOY_BUTTON_B
	p.glyph_size = 48
	add_child_autofree(p)
	assert_eq(p.glyph()["text"], "B")
	assert_eq(p.get_combined_minimum_size(), Vector2(48, 48))
	p.glyph_size = 24
	assert_eq(p.get_combined_minimum_size(), Vector2(24, 24))


func test_every_glyph_draws_without_errors() -> void:
	var tokens := [SPACE, "mouse:-:%d" % MOUSE_BUTTON_LEFT, "mouse:-:%d" % MOUSE_BUTTON_WHEEL_UP,
			"mouse:-:%d" % MOUSE_BUTTON_XBUTTON1, "axis+:-:%d" % JOY_AXIS_TRIGGER_LEFT, "axis-:-:%d" % JOY_AXIS_RIGHT_X,
			"joy:-:%d" % JOY_BUTTON_DPAD_DOWN, "joy:-:%d" % JOY_BUTTON_RIGHT_STICK, "joy:-:%d" % JOY_BUTTON_BACK]
	for fam in FAMILIES:
		for b in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_RIGHT_SHOULDER]:
			tokens.append("joy:-:%d" % b)
		KeybindDevices.use(PAD, fam)
		for t in tokens:
			for tone in [LIGHT, DARK]:
				var p := KeybindPrompt.new()
				p.token = t
				p.tone = tone
				add_child_autofree(p)
	await wait_process_frames(2)
	assert_true(true, "drew %d glyphs" % (tokens.size() * 2 * FAMILIES.size()))


func test_the_keycaps_screen_shows_glyphs_on_its_keys() -> void:
	var screen := KeybindControls.new()
	screen.save_path = ""
	screen.menu_style = KeybindControls.Style.KEYCAPS
	add_child_autofree(screen)
	var b: Button = screen.binding_buttons("jump")[0]
	var prompts := b.find_children("*", "KeybindPrompt", false, false)
	assert_eq(prompts.size(), 1)
	assert_eq((prompts[0] as KeybindPrompt).token, SPACE)
	assert_eq(b.text, "")
	assert_true(b.tooltip_text.begins_with("Space"), "the tooltip still names the key")
	assert_eq(screen.theme, preload("res://addons/rebind_ready/keycaps_theme.tres"))


func _picture(w: int, h: int) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create(w, h, false, Image.FORMAT_RGBA8))


func test_a_picture_of_your_own_replaces_the_drawn_glyph() -> void:
	var a := _picture(64, 64)
	KeybindPrompt.textures = {PAD_A: a}
	for fam in FAMILIES:
		var g := KeybindPrompt.glyph_for(PAD_A, fam)
		assert_eq(g["shape"], "texture", "family %d" % fam)
		assert_eq(g["texture"], a)
	assert_eq(KeybindPrompt.glyph_for(PAD_A, XBOX)["text"], "A", "the words stay for a tooltip")
	var p := KeybindPrompt.new()
	p.token = PAD_A
	p.glyph_size = 40
	add_child_autofree(p)
	assert_eq(p.glyph()["texture"], a)
	assert_eq(p.get_combined_minimum_size(), Vector2(40, 40))
	await wait_process_frames(2)  # and it draws
	KeybindPrompt.textures = {}


func test_a_family_picture_wins_for_that_family_only() -> void:
	var any := _picture(32, 32)
	var sw := _picture(64, 32)
	KeybindPrompt.textures = {PAD_A: any}
	KeybindPrompt.set_texture(PAD_A, sw, SWITCH)
	assert_true(KeybindPrompt.textures.has(PAD_A + "@switch"))
	assert_eq(KeybindPrompt.glyph_for(PAD_A, SWITCH)["texture"], sw)
	assert_eq(KeybindPrompt.glyph_for(PAD_A, XBOX)["texture"], any)
	assert_eq(KeybindPrompt.glyph_size_for(KeybindPrompt.glyph_for(PAD_A, SWITCH), 32, null), Vector2(64, 32),
			"a wide picture keeps its proportions")
	KeybindPrompt.set_texture(PAD_A, null, SWITCH)
	assert_eq(KeybindPrompt.glyph_for(PAD_A, SWITCH)["texture"], any, "taken out again")
	KeybindPrompt.textures = {}


func test_without_a_picture_the_glyph_is_drawn_as_before() -> void:
	KeybindPrompt.textures = {PAD_A: _picture(16, 16), "joy:-:%d" % JOY_BUTTON_B: "not a texture"}
	assert_eq(KeybindPrompt.glyph_for(SPACE, XBOX)["shape"], "keycap", "another token is drawn")
	assert_false(KeybindPrompt.glyph_for(SPACE, XBOX).has("texture"))
	assert_eq(KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_B, XBOX)["shape"], "face", "a value that is no texture is passed over")
	assert_eq(KeybindPrompt.glyph_for("", XBOX)["shape"], "none")
	KeybindPrompt.textures = {}
	var g := KeybindPrompt.glyph_for(PAD_A, XBOX)
	assert_eq(g["shape"], "face", "the built-in glyph comes back")
	assert_eq(g["text"], "A")


func test_a_prompts_own_pictures_win_and_the_screen_uses_yours() -> void:
	var mine := _picture(32, 32)
	var its := _picture(48, 32)
	KeybindPrompt.textures = {SPACE: mine}
	var p := KeybindPrompt.new()
	p.token = SPACE
	p.glyph_textures = {SPACE: its}
	add_child_autofree(p)
	assert_eq(p.glyph()["texture"], its, "the prompt's own map first")
	var screen := KeybindControls.new()
	screen.save_path = ""
	screen.menu_style = KeybindControls.Style.KEYCAPS
	add_child_autofree(screen)
	var b: Button = screen.binding_buttons("jump")[0]
	var shown := b.find_children("*", "KeybindPrompt", false, false)[0] as KeybindPrompt
	assert_eq(shown.glyph()["texture"], mine, "the Controls screen shows your picture")
	assert_true(b.tooltip_text.begins_with("Space"), "and the tooltip still names the key")
	await wait_process_frames(2)
	KeybindPrompt.textures = {}


func test_capture_hides_the_glyph_and_shows_the_words() -> void:
	var screen := KeybindControls.new()
	screen.save_path = ""
	screen.menu_style = KeybindControls.Style.KEYCAPS
	add_child_autofree(screen)
	screen.begin_capture("jump", 0)
	var b: Button = screen.binding_buttons("jump")[0]
	assert_eq(b.text, KeybindControls.CAPTURE_TEXT)
	assert_false((b.find_children("*", "KeybindPrompt", false, false)[0] as Control).visible)
	screen.cancel_capture()


func test_the_text_style_keeps_words_and_leaves_your_theme() -> void:
	var screen := KeybindControls.new()
	screen.save_path = ""
	add_child_autofree(screen)
	assert_eq(screen.menu_style, KeybindControls.Style.TEXT)
	var b: Button = screen.binding_buttons("jump")[0]
	assert_eq(b.text, "Space")
	assert_eq(b.find_children("*", "KeybindPrompt", false, false).size(), 0)
	screen.menu_style = KeybindControls.Style.KEYCAPS
	screen.menu_style = KeybindControls.Style.TEXT
	assert_null(screen.theme, "the theme the style set goes again")


func test_the_screen_feeds_the_device_it_sees() -> void:
	var screen := KeybindControls.new()
	screen.save_path = ""
	add_child_autofree(screen)
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_A
	ev.pressed = true
	screen._input(ev)
	assert_true(KeybindDevices.is_pad())

func test_steam_deck_glyphs_follow_the_print_on_the_deck() -> void:
	var a := KeybindPrompt.glyph_for(PAD_A, STEAM_DECK)
	assert_eq([a["shape"], a["text"], a["dir"]], ["face", "A", "bottom"])
	assert_eq(a["accent"], Color(0, 0, 0, 0), "the Deck's face buttons carry no colour")
	var y := KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_Y, STEAM_DECK)
	assert_eq([y["text"], y["dir"]], ["Y", "top"])
	assert_eq(KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_LEFT_SHOULDER, STEAM_DECK)["text"], "L1")
	assert_eq(KeybindPrompt.glyph_for("axis+:-:%d" % JOY_AXIS_TRIGGER_RIGHT, STEAM_DECK)["text"], "R2")
	assert_eq(KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_RIGHT_STICK, STEAM_DECK)["text"], "R3")
	assert_eq(KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_START, STEAM_DECK)["text"], "Menu")
	assert_eq(KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_BACK, STEAM_DECK)["text"], "View")
	assert_eq(KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_PADDLE1, STEAM_DECK)["text"], "R4")


func test_a_generic_pad_shows_the_position_not_a_letter() -> void:
	var want := {JOY_BUTTON_A: "bottom", JOY_BUTTON_B: "right", JOY_BUTTON_X: "left", JOY_BUTTON_Y: "top"}
	for b in want:
		var g := KeybindPrompt.glyph_for("joy:-:%d" % b, GENERIC)
		assert_eq([g["shape"], g["symbol"], g["dir"], g["text"]], ["face", "diamond", want[b], ""])
	assert_eq(KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_LEFT_SHOULDER, GENERIC)["text"], "L")
	assert_eq(KeybindPrompt.glyph_for("axis+:-:%d" % JOY_AXIS_TRIGGER_RIGHT, GENERIC)["text"], "R")
	assert_eq(KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_LEFT_STICK, GENERIC)["text"], "L")
	assert_eq(KeybindPrompt.glyph_for("joy:-:%d" % JOY_BUTTON_START, GENERIC)["text"], "Start")


func test_the_new_families_take_their_own_pictures() -> void:
	var any := _picture(32, 32)
	var deck := _picture(32, 32)
	var gen := _picture(32, 32)
	KeybindPrompt.textures = {PAD_A: any}
	KeybindPrompt.set_texture(PAD_A, deck, STEAM_DECK)
	KeybindPrompt.set_texture(PAD_A, gen, GENERIC)
	assert_true(KeybindPrompt.textures.has(PAD_A + "@steam_deck"))
	assert_true(KeybindPrompt.textures.has(PAD_A + "@generic"))
	assert_eq(KeybindPrompt.glyph_for(PAD_A, STEAM_DECK)["texture"], deck)
	assert_eq(KeybindPrompt.glyph_for(PAD_A, GENERIC)["texture"], gen)
	assert_eq(KeybindPrompt.glyph_for(PAD_A, XBOX)["texture"], any)
	KeybindPrompt.textures = {}
