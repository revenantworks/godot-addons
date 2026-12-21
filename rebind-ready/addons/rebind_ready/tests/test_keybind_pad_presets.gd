extends GutTest
## The pad presets (Left-hand pad, Right-hand pad, Southpaw) and lint(), the
## advice on an action whose only defaults are chords or combos.


func before_each() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.reserved = []
	KeybindActions.presets = {}


func after_all() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.reserved = []
	KeybindActions.presets = {}


func test_left_hand_pad_moves_every_button_to_the_left_half() -> void:
	var p := KeybindActions.preset("Left-hand pad")
	assert_eq(p["move_up"], ["key:-:87", "key:-:4194320", "axis-:-:1"], "the left stick stays")
	assert_eq(p["jump"], ["key:-:32", "joy:-:12"], "A goes to the d-pad's down")
	assert_eq(p["interact"], ["key:-:69", "joy:-:13"], "X goes to the d-pad's left")
	assert_eq(p["crouch"], ["key:-:67", "joy:-:14"], "B goes to the d-pad's right")
	assert_eq(p["attack"], ["mouse:-:1", "axis+:-:4"], "the right trigger goes to the left one")
	assert_eq(p["pause"], ["key:-:4194305", "joy:-:4"], "Start goes to Back")
	assert_eq(p["zoom_in"], KeybindActions.row_of("zoom_in")["defaults"], "the keyboard keeps every key")


func test_right_hand_pad_moves_every_button_to_the_right_half() -> void:
	var p := KeybindActions.preset("Right-hand pad")
	assert_eq(p["move_up"], ["key:-:87", "key:-:4194320", "axis-:-:3"], "movement goes to the right stick")
	assert_eq(p["move_right"], ["key:-:68", "key:-:4194321", "axis+:-:2"])
	assert_eq(p["jump"], ["key:-:32", "joy:-:0"], "a right-half button stays")
	assert_eq(p["attack"], ["mouse:-:1", "axis+:-:5"])
	assert_eq(p["pause"], ["key:-:4194305", "joy:-:6"])


func test_southpaw_trades_the_sticks_and_their_clicks() -> void:
	KeybindActions.configure([
		{"name": "move_left", "defaults": ["key:-:65", "axis-:-:0"]},
		{"name": "look_up", "defaults": ["axis-:-:3"]},
		{"name": "sprint", "defaults": ["joy:-:7"]},
		{"name": "melee", "defaults": ["joy:-:8"]},
		{"name": "both", "defaults": ["combo:joy:-:7&joy:-:8"]},
		{"name": "jump", "defaults": ["joy:-:0"]},
	])
	var p := KeybindActions.preset("Southpaw")
	assert_eq(p["move_left"], ["key:-:65", "axis-:-:2"])
	assert_eq(p["look_up"], ["axis-:-:1"])
	assert_eq(p["sprint"], ["joy:-:8"])
	assert_eq(p["melee"], ["joy:-:7"])
	assert_eq(p["both"], ["combo:joy:-:8&joy:-:7"], "a combo's parts trade too")
	assert_eq(p["jump"], ["joy:-:0"], "a face button stays")


func test_a_taken_button_gives_way_to_a_spare_on_the_near_half() -> void:
	KeybindActions.configure([
		{"name": "map", "defaults": ["joy:-:12"]},
		{"name": "jump", "defaults": ["joy:-:0", "key:-:32"]},
	])
	var p := KeybindActions.preset("Left-hand pad")
	assert_eq(p["map"], ["joy:-:12"], "an action already on the left keeps its button")
	assert_eq(p["jump"], ["key:-:32", "joy:-:11"], "A's place is taken, so the first free d-pad button")


func test_an_action_with_no_free_button_is_named() -> void:
	var rows := []
	for i in 9:
		rows.append({"name": "near_%d" % i, "defaults": [["joy:-:11", "joy:-:12", "joy:-:13", "joy:-:14",
			"joy:-:9", "axis+:-:4", "joy:-:7", "joy:-:4", "axis-:-:0"][i]]})
	rows.append({"name": "far", "label": "Far", "defaults": ["joy:-:0"]})
	KeybindActions.configure(rows)
	var warnings := []
	var p := KeybindActions.preset("Left-hand pad", warnings)
	assert_eq(p["far"], [], "nothing is left for it")
	assert_eq(warnings.size(), 1)
	assert_string_contains(str(warnings), "Far")


func test_a_pad_preset_never_takes_a_reserved_button() -> void:
	KeybindActions.reserved = ["joy:-:12"]
	var warnings := []
	var p := KeybindActions.preset("Left-hand pad", warnings)
	assert_false(p["jump"].has("joy:-:12"))
	assert_true(p["jump"].any(func(t: String) -> bool: return KeybindActions.is_pad_token(t)), "it gets a spare instead")
	assert_eq(warnings.size(), 1)


func test_a_pad_preset_starts_a_profile() -> void:
	var bindings := KeybindStore.reset_all()
	var path := "user://test_pad_presets.cfg"
	assert_eq(KeybindStore.copy_profile(bindings, "Southpaw", "Southpaw", path), OK)
	assert_true(KeybindStore.profile_names(path).has("Southpaw"))
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_lint_names_an_action_with_only_chords_or_combos() -> void:
	var rows := [
		{"name": "save", "defaults": ["key:C:83"]},
		{"name": "dodge", "defaults": ["combo:joy:-:9&joy:-:10", "key:CS:68"]},
		{"name": "zoom", "defaults": ["key:S:61", "key:-:61"]},
		{"name": "jump", "defaults": ["key:-:32"]},
		{"name": "unbound", "defaults": []},
	]
	var lines := KeybindActions.lint(rows)
	assert_eq(lines.size(), 2, str(lines))
	assert_string_contains(lines[0], "save")
	assert_string_contains(lines[1], "dodge")
	assert_eq(KeybindActions.lint(KeybindActions.DEFAULT_ACTIONS), [], "the shipped table needs no advice")
	assert_true(KeybindActions.lint_in_editor, "on at first")
	assert_eq(KeybindActions.configure(rows), OK, "advice never refuses a table")
