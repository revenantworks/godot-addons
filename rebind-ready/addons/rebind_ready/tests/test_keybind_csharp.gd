extends GutTest
## C# reaches the kit the way these tests do: it loads a script as a Script
## object, calls its static functions with call(), reads and sets its static
## variables with get() and set(), makes nodes with new() and connects signals by
## name. The C# door (csharp/RebindReady.cs) and the guide's "From C#" section
## use only the names that test_every_name_csharp_uses_exists finds here.

const DIR := "res://addons/rebind_ready/"
const PATH := "user://test_csharp.cfg"

## The handle names RebindReady.cs gives each script, and the script behind it.
const HANDLES := {
	"Actions": "keybind_actions.gd",
	"Store": "keybind_store.gd",
	"Devices": "keybind_devices.gd",
	"Axes": "keybind_axes.gd",
	"Assist": "keybind_assist.gd",
	"Motor": "keybind_motor.gd",
	"Layout": "keybind_layout.gd",
	"Players": "keybind_players.gd",
	"Settings": "keybind_settings.gd",
	"Tiers": "keybind_tiers.gd",
	"Intents": "keybind_intents.gd",
	"Touch": "keybind_touch.gd",
	"Prompt": "keybind_prompt.gd",
	"RichText": "keybind_rich_text.gd",
	"ControlsScript": "keybind_controls.gd",
	"SettingsMenuScript": "keybind_settings_menu.gd",
	"WizardScript": "keybind_wizard.gd",
	"FirstRunScript": "keybind_first_run.gd",
	"PressScript": "keybind_press.gd",
	"PadModelsScript": "keybind_pad_models.gd",
	"TurboScript": "keybind_turbo.gd",
	"LookFeelScript": "keybind_look_feel.gd",
	"controls": "keybind_controls.gd",
	"prompt": "keybind_prompt.gd",
	"events": "keybind_devices.gd",
}


func after_each() -> void:
	await wait_process_frames(1)
	KeybindActions.pad_style = KeybindActions.PadStyle.XBOX
	KeybindDevices.reset()
	KeybindActions.configure(KeybindActions.DEFAULT_ACTIONS)
	KeybindActions.install()
	for f in [PATH, PATH + ".bak", PATH + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


## The C# the user reads: the sample file and the guide's C# blocks.
func _csharp() -> String:
	var code := _text(DIR + "csharp/RebindReady.cs")
	var guide := _text(DIR + "README.md")
	for block in guide.split("```csharp\n").slice(1):
		code += "\n" + block.get_slice("```", 0)
	return code


## Every name a script answers to: functions, variables, signals and constants.
func _names_of(file: String) -> Dictionary:
	var script: GDScript = load(DIR + file)
	var names := {}
	for m in script.get_script_method_list():
		names[m["name"]] = true
	for p in script.get_script_property_list():
		names[p["name"]] = true
	for s in script.get_script_signal_list():
		names[s["name"]] = true
	for c in script.get_script_constant_map():
		names[c] = true
	# Static variables are not in the property list; read them from the source.
	for m in RegEx.create_from_string("(?m)^static var (\\w+)").search_all(script.source_code):
		names[m.get_string(1)] = true
	return names


func test_every_name_csharp_uses_exists() -> void:
	var code := _csharp()
	assert_string_contains(code, "namespace RebindReady", "the sample is there")
	assert_gt(_text(DIR + "README.md").split("```csharp\n").size(), 3, "the guide has C# blocks")
	var uses := RegEx.create_from_string('\\b(\\w+)\\.(?:Call|Get|Set|Connect|EmitSignal)\\("(\\w+)"').search_all(code)
	assert_gt(uses.size(), 25, "the C# calls the kit by name")
	var seen := {}
	for u in uses:
		var handle := u.get_string(1)
		var name := u.get_string(2)
		if not HANDLES.has(handle):
			continue
		seen[handle] = true
		assert_true(_names_of(HANDLES[handle]).has(name), "%s.%s is not in %s" % [handle, name, HANDLES[handle]])
	for h in ["Actions", "Store", "Devices", "Axes", "Settings", "controls"]:
		assert_true(seen.has(h), "the C# uses %s" % h)


func test_each_csharp_handle_loads_the_script_it_names() -> void:
	var handles := RegEx.create_from_string('GDScript (\\w+) => Script\\("(\\w+\\.gd)"\\)').search_all(_csharp())
	assert_eq(handles.size(), 22, "RebindReady.cs has a handle for each class")
	for h in handles:
		assert_eq(HANDLES.get(h.get_string(1), ""), h.get_string(2), "the handle %s" % h.get_string(1))
		assert_true(ResourceLoader.exists(DIR + h.get_string(2)), "%s is in the addon" % h.get_string(2))


func test_the_csharp_enums_follow_the_gdscript_order() -> void:
	var code := _csharp()
	for pair in [["PadStyle", KeybindActions.PadStyle], ["DeviceKind", KeybindDevices.Kind],
			["ConflictRule", KeybindStore.ConflictRule], ["PromptStyle", KeybindSettings.PromptStyle],
			["ControlsTier", KeybindTiers.Tier]]:
		var body := code.get_slice("enum %s" % pair[0], 1).get_slice("{", 1).get_slice("}", 0)
		var cs: Array = []
		for part in body.split(","):
			if part.strip_edges() != "":
				cs.append(part.strip_edges().to_upper())
		var gd: Array = []
		for key in (pair[1] as Dictionary).keys():
			gd.append(key.replace("_", ""))
		assert_eq(cs, gd, "enum %s" % pair[0])


func test_static_functions_answer_through_the_script_object() -> void:
	var actions: GDScript = load(DIR + "keybind_actions.gd")
	var rows := [
		{"name": "jump", "defaults": ["key:-:%d" % KEY_SPACE, "joy:-:%d" % JOY_BUTTON_A]},
		{"name": "fire", "defaults": ["mouse:-:%d" % MOUSE_BUTTON_LEFT]},
	]
	assert_eq(actions.call("configure", rows), OK)
	actions.call("install")
	assert_eq(actions.call("names"), ["jump", "fire"] as Array[String])
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	assert_true(InputMap.event_is_action(space, "jump"), "Space jumps")
	assert_false(actions.call("is_active", "jump"), "is_active answers")


func test_static_variables_and_constants_read_and_write_through_the_script_object() -> void:
	var actions: GDScript = load(DIR + "keybind_actions.gd")
	assert_eq(actions.get("pad_style"), KeybindActions.PadStyle.XBOX)
	actions.set("pad_style", KeybindActions.PadStyle.PLAYSTATION)
	assert_eq(KeybindActions.pad_style, KeybindActions.PadStyle.PLAYSTATION, "set reaches the static variable")
	assert_eq(actions.get("CONTEXT_MENU"), "menu")
	var store: GDScript = load(DIR + "keybind_store.gd")
	assert_eq(store.get("DEFAULT_PATH"), "user://keybinds.cfg")


func test_the_store_loads_saves_and_rebinds_through_call() -> void:
	var store: GDScript = load(DIR + "keybind_store.gd")
	var loaded: Dictionary = store.call("load", PATH)
	assert_true(loaded.has("bindings") and loaded.has("settings") and loaded.has("warnings"))
	var result: Dictionary = store.call("rebind", loaded["bindings"], "jump", 0, "key:-:%d" % KEY_W)
	assert_true(result["ok"])
	var bindings: Dictionary = result["bindings"]
	assert_eq(store.call("save", bindings, {}, PATH), OK)
	store.call("apply", bindings)
	var again: Dictionary = store.call("load", PATH)
	assert_eq((again["bindings"]["jump"] as Array)[0], "key:-:%d" % KEY_W)


func test_the_controls_screen_comes_from_new_and_its_signals_connect_by_name() -> void:
	var script: GDScript = load(DIR + "keybind_controls.gd")
	var controls: Control = script.new()
	controls.set("save_path", "")
	var got := []
	controls.connect("bindings_changed", func(b: Dictionary) -> void: got.append(b))
	controls.connect("closed", func() -> void: got.append("closed"))
	add_child_autofree(controls)
	controls.call("remove_binding", "jump", 0)
	assert_gt(got.size(), 0, "bindings_changed came by name")
	controls.call("refresh")


func test_the_device_signal_connects_by_name_with_two_numbers() -> void:
	var devices: GDScript = load(DIR + "keybind_devices.gd")
	var events: Object = devices.call("events")
	var got := []
	var heard := func(kind: int, family: int) -> void: got.append([kind, family])
	events.connect("changed", heard)
	devices.call("use", KeybindDevices.Kind.PAD, KeybindActions.PadStyle.SWITCH, 0)
	# The hub lives for the whole game; a test leaves nothing connected to it.
	events.disconnect("changed", heard)
	assert_eq(got, [[KeybindDevices.Kind.PAD, KeybindActions.PadStyle.SWITCH]])
	assert_eq(devices.get("kind"), KeybindDevices.Kind.PAD)
