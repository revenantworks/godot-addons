extends GutTest
## claims.json maps every sentence that promises something to the tests that
## would fail if it were false. These tests fail when a sentence is no longer
## where the list says, or when a test it names does not exist.
##
## "in" is a file beside the addon's README, "proof" names "<script>::<test>" or
## "check.py::<part>". A claim may be a part of a sentence; line breaks do not
## count.

var _tests := (get_script() as Script).resource_path.get_base_dir()
var _addon := _tests.get_base_dir()


func after_each() -> void:
	await wait_process_frames(1)
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _flat(text: String) -> String:
	return " ".join(text.replace("\n", " ").split(" ", false))


func _claims() -> Array:
	var all: Variant = JSON.parse_string(_text(_tests + "/claims.json"))
	return all if all is Array else []


func test_every_claim_still_stands_in_its_file() -> void:
	assert_gt(_claims().size(), 30, "the list can be read")
	for c in _claims():
		assert_true(_flat(_text(_addon + "/" + c["in"])).contains(_flat(c["claim"])),
				"%s says: %s" % [c["in"], c["claim"]])


func test_every_claim_names_a_test_that_exists() -> void:
	for c in _claims():
		assert_false((c["proof"] as Array).is_empty(), "no proof for: %s" % c["claim"])
		for proof in c["proof"]:
			var file: String = proof.get_slice("::", 0)
			var name: String = proof.get_slice("::", 1)
			var wanted := "\ndef %s(" % name if file == "check.py" else "\nfunc %s() -> void:" % name
			assert_true(proof.contains("::") and _text(_tests + "/" + file).contains(wanted), "%s does not exist" % proof)


func test_every_rule_of_the_readme_has_a_claim() -> void:
	var all := ""
	for c in _claims():
		all += c["claim"] + "\n"
	var rules := RegEx.create_from_string("(?m)^- ([*]{2}[^*]+[*]{2})").search_all(_text(_addon + "/README.md"))
	assert_gt(rules.size(), 4)
	for r in rules:
		assert_true(all.contains(r.get_string(1)), "no claim for the rule %s" % r.get_string(1))


func test_the_readmes_first_example_runs_as_it_stands() -> void:
	var code := _text(_addon + "/README.md").get_slice("```gdscript\n", 1).get_slice("```", 0)
	assert_string_contains(code, "KeybindStore.load()")
	var script := GDScript.new()
	script.source_code = "extends Node\n" + code.replace("KeybindStore.load()", 'KeybindStore.load("user://test_claims.cfg")')
	assert_eq(script.reload(), OK)
	var node := Node.new()
	node.set_script(script)
	add_child_autofree(node)
	assert_eq(KeybindActions.names(), ["move_left", "move_right", "jump", "fire"] as Array[String])
	var a := InputEventKey.new()
	a.physical_keycode = KEY_A
	a.pressed = true
	assert_true(InputMap.event_is_action(a, "move_left"), "A moves left")


func test_a_theme_of_the_project_reaches_the_screen() -> void:
	var look := Theme.new()
	look.set_color("font_color", "Button", Color.HOT_PINK)
	var screen := KeybindControls.new()
	screen.save_path = ""
	screen.theme = look
	add_child_autofree(screen)
	assert_eq((screen.binding_buttons("jump")[0] as Button).get_theme_color("font_color"), Color.HOT_PINK)
