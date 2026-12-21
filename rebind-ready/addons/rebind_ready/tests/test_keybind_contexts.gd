extends GutTest
## Contexts: every action belongs to one (gameplay, menu, or a name of your own).
## One key may serve one action in each context; inside a context it still
## belongs to one action. The "global" context shares with every other one.

const PATH := "user://test_keybind_contexts.cfg"
const MOVE := KeybindStore.ConflictRule.MOVE
const REFUSE := KeybindStore.ConflictRule.REFUSE

var SPACE := "key:-:%d" % KEY_SPACE
var ENTER := "key:-:%d" % KEY_ENTER
var ESCAPE := "key:-:%d" % KEY_ESCAPE
var C := "key:-:%d" % KEY_C
var H := "key:-:%d" % KEY_H
var K := "key:-:%d" % KEY_K
var F12 := "key:-:%d" % KEY_F12


func _table() -> Array[Dictionary]:
	return [
		{"name": "jump", "label": "Jump", "group": "Moves", "defaults": [SPACE, "joy:-:0"]},
		{"name": "confirm", "label": "Confirm", "group": "Menu", "context": "menu", "defaults": [SPACE, ENTER]},
		{"name": "crouch", "label": "Crouch", "group": "Moves", "context": "gameplay", "defaults": [C]},
		{"name": "back", "label": "Back", "group": "Menu", "context": "menu", "defaults": [ESCAPE]},
		{"name": "honk", "label": "Honk", "context": "vehicle", "defaults": [H]},
		{"name": "screenshot", "label": "Screenshot", "context": "global", "defaults": [F12]},
	]


func before_each() -> void:
	KeybindActions.reserved = []
	KeybindActions.dev_keys = true
	KeybindStore.conflict_rule = MOVE
	assert_eq(KeybindActions.configure(_table()), OK, "the table of the test is fine")
	KeybindActions.install()
	_clear()


func after_each() -> void:
	await wait_process_frames(1)
	for ctx in ["gameplay", "menu", "vehicle", "global"]:
		KeybindActions.set_context_enabled(ctx, true)
	KeybindStore.conflict_rule = MOVE
	_clear()
	for name in ["ui_rr_ok", "rr_fire"]:
		if InputMap.has_action(name):
			InputMap.erase_action(name)
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()


func _clear() -> void:
	for p in [PATH, PATH + ".tmp", PATH + ".bak", PATH + ".bad", PATH + ".new"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _tokens(action: String) -> Array[String]:
	var out: Array[String] = []
	for ev in InputMap.action_get_events(action):
		out.append(KeybindActions.encode(ev))
	return out


func test_a_row_without_a_context_plays_in_gameplay() -> void:
	assert_eq(KeybindActions.row_of("jump")["context"], KeybindActions.CONTEXT_GAMEPLAY)
	assert_eq(KeybindActions.context_of("jump"), "gameplay")
	assert_eq(KeybindActions.context_of("confirm"), "menu")
	assert_eq(KeybindActions.context_of("no_such_action"), "gameplay", "a name the table lacks reads as gameplay")


func test_the_contexts_come_in_table_order() -> void:
	assert_eq(KeybindActions.contexts(), ["gameplay", "menu", "vehicle", "global"] as Array[String])


func test_two_contexts_may_share_a_default() -> void:
	assert_eq(KeybindActions.validate(_table()), [] as Array[String])
	assert_true(KeybindActions.holds(KeybindActions.defaults_for("jump"), SPACE))
	assert_true(KeybindActions.holds(KeybindActions.defaults_for("confirm"), SPACE))


func test_one_context_may_not_share_a_default() -> void:
	var rows := _table()
	rows[2]["defaults"] = [SPACE]  # crouch, gameplay, like jump
	var problems := KeybindActions.validate(rows)
	assert_eq(problems.size(), 1)
	assert_string_contains(problems[0], "'jump' and 'crouch'")


func test_the_global_context_shares_with_every_other() -> void:
	var rows := _table()
	rows[3]["defaults"] = [F12]  # back, menu; screenshot is global
	assert_eq(KeybindActions.validate(rows).size(), 1)
	assert_true(KeybindActions.share_context("screenshot", "back"))
	assert_true(KeybindActions.share_context("honk", "screenshot"))
	assert_false(KeybindActions.share_context("honk", "jump"))
	assert_true(KeybindActions.share_context("jump", "crouch"))


func test_a_context_is_a_name() -> void:
	assert_eq(KeybindActions.validate([{"name": "a", "defaults": [], "context": ""}]).size(), 1)
	assert_eq(KeybindActions.validate([{"name": "a", "defaults": [], "context": 3}]).size(), 1)
	assert_eq(KeybindActions.validate([{"name": "a", "defaults": [], "context": &"menu"}]).size(), 0)


func test_the_input_map_sorts_ui_actions_into_the_menu() -> void:
	for name in ["ui_rr_ok", "rr_fire"]:
		InputMap.add_action(name)
		var ev := InputEventKey.new()
		ev.keycode = KEY_SPACE
		InputMap.action_add_event(name, ev)
	var rows := KeybindActions.from_input_map(["ui_rr_ok", "rr_fire"])
	assert_eq(rows[0]["context"], "menu")
	assert_eq(rows[1]["context"], "gameplay")
	assert_eq(rows[0]["defaults"], rows[1]["defaults"], "both hold Space")
	assert_eq(KeybindActions.configure(rows), OK, "a menu key and a game key may be one key")
	var mine := KeybindActions.from_input_map(["ui_rr_ok", "rr_fire"], "", "vehicle")
	assert_eq(mine[0]["context"], "vehicle")
	assert_eq(mine[1]["context"], "vehicle")
	assert_eq(KeybindActions.validate(mine).size(), 1, "in one context they clash")


func test_a_new_key_moves_only_inside_its_context() -> void:
	var b := KeybindStore.reset_all()
	var r := KeybindStore.rebind(b, "crouch", 0, SPACE)
	assert_eq(r["displaced"], "jump")
	assert_eq(r["bindings"]["confirm"], [SPACE, ENTER], "the menu keeps Space")
	r = KeybindStore.rebind(b, "back", 0, SPACE)
	assert_eq(r["displaced"], "confirm")
	assert_true(KeybindActions.holds(r["bindings"]["jump"], SPACE), "the game keeps Space")
	r = KeybindStore.rebind(b, "honk", 0, SPACE)
	assert_eq(r["displaced"], "")
	assert_eq(r["holder"], "")
	r = KeybindStore.rebind(b, "screenshot", 0, SPACE)
	assert_false(KeybindActions.holds(r["bindings"]["jump"], SPACE), "a global key leaves the game")
	assert_false(KeybindActions.holds(r["bindings"]["confirm"], SPACE), "and the menu")
	r = KeybindStore.rebind(b, "honk", 0, F12)
	assert_eq(r["displaced"], "screenshot", "a global key is in every context")


func test_refuse_counts_only_its_own_context() -> void:
	var b := KeybindStore.reset_all()
	assert_true(KeybindStore.rebind(b, "honk", 0, SPACE, REFUSE)["ok"])
	assert_false(KeybindStore.rebind(b, "crouch", 0, SPACE, REFUSE)["ok"])


func test_a_swap_counts_only_its_own_context() -> void:
	var b := KeybindStore.reset_all()
	var r := KeybindStore.rebind(b, "crouch", 0, SPACE, KeybindStore.ConflictRule.SWAP)
	assert_eq(r["displaced"], "jump")
	assert_true(KeybindActions.holds(r["bindings"]["jump"], C), "jump takes crouch's old key")
	assert_eq(r["bindings"]["confirm"], [SPACE, ENTER], "the menu keeps Space and gets no C")
	r = KeybindStore.rebind(b, "honk", 0, SPACE, KeybindStore.ConflictRule.SWAP)
	assert_eq(r["displaced"], "")
	assert_false(KeybindActions.holds(r["bindings"]["jump"], H), "no swap across contexts")


func test_owner_of_looks_in_the_context_of_an_action() -> void:
	var b := KeybindStore.reset_all()
	assert_ne(KeybindStore.owner_of(b, SPACE), "")
	assert_eq(KeybindStore.owner_of(b, SPACE, "back"), "confirm")
	assert_eq(KeybindStore.owner_of(b, SPACE, "crouch"), "jump")
	assert_eq(KeybindStore.owner_of(b, SPACE, "honk"), "")


func test_a_reset_takes_keys_back_only_inside_its_context() -> void:
	var b := KeybindStore.reset_all()
	b = KeybindStore.rebind(b, "honk", 0, ESCAPE)["bindings"]
	b = KeybindStore.rebind(b, "confirm", 0, ESCAPE)["bindings"]
	assert_eq(b["back"], [], "the menu's Escape moved to confirm")
	b = KeybindStore.reset_action(b, "back")
	assert_eq(b["back"], [ESCAPE])
	assert_false(KeybindActions.holds(b["confirm"], ESCAPE), "confirm gives it back")
	assert_eq(b["honk"], [ESCAPE], "the vehicle keeps its Escape")


func test_resolve_strips_only_inside_a_context() -> void:
	var b := {"jump": [SPACE], "confirm": [SPACE], "crouch": [SPACE]}
	var out := KeybindStore.resolve(b, ["crouch"] as Array[String])
	assert_eq(out["jump"], [])
	assert_eq(out["confirm"], [SPACE])


func test_a_saved_file_keeps_a_key_two_contexts_share() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", KeybindStore.VERSION)
	cfg.set_value("bindings", "jump", [SPACE])
	cfg.set_value("bindings", "confirm", [SPACE])
	cfg.set_value("bindings", "crouch", [SPACE])
	var got := KeybindStore.parse(cfg, KeybindActions.actions)
	assert_eq(got["bindings"]["jump"], [SPACE])
	assert_eq(got["bindings"]["confirm"], [SPACE], "another context may hold it too")
	assert_eq(got["bindings"]["crouch"], [], "the same context may not")
	assert_eq(got["keyless"].size(), 1)


func test_the_screen_groups_its_rows_by_context() -> void:
	var s := KeybindControls.new()
	s.save_path = PATH
	add_child_autofree(s)
	await wait_process_frames(1)
	assert_eq(s.visible_actions(), ["jump", "crouch", "confirm", "back", "honk", "screenshot"] as Array[String])
	var heads := []
	for c in s.find_children("Context_*", "Label", true, false):
		heads.append((c as Label).text)
	assert_eq(heads, ["Gameplay", "Menu", "Vehicle", "Everywhere"])
	var game := s.find_child("Context_gameplay", true, false) as Label
	var menu := s.find_child("Context_menu", true, false) as Label
	assert_eq(game.get_meta("context"), "gameplay")
	assert_lt(game.get_index(), menu.get_index())


func test_a_screen_with_one_context_shows_no_context_heading() -> void:
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	var s := KeybindControls.new()
	s.save_path = PATH
	add_child_autofree(s)
	await wait_process_frames(1)
	assert_eq(s.find_children("Context_*", "Label", true, false).size(), 0)
	var order: Array[String] = []
	for n in KeybindActions.names():
		if not KeybindActions.row_of(n)["dev_only"]:
			order.append(n)
	assert_eq(s.visible_actions(), order, "table order as before")


func test_a_context_turned_off_lets_go_of_its_keys_and_keeps_them() -> void:
	assert_true(KeybindActions.context_enabled("menu"))
	KeybindActions.set_context_enabled("menu", false)
	assert_false(KeybindActions.context_enabled("menu"))
	assert_eq(_tokens("confirm"), [] as Array[String], "the menu holds no key while it is off")
	assert_true(InputMap.has_action("confirm"), "the action stays, so Input can still ask about it")
	assert_true(_tokens("jump").has(SPACE), "the game keeps its keys")
	var b := KeybindStore.from_input_map()
	assert_eq(b["confirm"], [SPACE, ENTER], "a save writes the menu's keys, not nothing")
	b = KeybindStore.rebind(b, "confirm", 0, K)["bindings"]
	KeybindStore.apply(b)
	assert_eq(_tokens("confirm"), [] as Array[String], "a change while off stays off")
	assert_eq(KeybindStore.from_input_map()["confirm"], [K, ENTER])
	KeybindActions.set_context_enabled("menu", true)
	assert_eq(_tokens("confirm"), [K, ENTER], "back on with the player's keys")


func test_install_keeps_a_context_that_is_off_unbound() -> void:
	KeybindActions.set_context_enabled("vehicle", false)
	KeybindActions.install()
	assert_eq(_tokens("honk"), [] as Array[String])
	assert_eq(KeybindStore.from_input_map()["honk"], [H])
	KeybindActions.set_context_enabled("vehicle", true)
	assert_eq(_tokens("honk"), [H])
