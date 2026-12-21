extends GutTest
## KeybindKenney: Kenney's Input Prompts (CC0) as an optional prompt style, put in
## through the per-family override of KeybindPrompt.textures.

const XBOX := KeybindActions.PadStyle.XBOX
const PLAYSTATION := KeybindActions.PadStyle.PLAYSTATION
const SWITCH := KeybindActions.PadStyle.SWITCH
const STEAM_DECK := KeybindActions.PadStyle.STEAM_DECK
const GENERIC := KeybindActions.PadStyle.GENERIC
const SHIPPED := [XBOX, PLAYSTATION, SWITCH, STEAM_DECK]

var PAD_A := "joy:-:" + str(JOY_BUTTON_A)
var KEY_W_TOKEN := "key:-:" + str(KEY_W)
var CLICK := "mouse:-:" + str(MOUSE_BUTTON_LEFT)


func after_each() -> void:
	KeybindKenney.stop()
	KeybindPrompt.textures = {}
	await wait_process_frames(1)


func _picture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))


func _file(glyph: Dictionary) -> String:
	return (glyph["texture"] as Texture2D).resource_path.get_file()


func test_the_drawn_prompts_stay_the_default() -> void:
	assert_false(KeybindKenney.in_use())
	assert_eq(KeybindPrompt.glyph_for(PAD_A, XBOX)["shape"], "face")
	assert_eq(KeybindPrompt.glyph_for(KEY_W_TOKEN, XBOX)["shape"], "keycap")
	assert_eq(KeybindPrompt.glyph_for(CLICK, XBOX)["shape"], "mouse")


func test_use_shows_kenneys_pictures_for_each_pad_family_and_the_keyboard() -> void:
	var added := KeybindKenney.use()
	assert_gt(added, 150, "keyboard, mouse and four pad families")
	assert_true(KeybindKenney.in_use())
	var faces := {XBOX: "xbox_button_color_a.png", PLAYSTATION: "playstation_button_color_cross.png",
			SWITCH: "switch_button_b.png", STEAM_DECK: "steamdeck_button_a.png"}
	for fam in SHIPPED:
		var g := KeybindPrompt.glyph_for(PAD_A, fam)
		assert_eq(g["shape"], "texture", "family %d" % fam)
		assert_eq(_file(g), faces[fam])
		assert_eq(_file(KeybindPrompt.glyph_for(KEY_W_TOKEN, fam)), "keyboard_w.png")
		assert_eq(_file(KeybindPrompt.glyph_for(CLICK, fam)), "mouse_left.png")
	assert_eq(_file(KeybindPrompt.glyph_for("axis-:-:" + str(JOY_AXIS_LEFT_Y), XBOX)), "xbox_stick_l_up.png")
	assert_eq(_file(KeybindPrompt.glyph_for("axis+:-:" + str(JOY_AXIS_TRIGGER_RIGHT), PLAYSTATION)),
			"playstation_trigger_r2.png")
	assert_eq(_file(KeybindPrompt.glyph_for("modL:-:" + str(KEY_SHIFT), XBOX)), "keyboard_shift.png")
	assert_eq(KeybindPrompt.glyph_for(PAD_A, XBOX)["text"], "A", "the words stay for a tooltip")


func test_a_switch_picture_follows_the_button_position() -> void:
	KeybindKenney.use()
	# Godot's A is the bottom face button; on a Switch pad that button is printed B.
	assert_eq(_file(KeybindPrompt.glyph_for(PAD_A, SWITCH)), "switch_button_b.png")
	assert_eq(_file(KeybindPrompt.glyph_for("joy:-:" + str(JOY_BUTTON_B), SWITCH)), "switch_button_a.png")
	assert_eq(_file(KeybindPrompt.glyph_for("joy:-:" + str(JOY_BUTTON_X), SWITCH)), "switch_button_y.png")
	assert_eq(_file(KeybindPrompt.glyph_for("joy:-:" + str(JOY_BUTTON_Y), SWITCH)), "switch_button_x.png")


func test_a_generic_pad_and_a_combo_stay_drawn() -> void:
	KeybindKenney.use()
	assert_eq(KeybindPrompt.glyph_for(PAD_A, GENERIC)["shape"], "face", "the drawn diamond shows which button")
	assert_eq(KeybindPrompt.glyph_for("key:C:" + str(KEY_S), XBOX)["shape"], "keycap", "Ctrl+S has no one picture")


func test_use_keeps_the_pictures_you_set() -> void:
	var mine := _picture()
	var deck := _picture()
	KeybindPrompt.textures = {PAD_A: mine, KEY_W_TOKEN: mine}
	KeybindPrompt.set_texture(CLICK, deck, STEAM_DECK)
	KeybindKenney.use()
	for fam in SHIPPED:
		assert_eq(KeybindPrompt.glyph_for(PAD_A, fam)["texture"], mine, "family %d" % fam)
		assert_eq(KeybindPrompt.glyph_for(KEY_W_TOKEN, fam)["texture"], mine)
	assert_eq(KeybindPrompt.glyph_for(CLICK, STEAM_DECK)["texture"], deck)
	assert_eq(_file(KeybindPrompt.glyph_for(CLICK, XBOX)), "mouse_left.png")


func test_stop_brings_the_drawn_prompts_back_and_keeps_yours() -> void:
	var mine := _picture()
	KeybindPrompt.textures = {KEY_W_TOKEN: mine}
	KeybindKenney.use()
	var p := KeybindPrompt.new()
	p.token = PAD_A
	add_child_autofree(p)
	assert_eq(p.glyph()["shape"], "texture")
	KeybindKenney.stop()
	assert_false(KeybindKenney.in_use())
	assert_eq(KeybindPrompt.textures, {KEY_W_TOKEN: mine})
	assert_eq(p.glyph()["shape"], "face")
	await wait_process_frames(2)


func test_every_mapped_picture_ships_with_kenneys_licence() -> void:
	var table := KeybindKenney.table()
	assert_gt(table.size(), 150)
	for key: String in table:
		var path: String = KeybindKenney.FOLDER + "/" + table[key] + ".png"
		assert_true(ResourceLoader.exists(path), path)
	var licence := FileAccess.get_file_as_string(KeybindKenney.FOLDER + "/License.txt")
	assert_string_contains(licence, "Kenney")
	assert_string_contains(licence, "Creative Commons Zero, CC0")
