# Changelog

All notable changes to Rebind Ready. Versions follow semantic versioning.

## [Unreleased]

- Changed: the keycaps look (`keycaps_theme.tres`) has its own colours: navy panels, clearer edges, a light blue focus ring, and a gold edge on the marked row. The compact and paper looks are as they were.

## [1.0.0]

First public release, under Apache-2.0. Godot 4.5 and later; tested on 4.5, 4.6, 4.7 and 4.8.
Written in GDScript; a C# project calls it too.

- Changed: a new UI size (Settings, Video) waits for Keep, as a new window size does. The screen eases to the size in a quarter of a second, and with no answer the old size comes back after 30 seconds (`scale_keep_seconds`, `scale_ease_seconds`; Reduced motion changes it at once). A slider dragged with the mouse changes the screen when it is let go.
- Fixed: a size that still waits for Keep is not saved by a change on another row, and Revert takes back the size alone, not the other choices made since.
- Fixed: in the demo on a window larger than 1280 x 720, the UI size row started at the window's own scale (150% at 1080p) before any choice, so the first move jumped. It starts at 100%; a game that fits its own screens sets `game_fits_window` on the menu.
- Changed: every option on the demo's bar has a tooltip that says what it does and how to try it, on its caption too. The two theme pickers have a "Theme" caption, the picker for a key that another action holds reads "Key in use" (it was "Taken keys"), and the bar no longer starts with the word "Demo".
- Added: `KeybindSettingsMenu.add_button(text)` puts a button of your own on the menu's bottom row and returns it: Quit game, Credits, Main menu. Yours stand on the left, Close keeps the right corner. A menu dropped before it is shown takes its buttons along.
- Changed: in the demo, Esc or Start pauses the game and opens the Settings menu. It has a Controls button that leads to the Controls screen and, on a desktop, a Quit button. Start closes it again, and the focus starts inside the menu, so a pad reaches every button. Before, Esc opened the Controls screen and the demo had no way out but its window's own close button.
- Added: the demo's top right corner says "Demo mode" and has a Support Me button that opens the Buy Me a Coffee page. It is the demo's one link; the addon's own files hold none.
- Changed: the Settings menu's tabs start with Video (Video, Audio, Accessibility, Controls) and the menu opens on it. `Tab`'s values follow that order; code that names a tab (`Tab.AUDIO`) is unchanged.
- Fixed: the demo's ground grid lost lines at some window sizes and zooms, so its squares looked uneven. Each line is one pixel wide at any size.
- Fixed: on Godot 4.5, `grab_first_focus()` called in the frame the menu is added found nothing to focus, so the README's own example left a pad with no focus. The open tab is shown as the menu is built.
- Fixed: Keep or Revert answered from another tab left the keys and a pad with no focus. It goes to the open tab's first control.
- Fixed: the addon compiled with an error when a project turns addon warnings on (`debug/gdscript/warnings/exclude_addons=false`), and in a folder other than `res://addons/rebind_ready/`.
- Changed: the Kenney pictures ship without `.import` files; the editor makes them on first open with Godot's defaults, so Godot 4.8 no longer rewrites 203 files.
- Fixed: NOTICE names Kenney Input Prompts 1.5A.
- Changed: a wide Controls screen keeps no line of its own for the notice. The notice stands in the bottom bar, between "Reset all" and Close, and the list has that line. The bar takes it only when the "Reset all" question fits there on one line beside every button; a narrower screen keeps the notice line as before, and so does any screen while a save has failed. The rows still do not move when a notice of one or two lines comes or goes. A long notice wraps sooner in the bar than on a line of its own.
- Changed: the demo is drawn for 1280 x 720 (16 pixels of text at 720p, 24 at 1080p, 48 at 4K), so its Controls screen shows about twice as many rows at 1080p. A machine that reports a touch screen (a phone, a tablet, some laptops) keeps the larger fit, drawn for 1066 x 600; the UI size slider sets it either way. The demo's Controls screen is up to 1024 wide.

The parts:

- `KeybindActions`: a table of actions of your own, or one read from the Input Map (a name the map
  lacks is left out with a warning), an installer,
  and the token codec with labels a player can read, for keys, mouse buttons, gamepad buttons,
  sticks and triggers, with Xbox, PlayStation, Switch, Steam Deck or generic names. A generic pad
  names its buttons by where they sit ("Bottom Button"), never by a letter it may not have. It
  has three presets (`Default`, `Left hand`, `Right hand`) and takes presets of your own.
- `KeybindStore`: a versioned file (format 4) of named profiles and shared settings, and the rebind, move, cap and reset
  rules as plain functions, so you can build a screen of your own on them. `get_setting()` gives
  the fallback for a key the file lacks without an engine error, even a null fallback.
- `KeybindControls`: a ready-made Controls screen. Set `player` to make it one player's screen.
  Undo takes back the last change, up to 20 of them. `show_search` adds a search box that finds
  an action by its name, its group or the key it uses.
- `KeybindLetters`: letters on the screen, so a player with only a pad can name a profile or
  search. The Controls screen opens them by itself. A game that has Steam's own keyboard sets
  `pad_letters` to false and opens that one on the `text_wanted` signal.
- `KeybindPrompt`: draws the glyph of a binding for the device in hand: a keycap, the mouse, or an
  Xbox, PlayStation, Switch, Steam Deck or generic button, stick, trigger or d-pad. It is drawn in
  code, so it needs no image files. The Controls screen can show them on its keys.
  `KeybindPrompt.refresh_all()` redraws every prompt after you change `textures` by hand.
- `KeybindDevices` knows the new Steam Controller by its USB ids and shows it the Steam Deck's names and glyphs.
  It has not been tried with a real one.
- `KeybindLiveView`: for you while you build: each action with its inputs, whether it is held and its last second.
  It takes no input and frees itself in a release build. In the demo, F3 shows it.
- Subtitle choices on the Settings menu's Accessibility tab, off until `show_subtitles` asks for them: on or off, size
  and background. `KeybindSettings.style_subtitle()` puts them on your own label.
- `KeybindKenney`: Kenney's Input Prompts pictures (CC0) as an optional style. `use()` shows
  them for the keyboard, the mouse and the Xbox, PlayStation, Switch and Steam Deck pads, never
  over a picture of your own; `stop()` brings the drawn glyphs back. The drawn glyphs stay the
  default. The 203 pictures (about 85 KB) ship in `prompts/kenney` with Kenney's `License.txt`.
  Thanks to Kenney (www.kenney.nl) for them.
- `KeybindDevices`: knows the device the player used last and the pad family, with a signal when
  it changes. A resting stick or a shaking mouse does not flip it. It knows a Steam Deck by its
  name, its GUID or SteamOS, and a pad Godot does not know reads as generic. On a Deck
  (`deck_safe`) the trackpads and the touch screen do not flip the prompts to the keyboard.
  Anywhere else a finger on the screen makes the device `TOUCH`.
- `KeybindTouch`: on-screen touch buttons and sticks that press the same actions as the keys. A
  button holds its action while its finger is down, and a stick presses one action per direction.
  The touch profile holds whether the controls show, how see-through and how big they are, and
  which action each control presses; it keeps in the settings part of the save file, under
  `touch/`. The prompts show the touch control for an action on a touch screen.
  The player can move each control and size it on its own (`set_place`, `set_control_size`),
  and `reset_layout()` puts them all back; the layout saves with the profile, held 24 pixels
  from the screen edges.
- `KeybindTouchEditor`: a screen over the game where the player drags a touch control to move
  it, drags its corner or pinches to resize it, then picks Done, Reset layout or Cancel. The
  Controls screen opens it from a Touch layout line under the axes.
- `KeybindPlayers`: local multiplayer for up to four players. A press on a pad joins, and each
  player keeps their pad and its number. Each player has `p2_jump` style actions that answer only
  their pad, and the keys and mouse when they are the one keyboard player, plus a save file and
  profiles of their own. Player 1 also plays on the plain actions. `pad_lost` and `pad_back` tell
  the game when a player's pad goes and comes back.
- `KeybindIntents`: network-ready input for a game's own netcode. `capture()` turns what one
  player presses on one tick into an intent, with hold or toggle and contexts applied, and
  `encode()` makes it a message of a few bytes: the tick, a player id from 0 to 255, one bit per
  action and a strength byte for each pushed stick or trigger (an idle player is 10 bytes with the
  default table). A layout id refuses a message from a build with another action table. `pack()`
  sends the last few ticks in one packet, `newer()` compares ticks across the 32-bit wrap, and
  `play()` presses a received intent into `Input`, or into a seated player's actions. `setup()`
  sends only the actions you name. No networking is shipped.
- `KeybindAtomicFile`: writes through a temporary file and a rename.
- `KeybindRichText`: a RichTextLabel that turns `[action=jump]` into the player's key for the
  device in use, and redraws on a rebind or a device change.
- `KeybindWizard`: "Map my buttons", a guided setup. It asks for each action in turn (movement,
  then aim, then the rest), one pad input or one key a step, with Skip, Back and Cancel, asks
  swap or pick on a taken input, lists the changes to keep or revert, and saves the map as a
  profile the player names on a pad-friendly keyboard, in use at once (`KeybindStore.save_as_profile`).
  The demo has a Map my buttons button.
- `KeybindSettingsMenu`: a whole settings screen in tabs. Audio has a volume and a mute per
  bus, Video the window mode, the window size, vsync, scale and a frame cap, Accessibility the
  text size, reduced motion, high contrast, the button prompts and the language, and Controls is the Controls
  screen. A new window size waits for Keep and goes back on Revert, Close or a countdown
  (`keep_seconds`). High contrast turns the menu white on black with a yellow focus ring. The
  language row lists the translations your game loads and shows only when there are two or
  more. Every tab, and each of the window size, high contrast and language rows, can be turned
  off, and the tab bar goes when one tab is left. The pad's A presses the focused control on
  every tab. Every word, bus names included, goes through `tr()`.
- `KeybindSettings`: keeps those choices in the settings of the same save file as the keys,
  under `menu/`, stores only the choices the player made, and `apply()` puts them into the
  engine at startup. `set_prompt_style()` picks the prompts' family (Auto, Xbox, PlayStation,
  Switch or Generic); `KeybindDevices.shown_family()` gives the family to show.
  `set_swap_confirm()` is the Nintendo swap: the right face button confirms and the bottom one
  goes back, on the Controls screen and the Settings menu at once; `confirm_button()`,
  `back_button()` and `is_pad_back()` serve your own menus. The swap made the save format 4; a
  format 1, 2 or 3 file loads unchanged.
- `csharp/RebindReady.cs`: an optional C# door, a static class `Rebind` with a handle for each
  class, typed calls for the common jobs and the enums `PadStyle`, `DeviceKind`, `ConflictRule`,
  `PromptStyle` and `ControlsTier`. The guide's "From C#" section has examples. A test finds every
  name the C# calls in the GDScript classes, and the file and the guide's four examples compile on
  Godot 4.8 with .NET and three of them run (in Revenantworks' release tools).

Sharing and recovery:

- Share codes. `share_code()` puts a profile's keys in one `RR1-` line (base64 with a short
  SHA-256 check, declared in the repo's `crypto.json`), and `from_share_code()` refuses a mistyped, cut or foreign
  code with a reason. An imported key still passes every rule, so a code cannot bind a reserved
  or unknown key. The Controls screen can copy and paste one (`show_share_codes`).
- Staged changes. With `staged`, the Controls screen holds changes until Apply; Discard or Close
  puts the last applied keys back.
- Panic reset. `panic_reset_if_asked()` puts the default keys back when the game starts with
  `--reset-controls`, or with Ctrl+Shift+Backspace or a pad's Back and Start held, and keeps the
  old file as a backup.
- An accessibility guide in the README maps the addon to Xbox Accessibility Guideline 107 and the
  Game Accessibility Guidelines, with the test behind each line, and names the gaps.

Bindings:

- One key, one action. `conflict_rule` moves a taken key to the new action and says so, swaps it,
  refuses with a line that names the holder, or lets both actions share it. Reserved keys stay
  refused under every rule.
- Contexts. Every action belongs to one (`"gameplay"`, `"menu"` or a name of your own), and a key
  belongs to one action per context, so one key can serve the game and the menu. `"global"`
  shares with every context. `from_input_map()` puts `ui_` actions in the menu and the rest in
  gameplay. `set_context_enabled()` lets go of a context's keys and puts the player's keys back.
- Up to four bindings per action. Ctrl, Shift, Alt and Meta can be bound alone, left and right
  apart, and `pressed_only(event, action)` lets Ctrl+Shift+S fire only its own action.
- A new action in an update of your game takes no key from the player. It starts without the key
  that is in use, and `load()` says so when it has no other.
- Compare tokens with `same_key` or `holds`. If you build your own capture screen, ask
  `is_modifier_key(event)` first, or pressing Ctrl for Ctrl+S binds Ctrl.

Saving:

- A bindings file carries a checksum and an end mark. Each write is read back before it replaces
  the old file, and the file it replaces stays beside it as `.bak`.
- When the file can't be read, the last good one loads, and a line tells the player that their
  last change may be missing. A save that did not finish has a line too. The lines stay in the
  file until the Controls screen showed them or your game called `take_notice()`.
- A save that did not work is tried again every two seconds, also after the screen was freed, and
  once more when the game quits.
- When another program holds the file, `save()` returns `ERR_BUSY` and the old keys stay. A file
  from a newer version of your game gives `ERR_FILE_UNRECOGNIZED` and stays as it is.
- A save keeps the bindings of actions that this version of your game doesn't have, for example
  those of a beta.
- A read-only file is saved like any other. The save takes the mark off, also from the `.bak` and
  `.tmp` beside it.
- A damaged file that has no last good save is kept as `.bad`, and a new file with the line for
  the player takes its place. To put a player back to the defaults by deleting files, delete the
  `.bak` too.
- When the game runs twice at once, the last one to save wins, and it says so when it replaces
  other keys.
- We cut the file at each byte and flipped one bit in each byte, and loaded each file twice: no
  wrong keys without a warning in 233 cuts and 233 flips. A saving game that we killed 200 times
  kept its keys. A power cut or a failing disk can still take both files.

Motor access and feel:

- The pad's Back button cancels a wait on the Controls screen, so a player with only a pad can
  back out (`KeybindActions.capture_abort`, a list of your own or `[]`). Esc asks first, so it
  can be bound too: "Use Esc for Jump?" Enter binds Esc, Esc again cancels (`esc_asks`). In
  Map my buttons, Esc opens the step's choices, and on a keys step one of them uses Esc for it.
- The demo names each press for a moment: the key or button, its action and what it does.
- Esc closes the Controls screen and the Settings menu when they wait for nothing, as Close
  does, whatever key Pause is on (`esc_closes`).
- `KeybindSettingsMenu.access_theme()`: the menu's text size and high contrast for any screen.
  The demo's Theme picker has four access looks, each named for whom it serves: Low vision (high
  contrast), which turns it on everywhere; Colour blindness (safe colours); Sensory sensitivity (low
  stimulus), which turns on Reduced motion; and No colour vision (greyscale). Each meets the standard it
  serves: low vision 12:1 and APCA Lc 75 with no pure white; colour blindness keeps the states 14 or more
  CIEDE2000 apart under protan, deutan and tritan simulation; low stimulus has an off-white ground, not a
  near-white glare, and body text at APCA Lc 75 to 90; greyscale gives each state its own lightness.
- High contrast in the Settings menu (and `access_theme()`) writes near-white, not pure white, which
  blurs on black for a reader with astigmatism (`CONTRAST_INK`, 17:1).
- The demo's Theme picker is two: the theme (Standard or one of the four access themes) and, beside it,
  Auto, Light or Dark; every access theme has both versions, each held to its standard.
- The Video tab's slider is named UI size. `KeybindSettings.chosen_scale()` is the player's choice (1
  until they make one); the demo multiplies its fit to the window by it, so menus and text follow the
  resolution and the slider makes them larger or smaller on top.
- In Map my buttons, Esc twice leaves: the first opens the step's choices, the second cancels the run
  and changes nothing ("Press Escape again to leave Map my buttons.").
- A row's `slot_kinds` keeps a slot for keys, the pad, or a stick or trigger; a press of another
  kind is refused out loud and the screen keeps waiting.
- The move stick takes invert and speed per axis too (`move_x`, `move_y`), on the screen and in
  `move_from_stick()`.
- `KeybindAssist`: mash events take Tap, Hold or Auto (`mash_progress(action, delta)`), a choice on
  the Settings menu's Accessibility tab, saved as `assist/mash`.
- A repeat filter for tremor: a second press of the same button inside a window the player sets
  (Off to 1000 ms) is dropped with its release, on the Controls screen and through
  `KeybindAssist.pressed(event, action)` in your game.
- An outer dead zone per stick (0 to 0.5): a worn stick, or a thumb with little travel, reaches
  full tilt again. On the "Look and sticks" part, saved as `axes/outer_left` and `axes/outer_right`.
- Rumble strength per player, off to full, with a Test button on the Accessibility tab;
  `KeybindAssist.rumble(device, weak, strong, seconds)` scales a buzz by it, or sends none when off.
- `KeybindTiers`: a Controls view of Basic, Moderate or Advanced. Every setting carries one view;
  Basic (the first-run view) shows rebinding, prompts, the Nintendo swap, Map my buttons and invert,
  Moderate adds speed, dead zones, rumble, mash events and gyro, Advanced adds the triggers, the
  repeat filter and the outer dead zones. A picker on the Controls screen and on the Settings menu's
  Accessibility tab, saved as `menu/controls/tier`; `show_tiers = false` turns it off.
- The demo reads the mash, repeat filter and rumble choices back at startup.
- A response curve for each stick in `KeybindAxes` (Linear, Exponential, Dynamic or Digital, with
  a strength), saved with the other axes and shown under "Look and sticks".
- `KeybindLayout`: swap the sticks (Off, Always or While aiming), the triggers and the bumpers in
  the live InputMap, with no rebinding. Saved under `layout/`, shown under "Pad layout" in the
  Basic view, and read back by the demo.
- Three pad presets: `Left-hand pad` and `Right-hand pad` move every pad binding to one half of the
  pad, with a free button on that half for an action whose button is taken; `Southpaw` trades the
  sticks and their clicks.
- `KeybindActions.lint()` names each action whose only defaults are chords or combos;
  `configure()` prints it as a warning in a game run from the editor.
- `KeybindFirstRun`: a first-run setup screen with a preset, the button prompts, the text size and
  "Map my buttons" next. Shown once (`show_once()`, the save file's `first_run/done`), opened again
  with `open()`; the demo opens it from the button beside Map my buttons.
- `KeybindPress`: press modes per action. You declare what an action answers to (`TAP`, `LONG`,
  `DOUBLE`, `RELEASE`) and ask `happened(action, gesture)` each frame; a hold never leaks a tap and
  the first tap of a double tap never fires. Players set the hold time (200 ms to 2 s), the double
  tap window (150 ms to 1 s), fast menu holds and whether long presses and double taps are on,
  saved under `press/` and shown on the Settings menu's Accessibility tab (Moderate view) once an
  action is declared. Motor assists Some makes menu holds fast; Full also turns long presses and
  double taps into plain presses. `hold_progress(action)` draws a fill ring.
- `KeybindTurbo`: turbo and auto-repeat on the actions you offer (`offer(action)`, `forbid(action)`
  for fairness). The player picks Off, While held or Auto per action and one rate (2 to 30 a
  second), saved under `turbo/` and shown on the Settings menu's Accessibility tab (Moderate view)
  once an action is offered. The game asks `fired(action)` each frame.
- The Controls screen's `device_filter` (off by default) shows only the bindings of the device in
  use, the pad's or the keyboard and mouse's, and follows the player as they switch. A "Show every
  device" box brings the rest back, and a touch screen shows every binding.
- A live circle beside each stick's dead-zone sliders on the Controls screen: the stick's push
  against its dead zone and outer dead zone, hollow while the push does not count
  (`axes_control("deadzone_left/dot")`). Xbox Elite paddles read P1 to P4 on an Xbox pad.
- Row keys `"locked"` (keys shown, never changed by the screen, a rebind, a file, a share code or a
  preset; `Refusal.LOCKED`; "Map my buttons" skips it) and `"description"` (the row's tooltip, said
  by a screen reader with its keys). A screen reader hears "changed" with a key off its default.
- `KeybindStore.events().profile_changed(name, bindings)` when the profile in use changes, from the
  Controls screen or a call; `actions_using(bindings, token)`; and rebind()'s `"reason"`, a
  `Refusal` (`RESERVED`, `FULL`, `TAKEN`) with `refusal_text()`. `KeybindAxes.look_from_actions()`
  looks from four actions with the player's dead zone, invert and speed.
- `KeybindLookFeel`: a turn boost for the look stick (extra left and right turn at full tilt, after
  a wait and a ramp the player sets, off by default) and a scope speed for the stick and the mouse
  while the game's scope is up. Saved under `look_feel/` and shown on the Controls screen's "Look
  and sticks" part: the scope speed in the Moderate view, the turn boost in Advanced.
- `KeybindPadModels`: a profile tied to a pad's model (its SDL GUID), saved under `pad_model/`.
  `watch()` switches to it and applies its keys when a pad of that model connects, and "Map my
  buttons" ties the profile it saves to the pad that mapped it. `family_defaults` gives each pad
  family its own pad keys for Reset one and Reset all; the panic reset keeps the table's defaults.
- `KeybindMotor`: one "Motor assists" choice, Off, Some or Full, on the Settings menu's Accessibility
  tab. Some and Full set mash events, the repeat filter, the stick dead zones, the trigger points,
  toggle for held actions and the Controls screen's wait for a key, all at once and through each
  class's own `read_settings()`; Off puts them back. You define each level in `KeybindMotor.levels`,
  and `unreset_keys()` and `unknown_keys(level)` name a level Off does not undo or a key nothing
  reads. Saved as `assist/motor`; a change by hand leaves no level shown.
- A row can be `"required"` (the default table marks pause): the Controls screen refuses a remove or
  a move that would leave it with no input on the device in use (`guard`), and
  `KeybindActions.required_left_without()` answers the same for a screen of your own.
- Each trigger has its own actuation point (5% to 95%, half at first), put on the InputMap at once,
  and a dead zone for `trigger_value()`; both on "Look and sticks", saved under `axes/trigger_`.

Combos:

- An action can take a combo of up to four inputs held together, on the keyboard or a pad
  (`combo:<part>&<part>`). Order does not matter. While a combo is held, the single keys and the
  smaller combos inside it stay quiet.
- The Controls screen captures one: hold the inputs, let go to end it. The row shows each part's
  glyph.
- Conflicts are checked against other combos and against modifier chords, and reported like any
  other conflict. Combos save in the same file, and an older save loads unchanged.

Profiles:

- A player keeps more than one set of keys as named profiles in the one save file, with the
  settings shared. Each profile other than the one in use keeps only the actions that differ
  from the defaults.
- `switch_profile`, `copy_profile`, `copy_preset`, `rename_profile` and `delete_profile`, with
  clear error codes. The last profile cannot be deleted.
- The Controls screen lists the profiles above the actions, with Copy, Rename, Delete and New
  from preset. `show_profiles` hides the bar. On a narrow screen the line wraps, and on a short
  one the empty notice line steps aside for the list. On a wide one the notice stands in the bottom
  bar and takes no line from the list.
- The one-hand presets put every key on one half of the keyboard, keep the gamepad and never
  take a reserved key.
- The save file is format 3. A version 2 file loads unchanged; a version 1 file loads as it is,
  and its keys become `Default`.
  A damaged `[profiles]` section counts like any other damage.

Hold or toggle:

- For an action the player holds, such as crouch or zoom, the player picks Hold or Toggle on its
  row of the Controls screen. In Toggle one press starts it and the next stops it.
- The game asks `KeybindActions.is_active(action)`, which follows the player's choice. Asking twice
  in one frame counts the press once.
- Every held row offers the choice unless it says `"can_toggle": false`; `"toggle": true` makes
  Toggle its default. The default table keeps walking as Hold only.
- The choices are saved in the settings as `toggle/<action>`, shared by every profile, and
  `read_toggles()` brings them back. `release_toggles()` lets go at a death or a cut scene, and an
  action is let go when its context is switched off.

Invert and sensitivity:

- `KeybindAxes` keeps invert and a speed (0.1 to 5.0) for the look stick's X and Y and the mouse's
  X and Y, and a round dead zone for each stick (0 to 0.9, 0.2 at first).
- With `show_axes` on, the Controls screen shows them below the actions under "Look and sticks":
  an Invert box and a speed slider per axis, a dead zone slider per stick. A pad moves a slider
  with left and right, and a change is live at once and saved.
- The game reads them through `look_from_stick()`, `move_from_stick()`, `look_from_mouse()` and
  `action_vector()`. They are saved in the settings as `axes/...`, shared by every profile, and
  `read_settings()` brings them back. The save format stays 2.

Gyro aim:

- `KeybindGyro` gives gyro aim on Godot 4.7 or later for a pad with motion sensors: on or off,
  calibrate per pad (kept by the pad's GUID), invert and a speed (0.1 to 5.0) per direction, and a
  ratchet action (`gyro_ratchet`) that pauses the aim while held or aims only while held.
- The space says which turn aims: Player space (the default, from the pad's gravity, so the aim
  is the same flat or upright), local yaw, local roll or World space. A steady slider (a deadband
  up to 10 degrees a second) fades a shaking hand's turn toward zero.
- The game reads it through `aim()`, or `aim_from_rate()` for its own rate. It is saved in the
  settings as `gyro/...`, and `read_settings()` brings it back.
- The Controls screen shows its rows under the axes only when such a pad is connected. On Godot
  4.5 and 4.6, and on a Steam Deck under Steam Input (which shows the game a pad with no
  sensors), they stay hidden and `aim()` gives zero.

The screen:

- A player with only a gamepad can change a binding, remove it and close the screen.
- The first Tab, arrow, Space, Enter or pad push puts the focus on the first row, and your game
  gets that push too. Set `auto_focus` to false if your game plays on while the screen is visible.
- A stick or d-pad that is held moves on from row to row.
- Left and right move along one row and stop at its ends, on every engine (Godot 4.8 would
  otherwise jump to the nearest button of another row).
- With more than one context, the rows are grouped by context under a translated heading.
- Reset takes an action's defaults back. Reset all asks first: "Keep my keys" has the focus and
  covers the button's place, and "Yes" does nothing in the first half second.
- Changed actions are marked, Reset shows only where something changed, and the list keeps its
  place after a change.
- The screen stops waiting for a key after six seconds. Set `capture_seconds` to 0 to wait for
  ever.
- `menu_style` switches between four looks: `TEXT` (words on your Theme), `KEYCAPS`, `COMPACT` and
  the light `PAPER`. A Theme of your own still wins. `keycaps_theme.tres` is an optional look in
  which the keys are easy to see.
- The screen and `KeybindPrompt` set their `process_mode` to `ALWAYS` when they are made, so the
  screen takes a new key with `get_tree().paused` on and can sit in a pause menu as it is. A
  `process_mode` you set yourself stays.
- Pictures of your own for the prompts: `KeybindPrompt.textures` maps a token to a `Texture2D` (a
  `"<token>@xbox"`, `@playstation`, `@switch`, `@steam_deck` or `@generic` key for one pad family
  only), and a prompt's own
  `glyph_textures` wins over it. A token without one is drawn as before.
- Translation: every word the addon shows goes through `tr()`: the screen, the names of mouse and
  pad buttons, the words in the glyphs, the save file's notices and the demo.
  `translations/rebind_ready.pot` holds every text for a translator, and a change of language
  reaches an open screen at once.
- Screen readers: every button of the Controls screen has a name a screen reader reads ("Jump,
  bound to Space"), and the screen says aloud when it waits for a key, when the wait is near its
  end, what a rebind did (moved, swapped, shared, refused, reserved), a remove, a reset, the
  "Reset all" question and the save file's notices. The Settings menu says its keep-size
  question and says it again near the end of the countdown. On Godot 4.5 or later this goes
  through AccessKit (accessible names and a live region); on an older Godot it falls back to the
  system's text to speech. A "Screen reader" switch on the Accessibility tab turns it on or off;
  it starts on when the system's screen reader is running (`KeybindSettings.screen_reader()`).
  Every spoken line goes through `tr()`. The save format is unchanged.

The demo:

- A table of nineteen actions with gamepad defaults, starting in the keycaps look. It pauses while
  the screen is open.
- Four look actions of the demo's own (I J K L and the right stick) turn the square to face where
  they point, through the stick's dead zone and the player's invert and sensitivity; let go, it
  keeps its facing.
- Button prompts for Jump, Interact and Pause, and a line that names the device in use. They
  switch between keycaps and the pad's buttons as the player switches device.
- A menu style picker and a picker for what happens when a key is taken, both usable while the
  Controls screen is open.
- Touch controls on a touch screen: a stick and Jump, Interact and Pause buttons, Pause top right.
  On a short screen they shrink to fit above the bar, and the hints keep to the prompts; the bar
  steps aside while a menu is open there, and on a narrow upright screen the menus scale down.
- A light and a dark look for the demo's own panels, ground and square (a Theme picker: Auto,
  Dark, Light), in tidy panels: the hints top left, the input readouts top right, the pickers
  along the bottom, wrapping to two rows in a small window. The Controls screen, the Settings menu
  and Map my buttons keep their menu style (the Style picker's). A ring breathes under the square and the hints fade
  back after a screen closes; both hold still with Reduced motion.
- Input readouts: each stick's raw push over its dead zones, each trigger's pull against its
  dead zone and the point where its actions fire, and the gyro's turn.
- Something to try for every feature of the guide, listed in `tests/demo_coverage.json`; a test
  fails when a feature heading has no entry, an entry's demo code is gone or its proof is
  missing. New in the demo for it: the Settings menu (F1 or a button) closed by a menu-context
  Back on Esc while Esc also pauses, crouch with hold or toggle, a Q and Space combo that spins,
  a second pad that seats player 2, the network message size of each frame, a rich-text tip with
  `[action=jump]`, a pictures picker (drawn, Kenney's, the demo's own), an Apply button switch,
  a reserved F12, profiles and share codes on the Controls screen, the panic reset and the gyro
  choices read from the save file.
- Every kind of input a binding can hold has a demo action that reacts and can be rebound: a
  key, a layout key (M marks), a mouse button and the wheel, a pad button, a stick, both
  triggers (attack, dash), a key with a modifier, Shift or a Ctrl side alone, and combos of keys
  and of pad buttons. Quick save and load keep the square's place, fullscreen and the debug line
  answer their keys. Three tests check the table, the reactions and the rebinds.
- A web export (the `Web` preset, single-threaded) that `tools/web_demo.py` in the GitHub repo
  builds and tests in headless Chromium: keys, a gamepad through the Gamepad API, and touch.

Godot 4.5 and later; tested on 4.5, 4.6, 4.7 and 4.8 on Windows, and with a real gamepad. The web
build is tested in headless Chromium with Godot 4.7, with a scripted gamepad and scripted touches.
Not tried: Linux, macOS, a phone's browser, Firefox, Safari and consoles.

## Coming from the old name

Rebind Ready was called Safe Keybinds before this release. The classes and the save file keep
their names, so Rebind Ready reads the file your players already have; the guide's section on
coming from Safe Keybinds has the five steps. Check these when you change over:

- `configure()` takes every table that Safe Keybinds took. `from_input_map()` now keeps Shift,
  Ctrl, Alt and Meta alone: the first action that has one gets it, and a warning names the others.
- `encode()` now returns a token for Ctrl, Shift, Alt and Meta alone.
- `load()` and `parse()` no longer warn about an action in the file that your table doesn't have.
- `load()` returns a line in `warnings` at each start until a player could read it. If your game
  shows `warnings` in a place of its own, call `take_notice()` there.
- Files from Safe Keybinds have no checksum until the first save with Rebind Ready.
- The text of the clash error and of the tooltips changed.
