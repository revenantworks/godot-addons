class_name KeybindControls
extends PanelContainer
## A small, ready-made Controls screen: one row per action, a button per
## binding, a "+" to add one, and Reset buttons. It builds itself in code, so
## add it like any Control:
##
##     var controls := KeybindControls.new()
##     add_child(controls)
##
## Click a binding, then press the new key, mouse button, gamepad button,
## stick or trigger. Esc cancels, Close does too, and so does waiting
## capture_seconds. Right-click a binding, or focus it and press Delete or the
## pad's top face button (Y, Triangle), to remove it.
## "Reset all" asks first. Its "Yes" does nothing in the first half second, and
## Esc or the pad's right face button (B, Circle) keeps the keys.
## Every change goes into the live InputMap at once and, unless save_path is
## "", into the bindings file.
##
## It works while the game is paused: its process_mode is ALWAYS unless you set
## another one.
##
## The keyboard or a gamepad alone can drive it. When the screen is shown and a
## pad is connected, the first binding takes the focus; without one it does so at
## the first Tab, arrow, Space, Enter, d-pad or stick push (see auto_focus). The
## focus stays on the binding you changed. The pad's bottom face button (A, Cross)
## presses the button with the focus, unless your project gave ui_accept a pad
## button. A stick or d-pad that is held moves on from row to row (see Holding).
##
## It takes your project's Theme. The binding buttons have the theme type
## "KeybindKey" (a Button), so a Theme can make them look like keys, and the
## rows a notice speaks of are drawn with the StyleBox "mark" of "KeybindRow".
## keycaps_theme.tres beside this file is a ready look: controls.theme = load(...).
##
## The pure helpers (row_state, binding_text) are static, so a screen of your
## own can reuse them.

signal bindings_changed(bindings: Dictionary)
signal closed
## The player picked another Controls view (a KeybindTiers.Tier) on this screen.
signal view_changed(tier: int)
## The player wants to type in `field` (the profile's name or the search) and may
## have no keyboard: a pad's confirm button, or a click on a Steam Deck. With
## pad_letters the screen shows letters of its own. A game that has Steam's
## keyboard turns pad_letters off and opens that one here.
signal text_wanted(field: LineEdit)

## Where changes are saved. "" saves nothing (the InputMap still changes).
@export var save_path: String = KeybindStore.DEFAULT_PATH
## The player whose keys this screen changes (see KeybindPlayers), 0 for a game
## with one player. With a player, the screen saves to
## KeybindPlayers.path_for(player) unless save_path was set to another file,
## takes keys only from that player's pad and, if they have it, the keyboard,
## and names the player in its heading.
@export_range(0, 4) var player: int = 0
## Show the rows marked dev_only.
@export var show_dev_rows: bool = false
## Show the profile picker above the rows: named sets of keys, the presets
## (KeybindActions.preset_names) to start one from, and Rename, Copy and
## Delete. It needs a save_path; with "" it stays hidden.
@export var show_profiles: bool = true:
	set(value):
		show_profiles = value
		if _profile_bar != null:
			_profile_bar.visible = value and save_path != ""
## Shows a "Look and sticks" part under the actions: invert and sensitivity for
## the look stick and the mouse, and a dead zone per stick (see KeybindAxes).
## Off by default, for a game with no look axis to offer.
@export var show_axes: bool = false:
	set(value):
		show_axes = value
		if _rows != null:
			_fill_rows()
## Shows the Controls view picker (Basic, Moderate, Advanced) at the top of
## "Look and sticks", and only the settings of the view the player picked
## (KeybindTiers). Off: every setting shows and there is no picker.
@export var show_tiers: bool = true:
	set(value):
		show_tiers = value
		if _rows != null:
			_fill_rows()
## Staged changes: a new key shows on the screen but reaches the game and the
## save file only when the player presses Apply. Discard, or Close, puts the
## last applied keys back. Off by default: a change works at once. Hold or
## toggle and the "Look and sticks" choices still work at once.
@export var staged: bool = false:
	set(value):
		staged = value
		if not value and _pending:
			apply_changes()
		_show_changes_bar()
## Shows "Copy code" and "Paste code": a share code (KeybindStore.share_code)
## of the keys on the screen, through the clipboard, so players can pass a
## layout around. Off by default.
@export var show_share_codes: bool = false:
	set(value):
		show_share_codes = value
		_show_changes_bar()
## Shows only the bindings of the device the player is using: pad buttons while a
## pad is in use, keys and mouse buttons otherwise (on a touch screen every binding
## shows). A "Show every device" box above the list brings the rest back. The rows
## follow the device as the player switches. Off by default: every binding shows.
@export var device_filter: bool = false:
	set(value):
		device_filter = value
		if _device_bar != null:
			_device_bar.visible = value
		if _rows != null:
			_fill_rows()
## Shows a search box above the rows: it finds actions by their name, their group
## or an input they use, and the lines of "Look and sticks" by their name. For a
## game with many actions. Off by default.
@export var show_search: bool = false:
	set(value):
		show_search = value
		if _search != null:
			_search.visible = value
			if not value:
				search("")
## Shows letters on the screen (KeybindLetters) when a player without a keyboard
## wants to type. Off: only text_wanted goes out, for a keyboard of your own.
@export var pad_letters: bool = true
## The heading at the top of the screen.
@export var title: String = "Controls"  # i18n
## How long the screen waits for a key before it stops by itself, so a player
## with only a pad, whose every button can be bound, gets out too. The seconds
## left stand on the screen. 0 waits for ever. A motor assist level other than
## Off (KeybindMotor) can set its own wait in place of this one.
@export var capture_seconds: int = 6
## Whether Esc asks before it cancels a capture, so a player can bind Esc too.
## The first Esc asks "Use Esc for Jump?": Enter binds Esc, Esc again cancels,
## and any other key is bound as usual. False: Esc cancels at once.
@export var esc_asks: bool = true
## Whether Esc closes the screen when it waits for nothing, as Close does, so a
## player always has a way out, whatever key Pause is on. Inside a
## KeybindSettingsMenu the menu closes instead. False: Esc does nothing here.
@export var esc_closes: bool = true
## Whether the screen takes the focus by itself, as a player without a mouse needs
## it. The push that does it presses nothing on the screen and goes on to your
## game, so no press is lost. Set this to false when your game plays on while the
## screen is visible: its keys then stay with the game until you call
## focus_first() or the player clicks a button of the screen.
@export var auto_focus: bool = true
## What happens when the player picks a key another action holds: MOVE takes it
## from that action, SWAP gives that action the old key, REFUSE keeps it where it
## is and says who holds it, ALLOW_BOTH lets both have it. Reserved keys are
## refused under every rule. It sets KeybindStore.conflict_rule too, so the file
## loads the same way.
@export var conflict_rule: KeybindStore.ConflictRule = KeybindStore.ConflictRule.MOVE:
	set(value):
		conflict_rule = value
		KeybindStore.conflict_rule = value
## How the screen looks. TEXT writes each binding in words on your Theme. The
## others draw the button glyph (a keycap, a face button, a stick) for each
## binding and bring a Theme, put on only when the screen has none of its own:
## KEYCAPS (dark keycaps), COMPACT (small and dense) and PAPER (light).
@export var menu_style: Style = Style.TEXT:
	set(value):
		if value == menu_style:
			return
		menu_style = value
		_apply_style()

## Whether a change may leave a required action (a row with "required": true,
## such as pause) with no input on the device in use. BLOCK refuses the change
## and says why; OFF lets it through.
@export var guard: Guard = Guard.BLOCK

## The looks menu_style picks from.
enum Style { TEXT, KEYCAPS, COMPACT, PAPER }
## What guard does.
enum Guard { BLOCK, OFF }

const STYLE_THEMES := {
	# Paths relative to this script, so the addon still compiles in a folder of another name.
	Style.KEYCAPS: preload("keycaps_theme.tres"),
	Style.COMPACT: preload("compact_theme.tres"),
	Style.PAPER: preload("paper_theme.tres"),
}
const CAPTURE_TEXT := "Press a key or button..."  # i18n
const ADD_TEXT := "+"  # i18n
const RETRY_SECONDS := 2.0
const YES_WAITS_MSEC := 500
## A held stick or d-pad waits this long after its first step: longer than a tap
## lasts, so a tap is always one row.
const HOLD_PAUSE_MSEC := 400
## Then it takes a step this often: ten rows a second, a long list in a few
## seconds and still slow enough to stop on the row you want.
const HOLD_STEP_MSEC := 100
# i18n: begin
const SAVE_FAILED_TEXT := "Your change works, but it isn't saved yet. Trying again."
const NOT_SAVED_TEXT := "Your change works, but it can't be saved. Your settings file is from a newer version of the game."
const SAVED_TEXT := "Your keys are saved."
const ASK_RESET_TEXT := "Reset all your controls? This replaces every key you picked."
const ASK_ESC_TEXT := "Use Esc for %s? Press Enter to use it, or Esc again to cancel."  # i18n
# i18n: end
const _FOCUS_ACTIONS: Array[StringName] = [&"ui_focus_next", &"ui_focus_prev", &"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept"]
const KEY_TYPE := &"KeybindKey"
const ROW_TYPE := &"KeybindRow"
## The smallest the screen gets. A larger custom_minimum_size of yours stays.
const SMALLEST := Vector2(560, 360)
## Below this many rows of room for the list, an empty notice keeps no room.
const SHORT_ROWS := 3
## With this much room for it (in text sizes) between the buttons of the bottom bar,
## and room for the "Reset all" question on one line, the notice stands there and the
## list gets its line (_bar_has_room).
const NOTICE_IN_BAR := 18.0
## How many changes Undo goes back.
const UNDO_STEPS := 20
const INSET := 12

## The bindings the screen shows and edits.
var bindings: Dictionary = {}
## The last notice shown to the player ("" for none).
var status_text: String = ""
## What the screen says to a screen reader: capture, countdown near its end,
## conflicts, removes and resets (KeybindSpeech). It speaks only while
## KeybindSettings.screen_reader() is on.
var speech: KeybindSpeech
## Whether the last change is not in the file yet. It is tried again by itself
## every RETRY_SECONDS, also after the screen was freed, and once more when the
## game quits (see Saver).
var save_failed: bool = false

var _capture_action := ""
var _capture_slot := -1
var _esc_token := ""  # the Esc that asks "Use Esc for ...?", until the next press
# A combo being built: the key just bound is still held, and every key or
# button pressed with it joins it, up to KeybindActions.MAX_COMBO_PARTS. The
# first release ends it.
var _grow_action := ""
var _grow_slot := -1
var _grow_parts: Array = []
var _modifiers_down: Array[String] = []  # pressed since the capture began
var _modifier_alone := ""  # the one of them that a release would bind
var _countdown: Timer
var _holding: Holding
var _seconds_left := 0
var _close: Button
var _menu_close: Button  # the Close of a menu this screen is a tab of; its own is hidden then
var _reset_all: Button
var _keep: Button  # it and the next one are there only while "Reset all" asks
var _yes: Button
var _asking := false
var _asked_at := 0  # when the question came, in Time.get_ticks_msec()
var _yes_began_early := false  # the push on "Yes" that still lasts began before it counts
var _between: Control  # the room between the buttons on the left and Close
var _bar: HBoxContainer  # the bottom bar: "Reset all" to Close
var _status_box: MarginContainer  # the notice in its margins: a line of its own, or in the bar
var _notice_in_bar := false
var _not_saved := SAVE_FAILED_TEXT
## A hold or toggle choice the next save must write too.
var _modes_unsaved := false
var _axes_unsaved := false  # a choice of KeybindAxes waits for the next save
var _view_unsaved := false  # a new Controls view waits for the next save
var _gyro_unsaved := false  # a choice of KeybindGyro waits for the next save
var _gyro_shown := false  # the gyro rows are on the screen
var _touch_unsaved := false  # a new touch layout waits for the next save
var _touch_editor: KeybindTouchEditor = null
var _heading: Label
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _status: Label
var _marked: Array[String] = []  # the actions whose rows the last notice speaks of
var _focus_before := 0  # the instance id of what had the focus when the screen was shown
var _buttons := {}  # action -> Array of its binding Buttons (the "+" last, if shown)
var _style_theme: Theme  # the Theme menu_style put on the screen, to take off again
var _profile_bar: Control  # the picker's line, in its inset
var _device_bar: Control  # the "Show every device" box, in its inset
var _show_all_box: CheckBox
## True while device_filter is on and the player ticked "Show every device":
## every binding shows. The screen does not save it.
var show_all_devices := false
var _profile_label: Label
var _profiles: OptionButton  # the profiles, then "From preset" items
var _profile_name: LineEdit  # the name for Rename
var _rename: Button
var _copy: Button
var _delete: Button
var _changes_bar: Control  # Copy code, Paste code, Discard and Apply, in their inset
var _copy_code: Button
var _paste_code: Button
var _discard: Button
var _apply_button: Button
var _pending := false  # staged keys on the screen that the game does not have yet
var _kept: Dictionary = {}  # the keys the game has while _pending
var _grow_has_step := false  # the capture in hand has its step of undo
var _stay := {}  # action -> true: changed since the search, so its row stays
var _growing := false  # a key joins the combo just bound: the same change, not a new one
var _past: Array[Dictionary] = []  # the keys before each change, the newest last
var _undo: Button
var _search: LineEdit
var _letters: KeybindLetters


## The screen runs while the game is paused (get_tree().paused), as a pause menu
## needs: it, its key capture, its countdown and the held-stick steps all keep
## going. A process_mode you set yourself, in code or in a scene, stays.
func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	KeybindStore.conflict_rule = conflict_rule
	var hub := KeybindDevices.events()
	if not hub.changed.is_connected(_on_device_changed):
		hub.changed.connect(_on_device_changed)
	if not Input.joy_connection_changed.is_connected(_on_pad_connected):
		Input.joy_connection_changed.connect(_on_pad_connected)
	if player > 0 and save_path == KeybindStore.DEFAULT_PATH:
		save_path = KeybindPlayers.path_for(player)
	if bindings.is_empty():
		bindings = _live(player)
	_countdown = Timer.new()
	_countdown.name = "Countdown"
	_runs_always(_countdown, 1.0)
	_countdown.timeout.connect(_second_passed)
	add_child(_countdown)
	_holding = Holding.new(self)
	add_child(_holding)
	if speech == null:
		speech = KeybindSpeech.new()
		add_child(speech, false, Node.INTERNAL_MODE_BACK)
	_build()
	_tell.call_deferred()
	if is_visible_in_tree():
		_shown_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _rows != null:
		_size_texts()
	if what == NOTIFICATION_TRANSLATION_CHANGED and _rows != null:
		_name_texts()
		_status.text = shown_text(status_text if not save_failed else (status_text + "\n" + _not_saved).strip_edges())
		_fit_notice()
	if what in [NOTIFICATION_TRANSLATION_CHANGED, NOTIFICATION_THEME_CHANGED] and _rows != null:
		_fit_bar.call_deferred()  # the buttons get their new words and sizes after this
		_fit_notice.call_deferred()  # and with them the notice may change places
	if what in [NOTIFICATION_TRANSLATION_CHANGED, NOTIFICATION_THEME_CHANGED] and _rows != null and not is_capturing():
		_fill_rows.call_deferred()
	if what != NOTIFICATION_VISIBILITY_CHANGED or _rows == null:
		return
	if not is_visible_in_tree():
		cancel_capture()
		_letters.close()
		_holding.forget()
		return
	_tell.call_deferred()
	_shown_now()


func _shown_now() -> void:
	var holder := get_viewport().gui_get_focus_owner()
	_focus_before = holder.get_instance_id() if holder != null else 0
	if auto_focus and _pad_is_connected():
		focus_first.call_deferred()


func _pad_is_connected() -> bool:
	return not Input.get_connected_joypads().is_empty()


## Shows what the store found wrong with the file. Only a screen a player can
## see takes the notice: a hidden one leaves it for the next.
func _tell() -> void:
	if save_path == "" or not is_visible_in_tree():
		return
	if Saver.take_over(self):
		save_failed = true
		_not_saved = SAVE_FAILED_TEXT
	elif _not_saved == SAVE_FAILED_TEXT:
		save_failed = false
	var lines := status_text.split("\n", false)
	var fresh: Array[String] = []
	for line in KeybindStore.take_notice(save_path).split("\n", false):
		if not line in lines:
			lines.append(line)
			fresh.append(line)
	_set_status("\n".join(lines))
	_say(shown_text("\n".join(fresh)))


## Makes a timer run in a paused or slowed game too.
static func _runs_always(t: Timer, seconds: float) -> void:
	t.wait_time = seconds
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.set("ignore_time_scale", true)  # from Godot 4.4 on


## Gives the focus to the first binding button, so a gamepad or the keyboard
## can move through the screen. With auto_focus the screen does this by itself: at
## once with a pad connected, else at the first key or pad push. Returns false
## when there is no button to focus.
func focus_first() -> bool:
	if not is_inside_tree():
		return false
	for action in visible_actions():
		var buttons: Array = _buttons.get(action, [])
		if not buttons.is_empty():
			(buttons[0] as Button).grab_focus()
			return true
	return false


## Re-reads the live InputMap and redraws every row and the profile picker (a
## profile saved elsewhere, such as by KeybindWizard, shows up).
func refresh() -> void:
	var live := _live(player)
	if _pending or live != bindings:  # staged keys go, and their steps with them
		_forget_the_past()
	_pending = false
	_kept = {}
	bindings = live
	cancel_capture()
	_marked.clear()
	_fill_rows()
	_fill_profiles()


## The actions this screen lists: grouped by context, the contexts in the order
## their first action appears in the table, and table order inside each.
func visible_actions() -> Array[String]:
	var out: Array[String] = []
	for ctx in KeybindActions.contexts():
		for row in KeybindActions.actions:
			if row["context"] != ctx:
				continue
			if bool(row.get("dev_only", false)) and not show_dev_rows:
				continue
			out.append(row["name"])
	return out


## Whether the screen is waiting for a key or button.
func is_capturing() -> bool:
	return _capture_action != ""


## Starts waiting for the key or button that goes into `action`'s `slot`. A
## slot at the end of the action's list adds a binding.
func begin_capture(action: String, slot: int) -> void:
	cancel_capture()
	if _search != null and _search.text != "" and not _buttons.has(action):
		search("")
	_capture_action = action
	_capture_slot = slot
	_modifiers_down.clear()
	_modifier_alone = ""
	_mark([action])
	var buttons: Array = _buttons.get(action, [])
	if slot < buttons.size():
		(buttons[slot] as Button).text = tr(CAPTURE_TEXT)
		for p in (buttons[slot] as Button).find_children("*", "KeybindPrompt", false, false):
			(p as Control).visible = false
	_seconds_left = KeybindMotor.listen_seconds(capture_seconds)
	if _seconds_left > 0 and _countdown != null and _countdown.is_inside_tree():
		_countdown.start()
	_say_waiting()
	_say(status_text, true)


## Stops waiting for a key or for the answer to "Reset all", changing nothing.
func cancel_capture() -> void:
	_ask_reset(false)
	_end_grow()
	if _capture_action == "":
		return
	_end_capture()
	_mark([])
	_fill_rows()
	_set_status("")


## Marks the rows of `names` and no others.
func _mark(names: Array) -> void:
	_marked.assign(names)
	if _rows != null:
		for line in _rows.get_children():
			(line as CanvasItem).queue_redraw()


func _end_capture() -> void:
	_capture_action = ""
	_capture_slot = -1
	_esc_token = ""
	if _countdown != null:
		_countdown.stop()


func _say_waiting() -> void:
	var text := tr("Press the new key or button for %s, or Esc to cancel.") % _label_of(_capture_action)
	if _esc_token != "":
		text = tr(ASK_ESC_TEXT) % _label_of(_capture_action)
	if not KeybindActions.capture_abort.is_empty():
		text += " " + tr("%s cancels too.") % KeybindActions.label(String(KeybindActions.capture_abort[0]))
	if _seconds_left > 0:
		text += " " + tr("Waiting %d more seconds.") % _seconds_left
	_set_status(text)


func _second_passed() -> void:
	_seconds_left -= 1
	if _seconds_left > 0:
		_say_waiting()
		if _seconds_left == 3:
			_say(status_text)
		return
	var action := _capture_action
	cancel_capture()
	_set_status(tr("Nothing pressed. %s hasn't changed.") % _label_of(action))
	_say(status_text, true)


## Feeds one event to a running capture. Returns true when the event was
## used (bound, refused for its slot's kind, or Esc or an input of
## KeybindActions.capture_abort to cancel). A chord like Ctrl+S is captured when the S
## goes down; Ctrl, Shift, Alt or Meta alone when it is let go with nothing else
## pressed meanwhile; a stick or trigger once it is past
## KeybindActions.axis_threshold. A combo is held, not typed: while the key or
## button just bound is still down, each one pressed with it joins it (up to
## four, all keyboard and mouse or all pad), and letting go of one ends it.
func capture_event(event: InputEvent) -> bool:
	if _capture_action == "":
		return _grow_action != "" and _grow_event(event)
	if not _from_player(event):
		return false
	if KeybindActions.is_modifier_key(event):
		return _modifier_event(event)
	# A stick counts by axis_threshold alone; the engine's "pressed" is fixed at 0.5.
	if event.is_echo() or not (event is InputEventJoypadMotion or event.is_pressed()):
		return false
	# After an Esc that asked: Enter binds that Esc, Esc again cancels, any
	# other press is bound as usual.
	var asked := _esc_token
	_esc_token = ""
	if asked != "" and _is_enter(event):
		return _bind_pressed(asked)
	if KeybindActions.is_capture_abort(event):
		if esc_asks and asked == "" and KeybindActions.is_cancel_key(event):
			_esc_token = KeybindActions.encode(event)
			_set_status(tr(ASK_ESC_TEXT) % _label_of(_capture_action))
			_say(status_text, true)
			return true
		var was := _capture_action
		cancel_capture()
		_set_status(tr("Cancelled. %s hasn't changed.") % _label_of(was))
		_say(status_text)
		return true
	var token := KeybindActions.encode(event)
	if token == "":
		return false
	return _bind_pressed(token)


static func _is_enter(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null:
		return false
	var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
	return code == KEY_ENTER or code == KEY_KP_ENTER


## Binds `token`, the input just pressed, to the slot that waits.
func _bind_pressed(token: String) -> bool:
	var action := _capture_action
	if not KeybindActions.slot_accepts(action, _capture_slot, token):
		_set_status(_refusal(action, token))
		_say(status_text, true)
		return true
	var before := bindings
	_take(KeybindLayout.flip_token(token))  # under a flip, the binding is what lands on the pressed button
	_grow_has_step = bindings != before
	_start_grow(action, [token])
	return true


# What the screen says when a slot refuses `token` for its kind.
func _refusal(action: String, token: String) -> String:
	var takes := ""
	match KeybindActions.slot_kind(action, _capture_slot):
		KeybindActions.SLOT_KEYS:
			takes = tr("it only takes keys and mouse buttons.")
		KeybindActions.SLOT_PAD:
			takes = tr("it only takes gamepad buttons.")
		_:
			takes = tr("it only takes a stick or a trigger.")
	return tr("%s doesn't fit this slot of %s:") % [KeybindActions.label(token), _label_of(action)] + " " + takes


# After `parts` went into `action` (one key, or a combo), waits for more keys
# held with them.
func _start_grow(action: String, parts: Array) -> void:
	_end_grow()
	var token: String = parts[0] if parts.size() == 1 else "combo:" + "&".join(PackedStringArray(parts))
	var at: int = (bindings.get(action, []) as Array).find(token)
	if at < 0 or not _can_grow(parts[parts.size() - 1]):
		return
	_grow_action = action
	_grow_slot = at
	_grow_parts = parts.duplicate()


func _end_grow() -> void:
	_grow_action = ""
	_grow_slot = -1
	_grow_parts = []


# Whether `token` can be part of a combo the player holds: a key, mouse button
# or pad button with no modifier held.
static func _can_grow(token: String) -> bool:
	return token.get_slice(":", 0) in ["key", "keycode", "mouse", "joy"] and token.get_slice(":", 1) == "-"


# One event while a combo is being built. A release of one of its keys ends it;
# another key or button pressed with them joins it.
func _grow_event(event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return false
	if event.is_echo() or not _from_player(event):
		return false
	var token := KeybindActions.encode(event)
	if not event.is_pressed():
		for part: String in _grow_parts:
			if token != "" and KeybindActions.same_key(part, token):
				_end_grow()
				return true
			if part.begins_with("key:") and token == "keycode" + part.substr(3):
				_end_grow()
				return true
		return false
	# A combo grows only while every input taken so far is still held; a key
	# pressed after the first was let go is a press of its own.
	for part: String in _grow_parts:
		if not KeybindActions.is_held(part):
			_end_grow()
			return false
	if token == "" or KeybindActions.is_modifier_key(event) or KeybindActions.is_cancel_key(event) \
			or not _can_grow(token) or _grow_parts.size() >= KeybindActions.MAX_COMBO_PARTS \
			or KeybindActions.holds(_grow_parts, token) \
			or KeybindActions.is_pad_token(token) != KeybindActions.is_pad_token(_grow_parts[0]):
		_end_grow()
		return false
	var action := _grow_action
	var parts: Array = _grow_parts + [token]
	_capture_action = action
	_capture_slot = _grow_slot
	_growing = true
	_take("combo:" + "&".join(PackedStringArray(parts)))
	_growing = false
	_start_grow(action, parts)
	return true


## Ctrl, Shift, Alt or Meta went down or up during a capture. Down, it may
## become a chord, so it is bound only when it comes up and was alone.
func _modifier_event(event: InputEventKey) -> bool:
	if event.echo:
		return false
	var token := KeybindActions.encode(event)
	if event.pressed:
		_modifiers_down.erase(token)  # its release was not seen
		var alone := _modifiers_down.is_empty()
		_modifiers_down.append(token)
		_modifier_alone = token if alone and not _others_held(event) else ""
		return false
	var bind := token == _modifier_alone
	_modifiers_down.erase(token)
	_modifier_alone = ""
	if bind:
		_take(token)
	return bind


## Whether another modifier than the event's own key is held.
static func _others_held(event: InputEventKey) -> bool:
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	return (event.ctrl_pressed and code != KEY_CTRL) or (event.shift_pressed and code != KEY_SHIFT) \
			or (event.alt_pressed and code != KEY_ALT) or (event.meta_pressed and code != KEY_META)


## Puts `token` in the slot that waits, and says what happened.
func _take(token: String) -> void:
	var action := _capture_action
	var slot := _capture_slot
	var old: Array = bindings.get(action, [])
	var old_token: String = old[slot] if slot >= 0 and slot < old.size() else ""
	var result := KeybindStore.rebind(bindings, action, slot, token, conflict_rule)
	_end_capture()
	var holder: String = result["holder"]
	if not bool(result["ok"]):
		_fill_rows()
		if result.get("reason") == KeybindStore.Refusal.LOCKED and holder != "":
			_set_status(tr("%s is used for %s, and that one can't be changed.") % [KeybindActions.label(token), _label_of(holder)])
		elif result.get("reason") == KeybindStore.Refusal.LOCKED:
			_set_status(tr("%s can't be changed.") % _label_of(action))
		elif holder != "":
			_set_status(tr("%s is already used for %s.") % [KeybindActions.label(token), _label_of(holder)])
		else:
			_set_status(tr("You can't use %s here.") % KeybindActions.label(token))
		_say(status_text, true)
		return
	if _guard_refuses(result["bindings"]):
		return
	var displaced: String = result["displaced"]
	_mark([action] if holder == "" else [action, holder])
	_commit(result["bindings"])
	if holder == "":
		_set_status(tr("%s is now %s.") % [_label_of(action), KeybindActions.label(token)])
		_say(status_text)
		return
	if conflict_rule == KeybindStore.ConflictRule.ALLOW_BOTH:
		_set_status(tr("%s now works for %s and %s.") % [KeybindActions.label(token), _label_of(action), _label_of(holder)])
	elif conflict_rule == KeybindStore.ConflictRule.SWAP and old_token != "" \
			and KeybindActions.holds(result["bindings"].get(holder, []), old_token):
		_set_status(tr("%s and %s swapped %s and %s.") % [_label_of(action), _label_of(holder),
				KeybindActions.label(token), KeybindActions.label(old_token)])
	else:
		_set_status(tr("%s moved from %s to %s.") % [KeybindActions.label(token), _label_of(displaced), _label_of(action)])
	_say(status_text, true)


## Whether guard refuses `after`: a required action that had an input on the
## device in use would have none. A refusal is said and the rows drawn again.
func _guard_refuses(after: Dictionary) -> bool:
	if guard == Guard.OFF:
		return false
	var pad := KeybindDevices.is_pad()
	var before := KeybindActions.required_left_without(bindings, pad)
	for action in KeybindActions.required_left_without(after, pad):
		if action in before:
			continue
		_mark([action])
		_fill_rows()
		if pad:
			_set_status(tr("%s needs at least one gamepad button, so nothing changed.") % _label_of(action))
		else:
			_set_status(tr("%s needs at least one key or mouse button, so nothing changed.") % _label_of(action))
		_say(status_text, true)
		return true
	return false


## Removes the binding in `action`'s `slot`.
func remove_binding(action: String, slot: int) -> void:
	cancel_capture()
	if KeybindActions.is_locked(action):
		return
	var had: Array = bindings.get(action, [])
	var gone: String = had[slot] if slot >= 0 and slot < had.size() else ""
	var after := KeybindStore.remove_slot(bindings, action, slot)
	if _guard_refuses(after):
		return
	_mark([action])
	_commit(after)
	_set_status(tr("%s no longer uses %s.") % [_label_of(action), KeybindActions.label(gone)] if gone != "" else "")
	_say(status_text)


## Puts one action back to its defaults.
func reset_action(action: String) -> void:
	cancel_capture()
	_mark([action])
	_commit(KeybindStore.reset_action(bindings, action))
	_set_status(tr("%s is back to its default key.") % _label_of(action))
	_say(status_text)


## Opens or ends the question of the "Reset all" button. "Keep my keys" covers that
## button's whole place (_fit_bar) and takes its focus, so a double click or a
## double push changes nothing.
func _ask_reset(open: bool) -> void:
	if _asking == open or _reset_all == null:
		return
	_asked_at = Time.get_ticks_msec()
	_yes_began_early = false
	var had_focus := _reset_all.has_focus() or _keep.has_focus() or _yes.has_focus()
	_asking = open
	for b: Button in [_keep, _yes]:
		b.visible = open
	_reset_all.visible = not open
	_fit_bar()
	if is_visible_in_tree() and (open or had_focus):
		(_keep if open else _reset_all).grab_focus()
	_set_status(status_text)
	if open:
		_say(tr(ASK_RESET_TEXT), true)


## A push on "Yes" counts when it began half a second after the question or later.
func _yes_is_early() -> bool:
	return Time.get_ticks_msec() - _asked_at < YES_WAITS_MSEC


func _on_yes() -> void:
	if not _yes_began_early and not _yes_is_early():
		reset_all()


## Puts every action back to its defaults at once. Only the button asks first.
func reset_all() -> void:
	cancel_capture()
	_mark([])
	_commit(KeybindStore.reset_all())
	_set_status(tr("All your controls are back to their defaults."))
	_say(status_text)


## Tries to save again after a failed save. This happens by itself; call it for
## a button of your own. Returns save()'s error.
func retry_save() -> Error:
	if not save_failed:
		return OK
	var err := _save()
	if err == OK:
		_set_status(SAVED_TEXT if not is_capturing() else status_text)
	return err


# --- Profiles -----------------------------------------------------------------
# The picker's own calls, for a menu of your own too. Each saves to save_path
# and returns KeybindStore's error; ERR_UNCONFIGURED when save_path is "".

## Every profile in the save file, in natural order.
func profile_names() -> Array[String]:
	var none: Array[String] = []
	return KeybindStore.profile_names(save_path) if save_path != "" else none


## Puts the keys in use away under their profile and takes out `which`'s.
func profile_switch(which: String) -> Error:
	if save_path == "":
		return ERR_UNCONFIGURED
	cancel_capture()
	discard_changes()
	var got := KeybindStore.switch_profile(bindings, which, save_path)
	return _profile_done(got["error"], got["bindings"], tr("You're using %s now.") % _profile_text(which))


## Copies the profile in use under a new name ("Default copy") and switches to it.
func profile_copy() -> Error:
	if save_path == "":
		return ERR_UNCONFIGURED
	cancel_capture()
	discard_changes()
	var from := KeybindStore.active_profile(save_path)
	var to := _free_name(tr("%s copy") % _profile_text(from))
	var err := KeybindStore.copy_profile(bindings, from, to, save_path)
	return profile_switch(to) if err == OK else _profile_done(err, bindings, "")


## Gives the profile in use the name `new_name`.
func profile_rename(new_name: String) -> Error:
	if save_path == "":
		return ERR_UNCONFIGURED
	cancel_capture()
	discard_changes()
	var old := KeybindStore.active_profile(save_path)
	var err := KeybindStore.rename_profile(bindings, old, new_name, save_path)
	if err == OK and _profile_name != null:
		_profile_name.text = ""
	return _profile_done(err, bindings, tr("Profile renamed: %s") % new_name.strip_edges())


## Deletes the profile in use and takes out the next one. The last one stays
## (ERR_LOCKED).
func profile_delete() -> Error:
	if save_path == "":
		return ERR_UNCONFIGURED
	cancel_capture()
	discard_changes()
	var old := KeybindStore.active_profile(save_path)
	var got := KeybindStore.delete_profile(bindings, old, save_path)
	return _profile_done(got["error"], got["bindings"], tr("Profile deleted: %s") % _profile_text(old))


## Starts a new profile from a preset (KeybindActions.preset_names), named after
## it, and switches to it.
func profile_from_preset(preset: String) -> Error:
	if save_path == "":
		return ERR_UNCONFIGURED
	cancel_capture()
	discard_changes()
	var to := _free_name(tr(preset))
	var err := KeybindStore.copy_preset(bindings, preset, to, save_path)
	return profile_switch(to) if err == OK else _profile_done(err, bindings, "")


func _profile_done(err: Error, keys: Dictionary, said: String) -> Error:
	if err == OK and save_failed:
		save_failed = false
		Saver.stop_trying(save_path)
	if err == OK:
		_forget_the_past()  # an undo would put one profile's keys in another
	if keys != bindings:
		bindings = keys
		_apply(bindings)
		_fill_rows()
		bindings_changed.emit(bindings)
	_mark([])
	_set_status(said if err == OK else _profile_trouble(err))
	_fill_profiles()
	return err


func _profile_trouble(err: Error) -> String:
	match err:
		ERR_INVALID_PARAMETER:
			return tr("Type a name first.")
		ERR_ALREADY_EXISTS:
			return tr("You already have a profile with that name.")
		ERR_LOCKED:
			return tr("You need at least one profile, so this one stays.")
		ERR_DOES_NOT_EXIST:
			return tr("No profile has that name.")
	return tr("The profile couldn't be saved. Your keys haven't changed.")


## A profile's name as the player sees it: the one every file starts with is
## in the game's language.
func _profile_text(which: String) -> String:
	return tr(which) if which == KeybindStore.DEFAULT_PROFILE else which


## `base`, or "base 2", "base 3" and on when a profile is called that.
func _free_name(base: String) -> String:
	var taken := profile_names()
	for each in profile_names():
		taken.append(_profile_text(each))
	var out := base
	var n := 2
	while taken.has(out):
		out = "%s %d" % [base, n]
		n += 1
	return out


## The picker: every profile, the one in use chosen, then a new one from each preset.
func _fill_profiles() -> void:
	if _profiles == null:
		return
	_profiles.clear()
	if save_path == "":
		return
	var names := KeybindStore.profile_names(save_path)
	var active := KeybindStore.active_profile(save_path)
	for each in names:
		_profiles.add_item(_profile_text(each))
		_profiles.set_item_metadata(_profiles.item_count - 1, {"profile": each})
		if each == active:
			_profiles.select(_profiles.item_count - 1)
	_profiles.add_separator()
	for preset in KeybindActions.preset_names():
		_profiles.add_item(tr("New from preset: %s") % tr(preset))
		_profiles.set_item_metadata(_profiles.item_count - 1, {"preset": preset})
	_delete.disabled = names.size() < 2


func _on_profile_picked(index: int) -> void:
	var meta: Variant = _profiles.get_item_metadata(index)
	if typeof(meta) != TYPE_DICTIONARY:
		_fill_profiles()
	elif (meta as Dictionary).has("preset"):
		profile_from_preset(meta["preset"])
	else:
		profile_switch(meta["profile"])


## The binding Buttons of one row (not the "+"), for tests and custom styling.
func binding_buttons(action: String) -> Array:
	var out: Array = []
	for b in _buttons.get(action, []):
		if (b as Button).get_meta("slot", -1) < (bindings.get(action, []) as Array).size():
			out.append(b)
	return out


## Whether the row shows a "+" (it is under MAX_BINDINGS).
func has_add_button(action: String) -> bool:
	for b in _buttons.get(action, []):
		if (b as Button).text == tr(ADD_TEXT):
			return true
	return false


## "" when `action` holds exactly its defaults, "unbound" when it holds
## nothing, "changed" otherwise.
static func row_state(current: Dictionary, action: String) -> String:
	var tokens: Array = current.get(action, [])
	if tokens.is_empty():
		return "unbound"
	if tokens == KeybindPadModels.reset_defaults(action):
		return ""
	return "changed"


## The text of one binding button.
static func binding_text(token: String) -> String:
	var t := KeybindActions.label(token)
	return t if t != "" else token


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and KeybindAssist.filtered(event):
		get_viewport().set_input_as_handled()  # a shake (KeybindAssist's repeat filter)
		return
	KeybindDevices.feed(event)
	var old := _holding.knows(event)
	if _capture_action == "" and _grow_action != "" and capture_event(event):
		get_viewport().set_input_as_handled()
		return
	if _capture_action == "":
		if old and _holding.would_move(event):
			get_viewport().set_input_as_handled()
			return
		_leave_to_the_game(event)
		if _letters.is_open() and _says_no(event):
			_letters.close()
			get_viewport().set_input_as_handled()
		elif _asking and _says_no(event):
			_ask_reset(false)
			get_viewport().set_input_as_handled()
		elif _esc_leaves(event):
			get_viewport().set_input_as_handled()
			_close.pressed.emit()
		elif not _take_the_focus(event):
			_press_with_the_pad(event)
	elif not _is_on_close(event):
		# A stick still held from moving to the row is not the player's answer.
		if not old and capture_event(event):
			_holding.use_up(event)
			get_viewport().set_input_as_handled()
		elif _holding.would_move(event):
			get_viewport().set_input_as_handled()


## Whether `event` is a left click on the Close button, which must close the
## screen also while it waits for a key.
func _is_on_close(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return false
	for button: Button in [_close, _menu_close]:
		if button == null or not button.is_visible_in_tree():
			continue
		var local := button.make_input_local(click) as InputEventMouseButton
		if Rect2(Vector2.ZERO, button.size).has_point(local.position):
			return true
	return false


## Leaves closing to `button`, the Close of the menu around this screen.
func close_with(button: Button) -> void:
	_menu_close = button
	_close.hide()
	button.pressed.connect(func() -> void:
		cancel_capture()
		discard_changes())


## Whether `event` is the Esc that closes the screen: a fresh press, the screen
## shown and on its own (a menu around it closes itself), and esc_closes on.
func _esc_leaves(event: InputEvent) -> bool:
	return esc_closes and _menu_close == null and is_visible_in_tree() and _close != null \
			and KeybindActions.is_cancel_key(event) and event.is_pressed() and not event.is_echo()


## Esc, or the pad's back button (B, or A under the Nintendo swap:
## KeybindSettings.back_button) unless your project presses buttons with it.
func _says_no(event: InputEvent) -> bool:
	var pad := event as InputEventJoypadButton
	return event.is_action_pressed("ui_cancel") or (KeybindSettings.is_pad_back(event) \
			and not pad.is_action("ui_accept"))


## Godot gives Tab to the first button it finds when nothing has the focus and all
## parents are Controls, and an arrow can come over from a button beside the screen.
## For this one event no button can be reached so, and the event goes on to the game:
## no button of the screen without auto_focus, and none of the window when the
## screen is about to take the focus itself.
func _leave_to_the_game(event: InputEvent) -> void:
	var moves := false
	for action in _FOCUS_ACTIONS:
		moves = moves or event.is_action_pressed(action, true)
	if not moves or not is_visible_in_tree():
		return
	var holder := get_viewport().gui_get_focus_owner()
	var where: Node = get_viewport() if auto_focus else self
	if (auto_focus and (visible_actions().is_empty() or not _focus_is_free())) or (holder != null and is_ancestor_of(holder)):
		return
	var held := []
	for c: Control in where.find_children("*", "Control", true, false):
		if c.focus_mode == FOCUS_ALL:
			c.focus_mode = FOCUS_CLICK
			held.append(c)
	KeybindControls._let_go.bind(held).call_deferred()


## Static, so it also runs when the game frees the screen at that push.
static func _let_go(held: Array) -> void:
	for c in held:
		if is_instance_valid(c) and c.focus_mode == FOCUS_CLICK:
			c.focus_mode = FOCUS_ALL


## Without a focus the engine moves nothing else, so the first key or pad push that
## would move it or press something puts it on the first row. The focus comes when
## the push is over for every node, so it presses no button of the screen, and a
## game that plays on below the screen gets it too.
func _take_the_focus(event: InputEvent) -> bool:
	if not auto_focus or visible_actions().is_empty() or not is_visible_in_tree() or not _focus_is_free():
		return false
	var pad := event as InputEventJoypadButton
	var starts := pad != null and pad.pressed and pad.button_index == KeybindSettings.confirm_button()
	for action in _FOCUS_ACTIONS:
		starts = starts or event.is_action_pressed(action)
	if starts:
		var covered := get_viewport().gui_get_focus_owner()
		if covered != null:
			covered.release_focus()  # or the push would press the button under the screen
		_focus_now.call_deferred()
	return starts


func _focus_now() -> void:
	if not is_visible_in_tree() or not _focus_is_free():
		return
	if _asking:
		_keep.grab_focus()
	elif not focus_first():
		# A search without a result leaves no row: the box, or a button, so a pad is not stuck.
		for c: Control in [_search, _close, _reset_all]:
			if c.is_visible_in_tree():
				c.grab_focus()
				return


## Whether nothing has the focus, or only what had it before the screen was shown
## over it. A control beside the screen, or a dialog opened above it, keeps it.
func _focus_is_free() -> bool:
	var holder := get_viewport().gui_get_focus_owner()
	if holder == null:
		return true
	return holder.get_instance_id() == _focus_before and not is_ancestor_of(holder) \
			and holder.get_global_rect().intersects(get_global_rect())


## One more step of a held stick or d-pad, to where one more push would go. It stays
## in the list, so it ends at the first and the last row, and left and right end
## with the row.
func _move_on(side: Side) -> void:
	var from := get_viewport().gui_get_focus_owner()
	if from is Slider and side in [SIDE_LEFT, SIDE_RIGHT]:
		# A held push left or right moves a slider on, as the first push did.
		var slider := from as Slider
		slider.value += slider.step * (-1.0 if side == SIDE_LEFT else 1.0)
		return
	var to := from.find_valid_focus_neighbor(side)
	if to == null or not _rows.is_ancestor_of(to):
		return
	if side in [SIDE_LEFT, SIDE_RIGHT]:
		for line in _rows.get_children():
			if line.is_ancestor_of(to) and not line.is_ancestor_of(from):
				return
	to.grab_focus()


## Godot's own ui_accept has no pad button, so without this a pad could reach
## every button of the screen and press none. The pad's confirm button
## (KeybindSettings.confirm_button: A, or B under the Nintendo swap) presses. A
## project that gave ui_accept a pad button keeps its own choice.
func _press_with_the_pad(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if pad == null or pad.button_index != KeybindSettings.confirm_button() or not pad.pressed:
		return
	var box := get_viewport().gui_get_focus_owner() as LineEdit
	if box != null and box in [_profile_name, _search] and box.is_visible_in_tree():
		get_viewport().set_input_as_handled()
		_want_text(box)
		return
	var button := get_viewport().gui_get_focus_owner() as Button
	if button == null or button.disabled or not is_ancestor_of(button) or not button.is_visible_in_tree():
		return
	for e in InputMap.action_get_events("ui_accept"):
		if e is InputEventJoypadButton:
			return
	get_viewport().set_input_as_handled()
	button.pressed.emit()


func _commit(new_bindings: Dictionary, remember := true) -> void:
	for action: String in _buttons:
		if new_bindings.get(action, []) != bindings.get(action, []):
			_stay[action] = true
	if remember and not (_growing and _grow_has_step) and new_bindings != bindings:
		_grow_has_step = _growing
		_past.append(bindings.duplicate(true))
		if _past.size() > UNDO_STEPS:
			_past.pop_front()
	_show_undo()
	if staged:
		if not _pending:
			_kept = bindings.duplicate(true)
		bindings = new_bindings
		_pending = bindings != _kept
		_fill_rows()
		return
	bindings = new_bindings
	_apply(bindings)
	if save_path != "":
		_save()
	_fill_rows()
	bindings_changed.emit(bindings)


## Takes back the last change of a key on this screen (the Undo button): a new key,
## a removed one, a reset or a share code. Up to UNDO_STEPS changes, until the
## profile changes, refresh() finds other keys or staged keys are discarded. Look and stick
## settings have their own resets. False when nothing is left to undo.
func undo() -> bool:
	cancel_capture()
	if _past.is_empty():
		return false
	var before: Dictionary = _past.pop_back()
	var changed: Array[String] = []
	for action: String in before:
		if before[action] != bindings.get(action, []):
			changed.append(action)
	_mark(changed)
	_commit(before, false)
	_set_status(tr("Undone."))
	_say(status_text)
	return true


func _forget_the_past() -> void:
	_past.clear()
	_show_undo()


## The button is there while there is something to undo. If it goes with the focus
## on it, Close takes the focus.
func _show_undo() -> void:
	if _undo == null:
		return
	var had_focus := _undo.has_focus()
	_undo.visible = not _past.is_empty()
	if had_focus and not _undo.visible:
		(_close if _close.visible else _reset_all).grab_focus()


## Whether the screen holds staged keys the game does not have yet.
func has_pending() -> bool:
	return _pending


## Gives the game the staged keys and saves them (the Apply button).
func apply_changes() -> void:
	if not _pending:
		return
	cancel_capture()
	_pending = false
	_kept = {}
	_apply(bindings)
	if save_path != "":
		_save()
	_fill_rows()
	bindings_changed.emit(bindings)
	_set_status(tr("Done. Your new keys are in use."))


## Drops the staged keys and shows the ones the game has (the Discard button;
## Close does it too).
func discard_changes() -> void:
	if not _pending:
		return
	cancel_capture()
	_pending = false
	bindings = _kept
	_kept = {}
	_forget_the_past()
	_mark([])
	_fill_rows()
	_set_status(tr("Changes dropped. You have your old keys back."))


## The keys on the screen as a share code (KeybindStore.share_code).
func export_code() -> String:
	return KeybindStore.share_code(bindings)


## Takes the keys of a share code: they are in use and saved at once (staged:
## on the screen, until Apply). False, with the reason on the screen, when the
## code is not good.
func import_code(code: String) -> bool:
	var got := KeybindStore.from_share_code(code)
	if not got["ok"]:
		_set_status(tr(String(got["error"])))
		return false
	cancel_capture()
	_mark([])
	_commit(got["bindings"])
	_set_status(tr("Here are the keys from that code. Press Apply to use them.") if staged else tr("Done. You're using the keys from that code."))
	return true


## Puts the share code on the clipboard (the "Copy code" button).
func copy_code() -> void:
	DisplayServer.clipboard_set(export_code())
	_set_status(tr("Copied. Send the code to a friend and they can use your keys."))


## Takes a share code from the clipboard (the "Paste code" button).
func paste_code() -> bool:
	return import_code(DisplayServer.clipboard_get())


func _show_changes_bar() -> void:
	if _changes_bar == null:
		return
	_apply_button.visible = staged
	_discard.visible = staged
	_copy_code.visible = show_share_codes
	_paste_code.visible = show_share_codes
	_changes_bar.visible = staged or show_share_codes


## Shows only the rows that match `words` (show_search's box does it while the
## player types); "" shows them all again.
func search(words: String) -> void:
	if _search == null:
		return
	if _search.text != words:
		_search.text = words
	_stay.clear()
	cancel_capture()
	_fill_rows()


## Whether the search leaves `action`'s row in the list: every word of it is in the
## name of the action, its group, its context or an input it uses.
func _found(action: String) -> bool:
	if _search == null or _search.text.strip_edges() == "" or _stay.has(action):
		return true
	var row := KeybindActions.row_of(action)
	var words: Array = [_label_of(action), tr(String(row.get("group", ""))), tr(KeybindActions.context_label(String(row["context"])))]
	for token: String in bindings.get(action, []):
		words.append(binding_text(token))
	return _has_the_words(" ".join(PackedStringArray(words)))


func _has_the_words(text: String) -> bool:
	var low := text.to_lower()
	for word in _search.text.to_lower().split(" ", false):
		if not low.contains(word):
			return false
	return true


## The search in "Look and sticks": its lines from child `from` on that match by name.
func _search_the_axes(from: int) -> void:
	if _search == null or _search.text.strip_edges() == "":
		return
	for i in range(from, _rows.get_child_count()):
		var line := _rows.get_child(i) as Control
		var by_name := line.has_meta("action") and line.get_child(0) is Label and _has_the_words((line.get_child(0) as Label).text)
		line.visible = line.visible and by_name


## A text box of the screen, with a pad in hand or on a Steam Deck.
func _want_text(field: LineEdit) -> void:
	cancel_capture()
	text_wanted.emit(field)
	if pad_letters:
		_letters.open(field)


func _on_box_input(event: InputEvent, field: LineEdit) -> void:
	var click := event as InputEventMouseButton
	if KeybindDevices.steam_deck and click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and not _letters.is_open():
		_want_text(field)


func _letters_done(field: LineEdit) -> void:
	if field == _profile_name:
		profile_rename(field.text)
		_rename.grab_focus()
	elif not focus_first():
		field.grab_focus()


## Puts keys in the game: on the plain actions, or for this screen's player.
func _apply(keys: Dictionary) -> void:
	if player > 0:
		KeybindPlayers.apply(player, keys)
	else:
		KeybindStore.apply(keys)
	KeybindRichText.refresh_all()


## The keys in the game now: the plain actions', or the player's.
static func _live(who: int) -> Dictionary:
	return KeybindPlayers.bindings_of(who) if who > 0 else KeybindStore.from_input_map()


## Whether a capture may take this event: on a player's screen only their pad,
## and keys and the mouse only if they have the keyboard.
func _from_player(event: InputEvent) -> bool:
	if player <= 0:
		return true
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return event.device == KeybindPlayers.device_of(player)
	if event is InputEventKey or event is InputEventMouseButton:
		return KeybindPlayers.has_keyboard(player)
	return true


## Saves, and gives the game what the file itself held when another program had
## it open at the start (see KeybindStore.save).
static func _store(keys: Dictionary, path: String, who: int = 0) -> Error:
	var waited := KeybindStore.is_waiting(path)
	var err := KeybindStore.save(keys, {}, path)
	if err == OK and waited:
		var held: Dictionary = KeybindStore.load(path)["bindings"]
		if who > 0:
			KeybindPlayers.apply(who, held)
		else:
			KeybindStore.apply(held)
	return err


func _save() -> Error:
	var waited := KeybindStore.is_waiting(save_path)
	var err := _store(_kept if _pending else bindings, save_path, player)  # staged keys wait for Apply
	if err == OK and _modes_unsaved:
		err = KeybindStore.write_settings(KeybindActions.toggle_settings(), save_path)
		_modes_unsaved = err != OK
	if err == OK and _axes_unsaved:
		err = KeybindStore.write_settings(KeybindAxes.settings().merged(KeybindLayout.settings()).merged(KeybindLookFeel.settings()), save_path)
		_axes_unsaved = err != OK
	if err == OK and _view_unsaved:
		err = KeybindStore.write_settings({KeybindTiers.SAVE_KEY: KeybindTiers.tier()}, save_path)
		_view_unsaved = err != OK
	if err == OK and _gyro_unsaved:
		err = KeybindStore.write_settings(KeybindGyro.settings(), save_path)
		_gyro_unsaved = err != OK
	if err == OK and _touch_unsaved:
		err = KeybindStore.write_settings(KeybindTouch.settings(), save_path)
		_touch_unsaved = err != OK
	if err == OK and waited:
		bindings = _live(player)
		_forget_the_past()  # it would put the defaults over the keys the file brought
		if not is_capturing():
			_fill_rows()
		bindings_changed.emit.call_deferred(bindings)
	if err != OK and not save_failed:
		push_warning("KeybindControls: could not save %s (%s)" % [save_path, error_string(err)])
	if err == OK:
		_tell.call_deferred()
	save_failed = err != OK
	_not_saved = NOT_SAVED_TEXT if err == ERR_FILE_UNRECOGNIZED else SAVE_FAILED_TEXT
	if save_failed and err != ERR_FILE_UNRECOGNIZED:
		Saver.keep_trying(self)
	else:
		Saver.stop_trying(save_path)
	_set_status(status_text)
	return err


## Tries again what a screen could not save. It stands under the tree's root, so
## freeing the screen or changing the scene does not end it, and when the game
## quits it tries a last time.
class Saver extends Timer:
	static var _for := {}  # path -> the Saver that still tries
	var _path := ""
	var _player := 0
	var _screen: WeakRef

	func _init(path: String, who: int = 0) -> void:
		_path = path
		_player = who
		name = "KeybindSaver"
		autostart = true
		KeybindControls._runs_always(self, RETRY_SECONDS)
		timeout.connect(_try)

	static func keep_trying(screen: KeybindControls) -> void:
		if not take_over(screen):
			var saver := Saver.new(screen.save_path, screen.player)
			saver._screen = weakref(screen)
			_for[screen.save_path] = saver
			(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(saver)

	static func stop_trying(path: String) -> void:
		if _for.has(path):
			var saver: Saver = _for[path]
			_for.erase(path)
			saver.queue_free()

	## Whether a change is still not saved. From now on `screen` speaks of it.
	static func take_over(screen: KeybindControls) -> bool:
		if _for.has(screen.save_path):
			(_for[screen.save_path] as Saver)._screen = weakref(screen)
		return _for.has(screen.save_path)

	func _try() -> void:
		var screen := _screen.get_ref() as KeybindControls
		if screen != null and screen.save_path == _path:
			screen.save_failed = true
			screen.retry_save()
		elif KeybindControls._store(KeybindControls._live(_player), _path, _player) in [OK, ERR_FILE_UNRECOGNIZED]:
			stop_trying(_path)

	func _exit_tree() -> void:
		if _for.get(_path) != self:
			return
		_for.erase(_path)
		if KeybindControls._store(KeybindControls._live(_player), _path, _player) != OK:
			push_warning("KeybindControls: the last change is not in %s" % _path)


## A live dot beside a stick's dead-zone sliders: the stick's raw push drawn
## inside its full circle, with the dead zone and the outer dead zone as rings.
## The dot is filled while the push counts and hollow inside the dead zone, so a
## player sees a drifting stick and the slider value that silences it.
class StickDot extends Control:
	var stick := KeybindAxes.Stick.LEFT
	var device := 0
	## Set to a Vector2 to stand in for the pad, as the tests do; null reads the pad.
	var fake_push: Variant = null

	func _init(which: KeybindAxes.Stick, pad: int, size_px: float) -> void:
		stick = which
		device = pad
		custom_minimum_size = Vector2(size_px, size_px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	## The stick's raw push, before any dead zone.
	func push() -> Vector2:
		if fake_push != null:
			return fake_push
		if device < 0:
			return Vector2.ZERO
		return KeybindAxes.stick_vector(stick, device)

	## True when the push is past the dead zone, so the game sees it.
	func counts() -> bool:
		return KeybindAxes.apply_deadzone(push(), stick) != Vector2.ZERO

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5 - 1.0
		if r <= 2.0:
			return
		var c := size * 0.5
		var ink := get_theme_color("font_color", "Label")
		var faint := Color(ink, 0.35)
		draw_arc(c, r, 0.0, TAU, 48, faint, 1.0, true)
		var dz := KeybindAxes.deadzone(stick)
		if dz > 0.0:
			draw_circle(c, r * dz, Color(ink, 0.12))
		var outer := KeybindAxes.outer_deadzone(stick)
		if outer > 0.0:
			draw_arc(c, r * (1.0 - outer), 0.0, TAU, 48, faint, 1.0, true)
		var at := c + push().limit_length(1.0) * r
		if counts():
			draw_circle(at, maxf(r * 0.12, 2.0), ink)
		else:
			draw_arc(at, maxf(r * 0.12, 2.0), 0.0, TAU, 16, ink, 1.0, true)


## One push of a stick or of a pad button, from its start until it has gone back.
class Push:
	var device := 0
	var axis := -1  # the stick's axis, or -1 for a button
	var button := -1
	var way := 1.0  # the end of the axis it goes to
	var side := SIDE_TOP
	var moves := false  # whether it still moves the focus on
	var due := 0  # when it next may, in Time.get_ticks_msec()
	var out := 0.5  # pushed from here on
	var back := 0.5  # over when it is less than this

	## The pad itself is asked, so a push ends also when its release never came here
	## or the pad was unplugged.
	func strength() -> float:
		if axis < 0:
			return 1.0 if Input.is_joy_button_pressed(device, button) else 0.0
		return Input.get_joy_axis(device, axis) * way


## Moves the focus on while a stick or the d-pad is held. Godot does the first step
## of every push, and the system repeats a held key, so only a pad's pushes count
## here, and only those that began while a button of the screen had the focus.
## A held push ends with the focus on the screen, a capture, the question of "Reset
## all" or the window in front, and does not start again when they come back.
class Holding extends Node:
	const SIDES := {&"ui_up": SIDE_TOP, &"ui_down": SIDE_BOTTOM, &"ui_left": SIDE_LEFT, &"ui_right": SIDE_RIGHT}
	## A stick is back only well below where its push began, so one that trembles
	## there is one push and not many.
	const BACK := 0.7
	var _screen: KeybindControls
	var _pushes: Array[Push] = []
	var _away := false  # whether another window is in front

	func _init(screen: KeybindControls) -> void:
		_screen = screen
		name = "Holding"

	func _ready() -> void:
		set_process(false)

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT]:
			_away = true
		elif what in [NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_IN]:
			_away = false
		elif what == NOTIFICATION_EXIT_TREE:
			forget()

	func forget() -> void:
		_pushes.clear()

	## Whether `event` is a later part of a push that began before. A new push that
	## moves the focus is noted, but not while the screen waits for a key.
	func knows(event: InputEvent) -> bool:
		if not (event is InputEventJoypadMotion or event is InputEventJoypadButton) or not _screen.is_visible_in_tree():
			return false
		_drop_the_ended()
		var moving := _moving(event)
		for p in _pushes:
			if event is InputEventJoypadMotion and p.axis == event.axis and p.device == event.device \
					and event.axis_value * p.way > 0.0:
				if moving != &"" and Input.is_action_just_pressed(moving):
					p.due = Time.get_ticks_msec() + HOLD_PAUSE_MSEC  # it trembles
				return true
		if moving != &"" and not _screen.is_capturing():
			var fresh := event is InputEventJoypadButton or Input.is_action_just_pressed(moving)
			_note(event, InputMap.action_get_deadzone(moving), SIDES[moving], fresh and _may_move())
		return false

	## Notes a stick that was the answer to a capture: it moves nothing until it was back.
	func use_up(event: InputEvent) -> void:
		if event is InputEventJoypadMotion:
			_note(event, KeybindActions.axis_threshold, SIDE_TOP, false)

	## Whether Godot would move the focus of the screen at this event of a stick.
	func would_move(event: InputEvent) -> bool:
		var moving := _moving(event) if event is InputEventJoypadMotion else &""
		return moving != &"" and Input.is_action_just_pressed(moving) and _has_the_focus()

	func _moving(event: InputEvent) -> StringName:
		for action: StringName in SIDES:
			if event.is_action_pressed(action):
				return action
		return &""

	func _note(event: InputEvent, out: float, side: Side, moves: bool) -> void:
		var p := Push.new()
		p.device = event.device
		if event is InputEventJoypadMotion:
			p.axis = event.axis
			p.way = signf(event.axis_value)
			p.out = out
			p.back = out * BACK
		else:
			p.button = event.button_index
		p.side = side
		p.moves = moves
		p.due = Time.get_ticks_msec() + HOLD_PAUSE_MSEC
		_pushes.append(p)
		set_process(true)

	func _drop_the_ended() -> void:
		for i in range(_pushes.size() - 1, -1, -1):
			if _pushes[i].strength() < _pushes[i].back:
				_pushes.remove_at(i)

	func _has_the_focus() -> bool:
		var holder := get_viewport().gui_get_focus_owner()
		return holder != null and _screen.is_ancestor_of(holder)

	func _may_move() -> bool:
		return not _away and not _screen.is_capturing() and not _screen._asking and _has_the_focus()

	func _process(_delta: float) -> void:
		_drop_the_ended()
		set_process(not _pushes.is_empty())
		var may := _may_move()
		var first: Push = null  # of two ways at once the one pushed furthest counts
		for p in _pushes:
			p.moves = p.moves and may
			if p.moves and p.strength() >= p.out and (first == null or p.strength() >= first.strength()):
				first = p
		if first != null and Time.get_ticks_msec() >= first.due:
			first.due = Time.get_ticks_msec() + HOLD_STEP_MSEC
			_screen._move_on(first.side)


## A failed save stays on the screen below every other notice, and no notice
## covers the question of "Reset all".
func _set_status(text: String) -> void:
	status_text = text
	if _asking:
		text = ASK_RESET_TEXT
	if _status != null:
		_status.text = shown_text(text if not save_failed else (text + "\n" + _not_saved).strip_edges())
		_fit_notice()


## Hands `text`, already in the game's language, to the screen reader
## (KeybindSpeech). `loud` interrupts what it is saying.
func _say(text: String, loud := false) -> void:
	if speech != null:
		speech.announce(text, loud)


## `text` in the game's language, where your project has a translation for it.
func shown_text(text: String) -> String:
	return "\n".join(Array(text.split("\n")).map(func(line: String) -> String: return tr(line)))


func _label_of(action: String) -> String:
	var row := KeybindActions.row_of(action)
	return tr(String(row.get("label", action))) if not row.is_empty() else action


func _build() -> void:
	custom_minimum_size = Vector2(maxf(custom_minimum_size.x, SMALLEST.x), maxf(custom_minimum_size.y, SMALLEST.y))
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	add_child(_inset(outer, INSET))

	_heading = Label.new()
	_heading.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # _name_texts() does it
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	head.add_child(_heading)
	_search = LineEdit.new()
	_search.name = "Search"
	_search.clear_button_enabled = true
	_search.text_changed.connect(search)
	_search.visible = show_search
	head.add_child(_search)
	outer.add_child(_inset(head))

	var picks := HFlowContainer.new()  # wraps on a narrow screen
	picks.name = "ProfileBar"
	for gap_name in ["h_separation", "v_separation"]:
		picks.add_theme_constant_override(gap_name, 8)
	_profile_label = Label.new()
	_profile_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # _name_texts() does it
	picks.add_child(_profile_label)
	_profiles = OptionButton.new()
	_profiles.name = "Profiles"
	_profiles.fit_to_longest_item = false  # a long preset name must not push Delete to a line of its own
	_profiles.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # _fill_profiles() does it
	_profiles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profiles.item_selected.connect(_on_profile_picked)
	picks.add_child(_profiles)
	_profile_name = LineEdit.new()
	_profile_name.name = "ProfileName"
	_profile_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_name.text_submitted.connect(func(text: String) -> void: profile_rename(text))
	picks.add_child(_profile_name)
	_rename = _bar_button(picks, "Rename", func() -> void: profile_rename(_profile_name.text))  # i18n
	_rename.name = "RenameProfile"
	_copy = _bar_button(picks, "Copy", func() -> void: profile_copy())  # i18n
	_copy.name = "CopyProfile"
	_delete = _bar_button(picks, "Delete", func() -> void: profile_delete())  # i18n
	_delete.name = "DeleteProfile"
	_profile_bar = _inset(picks)
	_profile_bar.visible = show_profiles and save_path != ""
	outer.add_child(_profile_bar)

	var devices := HBoxContainer.new()
	devices.name = "DeviceBar"
	_show_all_box = CheckBox.new()
	_show_all_box.name = "ShowAllDevices"
	_show_all_box.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # _name_texts() does it
	_show_all_box.set_pressed_no_signal(show_all_devices)
	_show_all_box.toggled.connect(set_show_all_devices)
	devices.add_child(_show_all_box)
	_device_bar = _inset(devices)
	_device_bar.visible = device_filter
	outer.add_child(_device_bar)

	_letters = KeybindLetters.new()
	outer.add_child(_letters)
	_letters.done.connect(_letters_done)
	_letters.closed.connect(func(field: LineEdit) -> void:
		if field.is_visible_in_tree():
			field.grab_focus())
	for box: LineEdit in [_profile_name, _search]:
		box.gui_input.connect(_on_box_input.bind(box))

	_scroll = ScrollContainer.new()
	_scroll.name = "List"  # the profile picker's menu holds a ScrollContainer of its own
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	outer.add_child(_scroll)
	_scroll.resized.connect(func() -> void: _fit_notice.call_deferred())
	_rows = VBoxContainer.new()
	var rows_box := _inset(_rows)
	rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(rows_box)

	outer.add_child(HSeparator.new())
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # shown_text() did it
	_status.text = shown_text(status_text)
	_status_box = _inset(_status)
	_status_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(_status_box)

	var changes := HBoxContainer.new()
	changes.add_theme_constant_override("separation", 8)
	_changes_bar = _inset(changes)
	outer.add_child(_changes_bar)
	_copy_code = _bar_button(changes, "Copy code", copy_code)  # i18n
	_copy_code.name = "CopyCode"
	_paste_code = _bar_button(changes, "Paste code", func() -> void: paste_code())  # i18n
	_paste_code.name = "PasteCode"
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	changes.add_child(gap)
	_discard = _bar_button(changes, "Discard", discard_changes)  # i18n
	_discard.name = "Discard"
	_apply_button = _bar_button(changes, "Apply", apply_changes)  # i18n
	_apply_button.name = "Apply"
	_show_changes_bar()

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	outer.add_child(_inset(bar))
	_bar = bar
	_reset_all =_bar_button(bar, "Reset all", _ask_reset.bind(true))  # i18n
	_reset_all.name = "ResetAll"
	_keep = _bar_button(bar, "Keep my keys", _ask_reset.bind(false))  # i18n
	_keep.name = "KeepKeys"
	_yes = _bar_button(bar, "Yes, reset all", _on_yes)  # i18n
	_yes.name = "ResetAllYes"
	_yes.button_down.connect(func() -> void: _yes_began_early = _yes_is_early())
	_yes.button_up.connect(func() -> void: _yes_began_early = false)
	_keep.hide()
	_yes.hide()
	_between = Control.new()
	_between.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_between)
	_undo = _bar_button(bar, "Undo", func() -> void: undo())  # i18n
	_undo.name = "Undo"
	_undo.hide()
	_close = _bar_button(bar, "Close", func() -> void:  # i18n
		cancel_capture()
		discard_changes()
		closed.emit())
	_close.name = "Close"
	# Left and right stay on their own line; a row of the list can be nearer.
	# A hidden button hands the step on to its own neighbour.
	_chain([_profiles, _profile_name, _rename, _copy, _delete])
	_chain([_copy_code, _paste_code, _discard, _apply_button])
	_chain([_reset_all, _keep, _yes, _undo, _close])

	_name_texts()
	_size_texts()
	_fill_rows()


## The heading and the buttons below the rows, in the game's language.
func _name_texts() -> void:
	_heading.text = tr(title)
	if player > 0:
		# The screen's heading and the player's number: "Controls: Player 2".
		_heading.text = tr("%s: Player %d") % [tr(title), player]
	for b: Button in [_reset_all, _keep, _yes, _undo, _close, _rename, _copy, _delete, _copy_code, _paste_code, _discard, _apply_button]:
		b.text = tr(String(b.get_meta("words")))
	_profile_label.text = tr("Profile")
	_show_all_box.text = tr("Show every device")
	_show_all_box.tooltip_text = tr("Off: you only see the keys for what you used last, keyboard and mouse or gamepad.")
	_profile_name.placeholder_text = tr("New name")
	_search.placeholder_text = tr("Search the controls")
	_fill_profiles()


static func _chain(line: Array) -> void:
	for i in range(1, line.size()):
		var before := line[i - 1] as Control
		var after := line[i] as Control
		before.focus_neighbor_right = before.get_path_to(after)
		after.focus_neighbor_left = after.get_path_to(before)


static func _bar_button(bar: Container, words: String, does: Callable) -> Button:
	var b := Button.new()
	b.set_meta("words", words)  # _name_texts() puts them on in the game's language
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.pressed.connect(does)
	bar.add_child(b)
	return b


## `what` in a box that keeps it `top` from above and below, and INSET from the sides.
static func _inset(what: Control, top: int = 0) -> MarginContainer:
	var box := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		box.add_theme_constant_override("margin_" + side, top if side in ["top", "bottom"] else INSET)
	box.add_child(what)
	return box


## The text size of the Theme in use; the rows, the keys and the notice follow it.
func _em() -> float:
	return get_theme_font_size("font_size", "Label")


## The heading's size, the buttons below the rows, and room for a notice of two
## lines, so the rows do not move when one comes or goes (_fit_notice).
func _size_texts() -> void:
	_heading.add_theme_font_size_override("font_size", roundi(_em() * 1.375))
	_fit_notice()
	for b: Button in [_reset_all, _keep, _yes, _undo, _close, _rename, _copy, _delete, _copy_code, _paste_code, _discard, _apply_button]:
		b.custom_minimum_size =Vector2(5.0, 2.25) * _em()
	_profiles.custom_minimum_size = Vector2(9.0, 2.25) * _em()
	_profile_name.custom_minimum_size = Vector2(8.0, 2.25) * _em()
	_search.custom_minimum_size = Vector2(15.0, 2.25) * _em()
	_fit_bar()


## Where the notice stands. On a wide screen it is in the bottom bar, between "Reset
## all" and Close, and the list has the line it would take (_bar_has_room). Else, and
## while a save has failed, it has a line of its own above the buttons.
## Either way there is room for a notice of two lines, so the rows do not move when
## one comes or goes, unless that would leave the list less than SHORT_ROWS rows (a
## phone held sideways): then the notice takes only its own lines, an empty notice
## line steps aside, and the rows move when one comes or goes.
func _fit_notice() -> void:
	if _status == null or _scroll == null:
		return
	if _place_notice(_bar_has_room()):
		_fit_notice.call_deferred()  # the new places have their sizes after this frame's layout
		return
	var gap := float(_scroll.get_parent().get_theme_constant("separation"))
	var two := 2 * _status.get_line_height() + _status.get_theme_constant("line_spacing")
	var row := 2.25 * _em()
	# The list's room if the notice kept none, and what two waiting lines take from
	# it: the same whichever way it is.
	var spare := _scroll.size.y
	var cost := float(two) + gap
	if _notice_in_bar:
		# In the bar the two lines cost the list only what they stand above the buttons.
		var plain := _between.custom_minimum_size.y
		spare += maxf(0.0, _bar.size.y - plain)
		cost = maxf(0.0, two - plain)
	elif _status_box.visible:
		spare += _status_box.size.y + gap
	var room := _scroll.size.y <= 0.0 or spare - cost >= SHORT_ROWS * row
	var keep: float = float(two) if room else 0.0
	if not is_equal_approx(_status.custom_minimum_size.y, keep):
		_status.custom_minimum_size.y = keep
	_status_box.visible = _notice_in_bar or room or _status.text != ""


## Whether the notice fits in the bottom bar with every button of it showing, the two
## of the "Reset all" question too. The buttons' own widths decide, not which of them
## show now, so the notice does not change places while the player works. It has to
## hold the question on one line, so a notice wraps there about as it would on a line
## of its own. While a save has failed, every notice has a second sentence under it,
## and the notice keeps its own line, as wide as the screen.
func _bar_has_room() -> bool:
	if _bar == null or _scroll.size.x <= 0.0 or save_failed:
		return false
	var gap := float(_bar.get_theme_constant("separation"))
	var before := maxf(_reset_all.get_combined_minimum_size().x,
			_keep.get_combined_minimum_size().x + gap + _yes.get_combined_minimum_size().x)
	var after := _undo.get_combined_minimum_size().x + gap + _close.get_combined_minimum_size().x
	# The bar and the notice each stand INSET from their sides; three gaps part the places.
	var between := _scroll.size.x - 4.0 * INSET - before - after - 3.0 * gap
	var question := _status.get_theme_font("font").get_string_size(
			tr(ASK_RESET_TEXT), HORIZONTAL_ALIGNMENT_LEFT, -1, _status.get_theme_font_size("font_size")).x
	return between >= maxf(NOTICE_IN_BAR * _em(), question + 1.0)


## Moves the notice into the bottom bar or back to its own line, and says whether it
## moved. In the bar it has the room between the buttons, and they keep their own
## height beside its two lines.
func _place_notice(in_bar: bool) -> bool:
	if in_bar == _notice_in_bar or _status_box == null:
		return false
	_notice_in_bar = in_bar
	_status_box.get_parent().remove_child(_status_box)
	if in_bar:
		_bar.add_child(_status_box)
		_bar.move_child(_status_box, _between.get_index() + 1)
	else:
		var column := _scroll.get_parent()
		column.add_child(_status_box)
		column.move_child(_status_box, _changes_bar.get_index())  # below the line, above the buttons
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if in_bar else VERTICAL_ALIGNMENT_TOP
	_between.size_flags_horizontal = Control.SIZE_FILL if in_bar else Control.SIZE_EXPAND_FILL
	for b: Button in [_reset_all, _keep, _yes, _undo, _close]:
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER if in_bar else Control.SIZE_FILL
	_fit_bar()
	return true


## Makes "Keep my keys" at least as wide as "Reset all", whatever the words, and
## keeps the room the question needs free before it comes, so the screen does not
## grow and move its buttons then (with the notice in the bar, the notice gives that
## room). The bar is always as high as the highest of the three, for a translation
## with a line break.
func _fit_bar() -> void:
	var all := _reset_all.get_combined_minimum_size().x
	_keep.custom_minimum_size.x = maxf(5.0 * _em(), all)
	var gap := _reset_all.get_parent_control().get_theme_constant("separation")
	var asked := _keep.get_combined_minimum_size().x + gap + _yes.get_combined_minimum_size().x
	_between.custom_minimum_size.x = 0.0 if _asking or _notice_in_bar else maxf(0.0, asked - all)
	_between.custom_minimum_size.y = 0.0
	for b: Button in [_reset_all, _keep, _yes]:
		_between.custom_minimum_size.y = maxf(_between.custom_minimum_size.y, b.get_combined_minimum_size().y)


func _fill_rows() -> void:
	if _rows == null:
		return
	var refocus := _focused_id()
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_buttons.clear()
	var last_group := ""
	var first := true
	var shown := visible_actions().filter(_found)
	var heads := {}  # context -> true once it has rows on the screen
	for action in shown:
		heads[KeybindActions.context_of(action)] = true
	var last_context := ""
	for action in shown:
		var row := KeybindActions.row_of(action)
		var group := String(row.get("group", ""))
		var ctx := String(row["context"])
		if heads.size() > 1 and ctx != last_context:
			last_context = ctx
			first = true  # each context starts its groups afresh
			var cl := Label.new()
			cl.name = "Context_" + ctx
			cl.set_meta("context", ctx)
			cl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			cl.text = tr(KeybindActions.context_label(ctx))
			cl.add_theme_font_size_override("font_size", roundi(_em() * 1.375))
			cl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			cl.custom_minimum_size.y = _em() * 2.75
			_rows.add_child(cl)
		if first or group != last_group:
			first = false
			last_group = group
			if group != "":
				var gl := Label.new()
				gl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				gl.text = tr(group)
				gl.add_theme_font_size_override("font_size", roundi(_em() * 1.125))
				gl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
				gl.custom_minimum_size.y = _em() * 2.25
				_rows.add_child(gl)
		_rows.add_child(_make_row(action, row))
	if show_axes:
		var from := _rows.get_child_count()
		_add_axes()
		_search_the_axes(from)
	if _search != null and _search.text != "" and not _rows.get_children().any(func(c: Node) -> bool: return (c as Control).visible):
		var none := Label.new()
		none.name = "NothingFound"
		none.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		none.text = tr("Nothing matches that search.")
		none.custom_minimum_size.y = 2.25 * _em()
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_rows.add_child(none)
	if refocus != "":
		_scroll.follow_focus = false  # the new rows have no place yet, so the list would jump to its top
		_focus_id(refocus)
		_scroll.follow_focus = true


## The focus id ("<action>/<slot>" or "<action>/reset") of the row button
## that holds the focus, or "".
func _focused_id() -> String:
	if not is_inside_tree():
		return ""
	var f := get_viewport().gui_get_focus_owner()
	if f == null or not _rows.is_ancestor_of(f) or not f.has_meta("focus_id"):
		return ""
	return String(f.get_meta("focus_id"))


## Focuses the rebuilt button with `id`; if that slot is gone, the row's
## first button.
func _focus_id(id: String) -> void:
	var action := id.left(id.rfind("/"))  # a name may hold a "/" itself
	var row := _row_line(action)
	if row == null:
		row = _row_line("axes/" + action)  # a line of the "Look and sticks" part
	if row == null:
		return
	var first: Control = null
	for c in row.find_children("*", "Control", true, false):  # buttons, and the axes' sliders
		if (c as Control).focus_mode != Control.FOCUS_NONE:
			if first == null:
				first = c
			if String(c.get_meta("focus_id", "")) == id:
				(c as Control).grab_focus()
				return
	if first != null:
		first.grab_focus()


func _row_line(action: String) -> HBoxContainer:
	for c in _rows.get_children():
		if c is HBoxContainer and c.get_meta("action", "") == action:
			return c
	return null


func _make_row(action: String, row: Dictionary) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.name = action.validate_node_name()
	line.set_meta("action", action)
	line.draw.connect(_draw_mark.bind(line, action))
	var name_label := Label.new()
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	name_label.text = _label_of(action)
	var locked := KeybindActions.is_locked(action)
	var changed := row_state(bindings, action) == "changed"
	match row_state(bindings, action):
		"changed":
			name_label.text += " *"
		"unbound":
			name_label.text = tr("%s (unbound)") % name_label.text
	if locked:
		name_label.text = tr("%s (locked)") % name_label.text
	var about := tr(String(row.get("description", ""))) if row.has("description") else ""
	if about != "":
		name_label.tooltip_text = about
		name_label.mouse_filter = Control.MOUSE_FILTER_PASS  # so the tooltip shows
	KeybindSpeech.name_it(name_label, name_label.text, about)
	name_label.custom_minimum_size.x = maxf(120.0, _em() * 7.5) if menu_style == Style.COMPACT else maxf(180.0, _em() * 11.25)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(name_label)

	var keys := HFlowContainer.new()  # long names go to a second line
	keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(keys)
	var smallest := Vector2(2.5, 2.25) * _em()
	var tokens: Array = bindings.get(action, [])
	var buttons: Array = []
	for slot in tokens.size():
		var b := Button.new()
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # label() did it
		b.text = binding_text(tokens[slot])
		b.theme_type_variation = KEY_TYPE
		b.custom_minimum_size = smallest
		b.tooltip_text = tr("Click to change it. Right-click to remove it, or press Delete, or %s on a pad.") % KeybindActions.label("joy:-:%d" % JOY_BUTTON_Y)
		if locked:
			b.tooltip_text = tr(KeybindStore.refusal_text(KeybindStore.Refusal.LOCKED))
			b.disabled = true
		if menu_style != Style.TEXT:
			_put_glyph(b, tokens[slot], smallest)
		var words := tr("%s, bound to %s") % [_label_of(action), binding_text(tokens[slot])]
		if locked:
			words = tr("%s, bound to %s, locked") % [_label_of(action), binding_text(tokens[slot])]
		elif changed:
			words = tr("%s, bound to %s, changed") % [_label_of(action), binding_text(tokens[slot])]
		KeybindSpeech.name_it(b, words, (about + " " + b.tooltip_text).strip_edges())
		b.set_meta("slot", slot)
		b.set_meta("focus_id", "%s/%d" % [action, slot])
		if not shows_binding(tokens[slot]):
			b.visible = false  # it keeps its place in _buttons, so the slots still count
			b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(begin_capture.bind(action, slot))
		b.gui_input.connect(_on_binding_gui_input.bind(action, slot))
		keys.add_child(b)
		buttons.append(b)
	if tokens.size() < KeybindActions.MAX_BINDINGS and not locked:
		var add := Button.new()
		add.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		add.text = tr(ADD_TEXT)
		add.custom_minimum_size = smallest
		add.tooltip_text = tr("Add a binding")
		KeybindSpeech.name_it(add, tr("Add a key or button for %s") % _label_of(action))
		add.set_meta("slot", tokens.size())
		add.set_meta("focus_id", "%s/%d" % [action, tokens.size()])
		add.pressed.connect(begin_capture.bind(action, tokens.size()))
		keys.add_child(add)
		buttons.append(add)
	_buttons[action] = buttons

	var reset := Button.new()
	reset.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	reset.text = tr("Reset")
	reset.disabled = row_state(bindings, action) == ""
	reset.modulate.a = 0.0 if reset.disabled else 1.0  # it keeps its room
	reset.focus_mode = Control.FOCUS_NONE if reset.disabled else Control.FOCUS_ALL
	reset.custom_minimum_size.y = smallest.y
	reset.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	KeybindSpeech.name_it(reset, tr("Reset %s") % _label_of(action))
	reset.set_meta("focus_id", "%s/reset" % action)
	reset.pressed.connect(reset_action.bind(action))
	var tail: Array = [reset]
	if KeybindActions.can_toggle(action):
		var mode := Button.new()
		mode.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var on := KeybindActions.is_toggle(action)
		mode.text = tr("Toggle") if on else tr("Hold")
		mode.tooltip_text = tr("Toggle: press once to start, press again to stop.") if on \
				else tr("Hold: keep the key down to keep it going.")
		KeybindSpeech.name_it(mode, tr("%s mode: %s") % [_label_of(action), mode.text], mode.tooltip_text)
		mode.custom_minimum_size.y = smallest.y
		mode.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mode.set_meta("focus_id", "%s/toggle" % action)
		mode.pressed.connect(_flip_mode.bind(action))
		line.add_child(mode)
		tail.push_front(mode)
	line.add_child(reset)
	for b: Button in buttons + tail:
		b.focus_entered.connect(_show_row.bind(line))
	# Left and right stay inside the row on every engine: Godot 4.8 looks for the nearest
	# button by place and can find one in another row.
	var reachable: Array = (buttons + tail).filter(func(b: Button) -> bool: return b.focus_mode != Control.FOCUS_NONE)
	_chain(reachable)
	if not reachable.is_empty():
		var ends: Array[Control] = [reachable[0], reachable[-1]]
		ends[0].focus_neighbor_left = ^"."
		ends[1].focus_neighbor_right = ^"."
	return line


## Whether the binding `token` shows on the screen. Always, unless device_filter is
## on, "Show every device" is off, the player is not on a touch screen and the
## token belongs to the other device (a pad button while the keyboard is in use,
## or the other way round).
func shows_binding(token: String) -> bool:
	if not device_filter or show_all_devices or KeybindDevices.is_touch():
		return true
	return KeybindActions.is_pad_token(token) == KeybindDevices.is_pad()


## Ticks or clears "Show every device" and shows the rows again.
func set_show_all_devices(on: bool) -> void:
	show_all_devices = on
	if _show_all_box != null:
		_show_all_box.set_pressed_no_signal(on)
	if _rows != null:
		_fill_rows()


## The Hold or Toggle button of `action`'s row, or null when the row has none
## (the action does not offer the choice, or is not on the screen).
func mode_button(action: String) -> Button:
	var line := _row_line(action) if _rows != null else null
	if line == null:
		return null
	for c in line.get_children():
		if c is Button and String(c.get_meta("focus_id", "")) == "%s/toggle" % action:
			return c
	return null


## Switches `action` between hold and toggle, saves the choice and keeps the
## focus on the button.
func _flip_mode(action: String) -> void:
	KeybindActions.set_toggle(action, not KeybindActions.is_toggle(action))
	if save_path != "":
		_modes_unsaved = true
		_save()
	_fill_rows()


## The control of the "Look and sticks" part with focus id `id`
## ("<axis>/invert", "<axis>/sensitivity", "deadzone_left/deadzone",
## "deadzone_left/outer", "deadzone_left/dot",
## "curve_left/curve", "curve_left/strength", the same for the right stick),
## or null when show_axes is off.
func axes_control(id: String) -> Control:
	var line := _row_line("axes/" + id.left(id.rfind("/"))) if _rows != null else null
	if line == null:
		return null
	for c in line.get_children():
		if c is Control and String(c.get_meta("focus_id", "")) == id:
			return c
	return null


## The "Look and sticks" part: invert and sensitivity for each axis of
## KeybindAxes, then a dead zone for each stick.
func _add_axes() -> void:
	var head := Label.new()
	head.name = "Axes"
	head.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	head.text = tr("Look and sticks")
	head.add_theme_font_size_override("font_size", roundi(_em() * 1.375))
	head.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	head.custom_minimum_size.y = _em() * 2.75
	_rows.add_child(head)
	if show_tiers:
		_add_view()
	var names := {
		"stick_x": tr("Look stick, left/right"),
		"stick_y": tr("Look stick, up/down"),
		"mouse_x": tr("Mouse, left/right"),
		"mouse_y": tr("Mouse, up/down"),
		"move_x": tr("Move stick, left/right"),
		"move_y": tr("Move stick, up/down"),
	}
	for axis: String in KeybindAxes.AXES:
		var moves := axis.begins_with("move_")
		var line := _axes_line(axis, names[axis])
		var invert := CheckBox.new()
		invert.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		invert.text = tr("Invert")
		invert.tooltip_text = tr("Flips this direction.")
		invert.button_pressed = KeybindAxes.is_inverted(axis)
		invert.set_meta("focus_id", "%s/invert" % axis)
		invert.toggled.connect(_set_inverted.bind(axis))
		line.add_child(invert)
		var shown := Label.new()
		shown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		line.add_child(_axes_slider("%s/sensitivity" % axis, KeybindAxes.sensitivity(axis),
				KeybindAxes.SENSITIVITY_MIN, KeybindAxes.SENSITIVITY_MAX,
				tr("How fast this moves. 1.0 is the game's own speed.") if moves \
						else tr("How fast this turns. 1.0 is the game's own speed."), shown,
				func(v: float) -> String: return tr("Speed %.1f") % v,
				func(v: float) -> void: KeybindAxes.set_sensitivity(axis, v)))
		line.add_child(shown)
	var sticks := [[KeybindAxes.Stick.LEFT, "left", tr("Left stick")], [KeybindAxes.Stick.RIGHT, "right", tr("Right stick")]]
	for s in sticks:
		var stick: KeybindAxes.Stick = s[0]
		var line := _axes_line("deadzone_" + s[1], s[2])
		var shown := Label.new()
		shown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		line.add_child(_axes_slider("deadzone_%s/deadzone" % s[1], KeybindAxes.deadzone(stick),
				0.0, KeybindAxes.DEADZONE_MAX,
				tr("How far the stick moves before the game reacts. Raise it if your stick drifts."), shown,
				func(v: float) -> String: return tr("Dead zone %d%%") % roundi(v * 100.0),
				func(v: float) -> void: KeybindAxes.set_deadzone(stick, v)))
		line.add_child(shown)
		var outer_shown := Label.new()
		outer_shown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		line.add_child(_axes_slider("deadzone_%s/outer" % s[1], KeybindAxes.outer_deadzone(stick),
				0.0, KeybindAxes.OUTER_MAX,
				tr("How close to the edge counts as a full push. Raise it if you never reach full speed."), outer_shown,
				func(v: float) -> String: return tr("Outer %d%%") % roundi(v * 100.0),
				func(v: float) -> void: KeybindAxes.set_outer_deadzone(stick, v)))
		line.add_child(outer_shown)
		var pad := KeybindPlayers.device_of(player)
		var dot := StickDot.new(stick, pad if pad >= 0 or player != 0 else 0, roundf(_em() * 1.75))
		dot.name = "Dot"
		dot.set_meta("focus_id", "deadzone_%s/dot" % s[1])
		dot.tooltip_text = tr("Your stick, live. A hollow dot means the push is still in the dead zone.")
		dot.set("accessibility_name", tr("%s, live position") % s[2])
		line.add_child(dot)
	_add_curve(KeybindAxes.Stick.LEFT, "left", tr("Left stick response"))
	_add_curve(KeybindAxes.Stick.RIGHT, "right", tr("Right stick response"))
	_add_look_feel()
	for t in [[KeybindAxes.Trigger.LEFT, "left", tr("Left trigger")], [KeybindAxes.Trigger.RIGHT, "right", tr("Right trigger")]]:
		var trigger: KeybindAxes.Trigger = t[0]
		var line := _axes_line("trigger_" + t[1], t[2])
		var point_shown := Label.new()
		point_shown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		line.add_child(_axes_slider("trigger_%s/point" % t[1], KeybindAxes.trigger_point(trigger),
				KeybindAxes.TRIGGER_POINT_MIN, KeybindAxes.TRIGGER_POINT_MAX,
				tr("How far you pull the trigger before it counts as a press. Lower it for a lighter pull."), point_shown,
				func(v: float) -> String: return tr("Press at %d%%") % roundi(v * 100.0),
				func(v: float) -> void: KeybindAxes.set_trigger_point(trigger, v)))
		line.add_child(point_shown)
		var dz_shown := Label.new()
		dz_shown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		line.add_child(_axes_slider("trigger_%s/deadzone" % t[1], KeybindAxes.trigger_deadzone(trigger),
				0.0, KeybindAxes.TRIGGER_DEADZONE_MAX,
				tr("How far the trigger moves before the game notices."), dz_shown,
				func(v: float) -> String: return tr("Dead zone %d%%") % roundi(v * 100.0),
				func(v: float) -> void: KeybindAxes.set_trigger_deadzone(trigger, v)))
		line.add_child(dz_shown)
	_add_layout()
	_gyro_shown = KeybindGyro.available()
	if _gyro_shown:
		_add_gyro()
	if not KeybindTouch.controls().is_empty():
		_add_touch_layout()
	_show_view()


## The "Turn boost" and "Scope speed" lines of "Look and sticks" (KeybindLookFeel).
func _add_look_feel() -> void:
	var line := _axes_line("turn_boost", tr("Turn boost"))
	var parts := [
		["turn_boost/boost", KeybindLookFeel.boost, 0.0, KeybindLookFeel.BOOST_MAX,
			tr("Turns faster while you hold the look stick all the way to the side. 0 is off."),
			func(v: float) -> String: return tr("Boost off") if v <= 0.0 else tr("Boost +%d%%") % roundi(v * 100.0),
			func(v: float) -> void: KeybindLookFeel.set_boost(v)],
		["turn_boost/ramp", KeybindLookFeel.ramp_time, 0.0, KeybindLookFeel.RAMP_MAX,
			tr("How long the boost takes to reach full speed."),
			func(v: float) -> String: return tr("Ramp %.2f s") % v,
			func(v: float) -> void: KeybindLookFeel.set_ramp_time(v)],
		["turn_boost/delay", KeybindLookFeel.delay, 0.0, KeybindLookFeel.DELAY_MAX,
			tr("How long you hold the stick all the way over before the boost starts."),
			func(v: float) -> String: return tr("Wait %.2f s") % v,
			func(v: float) -> void: KeybindLookFeel.set_delay(v)],
	]
	for p in parts:
		var shown := Label.new()
		shown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		line.add_child(_axes_slider(p[0], p[1], p[2], p[3], p[4], shown, p[5], p[6]))
		line.add_child(shown)
	var scope_line := _axes_line("scope", tr("Scope speed"))
	var scope_shown := Label.new()
	scope_shown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	scope_line.add_child(_axes_slider("scope/speed", KeybindLookFeel.scope,
			KeybindLookFeel.SCOPE_MIN, KeybindLookFeel.SCOPE_MAX,
			tr("How fast you look around while aiming down the sights, with the stick or the mouse. 1.0 is your normal speed."), scope_shown,
			func(v: float) -> String: return tr("Scope %.2fx") % v,
			func(v: float) -> void: KeybindLookFeel.set_scope(v)))
	scope_line.add_child(scope_shown)


## A stick's response curve line of "Look and sticks": the curve, and how
## strongly Exponential and Dynamic bend the push.
func _add_curve(stick: KeybindAxes.Stick, side: String, text: String) -> void:
	var line := _axes_line("curve_" + side, text)
	var pick := OptionButton.new()
	pick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for c: int in KeybindAxes.CurveKind.values():
		pick.add_item(tr(KeybindAxes.CURVE_NAMES[c]), c)
	pick.select(pick.get_item_index(KeybindAxes.curve(stick)))
	pick.tooltip_text = tr("How a push turns into speed. Exponential slows small pushes for fine aim. Dynamic eases in and out. Digital treats any push as a full one.")
	pick.set_meta("focus_id", "curve_%s/curve" % side)
	line.add_child(pick)
	var shown := Label.new()
	shown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var strength := _axes_slider("curve_%s/strength" % side, KeybindAxes.curve_strength(stick),
			0.0, 1.0, tr("How strong the curve is. Only Exponential and Dynamic use it."), shown,
			func(v: float) -> String: return tr("Strength %d%%") % roundi(v * 100.0),
			func(v: float) -> void: KeybindAxes.set_curve_strength(stick, v))
	strength.editable = KeybindAxes.curve(stick) in [KeybindAxes.CurveKind.EXPONENTIAL, KeybindAxes.CurveKind.DYNAMIC]
	line.add_child(strength)
	line.add_child(shown)
	pick.item_selected.connect(func(index: int) -> void:
		KeybindAxes.set_curve(stick, pick.get_item_id(index))
		strength.editable = KeybindAxes.curve(stick) in [KeybindAxes.CurveKind.EXPONENTIAL, KeybindAxes.CurveKind.DYNAMIC]
		_axes_changed())


## The "Pad layout" line of "Look and sticks": when the sticks trade places,
## and whether the triggers and the bumpers do (KeybindLayout).
func _add_layout() -> void:
	var line := _axes_line("layout", tr("Pad layout"))
	var sticks := OptionButton.new()
	sticks.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for c: int in KeybindLayout.Sticks.values():
		sticks.add_item(tr("Swap sticks: %s") % tr(KeybindLayout.STICK_NAMES[c]), c)
	sticks.select(sticks.get_item_index(KeybindLayout.stick_swap()))
	sticks.tooltip_text = tr("Swaps the left and right sticks and everything on them. While aiming: only while you aim.")
	sticks.set_meta("focus_id", "layout/sticks")
	sticks.item_selected.connect(func(index: int) -> void:
		KeybindLayout.set_stick_swap(sticks.get_item_id(index))
		_axes_changed())
	line.add_child(sticks)
	line = _axes_line("layout_buttons", tr("Swap buttons"))  # its own line, so a narrow window fits
	for f in [["triggers", tr("Swap triggers"), tr("Swaps the left and right triggers and everything on them.")],
			["bumpers", tr("Swap bumpers"), tr("Swaps the left and right bumpers and everything on them.")]]:
		var box := CheckBox.new()
		box.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		box.text = f[1]
		box.tooltip_text = f[2]
		box.button_pressed = KeybindLayout.triggers_swapped() if f[0] == "triggers" else KeybindLayout.bumpers_swapped()
		box.set_meta("focus_id", "layout_buttons/" + f[0])
		var which: String = f[0]
		box.toggled.connect(func(on: bool) -> void:
			if which == "triggers":
				KeybindLayout.set_swap_triggers(on)
			else:
				KeybindLayout.set_swap_bumpers(on)
			_axes_changed())
		line.add_child(box)


## The Controls view picker of "Look and sticks": Basic, Moderate or Advanced.
func _add_view() -> void:
	var line := _axes_line("tier", tr("Controls view"))
	var pick := OptionButton.new()
	pick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for t: int in KeybindTiers.Tier.values():
		pick.add_item(tr(KeybindTiers.NAMES[t]), t)
	pick.select(pick.get_item_index(KeybindTiers.tier()))
	pick.tooltip_text = tr("Basic has what most players need. Moderate adds speed, dead zones, rumble and gyro. Advanced shows everything.")
	pick.set_meta("focus_id", "tier/view")
	pick.item_selected.connect(func(i: int) -> void: _set_view(pick.get_item_id(i)))
	line.add_child(pick)


## Saves a new Controls view and shows its settings; the focus stays on the picker.
func _set_view(value: int) -> void:
	KeybindTiers.set_tier(value)
	if save_path != "":
		_view_unsaved = true
		_save()
	_fill_rows()
	view_changed.emit(KeybindTiers.tier())


## Shows the rows again after the view changed somewhere else (the Settings
## menu's own picker, or your code through KeybindTiers.set_tier()).
func refresh_view() -> void:
	if _rows != null:
		_fill_rows()


## Hides each setting of "Look and sticks" that the view leaves out, the words
## of its value with it, and a line with nothing left to show.
func _show_view() -> void:
	for line in _rows.get_children():
		if not String(line.get_meta("action", "")).begins_with("axes/"):
			continue
		var any := false
		var shown := true
		for i in range(1, line.get_child_count()):
			var c := line.get_child(i) as Control
			if c == null:
				continue
			if c.has_meta("focus_id"):
				shown = not show_tiers or KeybindTiers.shows(KeybindTiers.setting_of_control(String(c.get_meta("focus_id"))))
				any = any or shown
			c.visible = shown  # a value's words follow the slider before them
		line.visible = any


## The "Touch layout" row of "Look and sticks": Move opens a KeybindTouchEditor
## over the game, Reset puts every touch control back where the scene put it.
## Only while the game has on-screen touch controls.
func _add_touch_layout() -> void:
	var line := _axes_line("touch", tr("Touch layout"))
	var move := Button.new()
	move.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	move.text = tr("Move and resize")
	move.tooltip_text = tr("Drag the touch controls to where your thumbs rest, and make them bigger or smaller.")
	move.custom_minimum_size.y = 48.0
	move.set_meta("focus_id", "touch/move")
	move.pressed.connect(_open_touch_editor)
	line.add_child(move)
	var reset := Button.new()
	reset.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	reset.text = tr("Reset layout")
	reset.tooltip_text = tr("Puts all the touch controls back where they started.")
	reset.custom_minimum_size.y = 48.0
	reset.set_meta("focus_id", "touch/reset")
	reset.pressed.connect(_reset_touch_layout)
	line.add_child(reset)


## The layout editor while it is open, else null.
func touch_editor() -> KeybindTouchEditor:
	return _touch_editor if is_instance_valid(_touch_editor) else null


func _open_touch_editor() -> void:
	if touch_editor() != null or not is_inside_tree():
		return
	var layer := CanvasLayer.new()
	layer.layer = 128
	_touch_editor = KeybindTouchEditor.new()
	layer.add_child(_touch_editor)
	_touch_editor.closed.connect(func(saved: bool) -> void:
		layer.queue_free()
		_touch_editor = null
		if saved and save_path != "":
			_touch_unsaved = true
			_save()
		var text := tr("Touch layout kept.") if saved else tr("Touch layout unchanged.")
		_set_status(text)
		_say(text, true))
	get_tree().root.add_child(layer)


func _reset_touch_layout() -> void:
	KeybindTouch.reset_layout()
	if save_path != "":
		_touch_unsaved = true
		_save()
	var text := tr("Touch layout back to normal.")
	_set_status(text)
	_say(text, true)


## The gyro rows of "Look and sticks" (KeybindGyro): on or off, calibrate and
## the ratchet's mode, then invert and sensitivity for each direction. Only
## while a pad with motion sensors is connected (Godot 4.7 and later).
func _add_gyro() -> void:
	var line := _axes_line("gyro", tr("Gyro aim"))
	var on := CheckBox.new()
	on.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	on.text = tr("On")
	on.tooltip_text = tr("Aim by turning and tilting the pad.")
	on.button_pressed = KeybindGyro.enabled
	on.set_meta("focus_id", "gyro/enabled")
	on.toggled.connect(func(pressed: bool) -> void:
		KeybindGyro.enabled = pressed
		_gyro_changed())
	line.add_child(on)
	var calibrate := Button.new()
	calibrate.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	calibrate.text = tr("Finish") if KeybindGyro.is_calibrating(KeybindGyro.sensor_device()) else tr("Calibrate")
	calibrate.tooltip_text = tr("Put the pad down and leave it still for a moment. This stops your aim from drifting.")
	calibrate.set_meta("focus_id", "gyro/calibrate")
	calibrate.pressed.connect(_calibrate_gyro.bind(calibrate))
	line.add_child(calibrate)
	var mode := OptionButton.new()
	mode.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mode.add_item(tr("Hold to pause"), KeybindGyro.Ratchet.HOLD_TO_PAUSE)
	mode.add_item(tr("Hold to aim"), KeybindGyro.Ratchet.HOLD_TO_AIM)
	mode.select(mode.get_item_index(KeybindGyro.ratchet))
	mode.tooltip_text = tr("What holding the gyro button does.")
	mode.set_meta("focus_id", "gyro/ratchet")
	mode.item_selected.connect(func(index: int) -> void:
		KeybindGyro.ratchet = mode.get_item_id(index) as KeybindGyro.Ratchet
		_gyro_changed())
	line.add_child(mode)
	var feel := _axes_line("gyro_feel", tr("Gyro feel"))
	var space := OptionButton.new()
	space.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	space.add_item(tr("Player space"), KeybindGyro.Space.PLAYER)
	space.add_item(tr("Turn (local yaw)"), KeybindGyro.Space.LOCAL_YAW)
	space.add_item(tr("Steer (local roll)"), KeybindGyro.Space.LOCAL_ROLL)
	space.add_item(tr("World space"), KeybindGyro.Space.WORLD)
	space.select(space.get_item_index(KeybindGyro.space))
	space.tooltip_text = tr("Which way you turn the pad to aim left and right. Player space works however you hold it.")
	space.set_meta("focus_id", "gyro_feel/space")
	space.item_selected.connect(func(index: int) -> void:
		KeybindGyro.space = space.get_item_id(index) as KeybindGyro.Space
		_gyro_changed())
	feel.add_child(space)
	var steady := Label.new()
	steady.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	feel.add_child(_axes_slider("gyro_feel/deadband", KeybindGyro.deadband, 0.0, KeybindGyro.DEADBAND_MAX,
			tr("Smooths out shaky hands. Anything slower than this fades away."), steady,
			func(v: float) -> String: return tr("Steady off") if v <= 0.0 else tr("Steady %.1f°/s") % v,
			func(v: float) -> void:
				KeybindGyro.set_deadband(v)
				_gyro_unsaved = true))
	feel.add_child(steady)
	var sides := [["gyro_x", tr("Gyro, left/right")], ["gyro_y", tr("Gyro, up/down")]]
	for s in sides:
		var id: String = s[0]
		var row := _axes_line(id, s[1])
		var invert := CheckBox.new()
		invert.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		invert.text = tr("Invert")
		invert.tooltip_text = tr("Flips this direction.")
		invert.button_pressed = KeybindGyro.invert_x if id == "gyro_x" else KeybindGyro.invert_y
		invert.set_meta("focus_id", "%s/invert" % id)
		invert.toggled.connect(func(pressed: bool) -> void:
			if id == "gyro_x":
				KeybindGyro.invert_x = pressed
			else:
				KeybindGyro.invert_y = pressed
			_gyro_changed())
		row.add_child(invert)
		var shown := Label.new()
		shown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var slider := _axes_slider("%s/sensitivity" % id,
				KeybindGyro.sensitivity_x if id == "gyro_x" else KeybindGyro.sensitivity_y,
				KeybindGyro.SENSITIVITY_MIN, KeybindGyro.SENSITIVITY_MAX,
				tr("How fast this turns. 1.0 is the game's own speed."), shown,
				func(v: float) -> String: return tr("Speed %.1f") % v,
				func(v: float) -> void:
					if id == "gyro_x":
						KeybindGyro.set_sensitivity_x(v)
					else:
						KeybindGyro.set_sensitivity_y(v)
					_gyro_unsaved = true)
		row.add_child(slider)
		row.add_child(shown)


## Starts calibrating the pad with sensors, or finishes it on the second press.
func _calibrate_gyro(button: Button) -> void:
	var device := KeybindGyro.sensor_device()
	var text := ""
	if device < 0:
		text = tr("Your gamepad has no motion sensors, or none is connected.")
	elif KeybindGyro.is_calibrating(device):
		KeybindGyro.finish_calibration(device)
		button.text = tr("Calibrate")
		text = tr("Gyro calibrated.")
		_gyro_changed()
	elif KeybindGyro.start_calibration(device):
		button.text = tr("Finish")
		text = tr("Put the pad down, leave it still, then press Finish.")
	_set_status(text)
	_say(text, true)


## Saves a new choice of KeybindGyro; the screen keeps its rows and focus.
func _gyro_changed() -> void:
	if save_path != "":
		_gyro_unsaved = true
		_save()


## A pad came or went: the gyro rows follow whether one with sensors is there.
func _on_pad_connected(_device: int, _connected: bool) -> void:
	if show_axes and _rows != null and _capture_action == "" and KeybindGyro.available() != _gyro_shown:
		_fill_rows.call_deferred()


func _axes_line(id: String, text: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.name = ("axes_" + id).validate_node_name()
	line.set_meta("action", "axes/" + id)
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.custom_minimum_size.x = maxf(120.0, _em() * 7.5) if menu_style == Style.COMPACT else maxf(180.0, _em() * 11.25)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(label)
	_rows.add_child(line)
	return line


## A slider for one value of KeybindAxes; `shown` tells its value in words.
func _axes_slider(id: String, value: float, low: float, high: float, tip: String,
		shown: Label, words: Callable, use: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = value
	slider.tooltip_text = tip
	slider.focus_mode = Control.FOCUS_ALL
	slider.custom_minimum_size = Vector2(maxf(100.0, _em() * 7.5), _em() * 2.25)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.set_meta("focus_id", id)
	shown.text = words.call(value)
	slider.value_changed.connect(func(v: float) -> void:
		use.call(v)
		shown.text = words.call(v)
		_axes_changed())
	return slider


func _set_inverted(on: bool, axis: String) -> void:
	KeybindAxes.set_inverted(axis, on)
	_axes_changed()


## Saves a new choice of KeybindAxes; the screen keeps its rows and focus.
func _axes_changed() -> void:
	if save_path != "":
		_axes_unsaved = true
		_save()


## Scrolls to the whole row, not only to the button in it that took the focus.
func _show_row(line: HBoxContainer) -> void:
	if _scroll.follow_focus:
		_scroll.ensure_control_visible(line)


## The ground of a row the last notice speaks of: the Theme's, or a light wash
## of its text colour.
func _draw_mark(line: HBoxContainer, action: String) -> void:
	if not _marked.has(action):
		return
	var box: StyleBox
	if has_theme_stylebox("mark", ROW_TYPE):
		box = get_theme_stylebox("mark", ROW_TYPE)
	else:
		var wash := StyleBoxFlat.new()
		wash.bg_color = Color(get_theme_color("font_color", "Label"), 0.12)
		box = wash
	line.draw_style_box(box, Rect2(Vector2.ZERO, line.size).grow_individual(INSET, 2, INSET, 2))


func _on_binding_gui_input(event: InputEvent, action: String, slot: int) -> void:
	if _capture_action != "":
		return
	if is_remove_event(event):
		remove_binding(action, slot)
		get_viewport().set_input_as_handled()


## Whether `event` asks to remove the binding it lands on: a right-click, a
## Delete or Backspace press, or the pad's top face button (Y, Triangle).
static func is_remove_event(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).button_index == JOY_BUTTON_Y
	if event is InputEventKey:
		var k := event as InputEventKey
		var code: int = k.physical_keycode if k.physical_keycode != 0 else k.keycode
		return code == KEY_DELETE or code == KEY_BACKSPACE
	return false


## Puts the theme of menu_style on (if the screen has none of yours) and draws
## the rows again.
func _apply_style() -> void:
	var want: Theme = STYLE_THEMES.get(menu_style)
	if _style_theme != null and theme == _style_theme:
		theme = null
	_style_theme = null
	if want != null and theme == null:
		theme = want
		_style_theme = want
	if _rows != null and _capture_action == "":
		_fill_rows()


func _on_device_changed(_kind: KeybindDevices.Kind, _family: KeybindActions.PadStyle) -> void:
	if (menu_style != Style.TEXT or device_filter) and _rows != null and _capture_action == "":
		_fill_rows.call_deferred()


## Swaps the words on binding button `b` for the glyph of `token`; the words go
## to the start of the tooltip, so a screen reader and a hover still name the key.
func _put_glyph(b: Button, token: String, smallest: Vector2) -> void:
	b.tooltip_text = "%s. %s" % [b.text, b.tooltip_text]
	b.text = ""
	var p := KeybindPrompt.new()
	p.token = token
	p.glyph_size = 24 if menu_style == Style.COMPACT else clampi(roundi(_em() * 2.0), 24, 64)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(p)
	var pad := Vector2(0.75, 0.5) * _em()
	b.custom_minimum_size = smallest.max(p.get_combined_minimum_size() + pad)
