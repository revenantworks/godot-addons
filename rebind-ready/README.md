# Rebind Ready for Godot 4

Players change keys, mouse buttons and gamepad buttons on a ready-made Controls screen. A taken
key moves and says so. Saves keep the last good copy.

![The Controls screen: Jump waits for a new key, E moves there from Interact, and the square jumps with E](media/rebind.gif)

An addon by Revenantworks™, under the Apache-2.0 licence. Its home is the GitHub repository
https://github.com/revenantworks/godot-addons, folder `rebind-ready`. The full guide is in
[`addons/rebind_ready/README.md`](addons/rebind_ready/README.md). Before this first public release
the addon had another name: the guide's section on coming from it says how to change over, and
Rebind Ready reads your players' old files.

## What it does

- One key, one action: a key that another action holds moves to the new one, and the screen says
  so.
- Actions belong to contexts (gameplay, menu, or one of your own), so Space can jump in the game
  and confirm in the menu. Actions from the Input Map sort themselves, and the screen puts each
  context under its own heading.
- Gamepad buttons, sticks and triggers bind like keys, with Xbox, PlayStation, Switch, Steam Deck
  or generic names.
- The player picks the button prompts in the Settings menu: Auto follows the pad in hand, or
  Xbox, PlayStation, Switch or Generic holds on any pad. The choice is saved with the keys.
- A Switch player can swap confirm and back, so the right face button confirms in the menus.
- Map my buttons asks for each action in turn and saves the result as a profile the player names.
- On a Steam Deck the prompts show the Deck's buttons, and the trackpads and the touch screen do
  not flip them to the keyboard.
- A player with only a gamepad can change a binding, remove it and close the screen.
- Undo takes back the last change, up to twenty of them, also after a reset of everything.
- A search box for a game with many actions finds one by its name or by the key it uses.
- Letters on the screen let a player with only a gamepad name a profile or search, and a game can
  show a keyboard of its own instead.
- The screen works in a paused game, so it can go straight into your pause menu.
- A stick or d-pad that is held moves on through the list, and stops when it goes back.
- Up to four bindings per action. S, Ctrl+S and Ctrl+Shift+S can go to three different actions.
- Combos: an action can take up to four inputs held together, such as Q and Space, on the keyboard
  or a pad. Order does not matter, and the keys inside a held combo stay quiet.
- Reset takes an action's defaults back, also from another action that has claimed one.
- Players keep more than one set of keys as named profiles, and switch, copy, rename or delete
  them on the Controls screen.
- Left-hand and right-hand presets put every key on one half of the keyboard, for a player who
  plays with one hand.
- Hold or toggle per action: a player who can't keep a key down sets crouch or zoom to Toggle,
  and your game asks one function, `KeybindActions.is_active()`.
- Invert and speed for the look stick and the mouse, and a dead zone per stick against drift, on
  the same Controls screen and in the same save file. Your camera code reads them through
  `KeybindAxes.look_from_stick()` and `look_from_mouse()`.
- Motor assists on the Settings menu: mash events as Tap, Hold or Auto, a repeat filter that drops
  the double presses of a hand that shakes, and rumble strength per player with a Test button.
  The move stick takes invert and speed too, each stick an outer dead zone and each trigger its
  own actuation point. The pad's Back button cancels a wait, and pause keeps its last button on the device in use.
- One "Motor assists" choice, Off, Some or Full, sets those assists, the dead zones, the triggers,
  toggle for held actions and the wait for a key at once. You decide what each level holds.
- A response curve for each stick, Linear, Exponential, Dynamic or Digital, with a strength: small
  pushes can move slowly for fine aim, or any push past the dead zone can count as a full one.
- Swaps for the sticks (always, or only while aiming), the triggers and the bumpers, with no
  rebinding: the save file keeps the buttons as set and the prompts show the button that fires.
- One-hand pad presets, Left-hand pad and Right-hand pad, move every pad button to one half of
  the pad, and Southpaw trades the sticks. A lint names any action whose only defaults are chords.
- A first-run setup screen, shown once before the first menu: a preset, the button prompts, the
  text size and the guided mapping next. Your own menu opens it again.
- Press modes: one button can do two jobs, a tap and a long press or a double tap, and a hold never
  leaks a tap. Players set the hold time and the double tap window, or make menu holds fast.
- Turbo on the actions you offer: it repeats while held, or starts on one press and stops on the
  next, at a rate the player sets.
- The Controls screen can show only the bindings of the device in use, keyboard or pad, and a box
  shows every device again.
- A turn boost for the look stick: held all the way to the side, the turn speeds up after a wait
  and a ramp the player sets. A scope speed slows the stick and the mouse while aiming.
- Pad models: a profile can belong to a pad's model, and it comes back when a pad of that model
  connects. The guided "Map my buttons" setup ties the profile it saves to the pad that mapped it.
- Gyro aim for a pad with motion sensors on Godot 4.7: on or off, calibrate, invert and speed per
  direction, and a button that pauses the aim while held, in the same save file. Player space
  aims the same with the pad flat or upright, and a steady slider takes out a shaking hand.
  Without sensors the gyro rows stay hidden.
- Local multiplayer for up to four players: a press on a pad joins, each player keeps their pad
  and its number, and each has keys, profiles, a save file and a Controls screen of their own.
  One player has the keyboard and mouse.
- On-screen touch buttons and sticks press the same actions as the keys, for phones, tablets and
  touch-screen PCs. Players can point each touch control at another action, and make the controls
  bigger, smaller, more see-through or hidden, in the same save file. They can drag each control
  to where their thumbs sit, resize it with its corner or a pinch, and reset the layout. On a
  touch screen the prompts show the touch control for each action.
- Network-ready input: what a player presses on one tick becomes a message of a few bytes for
  your game's own netcode, and back again at the other end. A message from a build with another
  action table is refused, not misread.
- Keys you reserve are refused, with a line that says so.
- The screen takes the Theme of your project, and the download has a keycaps theme to start
  from.
- Pictures of your own can stand in for any glyph, per key or button and per pad family, and the
  rest stay drawn.
- Kenney's CC0 prompt pictures come as an option: one call shows them, and the drawn prompts stay
  the default.
- Write `[action=jump]` in a RichTextLabel and it shows the player's key for the device in use,
  and changes on a rebind.
- A share code puts a player's keys in one line of text to pass on, with a check that catches a
  typo. The Controls screen can copy and paste one.
- The Controls screen can hold changes until the player presses Apply, and Discard or Close puts
  the last applied keys back.
- A player who bound the menu keys away starts the game with `--reset-controls`, or holds
  Ctrl+Shift+Backspace or a pad's Back and Start, and gets the default keys back. The old file is
  kept as a backup.
- The guide maps the addon to the input lines of Xbox Accessibility Guideline 107 and the Game
  Accessibility Guidelines, with the test behind each line.
- A player who uses a screen reader hears the Controls screen: each button has a name, and the
  screen says when it waits for a key, what a rebind did and what it asks.
- A Settings menu in tabs: a volume and a mute per audio bus, window mode, a window size the
  player keeps or takes back, vsync, scale, a frame cap, text size, reduced motion, a
  screen-reader switch, high contrast, a language picker and the Controls screen.
- Subtitle choices for a game that has speech: on or off, a size and a background, with a line
  that shows them, and one call puts them on your own label.
- While you build, a live view lists what each action is doing: its keys, whether it is held, and
  its last second; a release build never shows it.
- The settings go in the same save file as the keys, and a game can keep only the tabs it wants,
  even Controls alone.
- A C# project calls it too: one file,
  [`RebindReady.cs`](addons/rebind_ready/csharp/RebindReady.cs), gives typed calls, the enums and
  the signals, and the guide's [From C#](addons/rebind_ready/README.md#from-c) section has examples
  for the common jobs.
- The rules are plain functions, so you can build a screen of your own on them.
- Every word on the screen can be translated, and a template with every text is in the download.

![Jump now has E, and the line below the list says that E moved from Interact to Jump](media/02-moved.png)

## Install

Download the zip and open it somewhere outside your project. Copy only the folder
`rebind-ready-1.0.0/addons/rebind_ready` into your project's `addons` folder; don't extract the whole
zip into the project, or its README, LICENSE and other root files land there too. You don't need to
enable the plugin.

`SHA256SUMS.txt`, at the top of the zip, lists a checksum for each file, so you can check that
nothing changed on the way.

## Use

First add your actions in Project Settings > Input Map: the kit reads their names and keys from
there, and warns about a name the map lacks. `$UI` below is a CanvasLayer in your scene; call
`open_controls()` from a pause key or a Settings button.

```gdscript
var key_notice := ""

func _ready() -> void:
	KeybindActions.configure(KeybindActions.from_input_map(["move_left", "move_right", "jump"]))
	KeybindActions.install()
	var loaded := KeybindStore.load()
	KeybindStore.apply(loaded["bindings"])
	key_notice = "\n".join(loaded["warnings"])  # the Controls screen says it too
	KeybindActions.read_toggles(loaded["settings"])
	KeybindAxes.read_settings(loaded["settings"])

func open_controls() -> void:
	var controls := KeybindControls.new()
	controls.theme = preload("res://addons/rebind_ready/keycaps_theme.tres")  # optional
	controls.closed.connect(controls.queue_free)
	$UI.add_child(controls)
```

The `read_toggles` line brings back the player's hold or toggle choices (see
[Hold or toggle](addons/rebind_ready/README.md#hold-or-toggle)), and the `KeybindAxes` line their
invert, speed and dead zones (see
[Invert and sensitivity](addons/rebind_ready/README.md#invert-and-sensitivity)).

To see the demo, open `addons/rebind_ready/demo/demo.tscn` in your project's editor and press F6.
From a clone of the GitHub repo you can also open the `rebind-ready` folder as a project of its own.
WASD, the arrows or the left stick move, I J K L or
the right stick turn the square to face that way, Space or A jumps, E or X recolours, the wheel zooms, Esc or Start opens the Settings menu, where Controls leads to the Controls screen and Quit closes the demo.
Each press names itself for a moment: the key or button, its action and what it does. F1 or
the Settings button opens the Settings menu, C crouches, Q and Space together spin, and a second
pad joins as player 2; every feature in the guide has something to try in the demo. Every kind
of input has a demo action you can see and rebind: Shift alone dashes, M drops a mark, the left
mouse button or right trigger attacks, F5 and F9 save and load the square's place. On a touch
screen a stick and Jump, Interact and Pause buttons show; on a short screen the picker bar steps
aside while a menu is open, and on a narrow upright screen the menus scale down to fit. The demo
also exports for the web: `python tools/web_demo.py all`, from a clone of the GitHub repo, builds
it outside this folder (with Godot's web export templates), so a build never ships in the
package, and tests it in headless Chromium with keys, a gamepad and touch.

## Saving

Each save goes to a second file, is read back, and only then replaces the old one. The last good
save stays beside it. If the bindings file can't be read, the last good one loads and the
Controls screen says so. No addon can rule out every loss: a power cut or a failing disk can
still take both files.

![The line below the list says that the last good bindings are loaded](media/04-last-good.png)

The release check cuts the bindings file at each byte, flips a bit in each byte and kills a
saving game 200 times. Each time the last good keys have to load, or the player has to be told.
The test is in the GitHub repo.

## Limits

- Written in GDScript for Godot 4.5 and later; tested on 4.5, 4.6, 4.7 and 4.8, on Windows.
- The C# file and the guide's four C# examples compile on Godot 4.8 with .NET, three of the
  examples also run there, and a test looks up every name they call on each version.
- The new Steam Controller shows the Steam Deck's names; it has not been tried with a real one.
- Local multiplayer seats four players at most, and they share hold or toggle, stick settings and
  contexts. Player 1's plain actions and Godot's menu actions still answer every pad.
- Gyro aim needs Godot 4.7 or later and a pad with motion sensors; a Steam Deck under Steam
  Input shows the game a pad with none, so there the player uses Steam Input's own gyro.
- The touch layout editor is tested with scripted touches, not yet on a real phone.
- No networking comes with it: your game sends the input messages, and both ends need the same
  action layout.
- When the game runs twice at once, the last one to save wins, and says so when it replaces other
  keys.
- A share code's check catches typos, not tampering; any code still binds only keys your game
  allows.
- Reduced motion is a choice your game reads; the Settings menu does not calm your animations
  itself.
- High contrast styles the menu only, and the kit ships no languages: the language picker lists
  the ones your game loads.
- The download carries no tests, so your project needs no test framework; they live in the GitHub
  repository.

## Check it yourself

From a clone of the GitHub repository, in its `rebind-ready` folder, one command runs every test on
each Godot version it finds. It needs Python 3.10 and GUT 9.7.1, downloads nothing and opens no
window:

```
python addons/rebind_ready/tests/check.py --godot <folder with the Godot programs> --gut <folder addons/gut>
```

## Licence

Apache-2.0. See [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE). Use it in any game, commercial
ones included. Keep the NOTICE file (or its text) when you redistribute the plugin.

The optional prompt pictures in `addons/rebind_ready/prompts/kenney` are Kenney's Input Prompts,
by Kenney (www.kenney.nl), under CC0. Thanks to Kenney for them.

The addon comes "AS IS", without warranty of any kind, as the LICENSE says. Where the law allows,
nobody who made it is liable for what it does or fails to do in your game.

## Support

Bugs: open an issue on https://github.com/revenantworks/godot-addons with a minimal project that
shows it, and name Rebind Ready in the title. Issues are read when time allows; no reply time is
promised and no custom work is offered.

Donations help keep the work going. They buy nothing extra: every release, fix and line of source
is the same for everyone.

<a href="https://buymeacoffee.com/revenantworks"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me a Coffee" height="40"></a>
