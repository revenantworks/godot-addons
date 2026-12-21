extends GutTest
## Share codes, keys inside text, the panic reset and staged Apply/Discard.

const PATH := "user://test_keybind_niches.cfg"

var _screen: KeybindControls


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	KeybindDevices.reset()
	_clear()
	_screen = KeybindControls.new()
	_screen.save_path = PATH
	add_child_autofree(_screen)


func after_each() -> void:
	await wait_process_frames(1)
	KeybindAtomicFile.held_seam = Callable()
	KeybindControls.Saver.stop_trying(PATH)
	_clear()
	KeybindStore.take_notice(PATH)
	KeybindDevices.reset()
	KeybindActions.reserved = []
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _key(code: Key, ctrl := false, pressed := true) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.ctrl_pressed = ctrl
	ev.pressed = pressed
	return ev


func _live(action: String) -> Array[String]:
	var out: Array[String] = []
	for ev in InputMap.action_get_events(action):
		out.append(KeybindActions.encode(ev))
	return out


func _button(name: String) -> Button:
	return _screen.find_child(name, true, false) as Button


# A code built by hand the way the README says: RR1-, eight hex of the
# payload's SHA-256, a dash, the payload in URL-safe base64 without padding.
func _hand_code(diffs: Dictionary, prefix := "RR1") -> String:
	var payload := JSON.stringify(diffs, "", true).to_utf8_buffer()
	var b64 := Marshalls.raw_to_base64(payload).replace("+", "-").replace("/", "_").replace("=", "")
	return "%s-%s-%s" % [prefix, _sha8(payload), b64]


func _sha8(payload: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(payload)
	return ctx.finish().hex_encode().substr(0, 8)


func _glyph_text(token: String) -> String:
	return KeybindPrompt.glyph_for(token, KeybindDevices.family)["text"]


# --- share codes ---------------------------------------------------------

func test_a_share_code_carries_a_players_keys_to_another_player() -> void:
	var mine := KeybindStore.reset_all()
	mine["jump"] = ["key:-:74", "joy:-:0"]
	mine["crouch"] = []
	var code := KeybindStore.share_code(mine)
	assert_true(code.begins_with("RR1-"), "a versioned prefix: %s" % code)
	assert_eq(code, _hand_code({"crouch": [], "jump": ["key:-:74", "joy:-:0"]}),
			"only the changed actions, checked with the first 8 hex of SHA-256")
	var back := KeybindStore.from_share_code(code)
	assert_true(back["ok"], str(back))
	assert_eq(back["error"], "")
	assert_eq(back["bindings"], mine, "every action back, the unbound one too")
	# Edges: defaults make a short code that reads back as defaults; a code
	# pasted with spaces, line breaks or in lower case still reads.
	var plain := KeybindStore.share_code(KeybindStore.reset_all())
	assert_lt(plain.length(), 20, "no changes, a short code: %s" % plain)
	assert_eq(KeybindStore.from_share_code(plain)["bindings"], KeybindStore.reset_all())
	var messy := "  " + code.substr(0, 10) + "\n" + code.substr(10) + " \t"
	assert_eq(KeybindStore.from_share_code(messy)["bindings"], mine, "spaces and line breaks are dropped")
	assert_eq(KeybindStore.from_share_code("rr1-" + code.substr(4))["bindings"], mine, "the prefix in any case")


func test_a_damaged_or_foreign_share_code_is_refused_with_a_reason() -> void:
	var mine := KeybindStore.reset_all()
	mine["jump"] = ["key:-:74"]
	var code := KeybindStore.share_code(mine)
	var last := code.substr(code.length() - 1)
	var typo := code.substr(0, code.length() - 1) + ("A" if last != "A" else "B")
	for bad in [typo, code.substr(0, 4) + "00000000" + code.substr(12)]:
		var r := KeybindStore.from_share_code(bad)
		assert_false(r["ok"], "refused: %s" % bad)
		assert_eq(r["error"], KeybindStore.SHARE_DAMAGED)
		assert_eq(r["bindings"], {}, "no keys from a damaged code")
	for not_code in ["", "hello", "RR1-", "RR1-zz", "RR1-" + "A".repeat(9000)]:
		assert_eq(KeybindStore.from_share_code(not_code)["error"], KeybindStore.SHARE_NOT_CODE, "not a code: %s" % not_code.left(12))
	assert_eq(KeybindStore.from_share_code(_hand_code({"jump": ["key:-:74"]}, "RR2"))["error"],
			KeybindStore.SHARE_NEWER, "a code from a newer version says so")
	assert_eq(KeybindStore.from_share_code(_hand_code({"jump": "key:-:74"}))["error"],
			KeybindStore.SHARE_DAMAGED, "the wrong shape inside is damaged too")


func test_a_crafted_share_code_cannot_bind_a_reserved_or_unknown_key() -> void:
	KeybindActions.reserved = ["key:-:4194305"]
	var code := _hand_code({"jump": ["key:-:4194305", "nonsense", "key:-:74"], "no_such_action": ["key:-:75"]})
	var r := KeybindStore.from_share_code(code)
	assert_true(r["ok"], str(r))
	assert_eq(r["bindings"]["jump"], ["key:-:74"], "the reserved and the broken token are dropped")
	assert_false((r["bindings"] as Dictionary).has("no_such_action"), "an action this game lacks is ignored")


# --- prompts inside text -------------------------------------------------

func test_action_tags_in_text_show_the_key_on_the_device_in_use() -> void:
	var text := KeybindRichText.expand("Press [action=jump] to jump.")
	assert_eq(text, "Press [b]%s[/b] to jump." % _glyph_text("key:-:32"))
	KeybindDevices.use(KeybindDevices.Kind.PAD, KeybindActions.PadStyle.XBOX)
	assert_eq(KeybindRichText.expand("Press [action=jump]"), "Press [b]%s[/b]" % _glyph_text("joy:-:0"))
	# Edges: an action the game lacks stays as written; an action with no
	# binding says so; a picture you gave is used, sized to the line.
	assert_eq(KeybindRichText.expand("[action=no_such]"), "[action=no_such]")
	InputMap.action_erase_events("crouch")
	assert_eq(KeybindRichText.expand("[action=crouch]"), "[b]Not bound[/b]")
	var picture := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	picture.resource_path = "res://test_niches_glyph.png"
	KeybindPrompt.set_texture("joy:-:0", picture)
	assert_eq(KeybindRichText.expand("[action=jump]", 20), "[img height=20]res://test_niches_glyph.png[/img]")
	KeybindPrompt.set_texture("joy:-:0", null)


func test_a_rich_text_label_follows_a_rebind_and_a_device_change() -> void:
	var label := KeybindRichText.new()
	label.source_text = "Press [action=jump] to jump."
	add_child_autofree(label)
	assert_true(label.bbcode_enabled)
	assert_eq(label.text, "Press [b]%s[/b] to jump." % _glyph_text("key:-:32"))
	_screen.begin_capture("jump", 0)
	assert_true(_screen.capture_event(_key(KEY_J)))
	assert_eq(label.text, "Press [b]%s[/b] to jump." % _glyph_text("key:-:74"), "the rebind reached the text")
	KeybindDevices.use(KeybindDevices.Kind.PAD, KeybindActions.PadStyle.XBOX)
	assert_eq(label.text, "Press [b]%s[/b] to jump." % _glyph_text("joy:-:0"), "the pad's button once a pad is used")


# --- panic reset ---------------------------------------------------------

func test_the_reset_flag_puts_the_default_controls_back_and_keeps_the_old_file() -> void:
	var mine := KeybindStore.reset_all()
	mine["jump"] = ["key:-:74"]
	assert_eq(KeybindStore.save(mine, {"volume": 3}, PATH), OK)
	KeybindStore.apply(KeybindStore.load(PATH)["bindings"])
	KeybindStore.take_notice(PATH)
	var never := func(_token: String) -> bool: return false
	assert_false(KeybindStore.panic_reset_if_asked(PATH, PackedStringArray(["--fullscreen"]), never), "no flag, no reset")
	assert_eq(_live("jump"), ["key:-:74"])
	assert_true(KeybindStore.panic_reset_if_asked(PATH, PackedStringArray(["--", "--reset-controls"]), never))
	assert_eq(_live("jump"), ["key:-:32", "joy:-:0"], "the defaults are live")
	assert_string_contains(KeybindStore.last_notice(PATH), KeybindStore.PANIC_NOTICE, false)
	var read := KeybindStore.load(PATH, false)
	assert_eq(read["bindings"], KeybindStore.reset_all(), "the defaults are saved")
	assert_eq(read["settings"].get("volume"), 3, "the settings stay")
	assert_string_contains(FileAccess.get_file_as_string(PATH + ".bak"), "key:-:74", false)


func test_holding_the_panic_keys_or_pad_buttons_at_start_asks_for_a_reset() -> void:
	var args := PackedStringArray(["--fullscreen"])
	var holding := func(tokens: Array) -> Callable:
		return func(token: String) -> bool: return tokens.has(token)
	assert_eq(KeybindStore.PANIC_FLAG, "--reset-controls")
	assert_true(KeybindStore.wants_panic_reset(args, holding.call(KeybindStore.panic_keys)), "Ctrl+Shift+Backspace")
	assert_true(KeybindStore.wants_panic_reset(args, holding.call(KeybindStore.panic_pad)), "View+Menu on a pad")
	assert_false(KeybindStore.wants_panic_reset(args, holding.call(KeybindStore.panic_keys.slice(0, 2))), "two of three keys is not enough")
	assert_false(KeybindStore.wants_panic_reset(args, holding.call([])))
	assert_true(KeybindStore.wants_panic_reset(PackedStringArray(["--reset-controls"]), holding.call([])))
	assert_eq(KeybindStore.panic_keys, ["key:-:%d" % KEY_CTRL, "key:-:%d" % KEY_SHIFT, "key:-:%d" % KEY_BACKSPACE])
	assert_eq(KeybindStore.panic_pad, ["joy:-:%d" % JOY_BUTTON_BACK, "joy:-:%d" % JOY_BUTTON_START])


# --- staged Apply/Discard ------------------------------------------------

func test_a_staged_screen_changes_nothing_until_apply() -> void:
	assert_false(_button("Apply").is_visible_in_tree(), "off by default")
	_screen.staged = true
	assert_true(_button("Apply").is_visible_in_tree())
	assert_true(_button("Discard").is_visible_in_tree())
	watch_signals(_screen)
	_screen.begin_capture("jump", 0)
	assert_true(_screen.capture_event(_key(KEY_J)))
	assert_eq(_screen.bindings["jump"], ["key:-:74", "joy:-:0"], "the screen shows the change")
	assert_eq(_live("jump"), ["key:-:32", "joy:-:0"], "the game still plays with the old keys")
	assert_false(FileAccess.file_exists(PATH), "nothing saved yet")
	assert_true(_screen.has_pending())
	assert_signal_not_emitted(_screen, "bindings_changed")
	_button("Apply").pressed.emit()
	assert_eq(_live("jump"), ["key:-:74", "joy:-:0"])
	assert_eq(KeybindStore.load(PATH, false)["bindings"]["jump"], ["key:-:74", "joy:-:0"])
	assert_false(_screen.has_pending())
	assert_signal_emitted(_screen, "bindings_changed")


func test_discard_or_close_puts_the_last_applied_keys_back() -> void:
	_screen.staged = true
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_J))
	_screen.reset_all()
	_button("Discard").pressed.emit()
	assert_eq(_screen.bindings, KeybindStore.reset_all(), "back to what was applied")
	assert_false(_screen.has_pending())
	assert_eq((_screen.binding_buttons("jump")[0] as Button).text, KeybindActions.label("key:-:32"))
	_screen.begin_capture("jump", 0)
	_screen.capture_event(_key(KEY_K))
	_button("Close").pressed.emit()
	assert_false(_screen.has_pending(), "closing drops the change")
	assert_eq(_live("jump"), ["key:-:32", "joy:-:0"])
	assert_false(FileAccess.file_exists(PATH))


# --- share codes on the screen -------------------------------------------

func test_the_screen_exports_and_imports_a_share_code() -> void:
	assert_false(_button("CopyCode").is_visible_in_tree(), "off by default")
	_screen.show_share_codes = true
	assert_true(_button("CopyCode").is_visible_in_tree())
	assert_true(_button("PasteCode").is_visible_in_tree())
	var theirs := KeybindStore.reset_all()
	theirs["jump"] = ["key:-:74"]
	assert_true(_screen.import_code(KeybindStore.share_code(theirs)))
	assert_eq(_live("jump"), ["key:-:74"], "applied")
	assert_eq(KeybindStore.load(PATH, false)["bindings"]["jump"], ["key:-:74"], "saved")
	assert_eq(_screen.export_code(), KeybindStore.share_code(theirs))
	assert_false(_screen.import_code("hello"))
	assert_eq(_screen.status_text, KeybindStore.SHARE_NOT_CODE)
	assert_eq(_live("jump"), ["key:-:74"], "a bad code changes nothing")
