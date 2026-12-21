extends GutTest
## KeybindControls.menu_style: the looks of the Controls screen.

const S := KeybindControls.Style
const LIGHT := KeybindPrompt.Tone.LIGHT
const DARK := KeybindPrompt.Tone.DARK
## A var: an array of another script's enum values is not a constant expression.
var LOOKS := [S.KEYCAPS, S.COMPACT, S.PAPER]


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindDevices.reset()


func after_each() -> void:
	await wait_process_frames(1)
	KeybindDevices.reset()
	KeybindActions.reserved = []
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


## The WCAG contrast ratio, on linear light.
func _contrast(a: Color, b: Color) -> float:
	var la := a.srgb_to_linear().get_luminance() + 0.05
	var lb := b.srgb_to_linear().get_luminance() + 0.05
	return maxf(la, lb) / minf(la, lb)


func _screen(style: KeybindControls.Style) -> KeybindControls:
	var screen := KeybindControls.new()
	screen.save_path = ""
	screen.menu_style = style
	add_child_autofree(screen)
	return screen


## The glyph on the first binding of `action`, or null when the button has words.
func _glyph(screen: KeybindControls, action: String = "jump") -> KeybindPrompt:
	var b: Button = screen.binding_buttons(action)[0]
	var found := b.find_children("*", "KeybindPrompt", false, false)
	return found[0] if found.size() > 0 else null


func _name_width(screen: KeybindControls, action: String = "jump") -> float:
	return (screen._row_line(action).get_child(0) as Control).custom_minimum_size.x


func test_there_are_four_looks_and_text_is_the_default() -> void:
	assert_eq(S.keys(), ["TEXT", "KEYCAPS", "COMPACT", "PAPER"])
	var screen := KeybindControls.new()
	assert_eq(screen.menu_style, S.TEXT)
	screen.free()


func test_each_look_brings_a_theme_of_its_own() -> void:
	var seen := []
	for style in LOOKS:
		var screen := _screen(style)
		assert_not_null(screen.theme, "%s has a theme" % S.keys()[style])
		assert_false(screen.theme in seen, "%s has a theme of its own" % S.keys()[style])
		seen.append(screen.theme)
		assert_not_null(_glyph(screen), "%s draws glyphs" % S.keys()[style])


func test_one_property_switches_the_look_while_it_runs() -> void:
	var screen := _screen(S.TEXT)
	for style in LOOKS + [S.KEYCAPS]:
		screen.menu_style = style
		assert_eq(screen.theme, KeybindControls.STYLE_THEMES[style])
		assert_not_null(_glyph(screen))
	screen.menu_style = S.TEXT
	assert_null(screen.theme, "the look's theme goes again")
	assert_null(_glyph(screen))
	assert_eq((screen.binding_buttons("jump")[0] as Button).text, "Space")


func test_a_theme_of_your_own_wins() -> void:
	var mine := Theme.new()
	var screen := KeybindControls.new()
	screen.save_path = ""
	screen.theme = mine
	add_child_autofree(screen)
	for style in LOOKS:
		screen.menu_style = style
		assert_eq(screen.theme, mine)
		assert_not_null(_glyph(screen), "the glyphs come all the same")
	screen.menu_style = S.TEXT
	assert_eq(screen.theme, mine)


func test_compact_fits_more_on_the_screen() -> void:
	var big := _screen(S.KEYCAPS)
	var small := _screen(S.COMPACT)
	assert_eq(_glyph(small).glyph_size, 24)
	assert_gt(_glyph(big).glyph_size, 24)
	assert_lt(small._em(), big._em(), "smaller text")
	assert_lt(_name_width(small), _name_width(big), "a narrower name column")
	var b: Button = small.binding_buttons("jump")[0]
	var k: Button = big.binding_buttons("jump")[0]
	assert_lt(b.get_combined_minimum_size().y, k.get_combined_minimum_size().y, "lower keys")


func test_paper_is_a_light_look_with_light_glyphs() -> void:
	var paper := _screen(S.PAPER)
	var ground := (paper.theme.get_stylebox("panel", "PanelContainer") as StyleBoxFlat).bg_color
	assert_gt(ground.srgb_to_linear().get_luminance(), 0.6, "a light ground")
	assert_eq(_glyph(paper).resolved_tone(), LIGHT)
	assert_eq(_glyph(_screen(S.KEYCAPS)).resolved_tone(), DARK)
	assert_eq(_glyph(_screen(S.COMPACT)).resolved_tone(), DARK)


func test_every_look_reads() -> void:
	for style in LOOKS:
		var t: Theme = KeybindControls.STYLE_THEMES[style]
		var name: String = S.keys()[style]
		var ground := (t.get_stylebox("panel", "PanelContainer") as StyleBoxFlat).bg_color
		var key := (t.get_stylebox("normal", "KeybindKey") as StyleBoxFlat).bg_color
		var button := (t.get_stylebox("normal", "Button") as StyleBoxFlat).bg_color
		var focus := (t.get_stylebox("focus", "Button") as StyleBoxFlat).border_color
		assert_gte(_contrast(t.get_color("font_color", "Label"), ground), 4.5, "%s: words on the ground" % name)
		assert_gte(_contrast(t.get_color("font_color", "Button"), key), 4.5, "%s: words on a key" % name)
		assert_gte(_contrast(t.get_color("font_color", "Button"), button), 4.5, "%s: words on a button" % name)
		assert_gte(_contrast(focus, ground), 3.0, "%s: the focus ring" % name)


func test_the_glyphs_follow_the_device_in_every_look() -> void:
	for style in LOOKS:
		var screen := _screen(style)
		assert_eq(_glyph(screen).token, "key:-:%d" % KEY_SPACE)
		KeybindDevices.use(KeybindDevices.Kind.PAD, KeybindActions.PadStyle.PLAYSTATION)
		await wait_process_frames(1)
		var pad: Button = screen.binding_buttons("jump")[1]
		var p := pad.find_children("*", "KeybindPrompt", false, false)[0] as KeybindPrompt
		assert_eq(p.glyph().get("symbol"), "cross", "%s follows the pad" % S.keys()[style])
		KeybindDevices.reset()
