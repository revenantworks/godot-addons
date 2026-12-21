class_name KeybindWizard
extends Control
## "Map my buttons": a guided setup that walks the player through the actions one
## at a time, movement first, then aim, then the rest. Each step waits for one
## press, stick or trigger (or a key or mouse button in Device.KEYS), binds it
## and moves on. The player can skip a step, go back one, or cancel the lot. A
## button another action holds asks first: swap the two, or pick another. At the
## end a summary shows every change, to keep or revert. Keep asks a name, saves
## the map as a profile of that name (KeybindStore.save_as_profile), puts it in
## use and applies it. A name a profile already has asks before it is replaced.
##
## While a step waits, every pad button binds, so the pad's Start (or Esc) opens
## a few choices instead: use Start (or, on a keys step, Esc) for this action, go on,
## skip, back, cancel.
## Every other screen of it answers the pad's confirm and back buttons, the
## Nintendo swap included (KeybindSettings.confirm_button), and names buttons
## the way the prompts picker says (KeybindActions.pad_style).
##
##     var wizard := KeybindWizard.new()
##     wizard.finished.connect(func(saved: bool) -> void: wizard.queue_free())
##     add_child(wizard)
##     wizard.start(KeybindStore.load()["bindings"])
##
## Each choice is also a method (skip(), back(), swap(), keep(), confirm_name()
## and the rest), for a screen of your own.

## The map was saved and applied (true), or nothing changed (false: cancelled or
## reverted).
signal finished(saved: bool)
## The new keys, once they are applied.
signal bindings_changed(bindings: Dictionary)

## Which inputs a run maps: the pad's buttons, sticks and triggers, or the
## keyboard's keys and the mouse's buttons.
enum Device { PAD, KEYS }
## Where the run is. LISTEN waits for the input of the step; MENU is the choices
## Start opens; CONFLICT asks swap or pick; SUMMARY asks keep or revert; NAME
## takes the profile's name; REPLACE asks before a profile is replaced; DONE is
## over.
enum Phase { LISTEN, MENU, CONFLICT, SUMMARY, NAME, REPLACE, DONE }

const TITLE := "Map my buttons"  # i18n
## The pad button that opens the choices while a step waits.
const MENU_BUTTON := JOY_BUTTON_START
## How far one push moves the summary.
const SCROLL_STEP := 104
## The keys of the on-screen keyboard, besides Space, Delete and Done.
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
## The longest name the on-screen keyboard types.
const NAME_MAX := 24

@export var device: Device = Device.PAD
## The save file the profile goes to. "" applies the map and saves nothing.
@export var save_path: String = KeybindStore.DEFAULT_PATH
## The groups ("group" of the action table) that come first, in this order. The
## rest follow in table order.
@export var first_groups: PackedStringArray = PackedStringArray(["Movement", "Camera"])
## Whether rows marked "dev_only" get a step.
@export var show_dev_rows: bool = false
## Whether the pad run ties the profile it saves to the model of the pad that
## mapped it (KeybindPadModels.link), so the keys come back when that model
## connects.
@export var tie_to_pad_model: bool = true

## The map as it stands: one action name to its tokens.
var bindings: Dictionary = {}
var phase: Phase = Phase.DONE
## What the screen says under the step; the screen reader hears it too.
var status_text: String = ""
var speech: KeybindSpeech

var _start: Dictionary = {}
var _steps: Array[String] = []
var _step := 0
var _history: Array[Dictionary] = []
var _pending := ""
var _held := ""
var _stick_way := 0  # where a stick is pushed on the summary: one push, one step
var _modifiers_down: Array[String] = []
var _modifier_alone := ""  # the one of them that a release would bind
var _name := ""
var _pad_device := -1

var _title: Label
var _counter: Label
var _prompt: Label
var _body: VBoxContainer
var _status: Label
var _bar: HBoxContainer
var _line: LineEdit


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	_title = _text_label(box, "Title")
	_title.add_theme_font_size_override("font_size", 24)
	_counter = _text_label(box, "Counter")
	_prompt = _text_label(box, "Prompt")
	_prompt.add_theme_font_size_override("font_size", 20)
	_body = VBoxContainer.new()
	_body.name = "Body"
	_body.add_theme_constant_override("separation", 12)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_body)
	_status = _text_label(box, "Status")
	_bar = HBoxContainer.new()
	_bar.name = "Choices"
	_bar.add_theme_constant_override("separation", 8)
	box.add_child(_bar)
	speech = KeybindSpeech.new()
	add_child(speech)


func _text_label(parent: Node, node_name: String) -> Label:
	var l := Label.new()
	l.name = node_name
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


## Starts a run over `current`, the keys in use (KeybindStore.load()["bindings"]
## or the Controls screen's `bindings`). Cancel and revert give them back.
func start(current: Dictionary) -> void:
	_start = current.duplicate(true)
	bindings = current.duplicate(true)
	_steps = _order()
	_step = 0
	_history.clear()
	_pending = ""
	_held = ""
	_modifiers_down.clear()
	_name = ""
	_pad_device = -1
	status_text = ""
	phase = Phase.LISTEN if not _steps.is_empty() else Phase.SUMMARY
	refresh()


## The actions of the run, in the order it asks them.
func steps() -> Array[String]:
	return _steps.duplicate()


## The number of the step in hand, from 0.
func step() -> int:
	return _step


## The action of the step in hand ("" after the last).
func action() -> String:
	return _steps[_step] if _step < _steps.size() else ""


## The action that holds the input of a CONFLICT.
func conflict_holder() -> String:
	return _holder_of(_pending) if _pending != "" else ""


func _order() -> Array[String]:
	var rows: Array = KeybindActions.actions.filter(func(r: Dictionary) -> bool:
		return (show_dev_rows or not bool(r.get("dev_only", false))) and not bool(r.get("locked", false)))
	var out: Array[String] = []
	for group in first_groups:
		for r in rows:
			if r.get("group", "") == group:
				out.append(r["name"])
	for r in rows:
		if not out.has(r["name"]):
			out.append(r["name"])
	return out


# --- listening ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if phase == Phase.DONE or not is_visible_in_tree():
		return
	var was_held := _held != ""
	_track_release(event)
	if phase == Phase.LISTEN:
		if _opens_menu(event):
			open_menu()
			get_viewport().set_input_as_handled()
		elif _on_a_choice(event):
			return
		elif capture_event(event) or was_held:
			get_viewport().set_input_as_handled()
		return
	if phase == Phase.SUMMARY and _scrolls(event):
		get_viewport().set_input_as_handled()
	elif phase == Phase.MENU and KeybindActions.is_cancel_key(event) and event.is_pressed() and not event.is_echo():
		# Esc twice leaves: the first opened these choices, the second cancels the run.
		get_viewport().set_input_as_handled()
		cancel()
	elif _says_back(event):
		_go_back()
		get_viewport().set_input_as_handled()
	else:
		_press_with_the_pad(event)


## Feeds one event to the step that waits. Returns true when it was used: bound,
## held to a question, or refused with a word to the player. Ctrl, Shift, Alt or
## Meta alone counts when it is let go with nothing else pressed meanwhile; held
## with another key it makes a chord.
func capture_event(event: InputEvent) -> bool:
	if phase != Phase.LISTEN or action() == "":
		return false
	if _held != "" and _id_of(event) == _held:
		return true
	if KeybindActions.is_modifier_key(event):
		return _modifier_event(event)
	if event.is_echo() or not (event is InputEventJoypadMotion or event.is_pressed()):
		return false
	var token := KeybindActions.encode(event)
	if token == "":
		return false
	_modifier_alone = ""
	return _answer(event, token)


## Ctrl, Shift, Alt or Meta went down or up: the rule of KeybindControls.
func _modifier_event(event: InputEventKey) -> bool:
	if event.echo:
		return false
	var token := KeybindActions.encode(event)
	if event.pressed:
		_modifiers_down.erase(token)  # its release was not seen
		var alone := _modifiers_down.is_empty() and not KeybindControls._others_held(event)
		_modifiers_down.append(token)
		_modifier_alone = token if alone else ""
		return false
	var bind := token == _modifier_alone
	_modifiers_down.erase(token)
	_modifier_alone = ""
	if bind:
		_answer(event, token)
		_held = ""  # it is let go already
	return bind


## The player's answer to the step: one input, whole.
func _answer(event: InputEvent, token: String) -> bool:
	if KeybindActions.is_pad_token(token) != (device == Device.PAD):
		_tell(tr("That's not your gamepad. Press a button, or push a stick or trigger.") if device == Device.PAD
				else tr("That's your gamepad. Press a key or a mouse button."))
		return true
	if device == Device.PAD and event.device >= 0:
		_pad_device = event.device
	_take(token)
	return true


func _take(token: String) -> void:
	var act := action()
	_held = _id_of_token(token)
	if (bindings.get(act, []) as Array).has(token):
		_done_step(bindings.duplicate(true))
		return
	if KeybindActions.holds(KeybindActions.reserved, token):
		_tell(tr("You can't use %s here.") % KeybindActions.label(token), true)
		return
	if _holder_of(token) != "":
		_pending = token
		phase = Phase.CONFLICT
		status_text = tr("%s is already used for %s.") % [KeybindActions.label(token), _label_of(_holder_of(token))]
		refresh()
		_say(status_text, true)
		return
	var got := KeybindStore.rebind(bindings, act, _slot(act), token, KeybindStore.ConflictRule.MOVE)
	if not bool(got["ok"]):
		_tell(tr("You can't use %s here.") % KeybindActions.label(token), true)
		return
	_done_step(got["bindings"])


## The slot of `name` this run replaces: its first binding of the run's device,
## or a new one at the end.
func _slot(act: String) -> int:
	var tokens: Array = bindings.get(act, [])
	for i in tokens.size():
		if KeybindActions.is_pad_token(tokens[i]) == (device == Device.PAD):
			return i
	return mini(tokens.size(), KeybindStore.MAX_BINDINGS - 1)


func _holder_of(token: String) -> String:
	var act := action()
	for other in bindings:
		if other != act and KeybindActions.share_context(act, other) and KeybindActions.holds(bindings[other], token):
			return other
	return ""


func _done_step(new_bindings: Dictionary) -> void:
	_history.append({"step": _step, "bindings": bindings})
	bindings = new_bindings
	_pending = ""
	_step += 1
	status_text = ""
	phase = Phase.LISTEN if _step < _steps.size() else Phase.SUMMARY
	refresh()
	_say(prompt_text(), true)


## The input `event` comes from, for "let go first": a stick's axis, a button,
## a key or a mouse button.
static func _id_of(event: InputEvent) -> String:
	if event is InputEventJoypadMotion:
		return "axis:%d" % (event as InputEventJoypadMotion).axis
	if event is InputEventJoypadButton:
		return "joy:%d" % (event as InputEventJoypadButton).button_index
	if event is InputEventMouseButton:
		return "mouse:%d" % (event as InputEventMouseButton).button_index
	if event is InputEventKey:
		var key := event as InputEventKey
		return "key:%d" % (key.physical_keycode if key.physical_keycode != 0 else key.keycode)
	return ""


static func _id_of_token(token: String) -> String:
	var parts := token.split(":")
	if parts.size() < 3:
		return ""
	match parts[0]:
		"axis+", "axis-":
			return "axis:" + parts[2]
		"key", "keycode":
			return "key:" + parts[2]
	return parts[0] + ":" + parts[2]


func _track_release(event: InputEvent) -> void:
	if _held == "" or _id_of(event) != _held:
		return
	var motion := event as InputEventJoypadMotion
	if motion != null:
		if absf(motion.axis_value) < minf(KeybindActions.axis_threshold, 1.0):
			_held = ""
	elif not event.is_pressed():
		_held = ""


func _opens_menu(event: InputEvent) -> bool:
	if event.is_echo() or not event.is_pressed():
		return false
	var pad := event as InputEventJoypadButton
	return (pad != null and pad.button_index == MENU_BUTTON) or KeybindActions.is_cancel_key(event)


## A click on one of the run's own buttons is a click, not a binding.
func _on_a_choice(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	if click == null:
		return false
	for b in _bar.get_children():
		var button := b as Control
		var local := button.make_input_local(click) as InputEventMouseButton
		if Rect2(Vector2.ZERO, button.size).has_point(local.position):
			return true
	return false


## Up and down move the summary: its choices stand side by side, so nothing else needs them.
func _scrolls(event: InputEvent) -> bool:
	var list := _body.get_node_or_null("SummaryList") as ScrollContainer
	var way := int(event.is_action_pressed("ui_down", true)) - int(event.is_action_pressed("ui_up", true))
	if event is InputEventJoypadMotion and (event.is_action("ui_down") or event.is_action("ui_up")):
		var same := way == _stick_way
		_stick_way = way
		if same:
			return way != 0
	if list == null or way == 0:
		return false
	list.scroll_vertical += way * SCROLL_STEP
	return true


func _says_back(event: InputEvent) -> bool:
	if KeybindSettings.is_pad_back(event):
		return true
	return event is InputEventKey and event.is_action_pressed("ui_cancel")


## The pad's confirm button (A, or B under the Nintendo swap) presses the focused
## choice; Godot's own ui_accept has no pad button. A project that gave
## ui_accept one keeps its own choice.
func _press_with_the_pad(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if pad == null or not pad.pressed or pad.button_index != KeybindSettings.confirm_button():
		return
	var button := get_viewport().gui_get_focus_owner() as BaseButton
	if button == null or button.disabled or not is_ancestor_of(button):
		return
	for e in InputMap.action_get_events("ui_accept"):
		if e is InputEventJoypadButton:
			return
	get_viewport().set_input_as_handled()
	button.pressed.emit()


func _go_back() -> void:
	match phase:
		Phase.MENU:
			resume()
		Phase.CONFLICT:
			pick_again()
		Phase.SUMMARY:
			back()
		Phase.NAME:
			phase = Phase.SUMMARY
			status_text = ""
			refresh()
		Phase.REPLACE:
			rename()


# --- the player's choices ---------------------------------------------------------

## Leaves the step's keys as they are and goes to the next.
func skip() -> void:
	if phase in [Phase.LISTEN, Phase.MENU]:
		_done_step(bindings.duplicate(true))


## Goes back one step and takes its change away.
func back() -> void:
	if not phase in [Phase.LISTEN, Phase.MENU, Phase.SUMMARY]:
		return
	if _history.is_empty():
		phase = Phase.LISTEN
		_tell(tr("This is the first step."))
		return
	var last: Dictionary = _history.pop_back()
	bindings = last["bindings"]
	_step = last["step"]
	_pending = ""
	status_text = ""
	phase = Phase.LISTEN
	refresh()
	_say(prompt_text(), true)


## Ends the run and changes nothing.
func cancel() -> void:
	_end_without(tr("Cancelled. Nothing changed."))


## Opens the choices while a step waits (the pad's Start, or Esc).
func open_menu() -> void:
	if phase != Phase.LISTEN:
		return
	phase = Phase.MENU
	status_text = ""
	refresh()
	_say(tr("Choices for %s.") % _label_of(action()), true)


## Closes the choices; the step waits again.
func resume() -> void:
	if phase != Phase.MENU:
		return
	phase = Phase.LISTEN
	refresh()
	_say(prompt_text())


## Binds the pad's Start to the step's action: the one button the step cannot
## take by a press.
func use_start() -> void:
	if phase != Phase.MENU:
		return
	phase = Phase.LISTEN
	_take("joy:-:%d" % MENU_BUTTON)
	_held = ""


## Binds Esc to the step's action: the one key the step cannot take by a press,
## as Esc opens the choices.
func use_esc() -> void:
	if phase != Phase.MENU:
		return
	phase = Phase.LISTEN
	_take("key:-:%d" % KEY_ESCAPE)
	_held = ""


## Answers a CONFLICT: the action takes the input, and the one that held it takes
## the step's old binding in its place (or loses it, when there was none).
func swap() -> void:
	if phase != Phase.CONFLICT:
		return
	var act := action()
	var got := KeybindStore.rebind(bindings, act, _slot(act), _pending, KeybindStore.ConflictRule.SWAP)
	if not bool(got["ok"]):
		pick_again()
		return
	_done_step(got["bindings"])


## Answers a CONFLICT: nothing moves, and the step waits for another input.
func pick_again() -> void:
	if phase != Phase.CONFLICT:
		return
	_pending = ""
	phase = Phase.LISTEN
	status_text = tr("Pick another.")
	refresh()
	_say(prompt_text(), true)


## Every action the run changed: {"action", "before", "after"}, in table order.
func changes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row in KeybindActions.actions:
		var act: String = row["name"]
		var before: Array = _start.get(act, row["defaults"])
		var after: Array = bindings.get(act, row["defaults"])
		if before != after:
			out.append({"action": act, "before": before, "after": after})
	return out


## The summary as the player reads it, one line a change.
func summary_text() -> String:
	var lines: Array[String] = []
	for c in changes():
		lines.append(tr("%s: %s, was %s") % [_label_of(c["action"]), _labels(c["after"]), _labels(c["before"])])
	return "\n".join(lines) if not lines.is_empty() else tr("Nothing changed.")


## Ends the run at the summary and changes nothing.
func revert() -> void:
	_end_without(tr("Your controls are back to how they were."))


## Keeps the map: asks its profile's name, or applies it at once with no save
## file.
func keep() -> void:
	if phase != Phase.SUMMARY:
		return
	if save_path == "":
		_finish(tr("All set. Your new controls are in use."))
		return
	_name = _suggested()
	phase = Phase.NAME
	status_text = ""
	refresh()
	_say(tr("Give it a name, then press Done."), true)


## The name the profile gets.
func profile_name() -> String:
	return _name


func set_profile_name(text: String) -> void:
	_name = text.left(NAME_MAX)
	if _line != null and _line.text != _name:
		_line.text = _name
		_line.caret_column = _name.length()


## Adds `text` to the name, from the on-screen keyboard.
func type_text(text: String) -> void:
	set_profile_name(_name + text)


## Takes the last letter off the name.
func erase_letter() -> void:
	set_profile_name(_name.left(_name.length() - 1))


## Saves the map under the name, or asks first when a profile has it.
func confirm_name() -> void:
	if phase != Phase.NAME:
		return
	var n := _name.strip_edges()
	if n == "":
		_tell(tr("Type a name first."), true)
		return
	if KeybindStore.profile_names(save_path).has(n):
		phase = Phase.REPLACE
		status_text = tr("You already have a profile called %s. Replace it?") % n
		refresh()
		_say(status_text, true)
		return
	_save(false)


## Answers REPLACE: the profile of that name gets the new map.
func replace() -> void:
	if phase == Phase.REPLACE:
		_save(true)


## Answers REPLACE: back to the name.
func rename() -> void:
	if phase != Phase.REPLACE:
		return
	phase = Phase.NAME
	status_text = ""
	refresh()


func _save(replacing: bool) -> void:
	var n := _name.strip_edges()
	var err := KeybindStore.save_as_profile(_start, bindings, n, save_path, replacing)
	if err != OK:
		phase = Phase.NAME
		_tell(tr("The profile couldn't be saved. Your keys haven't changed."), true)
		return
	var said := tr("Saved as %s. You're using it now.") % n
	if _tie_to_pad(n):
		said += " " + tr("It switches on by itself when you connect this kind of pad.")
	_finish(said)


## Ties profile `n` to the model of the pad that mapped it. True when it did.
func _tie_to_pad(n: String) -> bool:
	if not tie_to_pad_model or device != Device.PAD or save_path == "" or _pad_device < 0:
		return false
	var model := KeybindPadModels.model_of(_pad_device)
	return model != "" and KeybindPadModels.link(model, n, save_path) == OK


func _finish(said: String) -> void:
	KeybindStore.apply(bindings)
	phase = Phase.DONE
	status_text = said
	refresh()
	_say(said, true)
	bindings_changed.emit(bindings)
	finished.emit(true)


func _end_without(said: String) -> void:
	if phase == Phase.DONE:
		return
	bindings = _start.duplicate(true)
	phase = Phase.DONE
	status_text = said
	refresh()
	_say(said)
	finished.emit(false)


func _suggested() -> String:
	var base := tr("My pad") if device == Device.PAD else tr("My keys")
	var taken := KeybindStore.profile_names(save_path)
	var out := base
	var n := 2
	while taken.has(out):
		out = "%s %d" % [base, n]
		n += 1
	return out


# --- what the screen shows ----------------------------------------------------

## What the step asks, with what the action has now.
func prompt_text() -> String:
	match phase:
		Phase.LISTEN, Phase.MENU, Phase.CONFLICT:
			var act := action()
			var now := _labels(bindings.get(act, []))
			if device == Device.PAD:
				return tr("Press a button, stick or trigger for %s.\nRight now it's %s.") % [_label_of(act), now]
			return tr("Press a key or mouse button for %s.\nRight now it's %s.") % [_label_of(act), now]
		Phase.SUMMARY:
			return tr("Here's what changed. Keep it?")
		Phase.NAME, Phase.REPLACE:
			return tr("Give it a name, then press Done.")
	return ""


## Draws the screen for the phase in hand.
func refresh() -> void:
	_modifier_alone = ""  # a key held over a step is no answer to the next
	_modifiers_down.clear()  # one let go at a question was not seen
	_title.text = tr(TITLE)
	_counter.text = tr("Step %d of %d") % [mini(_step + 1, _steps.size()), _steps.size()] \
			if phase in [Phase.LISTEN, Phase.MENU, Phase.CONFLICT] else ""
	_counter.visible = _counter.text != ""
	_prompt.text = prompt_text()
	_status.text = status_text
	_clear(_body)
	_clear(_bar)
	_line = null
	match phase:
		Phase.LISTEN:
			var hint := _text_label(_body, "Hint")
			hint.text = tr("Press %s for more choices, one of them uses it for this step.") % (KeybindActions.label("joy:-:%d" % MENU_BUTTON)
					if device == Device.PAD else KeybindActions.label("key:-:%d" % KEY_ESCAPE))
			for pair in [["Skip", tr("Skip"), skip], ["Back", tr("Back"), back], ["Cancel", tr("Cancel"), cancel]]:
				_choice(pair[0], pair[1], pair[2]).focus_mode = Control.FOCUS_NONE
		Phase.MENU:
			if device != Device.PAD:
				var leave := _text_label(_body, "Hint")
				leave.text = tr("Press %s again to leave Map my buttons.") % KeybindActions.label("key:-:%d" % KEY_ESCAPE)
			_choice("Resume", tr("Keep going"), resume)
			if device == Device.PAD:
				_choice("UseStart", tr("Use %s for %s") % [KeybindActions.label("joy:-:%d" % MENU_BUTTON), _label_of(action())], use_start)
			else:
				_choice("UseEsc", tr("Use %s for %s") % [KeybindActions.label("key:-:%d" % KEY_ESCAPE), _label_of(action())], use_esc)
			_choice("Skip", tr("Skip"), skip)
			_choice("Back", tr("Back"), back)
			_choice("Cancel", tr("Cancel"), cancel)
		Phase.CONFLICT:
			var holder := conflict_holder()
			var old_tokens: Array = bindings.get(action(), [])
			var slot := _slot(action())
			var gives: String = old_tokens[slot] if slot < old_tokens.size() else ""
			var swap_text := tr("Swap: %s gets %s") % [_label_of(holder), KeybindActions.label(gives)] if gives != "" \
					else tr("Take it from %s") % _label_of(holder)
			_choice("Swap", swap_text, swap)
			_choice("PickAnother", tr("Pick another"), pick_again)
		Phase.SUMMARY:
			var list := ScrollContainer.new()  # every action may have changed: more than fits
			list.name = "SummaryList"
			list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			list.size_flags_vertical = Control.SIZE_EXPAND_FILL
			_body.add_child(list)
			var lines := _text_label(list, "Summary")
			lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lines.text = summary_text()
			_choice("Keep", tr("Keep"), keep)
			_choice("Back", tr("Back"), back)
			_choice("Revert", tr("Revert"), revert)
		Phase.NAME:
			_name_box()
		Phase.REPLACE:
			_choice("Replace", tr("Replace"), replace)
			_choice("Rename", tr("Another name"), rename)
	if phase != Phase.LISTEN and phase != Phase.DONE and is_visible_in_tree():
		var first := _first_choice()
		if first != null:
			first.grab_focus()


func _first_choice() -> Control:
	if phase == Phase.NAME:
		return _body.find_child("Key Done", true, false) as Control
	return _bar.get_child(0) as Control if _bar.get_child_count() > 0 else null


## A choice of the bar; `text` is already translated.
func _choice(node_name: String, text: String, call: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(80, 36)
	b.pressed.connect(call)
	_bar.add_child(b)
	return b


func _name_box() -> void:
	_line = LineEdit.new()
	_line.name = "Name"
	_line.max_length = NAME_MAX
	_line.text = _name
	_line.custom_minimum_size = Vector2(320, 0)
	_line.text_changed.connect(func(t: String) -> void: _name = t)
	_line.text_submitted.connect(func(_t: String) -> void: confirm_name())
	_body.add_child(_line)
	var keys := KeybindLetters.lay_out("Key ", type_text, erase_letter, confirm_name)
	keys.name = "Keys"
	_body.add_child(keys)


static func _clear(parent: Node) -> void:
	for c in parent.get_children():
		parent.remove_child(c)
		c.queue_free()


func _labels(tokens: Array) -> String:
	var mine: Array = tokens.filter(func(t: String) -> bool: return KeybindActions.is_pad_token(t) == (device == Device.PAD))
	if mine.is_empty():
		return tr("nothing")
	return ", ".join(PackedStringArray(mine.map(func(t: String) -> String: return KeybindActions.label(t))))


func _label_of(act: String) -> String:
	var row := KeybindActions.row_of(act)
	return tr(row.get("label", act)) if not row.is_empty() else act


func _tell(text: String, loud := false) -> void:
	status_text = text
	if _status != null:
		_status.text = text
	_say(text, loud)


func _say(text: String, loud := false) -> void:
	if speech != null and speech.is_inside_tree():
		speech.announce(text, loud)
