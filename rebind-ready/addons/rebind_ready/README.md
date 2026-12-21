# Rebind Ready

Keyboard, mouse and gamepad rebinding for Godot 4: a table of actions, a
careful save file with the last good save beside it, the conflict rules players
expect, and a small ready-made Controls screen that a gamepad alone can drive.

- Godot 4.5 and later; tested on 4.5, 4.6, 4.7 and 4.8. Written in GDScript;
  a C# project calls it too (see [From C#](#from-c)).
- Keys, mouse buttons, gamepad buttons, sticks and triggers.
- Apache License 2.0. See `LICENSE` and `NOTICE`.

What is in it:

- [Button prompts](#button-prompts): a drawn glyph for each binding, for the
  keyboard and mouse or an Xbox, PlayStation, Switch, Steam Deck or generic pad,
  that follows the device in hand. The Controls screen can show them on its keys.
- [The device in use](#the-device-in-use): the device the player used last, and
  a signal when it changes.
- [Local multiplayer](#local-multiplayer): up to four players on one machine,
  each with a pad, keys, a save file and a Controls screen of their own.
- [Map my buttons](#map-my-buttons): a guided setup that asks for each action
  in turn and saves the result as a profile the player names.
- [When a key is taken](#when-a-key-is-taken): four rules for a key that another
  action holds: move it, swap, refuse or share.
- [Hold or toggle](#hold-or-toggle): the player picks, per action, whether a
  key must be held down or works as a switch, and the game asks one function.
- [Invert and sensitivity](#invert-and-sensitivity): invert and speed for the
  look stick and the mouse, and a dead zone per stick, on the Controls screen,
  with read helpers for your camera and movement code.
- [Menu styles](#menu-styles): four looks for the Controls screen (words,
  keycaps, compact and a light paper look), switched by one property.
- [The save file](#the-save-file): a careful writer with the last good save
  beside it, and plain words for the player when something went wrong.
- [Translation](#translation): every word on the screen goes through `tr()`, and
  a template with every text comes with it.
- [Network-ready input](#network-ready-input): what a player presses on one tick
  as a message of a few bytes, for your game's own netcode to send.
- [Prompts inside text](#prompts-inside-text): `[action=jump]` in a
  RichTextLabel shows the player's key and follows a rebind.
- [Share codes](#share-codes): a player's keys as one line of text to pass on,
  with a check that catches typos.
- [Apply or discard](#apply-or-discard): the Controls screen can hold changes
  until the player presses Apply.
- [Panic reset](#panic-reset): a launch option or a held combo at start puts the
  default controls back for a player who locked themselves out.
- [Settings menu](#settings-menu): Video, Audio, Accessibility and Controls in
  tabs, saved in the same file as the keys; keep only the tabs you want.
- [Accessibility](#accessibility): how the kit meets XAG 107 and the Game
  Accessibility Guidelines, line by line.
- [From C#](#from-c): a typed C# door to the kit, with examples for the
  actions, the save file, the screens and the signals.

## Install

Copy `addons/rebind_ready/` into your project's `addons/` folder. The classes
register through `class_name`, so enabling the plugin in Project Settings is
optional.

## Use

At startup, describe your actions, install them, then load and apply the
player's saved bindings:

```gdscript
var key_notice := ""

func _ready() -> void:
	var err := KeybindActions.configure([
		{"name": "move_left", "defaults": ["key:-:%d" % KEY_A, "key:-:%d" % KEY_LEFT], "group": "Movement"},
		{"name": "move_right", "defaults": ["key:-:%d" % KEY_D, "key:-:%d" % KEY_RIGHT], "group": "Movement"},
		{"name": "jump", "defaults": ["key:-:%d" % KEY_SPACE, "joy:-:%d" % JOY_BUTTON_A], "group": "Actions"},
		{"name": "fire", "defaults": ["mouse:-:%d" % MOUSE_BUTTON_LEFT], "group": "Actions"},
	])
	if err != OK:
		return  # the table was refused; the Output panel says which rows clash
	KeybindActions.install()
	var loaded := KeybindStore.load()
	KeybindStore.apply(loaded["bindings"])
	KeybindActions.read_toggles(loaded["settings"])
	KeybindAxes.read_settings(loaded["settings"])
	key_notice = "\n".join(loaded["warnings"])
```

The `read_toggles` line brings back the player's hold or toggle choices (see
[Hold or toggle](#hold-or-toggle)), and the `KeybindAxes` line their invert,
speed and dead zones (see [Invert and sensitivity](#invert-and-sensitivity)).

When something is different with the player's keys, `key_notice` says so in plain
words. The Controls screen shows the same lines by itself, and `load()` returns
them at each start until a player could read them. A game that shows them in
another place, for example on its title screen, calls
`KeybindStore.take_notice()` when it does, and they are not said again.

A table is taken whole or not at all. Two actions that share a key are the usual
reason for a refusal; the error names the key and both actions.

Already set your actions up in Project Settings > Input Map? Read them in
instead of writing the table by hand:

```gdscript
	var err := KeybindActions.configure(KeybindActions.from_input_map(["move_left", "move_right", "jump", "fire"]))
```

An action with more than four events keeps the first four, with a warning that
names the rest.

Then show the Controls screen wherever your menu needs it:

```gdscript
var controls := KeybindControls.new()
controls.theme = preload("res://addons/rebind_ready/keycaps_theme.tres")
controls.closed.connect(controls.queue_free)
$UI.add_child(controls)
```

Freeing the screen when it closes is fine, also when its last change could not be
saved yet (see "The save file").

The `theme` line is optional. Leave it out when your project has a Theme of its
own. On Godot's default theme the keys are hard to tell from the panel.

The screen works in a paused game, so it can sit in your pause menu as it is:
with `get_tree().paused = true` it still takes clicks, waits for the new key,
counts down and saves. It does this by setting its own `process_mode` to
`PROCESS_MODE_ALWAYS` when it is made; a `process_mode` you set yourself, in code
or in a scene, stays. `KeybindPrompt` does the same, so prompts on a pause menu
still follow the device in hand. The node that opens and closes your pause menu
must run while paused too (the demo sets its own `process_mode` to `ALWAYS`).

Click a binding, then press the new key, mouse button, gamepad button, stick
or trigger. Esc asks first: "Use Esc for Jump?" Enter binds Esc, Esc again
cancels, and any other key is bound as usual (`esc_asks = false` makes Esc
cancel at once). When the screen waits for nothing, Esc closes it as Close
does, whatever key Pause is on, so a player always has a way out
(`esc_closes = false` turns that off; inside the Settings menu, the menu
closes). Close works while the screen waits, and after six
seconds it stops waiting by itself, with the seconds left on the screen.
The pad's Back button (View, Share, Minus) cancels too, so a player with only a
pad can back out of a wait. `KeybindActions.capture_abort` is that list, as
tokens: set it to the inputs that should cancel in your game, or to `[]`. An
input in it cannot be bound from the screen.

A row's `"slot_kinds"` says what each slot takes: `"any"` (the default),
`"keys"` (keys and mouse buttons), `"pad"` (pad buttons, sticks and triggers) or
`"analog"` (a stick or trigger only). `"slot_kinds": ["keys", "pad"]` keeps the
first slot for the keyboard and the second for the pad. A press of another kind
is refused, out loud, and the screen keeps waiting ("Y doesn't fit this slot of
Jump: it only takes keys and mouse buttons."). The filter is for the screen's
waits; `KeybindStore.rebind()` from your own code is not filtered.

A row with `"required": true` is an action a player must always keep, such as
pause or your menu's confirm. The default table marks pause. The screen will not
remove or move a required action's last input on the device in use: a pad
player cannot take Start from pause, and a keyboard player cannot remove Esc
from it ("Pause menu would have no button left on the gamepad, so it stays as
it was."). The player can still bind another input to it first. Set the
screen's `guard` to `KeybindControls.Guard.OFF` to allow it. A screen of your
own asks `KeybindActions.required_left_without(bindings, pad)` before it saves.

A row with `"locked": true` shows its keys and never lets them change: the
screen draws its keys greyed out with no "+" and says "locked" with them,
`KeybindStore.rebind()` refuses it and refuses to take one of its keys from it
(`Refusal.LOCKED`), and a save file, a share code or a preset cannot move them.
"Map my buttons" skips it. Use it for a key your game needs fixed, such as a
debug console, while the player still sees it on the list.

A row's `"description"` is one sentence about the action. The screen shows it as
the row's tooltip, and a screen reader says it with each of the row's keys. A
screen reader also hears "changed" with a key that differs from the defaults,
where a sighted player sees the row's `*`.
Right-click a binding, or focus it and press Delete or the pad's top face button
(Y, Triangle), to remove it. "+" adds one. Every change is live at once and
saved to `user://keybinds.cfg`.

With a gamepad connected, the screen focuses its first binding when it is
shown. Without one, the first Tab, arrow, Space, Enter, d-pad or stick push does
that. This push presses nothing on the screen, and your game gets it too. If your
game plays on while the screen is visible, set `auto_focus` to false: the screen
then leaves every key and pad push to the game until you call `focus_first()` or
the player clicks one of its buttons.

From then on the focus stays on the binding you change, so a player can do all of
it from the pad or the keyboard. The bottom face button (A, Cross) presses the
button with the focus, unless your project gave `ui_accept` a pad button. Pad
buttons are named for an Xbox pad by default; set `KeybindActions.pad_style` (or
use `guess_pad_style(device)`) for PlayStation names such as Cross and R2, or
Switch names such as B and ZR. A Nintendo pad gets the Switch names and glyphs:
`guess_pad_style(device)` and `KeybindDevices.family` both read it as `SWITCH`.
`STEAM_DECK` follows the print on a Steam Deck: A and B, L1 and R2, View and Menu.
`GENERIC` is for a pad nobody knows: it names a button by where it sits, such as
Bottom Button or Right Trigger, never by a letter the pad may not have.

A stick or d-pad that is held moves on: one step at once, the next after 0.4 seconds,
then ten a second. It ends at the first and the last row, and a new push goes on to
the buttons below. Only a push that began on the screen does this, so your own menus
stay as they are.

"Reset all" asks first. "Keep my keys" has the focus and covers the place of the
button you pressed, in every language, so a double click or a double push keeps
them. "Yes, reset all" does nothing in the first half second. Esc or the pad's
right face button (B, Circle) keeps the keys too.

The screen shows your `label` and `group` texts and its own sentences through
`tr()`, so a translation whose key is the English text is used. See
[Translation](#translation).

Without `configure()`, the kit uses a generic table of fifteen actions (move,
jump, interact, attack, crouch, zoom, quick save and load, pause, full screen,
and a developer-only debug overlay). The demo uses it.

## Contexts

Every action belongs to a context: `"gameplay"`, `"menu"`, or a name of your own
such as `"vehicle"`. A row without a `context` plays in gameplay. Inside one
context a key belongs to one action; across contexts one key may serve several, so
Space can jump in the game and confirm in the menu.

```gdscript
{"name": "confirm", "label": "Confirm", "context": "menu", "defaults": ["key:-:32"]},
{"name": "honk", "label": "Honk", "context": "vehicle", "defaults": ["key:-:72"]},
```

`from_input_map()` sorts the actions by itself: an action whose name starts with
`ui_` goes to the menu, the rest to gameplay. Pass a context to put them all in
one: `from_input_map(names, "", "vehicle")`. There is nothing else to set up.

The `"global"` context shares with every other one: its keys are taken in the
game, in the menu and in your own contexts, so a key moves to or from a global
action whatever the context of the other.

Conflicts are checked per context: a key moves, swaps or is refused only between
actions that share a context, under every `conflict_rule`, and Reset takes keys
back only inside its own context. A table whose actions share a key inside one
context is refused, as before.

With more than one context, the Controls screen groups its rows by context, in
the order of your table, under a heading for each ("Gameplay", "Menu",
"Everywhere", or the name of your own context with a capital). With one context
it shows no heading.

`KeybindActions.set_context_enabled("vehicle", false)` lets go of a context's keys
while your game does not need them, so the actions stay but hold no event. The
player's keys are kept: a save writes them, a change while it is off waits, and
`set_context_enabled("vehicle", true)` puts them back.

## When a key is taken

When the player picks a key that another action holds, the screen's
`conflict_rule` decides what happens. Set it in the Inspector or in code:

```gdscript
$Controls.conflict_rule = KeybindStore.ConflictRule.SWAP
```

- `MOVE` (the default): the key moves, and the other action loses it ("E moved
  from Interact to Jump.").
- `SWAP`: the other action gets the key it replaces ("Jump and Interact swapped
  E and Space."). Into an empty slot there is nothing to give back, so the key
  moves.
- `REFUSE`: nothing changes, and the screen says why ("E is already used for
  Interact.").
- `ALLOW_BOTH`: both actions keep the key ("E now works for Jump and
  Interact."), and the file loads it for both.

A reserved key is refused under every rule. The screen copies its rule to
`KeybindStore.conflict_rule`, which `load()` reads: under the other rules a key
two actions share in the file stays with the first of them in the table. Without
the screen, pass the rule to `KeybindStore.rebind(bindings, action, slot, token,
rule)`; it returns the action that held the key as `"holder"`, and when it says
no (`"ok"` false) it says why in `"reason"`, a `KeybindStore.Refusal`:
`RESERVED`, `FULL` (the action holds `MAX_BINDINGS` keys) or `TAKEN` (the rule is
`REFUSE`). `KeybindStore.refusal_text(reason)` gives a sentence to show, ready
for `tr()`:

```gdscript
var got := KeybindStore.rebind(keys, "jump", 0, token, KeybindStore.ConflictRule.REFUSE)
if not got["ok"]:
	$Message.text = tr(KeybindStore.refusal_text(got["reason"]))
```

`KeybindStore.actions_using(bindings, token)` lists every action that holds a
key, in every context, for a check of your own before a rebind.

## Profiles and presets

A player can keep more than one set of keys. Each set is a profile with a name,
and every profile lives in the one save file. Settings are shared by every
profile. A new file has one profile, `Default`.

The Controls screen lists the profiles above the actions, with a name field and
Rename, Copy and Delete:

- Pick a profile in the list, and its keys are live at once and saved.
- Copy makes a copy of the profile in use, named "Default copy" and so on, and
  the copy is then the one in use.
- Type a name and press Rename to rename the profile in use.
- Delete takes out the profile in use, and the first other one in the list
  takes its place. The
  last profile cannot be deleted.
- The list ends with the presets ("New from preset: Left hand"). Picking one
  starts a new profile with its keys, named after the preset.

Six presets ship with the addon:

- `Default`: the keys of your own action table.
- `Left hand`: every key on the left half of the keyboard, for a player who
  plays with one hand. The arrows' actions move to WASD, and an action whose
  keys sit on the right gets a free key on the left: Q, R, F, G, T, Z, X, V, B,
  1 to 5 or Tab.
- `Right hand`: the mirror. WASD's actions move to the arrows, and the free
  keys come from the right: Right Ctrl, Right Shift, Enter, Delete, End, Page
  Down, Insert, Home, Page Up, `/`, `.`, `;`, `'` and the numpad digits.

- `Left-hand pad`: every pad button on the left half of the pad, for a player
  who holds it in one hand. The face buttons move to the d-pad (A to down, B to
  right, X to left, Y to up), the right bumper, trigger, stick and click to the
  left ones, and Start to Back. An action whose new button is taken gets a free
  one on the left: the d-pad, the left bumper, the left trigger, the left
  stick's click or Back.
- `Right-hand pad`: the mirror, onto the face buttons, the right bumper,
  trigger, stick and click, and Start.
- `Southpaw`: the two sticks and their clicks trade places in every binding.

Both one-hand presets keep every gamepad binding and give up the mouse buttons.
A preset never takes a reserved key: it picks a free one instead, and
`preset(name, warnings)` says so. The three pad presets keep every key and
mouse button; an action left with no free button on its half is named in
`warnings` too. Add presets of your own in
`KeybindActions.presets`, as the keys that differ from your defaults; one with a
shipped name takes that preset's place:

```gdscript
KeybindActions.presets = {"Speedrun": {"jump": ["key:-:4194309"]}}
```

Without the screen, use `KeybindStore.profile_names()`, `active_profile()`,
`switch_profile(bindings, name)`, `copy_profile(bindings, from, to)` (from a
profile or a preset), `rename_profile(bindings, old, new)` and
`delete_profile(bindings, name)`. A switch and a delete return the keys to
apply in `"bindings"`. A blank name gives `ERR_INVALID_PARAMETER`, a name in use
`ERR_ALREADY_EXISTS`, a name nobody has `ERR_DOES_NOT_EXIST`, and deleting the
last profile `ERR_LOCKED`. Set `show_profiles` to false to hide the picker; with
`save_path` "" it stays hidden.

Each change of the profile in use (a switch, a delete of the one in use, a new
profile put in use, the one in use renamed) sends
`KeybindStore.events().profile_changed(name, bindings)`, with the keys now in
use, from the Controls screen and from these calls alike. A quick switch on a
key of your own, outside the screen, with a note on screen:

```gdscript
func _ready() -> void:
	KeybindStore.events().profile_changed.connect(_on_profile)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("next_profile"):
		var names := KeybindStore.profile_names()
		var next := names[(names.find(KeybindStore.active_profile()) + 1) % names.size()]
		KeybindStore.switch_profile(KeybindStore.from_input_map(), next)

func _on_profile(name: String, bindings: Dictionary) -> void:
	KeybindStore.apply(bindings)
	$Toast.text = tr("Controls: %s") % name
```

### Pad models

A profile can belong to a pad's model, so an arcade stick, a one-hand
controller or a pad held a special way gets its own keys back by itself. The
model is the pad's SDL GUID (`Input.get_joy_guid`): every pad of the same make
and model has the same one. `KeybindPadModels.link(model, profile)` ties a
profile to a model, and the save file keeps the link in its settings, under
`pad_model/`. Call `watch()` once at startup: when a pad of a tied model
connects, the keys in use go under their own profile, the tied profile is put
in use and applied, and `switched(profile, device)` is sent on `events()`.
"Map my buttons" ties the profile it saves to the pad the player mapped it
with (`tie_to_pad_model`, on by default).

```gdscript
var loaded := KeybindStore.load()
KeybindPadModels.read_settings(loaded["settings"])
KeybindPadModels.watch()
KeybindPadModels.events().switched.connect(func(profile: String, _device: int) -> void:
	show_toast("Keys for this controller: %s" % profile))
```

Without `watch()`, `follow(bindings, device)` switches for one pad and returns
the keys to apply. A tied profile that was deleted is not followed
(`ERR_DOES_NOT_EXIST`); `unlink(model)` takes a link away.

Each pad family can also have its own defaults for Reset. Set
`KeybindPadModels.family_defaults` to the pad keys of the actions a family
changes. Reset one and Reset all then put back the action table's keyboard and
mouse keys and the family's pad keys, for the family of the pad in use
(`KeybindDevices.family`). An action that holds one of those buttons by default
gives it up. The panic reset keeps the table's own defaults, which reach the
menus.

```gdscript
KeybindPadModels.family_defaults = {
	KeybindActions.PadStyle.SWITCH: {"jump": ["joy:-:%d" % JOY_BUTTON_B]}}
```

## Map my buttons

`KeybindWizard` is a guided setup for a player who would rather be asked than
hunt through a list. It walks the actions one at a time: the movement actions
first, then aim (the camera), then the rest in table order. Your game picks the
groups that come first in `first_groups`.

- Each step names the action and what it has now, and waits for one input. In
  the pad run (`device = Device.PAD`) that is a button, a stick or a trigger; in
  the keys run (`Device.KEYS`) a key or a mouse button. An input of the other
  kind is refused with a word.
- The input replaces the action's first binding of that kind, and the next
  step starts. A stick or button just bound counts again only once it is let go,
  so one push maps one step.
- Skip keeps the step's keys. Back goes back one step and takes its change
  away. Cancel ends the run and changes nothing.
- Every pad button binds while a step waits, so the pad's Start (or Esc) opens
  a few choices: go on, use Start (or Esc, on a keys step) for this action, skip,
  back or cancel. On a keys step a second Esc leaves Map my buttons, changing
  nothing; the pad's back button goes back to the step.
- An input another action holds asks first: swap (that action takes this one's
  old binding) or pick another.
- After the last step a summary lists every change, the swaps included. Revert
  changes nothing. Keep asks a name for a new profile, with one offered ("My
  pad"), so a pad player can just press Done. The name can be typed on an
  on-screen keyboard with the pad, or on a keyboard.
- A name a profile already has asks before that profile is replaced.
- The map is saved as that profile, put in use and applied. The keys in use
  before stay under their own profile. With `save_path` "" it is only applied.
- In the pad run the profile is tied to the model of the pad that mapped it,
  so it comes back when that model connects (see Pad models). Set
  `tie_to_pad_model` to false to leave it untied.

Every screen after the first answers the pad's confirm and back buttons, the
Nintendo swap included, and the buttons have the names the prompts picker
gives them.

```gdscript
func _on_map_my_buttons_pressed() -> void:
	var wizard := KeybindWizard.new()
	wizard.device = KeybindWizard.Device.PAD if KeybindDevices.is_pad() else KeybindWizard.Device.KEYS
	wizard.finished.connect(func(_saved: bool) -> void: wizard.queue_free())
	add_child(wizard)
	wizard.start(KeybindStore.load()["bindings"])
```

`finished(saved)` says whether the map was kept. Your own screen can drive a
run with `skip()`, `back()`, `cancel()`, `swap()`, `pick_again()`, `keep()`,
`revert()`, `set_profile_name(text)`, `confirm_name()`, `replace()` and
`rename()`, and read `phase`, `action()`, `prompt_text()` and `changes()`.
Without the wizard, `KeybindStore.save_as_profile(in_use, keys, name, path,
replace)` saves keys as a new profile in use.

### First-run setup

`KeybindFirstRun` is one screen for the first start of your game, before the
first menu. It offers the four choices a player most often needs before
playing, so nobody has to find them in a menu they may not be able to use yet.

- **Preset:** keep the keys, or any preset (Default, the one-hand and pad
  presets, Southpaw, your game's own).
- **Button prompts:** Auto, Xbox, PlayStation, Switch or Generic.
- **Text size:** 75% to 200%, shown on the screen at once.
- **Map my buttons next:** Done then opens `KeybindWizard`.

Done applies the choices and saves them with the keys. Skip, or the pad's back
button, changes nothing. Either way the save file remembers that the screen was
shown, so `show_once()` shows it one time only. `open()` shows it again from
your own menu.

```gdscript
func _ready() -> void:
	var setup := KeybindFirstRun.show_once(self)
	if setup != null:
		setup.finished.connect(func(_map_buttons: bool) -> void: _show_title_menu())
```

`finished(map_buttons)` says whether Map my buttons opens next. With
`open_wizard` off your own code opens it. Your own screen can make the choices
with `pick_preset(name)`, `pick_prompt_style(style)`, `pick_text_scale(value)`,
`set_map_buttons(on)`, `done()` and `skip()`.

## Hold or toggle

Some players find it hard or tiring to keep a key down. For an action the
player holds, such as crouch, aim or sprint, the Controls screen offers a choice
on its row:

- **Hold**: the action works while the key is down. This is the default.
- **Toggle**: one press starts it, the next press stops it.

The button sits before Reset and says which one is in use; its tooltip explains
it. A press switches it, saves the choice and keeps the focus there, so a pad
alone can do it.

In your game, ask `KeybindActions.is_active(action)` instead of
`Input.is_action_pressed(action)` for these actions. It gives the same answer in
Hold, and in Toggle it stays true from one press to the next:

```gdscript
func _physics_process(_delta: float) -> void:
	crouching = KeybindActions.is_active("crouch")
```

Call it in `_process` or `_physics_process` while the action matters; it reads
the presses as they come. Asking twice in one frame is fine.

Which rows offer the choice:

- Every `HELD` row offers it, unless it says `"can_toggle": false`. The default
  table keeps the four move actions as Hold only, because a walk that keeps going
  surprises more than it helps.
- A `PRESSED` row offers it only with `"can_toggle": true`.
- `"toggle": true` makes Toggle the default for a row; it needs the row to offer
  the choice.

The choices are saved in the settings part of the file as `toggle/<action>`, and
are shared by every profile. Load them with `read_toggles(loaded["settings"])`
after `load()`; `toggle_settings()` gives the values to write when you save
without the screen.

A toggled action is let go when its context is switched off, and when the player
changes it back to Hold. Call `KeybindActions.release_toggles()` at a death, a
cut scene or a level change, so the player does not come back still crouched.
Pass an action name to let go of that one only.

### Press modes

One button can do two jobs: a tap opens a door and a long press picks its lock,
or a tap side-steps and a double tap rolls. `KeybindPress` follows each press
of an action you declare and says which kind it was. The player sets the timing
once for all of them on the Settings menu's Accessibility tab.

- **Tap**: pressed and let go before the hold time.
- **Long press**: held for the hold time, once per press.
- **Double tap**: a second press within the double tap window of the first.
- **Release**: the press is let go, whatever came before.

A hold never leaks a tap: when an action answers to a long press, a press held
past the hold time is a long press and nothing else. When it answers to a double
tap, a single tap waits until the double tap window is over, so the first tap of
a double tap never fires.

```gdscript
func _ready() -> void:
	KeybindPress.declare(&"use", [KeybindPress.TAP, KeybindPress.LONG])
	KeybindPress.declare(&"craft", [KeybindPress.LONG], true)  # a menu hold
	KeybindPress.read_settings(KeybindStore.load()["settings"])


func _process(_delta: float) -> void:
	if KeybindPress.happened(&"use", KeybindPress.TAP):
		open_the_door()
	if KeybindPress.happened(&"use", KeybindPress.LONG):
		pick_the_lock()
	craft_ring.value = KeybindPress.hold_progress(&"craft")
```

Ask every frame you read the action; asking twice in one frame gives the same
answer. Call `KeybindPress.forget()` when a menu opens, so a press that began
before it fires nothing.

The player's choices, saved as `press/...` in the settings:

- **Hold time**: how long a long press takes, from 200 ms to 2 seconds (500 ms at first).
- **Double tap window**: how soon the second press must come, from 150 ms to 1 second (300 ms at first).
- **Fast menu holds**: a hold you declared as a menu hold (crafting, buying) needs only 0.1 seconds.
- **Long presses and double taps**: off, an action with that one job does it on a plain press, for a player who cannot hold or double tap.

An action with two jobs (a tap and a long press) keeps its timing with them off,
so give its second job an action of its own too, which the player can bind to
another button. The four rows show on the Moderate view, and only once you have
declared an action. Motor assists Some turns on fast menu holds, and Full also
turns long presses and double taps off.

### Turbo

A player who cannot press fast can still fire, attack or scroll again and
again. You offer the actions turbo may reach with `KeybindTurbo.offer(action)`;
an action you never offer, or take back with `forbid(action)`, fires once per
press, so a competitive action stays fair. The player picks a mode for each
offered action, and one rate for all of them, on the Settings menu's
Accessibility tab.

- **Off**: one press, one fire, as a plain press does.
- **While held**: fires on the press, then again at the rate while the button is held.
- **Auto**: one press starts it firing at the rate, and the next press stops it.

```gdscript
func _ready() -> void:
	KeybindTurbo.offer(&"fire")
	KeybindTurbo.read_settings(KeybindStore.load()["settings"])


func _process(_delta: float) -> void:
	if KeybindTurbo.fired(&"fire"):
		shoot()
```

Ask `fired(action)` every frame you read the action, in place of
`is_action_just_pressed`. The rate goes from 2 to 30 presses a second (10 at
first). Call `KeybindTurbo.forget()` when a menu opens, which also stops Auto.
The choices are saved as `turbo/...` in the settings; a mode for an action you
no longer offer is left out. The rows show on the Moderate view, and only once
you have offered an action before the menu opens.

## Invert and sensitivity

Some players look up by pushing the stick down, some need the camera slower or
faster, and a worn stick drifts on its own. `KeybindAxes` keeps those choices:

- Invert and a speed for four axes: the look stick left and right (`stick_x`)
  and up and down (`stick_y`), and the mouse left and right (`mouse_x`) and up
  and down (`mouse_y`). Speed goes from 0.1 to 5.0; 1.0 is your game's own speed.
- The same for the move stick, left and right (`move_x`) and up and down
  (`move_y`), so every stick axis can be inverted on its own. Above 1.0 a part
  push reaches full speed sooner; below it the character moves slower.
- A dead zone for each stick, from 0 to 0.9 (0.2 at first). It is round, and a
  push just past it starts at zero, so the stick does not jump.
- An outer dead zone for each stick, from 0 (at first) to 0.5: the part of the
  stick's far edge that already reads as full tilt. A worn stick that no longer
  reaches its edge gets full speed back, and a thumb with little travel reaches
  it sooner.
- A response curve for each stick, after its dead zones: Linear (at first)
  keeps the push as it is, Exponential slows small pushes for fine aim, Dynamic
  eases in and out, and Digital turns any push past the dead zone into a full
  one. A strength from 0 to 1 (0.5 at first) sets how far Exponential and
  Dynamic bend the push. Every curve keeps the way the stick points.
- An actuation point for each trigger, from 5% to 95% of its travel (half at
  first): an action bound to the trigger fires once it is pulled that far, so
  weak or shaky fingers fire with a light pull and a pad with trigger stops
  still fires. It goes on the InputMap at once (the action's deadzone); an
  action on both triggers fires at the lower point. And a dead zone for each
  trigger, 0 to 0.5, for a game that reads the pull itself with
  `KeybindAxes.trigger_value(trigger, device)`.

Set `show_axes` to true and the Controls screen shows them below the actions,
under the heading "Look and sticks": an Invert box and a speed slider on each
axis, a dead zone and an outer dead zone slider for each stick, and a
response curve with its strength for each stick. A pad moves a slider with left and
right. A change is live at once and saved. Beside each stick's dead-zone sliders a
small circle shows that stick live: a dot for where it is pushed, a shaded middle
for the dead zone and a ring for the outer dead zone. The dot is hollow while the
push is inside the dead zone, so a player with a drifting stick raises the slider
until the dot stays hollow at rest.

The addon does not move your camera; your code reads the choices through these
helpers:

```gdscript
func _process(delta: float) -> void:
	var look := KeybindAxes.look_from_stick()  # dead zone, invert and speed done
	camera.rotation.y -= look.x * turn_speed * delta
	camera.rotation.x -= look.y * turn_speed * delta
	var move := KeybindAxes.move_from_stick()  # the other stick: dead zone, invert and speed

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var turn := KeybindAxes.look_from_mouse(event.relative)
		camera.rotation.y -= turn.x * mouse_speed
		camera.rotation.x -= turn.y * mouse_speed
```

- `look_from_stick(device = 0)` reads the look stick, the right one unless you
  set `look_stick = KeybindAxes.Stick.LEFT`. `move_from_stick(device = 0)` reads
  the other one with its dead zone, invert and speed. `action_vector()` keeps
  only the dead zone: invert and speed reach a game that reads the stick.
- `look_from_mouse(relative)` takes a mouse motion's `relative`.
- `look_from_actions(left, right, up, down)` looks from four actions (keys, or a
  stick you bound to actions) with the look stick's dead zone and the player's
  stick invert and speed. A missing action counts as not held.
- `action_vector(neg_x, pos_x, neg_y, pos_y, stick)` is `Input.get_vector()`
  with the player's dead zone, for a game that moves through actions.
- `apply(axis, value)` shapes one number, and `apply_deadzone(raw, stick)` one
  raw push, for a game that reads the sticks its own way.

The choices are saved in the settings part of the file under `axes/`, shared by
every profile. Load them with `KeybindAxes.read_settings(loaded["settings"])`
after `load()`; `KeybindAxes.settings()` gives the values to write when you save
without the screen. A value of the wrong type in a file edited by hand is left
out, and a number out of range is held to it. "Reset all" takes back keys only;
call `KeybindAxes.reset()` to take the axes back too.

### Turn boost and scope speed

`KeybindLookFeel` sits on top of `KeybindAxes` for a game that turns a camera
with the look stick. The turn boost adds turn speed while the stick is held all
the way to the side: past 0.9 after its dead zone. It waits `delay` seconds
there, then grows over `ramp_time` seconds until the turn is 1 + `boost` times
as fast. Letting the stick back, or pushing it to the other side, starts the
wait again. Only the left and right turn gets it, never up and down. The boost
is off by default.

The scope speed scales the look of the stick and the mouse while your game's
scope is up. Your game says when, with `KeybindLookFeel.scoped`; the boost is
off then, so it never throws a careful aim.

```gdscript
func _process(delta: float) -> void:
	KeybindLookFeel.scoped = Input.is_action_pressed(&"aim")
	var look := KeybindLookFeel.look_from_stick(delta) * TURN_SPEED * delta
	rotation.y -= look.x
```

Call `look_from_stick(delta)` once a frame: it counts how long the stick has
been at full tilt. `look_from_mouse(relative)` takes a mouse motion. The
Controls screen shows a "Turn boost" line (Advanced view) and a "Scope speed"
line (Moderate view) in "Look and sticks". The choices are saved under
`look_feel/`; load them with `KeybindLookFeel.read_settings(loaded["settings"])`.

### Pad layout

`KeybindLayout` lets a player trade the two sticks, the two triggers or the two
bumpers without rebinding anything. The trade happens in the live InputMap: the
bindings, the save file and the Controls screen keep the buttons as the player
set them, and the button prompts show the button that now fires each action. A capture made while a trade is on binds the
button the player pressed, so it works at once.

- "Swap sticks": Off, Always, or While aiming. Always trades the two sticks'
  directions and their clicks, and the look stick follows, so a game that
  reads `look_from_stick()` turns with the other stick too. While aiming trades
  only the directions, and only while the aim action (`aim_action`, `aim` at
  first) is held: call `KeybindLayout.update()` once a frame, or
  `set_aiming(on)` from your own aim code.
- "Swap triggers" trades the left and right trigger.
- "Swap bumpers" trades the left and right shoulder button.

An action held through a trade that moves its button is let go, and every
other held action stays held. The Controls screen shows the three choices under
"Pad layout" and "Swap buttons" when `show_axes` is on. They are saved under `layout/` in the
settings part of the file; load them with
`KeybindLayout.read_settings(loaded["settings"])` after `load()`, as the demo does.

## Gyro aim

On Godot 4.7 or later, a pad with motion sensors can aim by turning it. The
Controls screen shows a Gyro aim row under the axes when `show_axes` is on and
such a pad is connected: an On box, Calibrate, and the ratchet choice, then an
Invert box and a speed slider for left and right and for up and down, and a
Gyro feel row with the space and the steady slider. Without
sensors the gyro rows stay hidden, and they appear or go when a pad joins or
leaves.

```gdscript
func _ready() -> void:
	var loaded := KeybindStore.load()
	KeybindGyro.read_settings(loaded["settings"])

func _process(delta: float) -> void:
	var turn := KeybindGyro.aim() * delta  # radians this frame
	camera_yaw += turn.x
	camera_pitch += turn.y
```

- `aim(device = 0)` reads the gyroscope of pad `device` and gives the turn in
  radians a second, with the player's speed, invert and ratchet applied. It is
  zero while gyro aim is off or that pad has no sensors. `sensor_device()`
  gives the first pad with sensors, or -1. `aim_from_rate(rate, ratchet_held)`
  shapes a rate you read yourself.
- Speed goes from 0.1 to 5.0 per direction; at 1.0 the aim turns as far as the
  pad turns.
- The ratchet is the action `gyro_ratchet` (`ratchet_action`); add it to your
  Input Map and bind a button. `HOLD_TO_PAUSE` (the default) stops the aim
  while it is held, so the player can set the pad straight again.
  `HOLD_TO_AIM` aims only while it is held.
- Calibrate asks the player to set the pad down and keep it still, then press
  Finish. Each pad's calibration is kept by its GUID and put back when the pad
  is used again; `start_calibration(device)` and `finish_calibration(device)`
  do the same without the screen.
- The space says which turn of the pad aims left and right. Player space (the
  default) reads the turn around up, from the pad's gravity, so the aim works
  the same with the pad flat or held upright, and tipping the pad never turns
  the aim. Turn (local yaw) turns with the pad's own up axis, Steer (local roll) aims by rolling the pad like a wheel, and World
  space reads both turn and tilt against gravity. Without gravity from the pad,
  Player and World space read as local yaw. Set it with `KeybindGyro.space`;
  `turn_in_space(rate, gravity)` gives the turn and tilt for your own reading.
- The steady slider is a deadband for a shaking hand, from off to 10 degrees a
  second. A turn slower than it fades toward zero, so a shake stops and slow
  aim still moves; a faster turn passes whole. Set it with `set_deadband()`.
- `KeybindGyro.available()` tells whether a connected pad can do it, and
  `supported()` whether the engine can at all.

The choices and the calibrations are saved in the settings part of the file
under `gyro/`, beside the axes. `KeybindGyro.settings()` gives the values to write when you save
without the screen. A value of the wrong type in a file edited by hand is left
out, and a number out of range is held to it.

On a Steam Deck under Steam Input, the game sees a virtual Xbox pad, and that
pad has no motion sensors, so the gyro rows stay hidden. There the player sets
up gyro aim in Steam Input itself, which turns it into stick or mouse movement
that the axes settings already read. Xbox pads have no motion sensors either.

## The device in use

`KeybindDevices` is the one place that knows the device the player used last:
the keyboard and mouse, or a pad. It is not an autoload; its state is static.
Feed it events with `KeybindDevices.feed(event)` from your own `_input`.

```gdscript
func _ready() -> void:
	KeybindDevices.events().changed.connect(_on_device_changed)

func _input(event: InputEvent) -> void:
	KeybindDevices.feed(event)

func _on_device_changed(kind: KeybindDevices.Kind, family: KeybindActions.PadStyle) -> void:
	$Hint.text = "Press A" if kind == KeybindDevices.Kind.PAD else "Press Enter"
```

It sends `changed(kind, family)` on `KeybindDevices.events()` only when the
device or the pad family changes, not on every key. `kind` is
`Kind.KEYBOARD_MOUSE`, `Kind.PAD` or `Kind.TOUCH` (a finger on the screen; the
mouse clicks Godot makes from a touch do not take it back to the keyboard);
`family` is a `PadStyle`. A stick inside the
deadzone (0.25) does not count, nor does a mouse that moves less than four pixels
in one event; set `deadzone` and `mouse_slop` to change that. It tells Nintendo,
PlayStation and Xbox pads apart by name, and by the maker in the GUID when the
name says nothing. `use(kind, family)` sets it by hand, for a setting such as
"Show PlayStation buttons". It never changes `KeybindActions.pad_style` by
itself; copy `KeybindDevices.shown_family()` there when the names should follow
the pad. That is `family`, unless the player picked a prompt style (see
Prompt style).

It knows a Steam Deck by its name, by the Deck's own pad in the GUID, or by
SteamOS (`steam_deck` is true when the `SteamDeck` variable is set); there the
Steam virtual pad is a Deck too. The Steam Controller of 2026 has the Deck's
buttons and reads as a Deck, by its ids; the first Steam Controller keeps Xbox
names. A pad that is plugged in but that Godot does
not know reads as `GENERIC`.

On a Steam Deck the trackpads and the touch screen move the mouse while the
player holds the pad. So with `deck_safe` on, mouse motion and clicks do not
take the prompts from the pad; a key on the Deck's own keyboard or a plugged-in
keyboard still does. `deck_safe` starts as `steam_deck`; set it yourself to
change that.

### A live view while you build

`KeybindLiveView` lists what every action is doing right now: its name, its
inputs, whether it is held, and a strip of its last second, so a tap of one
frame is easy to see. Its first line names the device, the pad's family and the
contexts that are on.

```gdscript
var view := KeybindLiveView.new()
view.only = ["jump", "fire"]   # empty shows every action
add_child(view)
```

It reads and never takes input. In a release build it frees itself, so it can
stay in your scene; `debug_only = false` keeps it for a test tool of your own.
Call `rebuild()` after `KeybindActions.configure()`. In the demo, F3 shows it.

### One device on the Controls screen

With `device_filter = true`, the Controls screen shows only the bindings of the
device in use: the pad's buttons while a pad is in use, keys and mouse buttons
otherwise. The rows follow `KeybindDevices` as the player switches. A "Show
every device" box above the list brings every binding back; the screen does not
save it. On a touch screen every binding shows. A hidden binding keeps its
slot, so the add button still adds after it, and the focus never lands on it.
`shows_binding(token)` says whether one shows, and
`set_show_all_devices(on)` ticks the box from your code.

## Local multiplayer

`KeybindPlayers` seats up to four players on one machine
(`KeybindPlayers.MAX_PLAYERS`; set `max_players` for fewer). It is static, like
`KeybindDevices`. A player joins with a pad or with the keyboard and mouse:

```gdscript
func _ready() -> void:
	KeybindPlayers.events().joined.connect(_on_joined)
	KeybindPlayers.events().pad_lost.connect(_on_pad_lost)

func _unhandled_input(event: InputEvent) -> void:
	KeybindPlayers.join_from(event)  # a press on a new pad or the keyboard joins

func _physics_process(_delta: float) -> void:
	for p in KeybindPlayers.players():
		var move := KeybindPlayers.vector(p, "move_left", "move_right", "move_up", "move_down")
		if KeybindPlayers.is_just_pressed(p, "jump"):
			_jump(p)
```

A pad that joins gets the next free seat and keeps its device number. The same
pad joining again keeps its player. When no seat is left, `join()` answers -1.
`join(device, player)` gives a pad to a player you name. One player has the
keyboard and mouse (`join_keyboard()`, `keyboard_player()`); that player can
pick up a pad as well. `leave(player)` frees the seat and the player's actions.

Each player gets an action `p2_jump` for player 2's `jump`
(`action_for(player, action)`) for every action in the table. Its pad keys answer
only that player's pad, and its keys and mouse buttons only the keyboard player.
Read them with `is_pressed`, `is_just_pressed`, `strength` and `vector`.

Each player has keys and a save file of their own: `path_for(2)` is
`user://keybinds_p2.cfg` beside `user://keybinds.cfg`. Their profiles live in
that file too. A player who joins gets the keys in their file;
`bindings_of(player)` and `apply(player, bindings)` read and change them.
Player 1 is the plain game: their keys are the plain actions, in
`first_path`, as with one player.

A pad that is unplugged keeps its player and its number:
`events().pad_lost(player)` tells the game, and `pad_back(player)` when a pad of
that number comes back. If it comes back with another number, call
`join(device, player)`.

A "reconnect your controller" prompt, with the pad taken back by whatever number
it comes back with:

```gdscript
var waiting := -1  # the player whose pad was lost, -1 for none

func _ready() -> void:
	KeybindPlayers.events().pad_lost.connect(func(p: int) -> void:
		waiting = p
		get_tree().paused = true
		$Reconnect.text = "Player %d: reconnect your controller" % p
		$Reconnect.show())
	KeybindPlayers.events().pad_back.connect(func(p: int) -> void:
		if p == waiting:
			_resume())

func _input(event: InputEvent) -> void:
	# A pad that came back with a new number, or another pad picked up instead.
	if waiting > 0 and (event is InputEventJoypadButton and event.pressed) \
			and KeybindPlayers.player_of(event.device) < 0:
		KeybindPlayers.join(event.device, waiting)
		_resume()

func _resume() -> void:
	waiting = -1
	$Reconnect.hide()
	get_tree().paused = false
```

Give the node that runs this `process_mode = PROCESS_MODE_ALWAYS` so it still
hears the pad while the game is paused.

Several devices for one player. With one player you need nothing: the plain
actions answer every pad and the keyboard and mouse at once, so a player can put
the pad down and pick up the mouse. With seats, the keyboard player can hold a
pad as well: give both to the same player.

```gdscript
var p := KeybindPlayers.join_keyboard()  # the keyboard and mouse
KeybindPlayers.join(pad_device, p)       # and this pad, for the same player
```

That player's actions then answer the keyboard, the mouse and that pad. A
player has one pad at a time: `join` with a second pad moves them to it.

Give each player a Controls screen of their own with `player`:

```gdscript
var screen := KeybindControls.new()
screen.player = 2  # saves to KeybindPlayers.path_for(2)
add_child(screen)
```

The heading then reads "Controls: Player 2". A player's screen saves to that
player's file and takes only that player's pad, and the keys only when the
player has the keyboard. It changes that player's actions, never the plain ones.

Hold or toggle, stick settings and which contexts are on are shared by all
players. After `KeybindActions.install`, `configure` or `set_context_enabled`,
call `KeybindPlayers.refresh()` so the players' actions follow.

## Touch controls

`KeybindTouch` (a `Control`) is an on-screen button or stick for a phone, a
tablet or a touch-screen PC. Put one in your HUD, give it an action and size it
like any Control. It presses the same actions as the keys, so the rest of your
game does not change:

```gdscript
func _ready() -> void:
	var jump := KeybindTouch.new()
	jump.id = "jump_button"
	jump.action = "jump"
	jump.size = Vector2(120, 120)
	$HUD.add_child(jump)

	var stick := KeybindTouch.new()
	stick.id = "move_stick"
	stick.mode = KeybindTouch.Mode.STICK
	stick.left_action = "move_left"
	stick.right_action = "move_right"
	stick.up_action = "move_up"
	stick.down_action = "move_down"
	stick.size = Vector2(200, 200)
	$HUD.add_child(stick)
```

A button holds its action while a finger is on it and lets go when that finger
lifts, even off the button. A stick presses its four direction actions with a
strength from 0 to 1, so `Input.get_vector()` reads it like a pad's stick. A
push past the rim reads 1, and `deadzone` (0.2) is the stick's own round dead
zone. Each control follows the finger that pressed it, so two thumbs work two
controls at once. `text` names a button; left empty, it shows the action's
label from your table.

`shown` is `AUTO`, `ALWAYS` or `NEVER`. `AUTO` shows the controls on a touch
screen and hides them while a pad is in use. A hidden control takes no touch.

A finger on the screen makes `KeybindDevices.kind` `TOUCH`. Every
`KeybindPrompt` then shows the on-screen control for its action: a round button
with its words, or the stick with an arrow the way to push it. An
action no control presses shows its key, as before. On a Steam Deck with
`deck_safe` on, a touch does not take the prompts from the pad.

### The touch profile

The player's own touch layout is static, like the stick settings:

- `set_shown(KeybindTouch.Shown.ALWAYS)` overrides every control's `shown`;
  `set_shown(-1)` hands the choice back to the scene.
- `set_opacity(0.5)` makes them more see-through (0.1 to 1, 0.75 to start).
- `set_size_scale(1.5)` makes them bigger (0.5 to 2).
- `set_action("jump_button", "attack")` makes a button press another action.
  A stick's directions are parts 1 to 4: `set_action("move_stick", "walk_left", 1)`.
  An action not in the Input Map is refused. `""` gives the scene's action back.

Keep the profile in the settings part of the save file, under `touch/`:

```gdscript
KeybindStore.write_settings(KeybindTouch.settings())  # after a change
KeybindTouch.read_settings(KeybindStore.load()["settings"])  # at start
```

A value of the wrong type in a file edited by hand is left out, a number out of
range is held to it, and an action the game does not have is left out.

### Moving and resizing the controls

The player can put each control where their thumbs sit and make it bigger or
smaller. The layout is part of the touch profile, so it saves with it:

- `set_place("jump_button", Vector2(0.85, 0.7))` moves a control. The point is
  its middle, from 0 to 1 across its parent Control (or the screen), so a new
  screen size keeps the place. `place_of(id)` reads it back, or (-1, -1) while
  the control sits where its scene put it.
- `set_control_size("jump_button", 1.4)` makes one control bigger, on top of
  `set_size_scale()`, from 0.5 to 2. `control_size(id)` reads it back.
- `reset_layout()` puts every control back where the scene put it, at its own
  size, and sets the size scale back to 1. Opacity, when they show and their
  actions stay.

A control always keeps 24 pixels from every edge of its area, so the system's
edge swipes stay free. The save file holds `touch/at_<id>` and
`touch/size_<id>`; a place or size of the wrong type in a file edited by hand
is left out, and one out of range is held to it.

`KeybindTouchEditor` is the screen for it. Add it over your game and the player
drags a control to move it, drags its corner handle or pinches to resize it,
then picks Done, Reset layout or Cancel. While it is open the controls press
nothing. Done keeps the layout (and writes it to `save_path`, when you set
one); Cancel and the Back key put it back as it was. `closed(saved)` fires
either way, and the editor frees itself.

```gdscript
var editor := KeybindTouchEditor.new()
editor.save_path = "user://controls.cfg"
$UI.add_child(editor)
```

With `show_axes` on, the Controls screen has a Touch layout line under the axes
when the game has touch controls: Move and resize opens the editor, and Reset
layout puts the controls back.
Both save to the screen's `save_path` when it has one.

## Network-ready input

`KeybindIntents` turns what one player presses on one tick into a message of a
few bytes, for your game's own netcode to send. Rebind Ready ships no
networking: it makes the message, reads it back, and can press it into `Input`
at the other end.

```gdscript
# The sender, on each physics tick:
var intent := KeybindIntents.capture(tick, my_id)
send_to_host(KeybindIntents.encode(intent))  # your own netcode

# The receiver:
var got := KeybindIntents.decode(bytes)  # null when the bytes are bad
if got and got.is_pressed("jump"):
	jump()
```

- A message holds the tick, a player id from 0 to 255, one bit per action and
  one byte of strength for each stick or trigger that is pushed. With the
  default table an idle player is 10 bytes.
- The actions go in the order of your table. An action whose default keys hold
  a stick or trigger is sent with its strength; the rest are one bit.
- Every message carries a layout id, a hash of that order, so a message from a
  build with another table is refused, not misread. Bytes that are cut short,
  too long or broken are refused too: `decode()` gives null.
- `capture()` reads the actions the way the game does: hold or toggle counts,
  and an action whose context is off is not sent. A player seated in
  `KeybindPlayers` is read from their own actions: `capture(tick, 2)`.
- `play(intent)` presses and lets go of the plain actions to match, with their
  strength, so the rest of your code reads `Input` as before. `play(intent, 2)`
  drives the actions of seated player 2.
- `is_just_pressed(action, before)` and `is_just_released(action, before)`
  compare two ticks. `same_input(other)` ignores the tick, for a game that sends
  only changes.
- Ticks are 32 bits and wrap; `newer(a, b)` says whether tick `a` comes after
  tick `b`, also across the wrap.
- `pack(intents)` puts the last few ticks in one packet, so one lost packet
  loses no input; `unpack(bytes)` gives them back, oldest first, or `[]` when a
  byte is wrong.

To send fewer actions, name them:
`KeybindIntents.setup(["jump", "move_left", "move_right"], ["move_left", "move_right"])`.
The second list is the actions sent with a strength. An unknown action, a name
given twice, or a strength action not in the first list is refused, and the
layout before stays. `setup()` goes back to the whole table. Both ends must use
the same layout.

## Button prompts

`KeybindPrompt` (a `Control`) draws the glyph of a binding for the device the
player uses: a keycap with the key's name, the mouse with its button lit, a face
button, a stick, a trigger or shoulder button, or the d-pad. It draws with lines
and the theme font, so it needs no image files. Kenney's pictures come along as
an option (see "Kenney's prompt pictures").

```gdscript
var prompt := KeybindPrompt.new()
prompt.action = "jump"
prompt.glyph_size = 32
$Hint.add_child(prompt)
```

With `action` set, it shows the action's first pad binding while a pad is in use
and its first keyboard or mouse binding otherwise, and it changes when
`KeybindDevices` says the device changed. It feeds `KeybindDevices` itself. Set
`token` to show one binding whatever the device.

- Xbox face buttons have their letters in their colours: A green, B red, X blue
  and Y yellow.
- PlayStation face buttons are the cross, circle, square and triangle.
- Switch face buttons go by place: the bottom one is B, the right one A.
- Steam Deck face buttons have the Deck's letters, A B X Y, in one colour.
- A generic pad shows its four face buttons as a diamond with the one to press
  filled in.
- Triggers and shoulder buttons are named for the pad: RT, R2 or ZR; LB, L1 or L.
  A Steam Deck has L2, R2, L1 and R1; a generic pad has L and R.
- Start, Back and the other buttons are pills with the pad's own name for them.

The pad family is `KeybindDevices.family`, so the glyphs follow the pad in hand
even while `KeybindActions.pad_style` keeps the words on Xbox names.

`glyph_size` sets the height, from 24 to 64 px; the text in a glyph stays at 10 px
or more. `tone` is `AUTO`, `LIGHT` or `DARK`; `AUTO` draws light glyphs on a theme
with dark Label text and dark glyphs on one with light text. Every glyph has text
at 4.5:1 contrast or more and an outline at 3:1 against its backdrop, in both
tones.

On the Controls screen, `menu_style = KeybindControls.Style.KEYCAPS` draws a glyph
on every binding button. The words move to the start of the tooltip, so a hover
still names the key. While the screen waits for a new key, the button shows the
words again. The default style, `TEXT`, keeps the words and your Theme.

### Prompt style

The player picks whose buttons the prompts show: Auto (the pad in hand, the
default), Xbox, PlayStation, Switch or Generic. A picked style holds on any pad,
for a pad that reads wrong or a player who knows another layout better. The
Settings menu has it as the Button prompts row of the Accessibility tab; your
own menu calls `KeybindSettings.set_prompt_style(KeybindSettings.PromptStyle.SWITCH)`.
It puts the family in `KeybindActions.pad_style` at once, redraws every prompt
and is saved with the other settings (`menu/controls/prompts`).
`KeybindDevices.shown_family()` gives the family the prompts show now; set
`pad_style` from it in your device-changed handler. A Steam Deck keeps its own
names under Auto.

```gdscript
func _on_device_changed(_kind: KeybindDevices.Kind, _family: KeybindActions.PadStyle) -> void:
	KeybindActions.pad_style = KeybindDevices.shown_family()
```

### Confirm and back (the Nintendo swap)

On a Switch the right face button confirms and the bottom one goes back; on
Xbox and PlayStation pads it is the other way round. The player picks: the
Settings menu has a Swap confirm and back row in the Accessibility tab, and your
own menu calls `KeybindSettings.set_swap_confirm(true)`. Off is the default:
the bottom button (A, Cross) presses and the right one (B, Circle) goes back.
On, the Controls screen and the Settings menu press with the right button and
say no with the bottom one at once. It is saved with the other settings
(`menu/controls/swap_confirm`). Your own menus ask
`KeybindSettings.confirm_button()`, `back_button()` or `is_pad_back(event)`:

```gdscript
func _unhandled_input(event: InputEvent) -> void:
	if KeybindSettings.is_pad_back(event):
		close_my_menu()
```

It changes only which button presses and which goes back in menus. The
player's game bindings stay where they are.

### Pictures of your own

Your own button art can stand in for any drawn glyph. Give a picture
(`Texture2D`) per token in `KeybindPrompt.textures`; every prompt and the
Controls screen's glyph styles use it, and every token without one is drawn as
before:

```gdscript
KeybindPrompt.textures = {
	"joy:-:%d" % JOY_BUTTON_A: preload("res://ui/prompts/pad_a.png"),
	"key:-:%d" % KEY_SPACE: preload("res://ui/prompts/space.png"),
}
# A picture for one pad family only wins over the plain token on that family:
KeybindPrompt.set_texture("joy:-:%d" % JOY_BUTTON_A, preload("res://ui/prompts/cross.png"),
		KeybindActions.PadStyle.PLAYSTATION)
```

The family keys are `"<token>@xbox"`, `"<token>@playstation"`,
`"<token>@switch"`, `"<token>@steam_deck"` and `"<token>@generic"`. `set_texture(token, null, family)` takes one out again, and
`set_texture` redraws the prompts on screen; after you set `textures` whole, call
`KeybindPrompt.refresh_all()` to redraw every prompt and every `KeybindRichText`.
A single prompt can carry its own map in
`glyph_textures` (same keys), which wins over `textures`. The picture keeps its
proportions at `glyph_size` height. `glyph_for()` then gives the shape
`"texture"` with the picture in `"texture"`, and the key's words stay in
`"text"`, so the Controls screen's tooltip still names the key.

### Kenney's prompt pictures

The addon ships Kenney's Input Prompts pictures (CC0, by Kenney,
www.kenney.nl) as an optional style. The drawn glyphs stay the default. One line
at start shows Kenney's pictures instead, in every prompt, on the Controls
screen and in `KeybindRichText`:

```gdscript
func _ready() -> void:
	KeybindKenney.use()  # KeybindKenney.stop() goes back to the drawn glyphs
```

- It covers the keyboard (letters, digits, F1 to F12, the arrows, the
  modifiers and the common named keys), the mouse buttons and wheel, and the
  Xbox, PlayStation, Switch and Steam Deck pads: face buttons, shoulders,
  triggers, sticks (each direction and the press), the d-pad and the menu
  buttons.
- A Switch picture follows the button's place, as the drawn glyph does: Godot's
  bottom button shows Kenney's B.
- A generic pad and a key with modifiers (Ctrl+S) stay drawn, because no single
  picture shows them.
- `use()` never replaces a picture you set yourself, plain or for one family,
  and `stop()` takes out only Kenney's. `KeybindKenney.in_use()` says whether
  they are in. `KeybindKenney.table()` lists every token and its file.
- The pictures are in `addons/rebind_ready/prompts/kenney` (about 85 KB), with
  Kenney's `License.txt` beside them. Not using them? Delete that folder;
  `use()` then adds nothing. The pictures load only from
  `res://addons/rebind_ready/prompts/kenney`: in a project that keeps the
  addon in another folder, `use()` adds none and the drawn prompts stay.

Kenney's pictures are CC0, so they need no credit; we credit Kenney with thanks
in `NOTICE`.

### Prompts inside text

`KeybindRichText` is a `RichTextLabel` for a sentence with keys in it. Write the
text in `source_text` with an `[action=name]` tag where the key goes:

```gdscript
var hint := KeybindRichText.new()
hint.source_text = "Press [action=jump] to jump."
$HUD.add_child(hint)
```

Each tag becomes the key or button bound to the action on the device in use, in
bold, or your picture for it (an `[img]` tag) when you gave one with
`KeybindPrompt.set_texture`. It picks the binding as `KeybindPrompt` does: one
for the device in use, else the first of any kind; an action with no binding
reads "Not bound". The text follows a rebind on the Controls screen, a change of device and
a new picture, with no code of yours. After you change bindings some other way,
call `KeybindRichText.refresh_all()`. Other BBCode in the text stays as written,
and a tag for an action the game lacks stays as it is, so a typo shows.
`KeybindRichText.expand(text, height)` gives the replaced text for a label of your
own.

## Menu styles

One property, `menu_style`, sets the look of the Controls screen. It can change
while the screen is open. There is no autoload to add.

```gdscript
$Controls.menu_style = KeybindControls.Style.PAPER
```

- `TEXT` (the default) writes each binding in words on your own Theme.
- `KEYCAPS` draws a glyph on every binding, on a dark theme with keycap buttons.
- `COMPACT` is small and dense: smaller text, 24 px glyphs, a narrower name
  column and lower keys, so more actions fit on one screen.
- `PAPER` is a light look with dark text, and its glyphs are drawn light to
  match.

Each look but `TEXT` brings a Theme of its own: `keycaps_theme.tres`,
`compact_theme.tres` and `paper_theme.tres`. The look's Theme goes on only when
the screen has no Theme; a Theme of your own wins, and the glyphs come all the
same. In every look the words have 4.5:1 contrast or more on the ground, the
keys and the buttons, and the focus ring 3:1 on the ground. The glyphs follow
the device in hand in every look.

## Share codes

A share code is a player's keys as one short line of text, for a chat, a forum
post or a support ticket:

```gdscript
var code := KeybindStore.share_code(bindings)  # "RR1-3f9a0c2e-eyJqdW1wIjpb..."
var got := KeybindStore.from_share_code(code)
if got["ok"]:
	KeybindStore.apply(got["bindings"])
else:
	$Notice.text = tr(got["error"])
```

The code is `RR1-`, eight hex characters, a dash, and the actions that differ
from their defaults as JSON in URL-safe base64. The eight characters are the
start of the JSON's SHA-256, so a mistyped or cut code is refused with "That
controls code is damaged or mistyped". A code from a newer version of the format
is refused with its own sentence, and so is text that is not a code. Spaces, line
breaks and the case of `RR` do not matter, so a code that a chat wrapped still
reads.

The check finds typos; it is not a lock. Anyone can make a code, so
`from_share_code()` reads one by the same rules as a save file: a reserved key, a
broken token, an action the game does not have, and keys over the four per
action are dropped, and an action the code leaves out keeps its defaults.

On the Controls screen, `show_share_codes = true` adds Copy code and Paste code
buttons below the list. Copy code puts the code on the clipboard; Paste code
takes one from it and says why when it is not good. `export_code()` and
`import_code(code)` do the same from your own code.

## Apply or discard

By default a change on the Controls screen is in use and saved at once. With
`staged = true`, changes stay on the screen, and Apply and Discard buttons come
below the list. Apply puts the keys in use, saves them and emits
`bindings_changed`; Discard puts the last applied keys back on the screen. Close
discards too, and so does a profile switch, copy, rename or delete, so the
stored profile always holds applied keys. `has_pending()` says whether there is
something to apply, and `apply_changes()` and `discard_changes()` are the
buttons. Reset and Reset all are staged too. Turning `staged` off applies what is
pending.

## Panic reset

A player who binds the menu keys away can lock themselves out of the Controls
screen. Call `KeybindStore.panic_reset_if_asked()` once at start, after `load()`
and `apply()`:

```gdscript
var loaded := KeybindStore.load()
KeybindStore.apply(loaded["bindings"])
KeybindStore.panic_reset_if_asked()
```

It resets every control to its default, applies and saves them when the game was
started with `--reset-controls` (a launch option, or after `--` in an editor
run), or while Ctrl+Shift+Backspace or a pad's Back and Start are held at start.
The file's settings and profiles stay, the old file is kept beside it as
`<path>.bak`, and `last_notice()` says "Your controls are back to the defaults;
your last keys are kept in a backup", which the next Controls screen on that
file shows. Change
the combos with `KeybindStore.panic_keys` and `panic_pad` (an empty list turns
one off). A key held before the game window has focus may not count, so tell
players about the launch option first.

## Controls view

A new player sees a short Controls screen; a player who wants more opens it up.
The "Controls view" picker at the top of the "Look and sticks" part, and on the
Settings menu's Accessibility tab, has three steps. Each step shows the one
before it and more:

| View | What it shows |
| --- | --- |
| Basic | Rebinding, hold or toggle, profiles and presets, Map my buttons, the button prompts, the Nintendo swap, invert, the stick, trigger and bumper swaps and the touch layout. |
| Moderate | Basic, plus look speed, the dead zone and response curve of each stick, rumble strength, mash events, press timing, turbo, gyro aim and the scope speed. |
| Advanced | Everything: the trigger actuation points, the repeat filter for tremor, the outer dead zones and the turn boost. |

Basic is the view of a first run. The choice is saved as `menu/controls/tier`
in the save file and read back on the next run, so a restart keeps it. A
hidden setting keeps its value and keeps working; the view only hides its row.

The required-action guard and the capture abort filter are Advanced settings
with no row for the player: they are yours to set in code, so a player cannot
switch off the lockout protection by accident.

```gdscript
KeybindSettings.read_settings(loaded["settings"])  # reads the view with the rest
KeybindTiers.tier()                                # Tier.BASIC at first
KeybindTiers.shows("outer_deadzone")               # false until Advanced
controls.show_tiers = false                        # no picker; every row shows
```

`KeybindTiers.SETTINGS` tags every setting of the kit with one view. A setting
with no tag, such as one of your own, always shows.

## Settings menu

`KeybindSettingsMenu` is a whole settings screen in tabs. Esc closes it on
every tab, as Close does (`esc_closes`); a wait for a key on the Controls tab
takes Esc first. `KeybindSettingsMenu.access_theme(your_theme, font_size)`
gives any screen of yours the menu's text size and high contrast in one call.
`add_button("Quit game")` puts a button of your own on the bottom row and
returns it; what its press does is yours (the demo's menu has Controls and Quit
this way). Your buttons stand on the left in the order you add them and Close
keeps the right corner, so a press meant for Close never lands on Quit. The
menu opens on its first tab, Video:

| Tab | What the player sets |
| --- | --- |
| Video | The window mode (windowed, borderless fullscreen or exclusive fullscreen), the window size, vsync, the UI size (50% to 200%; `KeybindSettings.chosen_scale()` gives a game that already fits its screens to the window the player's choice to multiply by, as the demo does, and such a game sets `game_fits_window` so the row starts at 100%) and a frame cap (none, 30, 60, 120, 144 or 240 frames a second). |
| Audio | A volume (0 to 100%) and a mute for each audio bus of your layout. |
| Accessibility | The text size (75% to 200%), reduced motion, the screen reader, high contrast, the button prompts (Auto, Xbox, PlayStation, Switch or Generic) and the language. The Controls view (Basic, Moderate or Advanced) sets how many rows show here and on the Controls tab. |
| Controls | The Controls screen, the same `KeybindControls` as on its own. |

```gdscript
var menu := KeybindSettingsMenu.new()
menu.show_video = false            # every tab can be turned off
menu.buses = ["Master", "Music"]   # empty shows every bus
menu.bus_words = {"Master": "Main volume"}
menu.closed.connect(menu.queue_free)
add_child(menu)
menu.grab_first_focus()
```

Each change applies at once and is saved in the settings of the same save file as
the keys (`save_path`, which the Controls tab uses too). The choices sit under
`menu/` keys, so a save of the Controls tab keeps them, and a save of the menu
keeps the keys. A choice the player never made is not stored: the volume of your
bus layout, `Engine.max_fps` and the window's mode stay what your game set. The
menu reads the save file when it opens.

With one tab left, the tab bar goes away: set `show_audio`, `show_video` and
`show_accessibility` to `false` and the menu is a Controls screen with the menu's
title. Its Close button and the Controls tab's Close both send `closed`.
`open_tab(KeybindSettingsMenu.Tab.VIDEO)` opens a tab, `shown_tabs()` lists the
open ones, and `controls()` gives the Controls screen inside.
`grab_first_focus()` puts the focus on the first control of the open tab, for a
pad or the keys.

A new window size asks first. The window takes the size at once, and Keep and
Revert show under the tabs with the seconds left; the focus moves to Keep. Keep
saves the size. Revert, Close, or no answer within `keep_seconds` (10 by
default) puts the old size back and saves nothing. The list holds the common
sizes that fit the screen, smallest first, plus the size in use. The size is
for windowed mode; fullscreen keeps the screen's own size.

A new UI size asks the same way, with the same Keep and Revert. The screen eases
to the size in a quarter of a second (`scale_ease_seconds`; 0, or Reduced
motion, changes it at once). The slider keeps the focus, so a player can go on
stepping, and each step starts the wait again. A slider dragged with the mouse
changes the screen when it is let go, so it does not move away from the
pointer. Keep saves the size. Revert, or no answer within `scale_keep_seconds`
(30 by default), eases the old size back and saves nothing; Close puts it back
at once. While a size waits, a change on another row is saved without it, and
Revert takes back the size alone. A window size and a UI size that wait
together share the question and the longer wait of the two.

High contrast turns the menu's words white on black, with a yellow ring on the
control that has the focus; it builds on your theme like the text size does.
A game with speech can offer subtitle choices on the same tab: on or off, a size
from 75% to 300%, and how solid the box behind the words is, with a line that
wears them. The rows are off until you ask:

```gdscript
menu.show_subtitles = true
```

`KeybindSettings.style_subtitle(label, 24)` puts the three choices on your own
subtitle label, 24 being your normal size. Call it when the label appears and
again on the menu's `settings_changed`.

The language row lists the languages your project loads (Project Settings >
Localization > Translations) and sets the one the player picks through
`TranslationServer`. The kit ships no languages, so the row shows only when
your game loads two or more.

Every new piece can be turned off on its own:

```gdscript
menu.show_resolution = false      # the window size row and its Keep question
menu.show_high_contrast = false   # the high contrast row
menu.show_language = false        # the language row
menu.keep_seconds = 15            # how long a new size waits for Keep
menu.scale_keep_seconds = 20      # how long a new UI size waits for Keep
menu.scale_ease_seconds = 0.0     # the screen takes a new UI size at once
menu.game_fits_window = true      # your game multiplies its own fit by chosen_scale()
```

The pad's A (or Cross) presses the focused button, check box or list on every
tab, the same as Enter, even when your project gave `ui_accept` no pad button.

Put the saved choices into the engine at startup, after the `KeybindStore.load()`
your game already makes:

```gdscript
var loaded := KeybindStore.load()
KeybindSettings.read_settings(loaded["settings"])
KeybindSettings.apply()
```

`KeybindSettings.apply()` puts the stored choices into the engine: bus volumes
and mutes, the window mode, vsync, the scale and the frame cap, then the window
size and the language. A bad value in the file is skipped, one out of range is
pulled back in, and a bus your layout no longer has is dropped.

Text size and reduced motion are choices your game reads. The menu sizes its own
text by the text size, on all four tabs, the Controls tab too; size your other
screens by `KeybindSettings.text_scale()`. `KeybindSettings.reduced_motion()` is
a flag for your camera shake, flashes and transitions. High contrast reaches the
menu itself; read `KeybindSettings.high_contrast()` to switch your own screens
to a high-contrast theme.

## Translation

Every word the addon shows goes through `tr()`: the screen's title, buttons,
tooltips and sentences, the names of mouse buttons, pad buttons, sticks and
triggers ("Wheel Up", "Left Stick Up", "Cross"), the words in the glyphs, the
save file's notices and the demo's texts. The names Godot gives keys ("Space",
"Enter") go through it too, so your translation can name them. The Settings
menu's tab titles and choices go through it as well, and so do the names of
your audio buses, so name them in your translation or in `bus_words`.

`translations/rebind_ready.pot` holds every text, in the layout Godot's own POT
generation writes. Copy it to a `.po` file for each language (`de.po`, `fr.po`),
fill in the `msgstr` lines, and add the files in Project Settings >
Localization > Translations. Texts with `%s` keep it where the name goes.

A change of language reaches an open Controls screen at once. The notices
`load()` returns are the template's sentences: show them through `tr()`, or
let the Controls screen show them.

The template comes from `tools/make_pot.py` in the GitHub repo, which reads the
addon's scripts. Godot's own POT generation finds only the texts written
straight into `tr()`, so use the script after a change.

## The demo

`demo/demo.tscn`: move the square with WASD, the arrows or the left stick,
Space or A to jump, E or X to recolour it, the wheel or +/- to zoom. Each
press names itself for a moment, as "E: Interact. Changes the square's
colour." Esc or
Start pauses the game (`get_tree().paused`) and opens the Settings menu. Its
Controls button opens the Controls screen, which works while paused; closing
either lets the game go on. On a desktop the menu also has Quit, which closes
the demo; in a browser tab or on a phone there is no Quit.

- **Prompts that follow the device.** Under the hint line, `KeybindPrompt`s
  show Jump, Interact and Pause, and a line names the device in use. Press a key
  and they are keycaps; touch a pad and they turn into that pad's buttons, with
  the pad's own names (Cross on a PlayStation pad). The hint line follows too.
  The demo feeds every event to `KeybindDevices.feed()` in its `_input()`.
- **Menu style.** The picker at the bottom left switches the Controls screen
  between Text, Keycaps (the demo starts here), Compact and Paper
  (`menu_style`).
- **When a key is taken.** The picker beside it sets `conflict_rule`: Move it,
  Swap, Refuse or Allow both. Open the screen and bind a key that another action
  holds to see each rule. The bar's caption for it is Key in use.
- **Touch controls.** On a touch screen a stick and Jump, Interact and Pause buttons show, made with `KeybindTouch`.
  The stick sits bottom left, Jump and Interact bottom right and Pause top right,
  and they hide while the Controls screen is open. On a short screen, such as a
  phone held sideways, they shrink to fit above the bar (never below 56 pixels),
  and the hints keep to the prompts: the key list and Map my buttons are for a
  keyboard or a pad. A touch button holds its action and sends no event,
  so the demo watches the Jump, Interact and Pause actions in `_process()`.
- **Themes, light and dark.** The Theme picker sets the demo's own panels,
  ground and square to Standard or an access theme, each named for the players
  it serves: Low vision (high contrast), every word 7:1 or more and no pure
  white; Colour blindness (safe colours); Sensory sensitivity (low stimulus),
  soft colour that also turns on Reduced motion; and No colour vision
  (greyscale). Beside it, Auto, Light or Dark picks the theme's light or dark
  version; Auto follows the system. Low vision also turns on
  the addon's High contrast, so the Controls screen, the Settings menu and Map
  my buttons wear it too; turning High contrast on or off in Settings moves
  the picker with it. Otherwise those screens keep the menu style you pick. With Reduced
  motion on in the Settings menu, the ring under the square holds still and the
  hints come back without a fade.
- **What the pad sends.** The panel top right plots each stick's raw push over
  its dead zone and each trigger's pull against its dead zone and the point
  where its actions fire, with the gyro's turn under them, so a change on the
  Controls screen shows as you make it.

- **Every feature to try.** Each feature heading of this guide has something
  to do in the demo, listed in the GitHub repo's `tests/demo_coverage.json` with the test that
  proves it; a test fails when a new feature has nothing in the demo. Beside the
  above: Esc or the pad's B closes the Settings menu (F1 or the Settings button)
  in the menu context while Esc pauses the game; C crouches (hold or toggle);
  Q and Space, or both bumpers, spin the square (a combo); a second pad seats
  player 2 with a square of their own; a line shows this frame's input as a
  network message in bytes; a sentence with `[action=jump]` follows a rebind;
  the Pictures picker swaps in Kenney's pictures or one of the demo's own; the
  Apply button box makes the screen hold changes; F12 is reserved; profiles,
  presets and share codes are on the Controls screen; `--reset-controls` brings
  the defaults back; the gyro choices come from the save file.

- **Every kind of input.** The demo's table binds each kind of input a token
  can hold, and each one does something you can see: a key (Space jumps), a
  layout key (M drops a mark), a mouse button (left attacks), the wheel (zoom),
  a pad button (X recolours), a stick (move), a trigger (right attacks, left
  dashes), a key with a modifier (Shift+= zooms), Shift, left Ctrl or right
  Ctrl alone (dash, spin, mark) and combos of keys or of pad buttons (spin). F5
  and F9 save and load the square's place, F11 or Alt+Enter says fullscreen,
  F3 shows a debug line. Each of them can be bound again on the Controls screen.

The pickers stay usable while the screen is open, so a change shows at once.
Each option on the bar has a tooltip that says what it does and how to try it.
The top right corner says "Demo mode" and has a Support Me button, which opens
the Buy Me a Coffee page in the browser. It is the demo's one link; the addon's
own files hold none, so a game that uses the addon shows it to nobody.

The demo runs in a web browser too. `tools/web_demo.py` in the GitHub repo
exports it with the project's `Web` preset (single-threaded, so any static host
serves it with no extra headers) and drives it in headless Chromium: keys, a
gamepad through the browser's Gamepad API, and touch.

## Accessibility

This maps the kit to the input lines of Xbox Accessibility Guideline (XAG) 107
and the remapping guideline of the Game Accessibility Guidelines (GAG), with the
test that proves each line. It covers what the addon does; your camera, your
other menus and the subtitles themselves stay your game's.

| Guideline | What Rebind Ready does |
| --- | --- |
| XAG 107 and GAG (basic): let players remap every control | Every action in your table takes a new key, mouse button, pad button, stick or trigger, up to four per action. |
| GAG: offer presets beside custom keys | One-hand presets (`Left hand`, `Right hand`), one-hand pad presets (`Left-hand pad`, `Right-hand pad`), `Southpaw` and named profiles sit beside the player's own keys. |
| XAG 107 and GAG: swap the sticks and the triggers | One choice each trades the sticks (always, or only while aiming), the triggers and the bumpers, with no rebinding (`KeybindLayout`). |
| XAG 107: invert each axis on its own | The look stick, the move stick and the mouse can be inverted per axis, left and right apart from up and down. |
| XAG 107: adjustable sensitivity | Look speed goes from a tenth to five times your game's own speed on the stick and the mouse, and each stick has its own dead zone and response curve. Each trigger has its own actuation point and dead zone. |
| XAG 107: an alternative to holding a button | A held action can switch to Toggle: one press starts it and the next stops it. |
| XAG 107: an alternative to pressing fast | Each player turns on turbo for the actions you offer: it repeats while held, or starts on one press and stops on the next, at a rate they set (`KeybindTurbo`). |
| XAG 107: time to hold and to double tap | Each player sets the hold time of a long press and the double tap window, makes menu holds fast, or turns long presses and double taps into plain presses (`KeybindPress`). |
| XAG 112: settings before the first menu | A first-run screen (`KeybindFirstRun`) offers a preset, the button prompts, the text size and Map my buttons before the first menu, once, and opens again from your own menu. |
| XAG 107: menus usable with single presses | The Controls screen works from a pad or a keyboard alone, one press at a time: change, wait, remove and close. A held stick or d-pad steps through the rows at a set pace. |
| XAG 107: prompts that match the remap | Button prompts and action tags inside text show the player's own binding for the device in use, and change on a rebind. |
| XAG 107: time to answer | The wait for a new key counts down on the screen, and `capture_seconds` sets its length. |
| XAG 101 and 102: text size and contrast | The screen follows the text size of your game's Theme, and every menu style keeps its words at 4.5:1 contrast or more. |
| GAG (basic): separate volume controls | The Settings menu's Audio tab gives each bus of your layout its own volume and mute. |
| XAG 101: adjustable text size | The Settings menu's Accessibility tab sets a text size from 75% to 200% for every tab of the menu, the Controls tab too. |
| XAG 104: subtitles the player can size | A game that asks for them gets subtitle rows on the Accessibility tab: on or off, 75% to 300%, and the background (`KeybindSettings.style_subtitle`). |
| GAG: an option to cut motion | The Accessibility tab stores a reduced-motion choice that your game reads with `KeybindSettings.reduced_motion()`. |
| GAG: a way back from a mistake | "Reset all" asks first, Discard takes back staged changes, and the panic reset gives a locked-out player the defaults back. |
| GAG and PS5 Access: no lockout | A required action (pause, your menu's confirm) keeps an input on the device in use; the screen refuses the change that would take its last one. |
| XAG 107: alternatives to rapid button presses | A mash event can take a held button or go by itself (`KeybindAssist`, the Accessibility tab's "Mash events"). |
| XAG 107 and GAG: assists in one place | One "Motor assists" choice (Off, Some or Full) sets the mash mode, the repeat filter, the dead zones, the triggers, toggle and the wait for a key at once (`KeybindMotor`). |
| GAG (advanced): avoid repeated inputs from tremor | The repeat filter drops a second press of the same button inside a window the player sets, also on the Controls screen. |
| CIPT (basic mobility) and GAG: rumble off or turned down | Each player sets a rumble strength from off to full, with a Test button, and `KeybindAssist.rumble()` follows it. |
| XAG 107 and GAG: menus a screen reader can use | Every button of the Controls screen has a name ("Jump, bound to Space"), and the screen says aloud when it waits for a key, when the wait is near its end, what a rebind did, a remove, a reset and the "Reset all" question. |

### Motor assists

`KeybindAssist` keeps the choices a player makes once for every event of your
game, saved in the settings as `assist/...` and shown on the Settings menu's
Accessibility tab. Load them with `KeybindAssist.read_settings(loaded["settings"])`
after `load()`.

**Mash events.** A player who cannot press a button fast still gets through a
door to force or a grab to break. The "Mash events" choice is Tap (the default:
each new press counts), Hold (a held button counts as `mash_rate` presses a
second, 6 at first) or Auto (the event fills by itself at that rate). Your mash
event asks for its progress once a frame:

```gdscript
progress += KeybindAssist.mash_progress(&"interact", delta)
if progress >= presses_needed:
	open_the_door()
```

**Repeat filter.** A hand with a tremor can press a button twice when it meant
once, so one jump fires twice or a menu pick lands on the next row. The
"Repeat filter" slider (Off at first, up to 1000 ms) drops a second press of the
same key, mouse button or pad button that comes within that time of the first,
and its release with it. A held key's echo, the mouse wheel and sticks always
go through. The Controls screen and the Settings menu use it by themselves, so
a shake never binds the button that began the wait. Your game uses it where it
reads events:

```gdscript
func _unhandled_input(event: InputEvent) -> void:
	if KeybindAssist.pressed(event, &"jump"):  # event.is_action_pressed, less the shakes
		jump()
```

`KeybindAssist.filtered(event)` answers whether an event is a shake to drop.

**One choice for all of them.** The "Motor assists" picker (`KeybindMotor`) is
Off, Some or Full. Some makes mash events take a held button, turns on a
150 ms repeat filter, widens the stick dead zones to 0.25, fires the triggers
at 35%, makes every held action that offers it a toggle, makes menu holds fast
and gives the player 10 seconds to press a key on the Controls screen. Full
makes mash events go by themselves, filters 300 ms, widens the dead zones to
0.3, fires the triggers at 20%, makes menu holds fast, turns long presses and
double taps into plain presses and waits for a key for ever. Off puts every one of those back to its
default. A pressed action (jump, pause) never turns into a toggle. Each value
goes through the `read_settings()` of the class that owns it, so a level sets
nothing a player could not set by hand, and the rows of the menu move with it.
Change one of them by hand and the picker shows no level.

You decide what each level holds. A level is a list in the keys of the save
file, plus `toggle_all`, `listen_seconds` and `preset` (a binding preset,
started as a profile on the Controls screen you pass to `apply()`):

```gdscript
KeybindMotor.levels[KeybindMotor.Level.FULL]["gyro/enabled"] = true
KeybindMotor.levels[KeybindMotor.Level.OFF]["gyro/enabled"] = false
assert(KeybindMotor.unreset_keys().is_empty())  # Off undoes every other level
assert(KeybindMotor.unknown_keys(KeybindMotor.Level.FULL).is_empty())  # no typo
```

In a menu of your own, `KeybindStore.write_settings(KeybindMotor.apply(level))`
applies a level and saves every setting it touched; at startup
`KeybindMotor.read_settings(loaded["settings"])` reads the level back (each
setting is read by its own class, as before).

**Rumble strength.** Some players find rumble painful or distracting. The
"Rumble" slider goes from off to 100% (full at first), and "Test rumble" buzzes
the pad in use at that strength. Each player of `KeybindPlayers` has a strength
of their own (`set_rumble_strength(value, player)`); the settings menu sets the
one of player 0, the one player of a game without seats. Buzz a pad through the
addon in place of `Input.start_joy_vibration`, and the choice is kept:

```gdscript
KeybindAssist.rumble(device, 0.3, 0.8, 0.25)  # weak, strong, seconds; scaled, or nothing when off
```

### Screen readers

On Godot 4.5 or later the Controls screen and the Settings menu speak through
AccessKit: each button carries an accessible name, and a hidden live region
says what changed. A key that waits, a moved, swapped, shared, refused or
reserved key, and the "Reset all" question are said at once; a plain rebind, a
remove, a reset and the save file's notices are said when the reader is free.
The wait for a key is said when it starts and again three seconds before it
ends, and the Settings menu's keep-size question the same way. On an older
Godot the same lines go to the system's text to speech
(`DisplayServer.tts_speak`, which needs the project setting
`audio/general/text_to_speech`).

The Accessibility tab has a "Screen reader" switch. It starts on when the
system's screen reader is running, and the player's choice is kept in the
settings as `access/screen_reader`. Your game reads it with
`KeybindSettings.screen_reader()` and sets it with
`KeybindSettings.set_screen_reader(on)`. Every spoken line goes through `tr()`
and sits in `translations/rebind_ready.pot`.

What it does not do yet: the inputs of `capture_abort` (the pad's Back at
first) cannot be captured on the screen, because they cancel the wait; put
them in your table's defaults or keep them reserved. Esc can be captured: it
asks first (`esc_asks`).

## Combos

A combo is up to four inputs held together, such as Q and Space for a special
move. Its token is `combo:` with the parts joined by `&`:
`"combo:key:-:81&key:-:32"`. Each part is one input with no modifier letters
(`-`), and a combo is all keyboard or all pad. Give one as a default like any
other token, or let the player make one: on the Controls screen, hold the first
input, press the others while it is held, and let go. The row shows the parts
with their glyphs.

- **Order does not matter.** Q then Space and Space then Q are the same combo.
  It fires once every part is held, whatever came first.
- **A combo hides what is inside it.** While Q and Space are held for a combo,
  the action on Space alone does not fire, and a smaller combo inside a bigger
  held one does not fire either. This holds inside one context.
- **Ask the addon, not Godot.** A combo is not an Input Map event, so
  `Input.is_action_pressed` never sees it. Use `KeybindActions.is_active(action)`
  or `KeybindActions.pressed_only(event, action)`.
- **Conflicts** are checked like any other key: one combo on two actions, in any
  order, or a combo of a modifier and a key, which is that chord (Ctrl and S is
  Ctrl+S).
- Combos are for the shared actions; `KeybindPlayers` leaves them out. There are
  no double or triple taps.

## Rules

- **One key, one action.** Binding a key or button that another action holds
  moves it, and the screen says so ("E moved from Interact to Jump."). That is
  the default rule; [When a key is taken](#when-a-key-is-taken) has three more.
  The rule holds inside one context; see [Contexts](#contexts).
- **At most four bindings per action** (`KeybindActions.MAX_BINDINGS`).
- **Reset takes its defaults back** from any action that has since claimed one.
- **Chords count as different keys.** S, Ctrl+S and Ctrl+Shift+S can belong to
  three actions. Godot fires all three when the player presses Ctrl+Shift+S,
  unless you ask for one: `KeybindActions.pressed_only(event, "save")` in
  `_unhandled_input()`, or `Input.is_action_just_pressed("save", true)`, where
  `true` is Godot's `exact_match`. Exact match has a price for walking: W with
  Shift held is then no longer W. `pressed_only` keeps it.
- **A new action never takes a key from the player.** When an update of your
  game adds an action whose default key is in use, the action starts without that
  key. If it has no other, `load()` and the Controls screen say so until the
  player saves. An action that comes back and has keys in the file is not new:
  see [The save file](#the-save-file).
- **Ctrl, Shift, Alt and Meta can be bound alone,** left and right apart, for a
  sprint on Shift. The screen takes one when it is let go, so Shift+S is still a
  chord. A game that gives Shift to one action and Shift+S to another gets both
  when the player presses Shift+S.
- **An action needs a single input among its defaults.** A player with one hand
  or a tremor may not hold Ctrl+S or two buttons at once. `KeybindActions.lint()`
  names every action whose only defaults are chords or combos, and `configure()`
  prints those lines as warnings when the game runs from the editor. The advice
  never refuses a table.
- **Reserved keys** (`KeybindActions.reserved`) are refused, with a line that
  says so, for keys your game handles itself. That holds under every conflict
  rule.
- **Developer rows** (`"dev_only": true`) bind only while
  `KeybindActions.dev_keys` is on (by default, in the editor).

## The save file

A `ConfigFile`: `[meta]` with a checksum, the format version and what the player
has not read yet, `[bindings]` with only the actions that differ from their defaults, `[settings]` for any
other values your game wants to keep beside them (`KeybindStore.get_setting`,
`set_setting`, `write_settings`; the addon's own are `toggle/<action>`,
`axes/...` and `touch/...`), and `[end]`, which shows that the file was not
cut short. The name of the profile in use is in `[meta]`, and `[profiles]` keeps
the other profiles, each with only the actions that differ from their defaults.
The checksum covers them too, so a damaged `[profiles]` counts like any other
damage.

The format is version 4, which added the Nintendo swap of confirm and back
(version 3 added combos). A version 2 or 3 file loads unchanged; a game of
version 3 or older leaves a version 4 file alone, as one from a newer version.
A version 1 file, from before profiles, loads as it is:
its keys become the `Default` profile and its settings stay
(`KeybindStore.migrate`).

Every write goes to a `.tmp` file first, is read back and compared, and is then
renamed over the real one. The file it replaces stays beside it as `.bak`, the
last good save. So a game that crashes or is ended while it saves should leave
the old keys or the new ones. A power cut or a failing disk can still lose a
save, because Godot cannot force the bytes onto the disk.

What `load()` does. Each of these has a sentence for the player in `warnings`:

| The file | What loads | What happens to the file |
|---|---|---|
| damaged, cut short, or gone while a last good save is there | the last good save, or the defaults when there is none | a damaged one is kept as `.bad`, `.bad2`, up to `.bad5` |
| there, with a save beside it that did not finish (`.tmp`) | the newer one of the two that is whole | it becomes the one that loaded |
| changed by hand, and every key in it can be read | the file, with your changes | it stays |
| held by another program | the last good save or the defaults, for now | it stays; `save()` returns `ERR_BUSY` until it is free, then writes only what the player changed |
| from a newer version of your game | the last good save or the defaults | it stays; `save()` returns `ERR_FILE_UNRECOGNIZED` |

A sentence stays in the file itself, so a restart does not lose it. It is taken
out when a player could read it: the Controls screen does that while it is
visible, and `take_notice()` does it for a game that shows it itself. That a file
is held, or too new, is said at each start for as long as it is so.

Bindings of an action that this version of your game doesn't have stay in the
file: one you removed, or one that only your beta has. They hold no key, nobody
is told about them, and "Reset all" leaves them. They count again when the action
is back. If another action has the key by then, only one of the two gets it: the
one that is back when the other is on its defaults, else the one that stands first
in your table. `load()` says so when that leaves an action without any key.

On Windows a save takes the read-only mark off the file, and off the `.bak` and
`.tmp` beside it.

A game that still runs the addon under its old name can read a file of Rebind
Ready. It skips what it does not know, which is Ctrl, Shift, Alt and Meta alone.

Settings of your own, kept beside the keys. Put them under a prefix of your own
(the addon uses `toggle/`, `axes/`, `touch/` and `pad_model/`), pass the player's
path in a local multiplayer game, and write several at once with
`write_settings` so the file is saved once:

```gdscript
var path := KeybindPlayers.path_for(player)  # KeybindStore.DEFAULT_PATH for one player
KeybindStore.write_settings({"game/subtitles": true, "game/rumble_menus": false}, path)
var subtitles: bool = KeybindStore.get_setting("game/subtitles", true, path)
```

The settings are shared by every profile in the file, and Reset all and the
panic reset leave them alone. A key the file lacks gives the fallback.

Files written under the old name load as before. They have no checksum, so damage
that still looks like a bindings file cannot be noticed in them before the first
save. To put a player back to the defaults by deleting files, delete the `.bak`
as well.

The Controls screen shows these sentences by itself. When a save does not work
it says so, and the save is tried again every two seconds, also after the screen
was closed or freed, and once more when the game quits (`save_failed`,
`retry_save()`). When another program still holds the file at the quit, the next
start says that the last save did not finish.

## Tokens

A binding is a string `"<kind>:<mods>:<code>"`:

- `kind`: `key` (a physical key, layout-independent), `keycode` (a layout key),
  `mouse` (a mouse button or wheel), `joy` (a gamepad button), `axis+` /
  `axis-` (a stick or trigger pushed toward that end), or `modL`, `modR` and
  `mod` (Ctrl, Shift, Alt or Meta alone: the left one, the right one, either).
- `mods`: `-` for none, or any of `C` `S` `A` `M` (Ctrl, Shift, Alt, Meta) in
  that order. Gamepad tokens and a modifier alone always use `-`.
- `code`: Godot's own `Key`, `MouseButton`, `JoyButton` or `JoyAxis` number.
- A combo is `combo:` and two to four of these tokens joined by `&`; see
  [Combos](#combos).

So `joy:-:0` is the bottom face button (A, Cross) and `axis-:-:1` is the left
stick pushed up. A gamepad binding works on every connected pad. A stick or
trigger counts once it is pushed past `KeybindActions.axis_threshold` (0.5 until
you change it), and a trigger has no `axis-` end.

`KeybindActions.encode(event)` and `decode(token)` convert, and `label(token)`
gives the text a player reads ("Ctrl+S", "Wheel Up", "Numpad +", "A",
"Left Stick Up", "RT").

## From C#

The kit is GDScript, and a C# project (Godot .NET) can use all of it. C# reaches
a GDScript class through its script: `Call("name", ...)` runs a static function,
`Get("name")` and `Set("name", value)` read and change a static variable, `New()`
makes a node, and `Connect("signal", ...)` hears a signal.

`csharp/RebindReady.cs` does that for you: a static class `Rebind` with a handle
for each class (`Rebind.Actions`, `Rebind.Store`, `Rebind.Devices`, `Rebind.Axes`,
`Rebind.Players`, `Rebind.Settings`, `Rebind.Tiers`, `Rebind.Intents`, `Rebind.Touch`, ...), typed
calls for the common jobs, and the enums `PadStyle`, `DeviceKind`,
`ConflictRule`, `PromptStyle` and `ControlsTier`. A GDScript project never builds the file. A C# project builds it
with its other scripts; delete the `csharp` folder if you would rather call the
kit by hand. Moved the addon? Set `Rebind.Folder` first.

At startup, the same steps as in [Use](#use):

```csharp
using Godot;
using RebindReady;

public partial class Game : Node
{
    public string KeyNotice = "";

    public override void _Ready()
    {
        var rows = new Godot.Collections.Array
        {
            Rebind.Row("move_left", "Movement", Rebind.KeyToken(Key.A), Rebind.KeyToken(Key.Left)),
            Rebind.Row("move_right", "Movement", Rebind.KeyToken(Key.D), Rebind.KeyToken(Key.Right)),
            Rebind.Row("jump", "Actions", Rebind.KeyToken(Key.Space), Rebind.PadToken(JoyButton.A)),
            Rebind.Row("fire", "Actions", Rebind.MouseToken(MouseButton.Left)),
        };
        if (Rebind.Configure(rows) != Error.Ok)
            return;  // the table was refused; the Output panel says which rows clash
        Rebind.Install();
        KeyNotice = Rebind.LoadAndApply();  // bindings, hold or toggle, invert and speed
    }

    public override void _PhysicsProcess(double delta)
    {
        if (Rebind.IsActive("jump"))  // held, or switched on when the player chose Toggle
            GD.Print("jumping");
    }
}
```

The Controls screen and its signals:

```csharp
using Godot;
using RebindReady;

public partial class PauseMenu : Control
{
    public void OpenControls()
    {
        var controls = Rebind.NewControls();
        controls.Theme = GD.Load<Theme>("res://addons/rebind_ready/keycaps_theme.tres");
        controls.Set("show_axes", true);
        controls.Connect("bindings_changed", Callable.From((Godot.Collections.Dictionary bindings) => GD.Print("new keys")));
        controls.Connect("closed", Callable.From(() => controls.QueueFree()));
        AddChild(controls);
        controls.Call("focus_first");
    }
}
```

The Settings menu is made the same way, with `Rebind.NewSettingsMenu()`; its
`show_audio`, `show_video` and `show_accessibility` are set with `Set`.
`Rebind.Resolution`, `Rebind.HighContrast`, `Rebind.Subtitles` and
`Rebind.Language` read and set those choices, `Rebind.StyleSubtitle(label)` puts
the subtitle ones on a label, and `Rebind.Resolutions()` and `Rebind.Locales()` list the
sizes and languages on offer. Its choices go into the engine at startup, after
the load:

```csharp
var loaded = Rebind.Store.Call("load").AsGodotDictionary();
Rebind.Settings.Call("read_settings", loaded["settings"]);
Rebind.Settings.Call("apply");
```

The device in hand, a prompt that follows it, and anything without a typed call:

```csharp
using Godot;
using RebindReady;

public partial class Hud : Control
{
    public override void _Ready()
    {
        AddChild(Rebind.NewPrompt("jump"));
        Rebind.PadStyle = PadStyle.PlayStation;
        Rebind.OnDeviceChanged((kind, family) => GD.Print($"now on {kind}, {family}"));

        // Any other function or variable: the class's own name, as in the API list.
        Rebind.Actions.Call("set_toggle", "crouch", true);
        Rebind.Axes.Call("set_inverted", "mouse_y", true);
        var loaded = Rebind.Store.Call("load").AsGodotDictionary();
        string code = Rebind.Store.Call("share_code", loaded["bindings"]).AsString();
        GD.Print(Rebind.Label(Rebind.PadToken(JoyButton.A)), " ", code);

        // A static class's signals come from its events() object.
        var events = Rebind.Devices.Call("events").AsGodotObject();
        events.Connect("changed", Callable.From((int kind, int family) => GD.Print(kind, family)));
    }

    public override void _Input(InputEvent @event)
    {
        if (@event is InputEventMouseMotion motion)
            GD.Print(Rebind.LookFromMouse(motion.Relative));  // with the player's invert and speed
    }
}
```

Values cross as Godot's own types: a binding table is a
`Godot.Collections.Dictionary` of action names to arrays of token strings, an
enum is its number, and a function that returns nothing returns an empty
`Variant`. The names are the GDScript ones from [API](#api), in snake_case.

## API

`KeybindActions` (static):

- `configure(rows) -> Error`, `validate(rows) -> Array[String]`: set the action
  table; a bad table is refused whole, with one error per problem.
- `from_input_map(names, group = "", context = "")`: rows from the project's
  Input Map; without a context, `ui_` actions go to the menu and the rest to
  gameplay. A name the map lacks is left out with a warning.
- Contexts: `context_of(name)`, `contexts()`, `share_context(a, b)`,
  `context_label(context)`, `context_enabled(context)`,
  `set_context_enabled(context, on)`, and `CONTEXT_GAMEPLAY`, `CONTEXT_MENU`,
  `CONTEXT_GLOBAL`.
- `install()`: create the actions in the InputMap with their defaults.
- `names()`, `row_of(name)`, `defaults_for(name)`, `is_locked(name)`.
- `encode(event)`, `decode(token)`, `label(token)`, `matches_token(event, token)`,
  `is_pad_token(token)`.
- `translated(text)`: `TranslationServer.translate` for code that is not a Node.
- `same_key(a, b)` and `holds(tokens, token)`: compare tokens with these, because
  `mod` (either Shift) and `modL` (the left one) are the same key.
- `is_modifier_key(event)`: a capture screen of your own asks this first, and
  waits for the release, or pressing Ctrl for Ctrl+S binds Ctrl.
- `pressed_only(event, action)`: this action and no better fitting one.
- Combos (see Combos): `is_combo(token)`, `combo_parts(token)`,
  `combos_of(action)`, `is_held(token)`.
- `pad_style` (`PadStyle.XBOX`, `PLAYSTATION`, `SWITCH`, `STEAM_DECK` or
  `GENERIC`), `guess_pad_style(device)`
  and `pad_style_for_name(joy_name)`.
- `axis_threshold`: how far a stick must move to be taken, for a player who
  cannot push it far.
- `reserved`, `dev_keys` / `set_dev_keys(on)`, `keep_space_out_of_accept`.
- Presets (see Profiles and presets): `preset_names()`, `preset(name, warnings
  = [])` ({} for no such preset), `presets` for your own, and `PRESET_DEFAULT`,
  `PRESET_LEFT_HAND`, `PRESET_RIGHT_HAND`, `PRESET_LEFT_PAD`, `PRESET_RIGHT_PAD`,
  `PRESET_SOUTHPAW`.
- `lint(rows = actions)`: advice on a table, one line per action whose only
  defaults are chords or combos; `lint_in_editor` (on at first) prints it when
  `configure()` runs in a game started from the editor.
- Hold or toggle (see Hold or toggle): `is_active(action)`, `can_toggle(action)`,
  `is_toggle(action)`, `set_toggle(action, on)`, `toggle_actions()`,
  `release_toggles(action = "")`, `toggle_settings()`, `read_toggles(settings)`
  and `TOGGLE_KEY` (`"toggle/"`).

`KeybindAssist` (static, see Motor assists): `mash()`, `set_mash(mode)`,
`mash_progress(action, delta)`, `mash_rate`, `repeat_window()`,
`set_repeat_window(msec)`, `filtered(event)`, `pressed(event, action)`,
`REPEAT_MAX`, `rumble_strength(player)`, `set_rumble_strength(value, player)`,
`rumble(device, weak, strong, seconds)`, `settings()`, `read_settings(settings)`,
`reset()`, and `Mash.TAP` / `Mash.HOLD` / `Mash.AUTO`.

`KeybindTurbo` (static, see Turbo): `offer(action)`, `forbid(action)`, `offered()`,
`is_offered(action)`, `mode(action)`, `set_mode(action, mode)`, `rate()`,
`set_rate(per_second)`, `period()`, `label_of(action)`, `fired(action)`,
`auto_running(action)`, `forget()`, `settings()`, `read_settings(settings)`,
`reset()`; `Mode` (`OFF`, `WHILE_HELD`, `AUTO`), `KEY`, `RATE_DEFAULT`,
`RATE_MIN`, `RATE_MAX`.

`KeybindLookFeel` (static, see Turn boost and scope speed): `boost`, `ramp_time`,
`delay`, `scope`, `scoped`, `set_boost(value)`, `set_ramp_time(seconds)`,
`set_delay(seconds)`, `set_scope(value)`, `yaw_multiplier()`,
`scope_multiplier()`, `look_from_stick(delta, device)`,
`look_from_stick_value(raw, delta)`, `look_from_mouse(relative)`, `settings()`,
`read_settings(settings)`, `reset()`; `KEY`, `FULL_TILT`, `BOOST_MAX`,
`RAMP_MAX`, `DELAY_MAX`, `SCOPE_MIN`, `SCOPE_MAX`.

`KeybindPress` (static, see Press modes): `declare(action, gestures, menu)`,
`gestures_of(action)`, `declared_actions()`, `is_menu_hold(action)`,
`happened(action, gesture)`, `hold_progress(action)`, `forget()`, `hold_time()`,
`set_hold_time(msec)`, `hold_time_of(action)`, `double_window()`,
`set_double_window(msec)`, `fast_menu_holds()`, `set_fast_menu_holds(on)`,
`timed_presses()`, `set_timed_presses(on)`, `settings()`,
`read_settings(settings)`, `reset()`; `TAP`, `LONG`, `DOUBLE`, `RELEASE`,
`GESTURES`, `KEY`, `HOLD_DEFAULT`, `HOLD_MIN`, `HOLD_MAX`, `DOUBLE_DEFAULT`,
`DOUBLE_MIN`, `DOUBLE_MAX`, `FAST_MENU_MS`; test seams `down_probe`, `clock`,
`frame_probe`.

`KeybindPadModels` (static, see Pad models): `link(model, profile, path)`,
`unlink(model, path)`, `profile_for(model)`, `links()`, `model_of(device)`,
`follow(bindings, device, path)`, `watch(path)`, `unwatch()`, `watching()`,
`events()` and its `switched(profile, device)` signal, `reset_defaults(action,
family)`, `reset_all(family)`, `family_defaults`, `settings()`,
`read_settings(settings)`, `reset()`, `KEY` (`"pad_model/"`); test seam
`model_probe`.

`KeybindMotor` (static, see Motor assists): `level()`, `apply(level, controls)`,
`current()`, `matches(level)`, `listen_seconds(fallback)`, `unreset_keys()`,
`unknown_keys(level)`, `held_toggles()`, `saved_settings()`, `settings()`,
`read_settings(settings)`, `reset()`, `shipped_levels()`, `levels`, `NAMES`,
`SPECIAL`, `KEY` (`"assist/motor"`) and `Level.OFF` / `Level.SOME` / `Level.FULL`.

`KeybindLayout` (static, see Pad layout): `stick_swap()`, `set_stick_swap(value)`,
`sticks_swapped()`, `triggers_swapped()`, `set_swap_triggers(on)`,
`bumpers_swapped()`, `set_swap_bumpers(on)`, `set_aiming(on)`, `update()`,
`flip_token(token)`, `flipping()`, `settings()`, `read_settings(settings)`,
`reset()`, `aim_action`, `STICK_NAMES`, `KEY` (`"layout/"`) and
`Sticks.OFF` / `Sticks.ALWAYS` / `Sticks.WHILE_AIMING`.

`KeybindTiers` (static, see Controls view): `tier()`, `set_tier(value)`,
`tier_of(setting)`, `shows(setting)`, `settings_in(tier)`,
`setting_of_key(key)`, `setting_of_control(focus_id)`, `SETTINGS`, `NAMES`,
`DEFAULT` (`Tier.BASIC`), `SAVE_KEY` (`"menu/controls/tier"`) and
`Tier.BASIC` / `Tier.MODERATE` / `Tier.ADVANCED`. `KeybindControls.show_tiers`
and `KeybindSettingsMenu.show_tiers` (both on at first) show the picker; the
`view_changed(tier)` signal of `KeybindControls` tells you of a switch.

`KeybindAxes` (static, see Invert and sensitivity): `is_inverted(axis)`,
`set_inverted(axis, on)`, `sensitivity(axis)`, `set_sensitivity(axis, value)`,
`deadzone(stick)`, `set_deadzone(stick, value)`, `outer_deadzone(stick)`,
`set_outer_deadzone(stick, value)`, `OUTER_MAX`, `trigger_point(trigger)`,
`set_trigger_point(trigger, value)`, `trigger_deadzone(trigger)`,
`set_trigger_deadzone(trigger, value)`, `trigger_value(trigger, device)`,
`trigger_value_of(raw, trigger)`, `apply_triggers()`, `Trigger.LEFT` /
`Trigger.RIGHT`, `look_stick`,
`look_from_stick(device)`, `move_from_stick(device)`, `look_from_mouse(relative)`,
`look_from_actions(left, right, up, down)`, `action_vector(...)`, `apply(axis, value)`, `apply_deadzone(raw, stick)`,
`stick_vector(stick, device)`, `settings()`, `read_settings(settings)`, `reset()`,
and `AXES`, `Stick.LEFT` / `Stick.RIGHT`, `SENSITIVITY_MIN`, `SENSITIVITY_MAX`,
`DEADZONE_MAX`, `DEFAULT_DEADZONE`.

`KeybindSettings` (static, see Settings menu): `volume(bus)`,
`set_volume(bus, value)`, `is_muted(bus)`, `set_muted(bus, on)`, `bus_names()`,
`window_mode()`, `set_window_mode(mode)`, `vsync()`, `set_vsync(on)`, `scale()`,
`set_scale(value)`, `max_fps()`, `set_max_fps(value)`, `text_scale()`,
`set_text_scale(value)`, `reduced_motion()`, `set_reduced_motion(on)`,
`resolution()`, `set_resolution(size)`, `resolutions()`, `high_contrast()`,
`set_high_contrast(on)`, `subtitles()`, `set_subtitles(on)`, `subtitle_scale()`,
`set_subtitle_scale(value)`, `subtitle_background()`, `set_subtitle_background(value)`,
`style_subtitle(label, base_size)`, `language()`, `set_language(locale)`, `locales()`,
`prompt_style()`, `set_prompt_style(style)`, `prompt_family(detected)`,
`swap_confirm()`, `set_swap_confirm(on)`, `confirm_button()`, `back_button()`,
`is_pad_back(event)`,
`settings()`, `read_settings(values)`, `apply()`, `reset()`, and `WindowMode`, `PromptStyle`,
`KEY` (`"menu/"`), `SCALE_MIN`, `SCALE_MAX`, `TEXT_MIN`, `TEXT_MAX`, `FPS_MAX`,
`FPS_CHOICES`.

`KeybindSettingsMenu` (see Settings menu): `show_audio`, `show_video`,
`show_accessibility`, `show_controls`, `show_resolution`, `show_high_contrast`,
`show_subtitles`, `show_language`, `keep_seconds`, `scale_keep_seconds`,
`scale_ease_seconds`, `game_fits_window`, `buses`, `bus_words`, `title`,
`save_path`, `controls()`, `open_tab(tab)`, `shown_tabs()`, `grab_first_focus()`,
`add_button(text)`,
the `settings_changed` and `closed` signals, and `Tab`.

`KeybindDevices` (static, see The device in use): `kind`, `family`, `device`,
`is_pad()`, `is_touch()`, `feed(event)`, `use(kind, family, device)`, `events().changed`,
`deadzone`, `mouse_slop`, `steam_deck`, `deck_safe`, `family_of(device)`,
`family_for(joy_name, guid, known)` and `reset()`.

`KeybindLiveView` (see A live view while you build): `only`, `debug_only`,
`rebuild()`, `sample()`, `shown_actions()`, `line_of(action)`,
`history_of(action)` and `SAMPLES`.

`KeybindPlayers` (static, see Local multiplayer): `MAX_PLAYERS` (4),
`max_players`, `first_path`, `PREFIX`, `join(device, player = 0)`,
`join_keyboard()`, `join_from(event)`, `leave(player)`, `reset()`, `refresh()`,
`players()`, `device_of`, `player_of`, `has_keyboard`, `keyboard_player()`,
`path_for`, `action_for`, `bindings_of`, `apply`, `is_pressed`,
`is_just_pressed`, `strength`, `vector`, and `events()` with the signals
`joined`, `left`, `pad_lost` and `pad_back`.

`KeybindTouch` (a `Control`, see Touch controls): `mode` (`Mode.BUTTON` or
`Mode.STICK`), `id`, `action`, `left_action`, `right_action`, `up_action`,
`down_action`, `text`, `deadzone`, `shown` (`Shown.AUTO`, `ALWAYS`, `NEVER`),
`control_id()`, `bound_action(part)`, `is_pressed()`, `vector()`,
`handle(event)`, `effective_scale()`, `screen_rect()`, `place_at_screen(middle)`,
and static `set_shown`, `shown_override()`, `set_opacity`,
`opacity()`, `set_size_scale`, `size_scale()`, `set_action(id, action, part)`,
`action_for(id, part)`, `set_place(id, at)`, `place_of(id)`,
`set_control_size(id, value)`, `control_size(id)`, `reset_layout()`,
`set_editing(on)`, `is_editing()`, `settings()`, `read_settings(settings)`,
`controls()`, `find(id)`, `token_for(action)`, `label_for(id, part)`,
`reset()`, and `DIRS`, `OPACITY_MIN`, `OPACITY_MAX`, `SIZE_MIN`, `SIZE_MAX`,
`DEFAULT_OPACITY`, `DEADZONE_MAX`, `EDGE`. A touch token is
`"touch:<id>:<part>"`.

`KeybindTouchEditor` (a `Control`, see Moving and resizing the controls):
`save_path`, `done()`, `cancel()`, `handle(event)`, `done_button()`,
`reset_button()`, `cancel_button()`, the signal `closed(saved)`, and `HANDLE`.

`KeybindStore` (static):

- `load(path, quarantine = true)`, `save(bindings, settings = {}, path)`.
- `apply(bindings)`, `from_input_map()`.
- `rebind(bindings, action, slot, token, rule = ConflictRule.MOVE)`, `remove_slot`,
  `reset_action`, `reset_all`, `owner_of`, `actions_using(bindings, token)`.
- `Refusal` (`NONE`, `RESERVED`, `FULL`, `TAKEN`, `LOCKED`), rebind()'s `"reason"`, and
  `refusal_text(reason)` (see When a key is taken).
- `ConflictRule` (`MOVE`, `SWAP`, `REFUSE`, `ALLOW_BOTH`) and `conflict_rule`, the
  rule `load()` reads a file with (see When a key is taken).
- `get_setting(key, fallback, path)`, `set_setting`, `write_settings`.
- `last_notice(path)`: what no player has read yet about the file, or "".
- `take_notice(path)`: the same, for a game that shows it now. It is not said
  again.
- `is_waiting(path)`: another program held the file at the last `load()`.
- Profiles (see Profiles and presets): `profile_names(path)`,
  `active_profile(path)`, `switch_profile(bindings, name, path)`,
  `copy_profile(bindings, from, to, path)`, `copy_preset(bindings, preset, to,
  path)`, `rename_profile(bindings, old, new, path)`,
  `delete_profile(bindings, name, path)`, `save_as_profile(in_use, keys, name,
  path, replace = false)` and `DEFAULT_PROFILE`. `events()` sends
  `profile_changed(name, bindings)` when the profile in use changes.
- `VERSION` (2), the file format, and `migrate(from_version, cfg)`, which lifts
  an older file.
- Share codes (see Share codes): `share_code(bindings)`, `from_share_code(code)`
  (`{ok, bindings, error}`), `SHARE_PREFIX`, `SHARE_VERSION`, `SHARE_MAX` and the
  refusals `SHARE_NOT_CODE`, `SHARE_DAMAGED`, `SHARE_NEWER`.
- Panic reset (see Panic reset): `panic_reset_if_asked(path, args, held)`,
  `wants_panic_reset(args, held)`, `panic_keys`, `panic_pad`, `PANIC_FLAG`
  (`"--reset-controls"`) and `PANIC_NOTICE`.

`KeybindWizard` (a `Control`, see Map my buttons): `start(current)`, `steps()`,
`step()`, `action()`, `capture_event(event)`, `skip()`, `back()`, `cancel()`,
`open_menu()`, `resume()`, `use_start()`, `swap()`, `pick_again()`,
`conflict_holder()`, `changes()`, `summary_text()`, `keep()`, `revert()`,
`profile_name()`, `set_profile_name(text)`, `type_text(text)`,
`erase_letter()`, `confirm_name()`, `replace()`, `rename()`, `prompt_text()`,
`refresh()`; `device`, `save_path`, `first_groups`, `show_dev_rows`,
`bindings`, `phase`, `status_text`; signals `finished(saved)` and
`bindings_changed(bindings)`; `Device`, `Phase`, `MENU_BUTTON`, `NAME_MAX`.

`KeybindFirstRun` (a `Control`, see First-run setup): `seen(path)`,
`show_once(parent, current, path)`, `open(parent, current, path)`,
`start(current)`, `pick_preset(name)`, `pick_prompt_style(style)`,
`pick_text_scale(value)`, `set_map_buttons(on)`, `done()`, `skip()`;
`save_path`, `open_wizard`, `close_on_finish`, `bindings`, `preset_name`,
`prompt_style`, `text_scale`, `map_buttons`, `warnings`, `wizard`; signal
`finished(map_buttons)`; `DONE_KEY`, `KEEP_KEYS`, `TEXT_SIZES`.

`KeybindControls` (a `PanelContainer`):

- `guard` (`Guard.BLOCK` or `Guard.OFF`, see the required rows in Use)
- `save_path` ("" saves nothing), `show_dev_rows`, `title`, `capture_seconds`
  (6; 0 waits for ever). Offer a longer wait in your accessibility settings: six
  seconds is short for some players.
- `auto_focus` (true): false for a game that plays on while the screen is visible.
- `player` (0): 1 to 4 makes it that player's screen (see Local multiplayer); a
  `save_path` left at the default becomes `KeybindPlayers.path_for(player)`.
- `menu_style`: `Style.TEXT` (words on your Theme), `Style.KEYCAPS`,
  `Style.COMPACT` or `Style.PAPER` (a glyph on each binding, on the look's own
  Theme when the screen has no Theme). See Menu styles.
- `show_profiles` (true): the profile picker above the rows. Its methods,
  `profile_names()`, `profile_switch(name)`, `profile_copy()`,
  `profile_rename(new_name)`, `profile_delete()` and
  `profile_from_preset(preset)`, return `ERR_UNCONFIGURED` when `save_path` is "".
- `mode_button(action)`: the Hold or Toggle button of a row, or null when the
  row does not offer the choice.
- `show_axes` (false): the invert, speed and dead zone lines below the actions.
  `axes_control(id)` gives one of them, such as `"mouse_y/invert"`,
  `"stick_x/sensitivity"` or `"deadzone_left/deadzone"`.
- `undo()`: takes back the last change of a key, as the Undo button does. The button
  shows while there is something to undo, up to `UNDO_STEPS` (20) changes. A change
  of profile, Discard, and a `refresh()` that finds other keys start it afresh.
- `show_search` (false): a search box above the rows, for a game with many
  actions. It finds an action by its name, its group or an input it uses, and
  `search(words)` does the same from your code.
- `pad_letters` (true): when a player with a pad, or on a Steam Deck, picks the
  profile's name or the search, letters appear on the screen (`KeybindLetters`). Set
  it to false to show a keyboard of your own, such as Steam's, when the signal
  `text_wanted(field)` goes out, and put the text it returns in `field`.
- `staged` (false): Apply and Discard buttons, with `has_pending()`,
  `apply_changes()` and `discard_changes()` (see Apply or discard).
- `show_share_codes` (false): Copy code and Paste code buttons, with
  `export_code()`, `import_code(code)`, `copy_code()` and `paste_code()` (see
  Share codes).
- `device_filter` (false): only the bindings of the device in use, with a "Show
  every device" box, `show_all_devices`, `set_show_all_devices(on)` and
  `shows_binding(token)` (see One device on the Controls screen).
- Signals `bindings_changed(bindings)`, `text_wanted(field)` and `closed`.
- `save_failed` and `retry_save()`: the last change is not in the file yet.
- `refresh()`, `begin_capture(action, slot)`, `cancel_capture()`,
  `capture_event(event)`, `remove_binding`, `reset_action`, `reset_all`,
  `focus_first()`. `reset_all` does not ask; only the button does.
- Static `row_state(bindings, action)`, `binding_text(token)` and
  `is_remove_event(event)` for a screen of your own.

`KeybindPrompt` (a `Control`, see Button prompts): `action`, `token`,
`glyph_size` (24 to 64), `tone` (`Tone.AUTO`, `LIGHT`, `DARK`), `shown_token()`,
`glyph()`, `glyph_textures`, and static `textures`, `set_texture(token, texture,
family)`, `texture_for(token, family, own)`, `glyph_for(token, family, own)`,
`colors_for(glyph, tone)`, `glyph_size_for(glyph, height, font)` and
`draw_glyph(...)` for a control of your own, `token_for_action(action)`, the
binding a prompt for that action shows now, and `refresh_all()`, which redraws
every prompt after you change `textures` by hand.

`KeybindKenney` (static, see Kenney's prompt pictures): `use()` (returns how
many pictures it put in), `stop()`, `in_use()`, `table()` and `FOLDER`.

`KeybindRichText` (a `RichTextLabel`, see Prompts inside text): `source_text`,
`refresh()`, and static `refresh_all()` and `expand(text, height)`.

`KeybindAtomicFile` (static): the writer the store uses, for your own save files
too (`save_config`, `store_string`, `store_var`).

`KeybindIntents` (static, see Network-ready input): `setup(names, analog)`,
`layout()`, `schema_id()`, `capture(tick, player)`, `encode(intent)`,
`decode(bytes)`, `pack(intents)`, `unpack(bytes)`, `play(intent, player)` and
`newer(a, b)`. An `Intent` has `tick`, `player`, `is_pressed(action)`,
`strength(action)`, `pressed()`, `is_just_pressed(action, before)`,
`is_just_released(action, before)` and `same_input(other)`.

## Limits

- The repeat filter works on events. `Input.is_action_just_pressed()` in
  `_process` still sees every press; read such actions through
  `KeybindAssist.pressed(event, action)` in `_unhandled_input` to drop shakes.
  A minimum press time (a press counts only once held a while) is not built.
- Local multiplayer seats four players at most. Player 1's plain actions, and
  the menus Godot drives with `ui_` actions, still answer every pad; read
  players through `KeybindPlayers`. Hold or toggle, stick settings and contexts
  are shared by all players.
- The touch layout editor is tested with scripted touches in the headless
  tests, not yet on a real phone. Outside the Controls screen, save the touch
  profile yourself (see The touch profile).
- Gyro aim needs Godot 4.7 or later and a pad with motion sensors. On Godot 4.5
  and 4.6 the gyro rows stay hidden and `aim()` gives zero. A Steam Deck under
  Steam Input shows the game a pad with no sensors; use Steam Input's own gyro
  there. The feel of the aim is tried on a real pad, not in the headless tests.
- No networking comes with it: `KeybindIntents` makes and reads the bytes, and
  your game sends them. Both ends need the same action layout, and a player id
  is 0 to 255.
- Map my buttons maps one player's keys (player 1's), one binding per action
  and kind, and never a combo; the Controls screen does those.
- One bindings file at a time per call. When the game runs twice at once, the
  last one to save wins, and says so when it replaces other keys.
- The Controls screen is plain Godot controls with no theme of its own in the
  `TEXT` style; style it with your project's Theme, or start from
  `keycaps_theme.tres`.
- The glyphs are drawn shapes, not the console makers' own button art. A game
  on a console store may have to use the platform's art there; give it as
  pictures of your own (see "Pictures of your own"). Kenney's pictures are
  look-alikes too, not the makers' own art.
- `keycode` labels follow the player's keyboard layout; `key` labels use it too
  when a display server is running, and US names in headless runs.
- A share code's check finds typos, not tampering; a code is read by the save
  file's rules, so it can only bind keys the game allows.
- The panic combos count only keys held once the game window has focus; the
  `--reset-controls` launch option always works.
- Reduced motion is a choice your game reads; the Settings menu does not calm
  your animations itself. The text size reaches the menu, and your other
  screens when they read `KeybindSettings.text_scale()`. High contrast styles
  the menu only; your screens read `KeybindSettings.high_contrast()`.
- The window mode, vsync and the window size wait while no screen is running (a
  headless run). The window size applies in windowed mode only.
- The C# door and the guide's four C# examples compile on Godot 4.8 with .NET
  only, and three of the examples also run there. On every tested version a test finds each name they call in
  the GDScript classes, checks that the C# enums follow the GDScript order, and
  makes the same calls from GDScript.
- The new Steam Controller is known by its ids and has not been tried for real.
- The tests do not come in this download. They are in the GitHub repository
  https://github.com/revenantworks/godot-addons, folder `rebind-ready`, and
  need GUT 9.x.

## Checking it yourself

The tests and `tests/check.py` live in the GitHub repository
https://github.com/revenantworks/godot-addons, folder `rebind-ready`; copy its
`addons/rebind_ready/tests` folder into your copy of the addon first.
`tests/check.py` runs every test on each Godot version in one go, and checks
that every script of the addon compiles with addon warnings on and in a folder
outside `res://addons/`. It needs Python 3.10 and GUT 9.7.1, downloads nothing
and opens no window:

```
python addons/rebind_ready/tests/check.py --godot <folder with the Godot programs> --gut <folder addons/gut>
```

It fails when a test script or a single test did not run, and it names every
Godot version it did not find. Stock GUT 9.7.1 prints SCRIPT ERROR lines of its
own on Godot 4.5 and 4.6, which fail the run; `--gut-patch <folder>` copies a
folder of patched GUT files over it first.

## Coming from Safe Keybinds 1.0.0

Rebind Ready is the same addon under a new name. The classes are still called
`Keybind*`, and the save file keeps its place and its format, so the new
version reads the file your players already have.

1. Close the project in the editor.
2. Delete the folder `addons/safe_keybinds/`. With both folders in one project
   every `Keybind*` class exists twice, and Godot refuses the second one.
3. Copy `addons/rebind_ready/` into `addons/`.
4. Search your scenes, scripts and `project.godot` for `addons/safe_keybinds`
   and change it to `addons/rebind_ready`.
5. Open the project again.

## Licence

Apache License 2.0. See `LICENSE` and `NOTICE`.
