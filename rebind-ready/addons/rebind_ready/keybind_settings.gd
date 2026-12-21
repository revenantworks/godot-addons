class_name KeybindSettings
## The player's audio, video and accessibility choices: a volume and a mute per
## audio bus, the window mode, the window size, vsync, the scale of the screen, a
## frame cap, a text size, reduced motion, high contrast, subtitles, the screen reader, the
## language, the family of the button prompts and which face button confirms
## (the Nintendo swap). Rebind
## Ready keeps them in the settings of the same save file as the keys
## (KeybindStore), so one file holds every choice.
##
## The window size is used in windowed mode only. The language is a locale your
## game ships a translation for (TranslationServer); Rebind Ready ships none, so
## locales() lists what your project loaded.
##
## A choice the player never made is not stored: its value is what your game
## set (the bus volume in your bus layout, Engine.max_fps, the window's mode),
## and apply() leaves it alone.
##
## At startup, after KeybindStore.load():
##     KeybindSettings.read_settings(loaded["settings"])
##     KeybindSettings.apply()
## In play, your own code reads the accessibility choices:
##     if KeybindSettings.reduced_motion(): skip_the_screen_shake()
##     if KeybindSettings.high_contrast(): use_the_bold_palette()
##     label.add_theme_font_size_override("font_size", int(18 * KeybindSettings.text_scale()))
##     KeybindSettings.style_subtitle(caption)  # shown or not, its size, its background
## KeybindSettingsMenu is the screen that changes them.

## How the game's window fills the screen.
enum WindowMode { WINDOWED, FULLSCREEN, EXCLUSIVE }
## Whose names and pictures the pad's buttons show. AUTO follows the pad in hand
## (KeybindDevices.family: an Xbox, PlayStation, Switch, Steam Deck or generic
## pad); the others hold that family on any pad, for a player whose pad reads
## wrong or who knows another layout better.
enum PromptStyle { AUTO, XBOX, PLAYSTATION, SWITCH, GENERIC }

## The prefix of every key this class writes to the settings of the save file.
const KEY := "menu/"
## The PadStyle each PromptStyle but AUTO holds.
const _PROMPT_FAMILY := {
	PromptStyle.XBOX: KeybindActions.PadStyle.XBOX,
	PromptStyle.PLAYSTATION: KeybindActions.PadStyle.PLAYSTATION,
	PromptStyle.SWITCH: KeybindActions.PadStyle.SWITCH,
	PromptStyle.GENERIC: KeybindActions.PadStyle.GENERIC,
}
const SCALE_MIN := 0.5
const SCALE_MAX := 2.0
const TEXT_MIN := 0.75
const TEXT_MAX := 2.0
const SUBTITLE_MIN := 0.75
const SUBTITLE_MAX := 3.0
const SUBTITLE_BACK := 0.6
const FPS_MAX := 1000
## The frame caps the menu offers; 0 is no cap.
const FPS_CHOICES: Array[int] = [0, 30, 60, 120, 144, 240]
const RES_MIN := Vector2i(320, 180)
const RES_MAX := Vector2i(16384, 16384)
## The window sizes the menu offers, when they fit the screen.
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160),
]

static var _values := {}


## Forgets every choice; each value is your game's own again.
static func reset() -> void:
	_values.clear()


## The names of the audio buses of your bus layout, in order.
static func bus_names() -> Array[String]:
	var out: Array[String] = []
	for i in AudioServer.bus_count:
		out.append(AudioServer.get_bus_name(i))
	return out


## The volume of audio bus `bus`, from 0 (silent) to 1 (as loud as your layout).
static func volume(bus: String) -> float:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return 0.0
	return float(_values.get(_bus_key(bus, "volume"), clampf(db_to_linear(AudioServer.get_bus_volume_db(i)), 0.0, 1.0)))


static func set_volume(bus: String, value: float) -> void:
	if AudioServer.get_bus_index(bus) >= 0:
		_values[_bus_key(bus, "volume")] = clampf(value, 0.0, 1.0)


static func is_muted(bus: String) -> bool:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return false
	return bool(_values.get(_bus_key(bus, "mute"), AudioServer.is_bus_mute(i)))


static func set_muted(bus: String, on: bool) -> void:
	if AudioServer.get_bus_index(bus) >= 0:
		_values[_bus_key(bus, "mute")] = on


static func window_mode() -> WindowMode:
	if _values.has(KEY + "video/window_mode"):
		var stored: int = _values[KEY + "video/window_mode"]
		return stored as WindowMode
	if _has_screen():
		match DisplayServer.window_get_mode():
			DisplayServer.WINDOW_MODE_FULLSCREEN:
				return WindowMode.FULLSCREEN
			DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
				return WindowMode.EXCLUSIVE
	return WindowMode.WINDOWED


static func set_window_mode(mode: int) -> void:
	_values[KEY + "video/window_mode"] = clampi(mode, WindowMode.WINDOWED, WindowMode.EXCLUSIVE)


static func vsync() -> bool:
	if _values.has(KEY + "video/vsync"):
		return bool(_values[KEY + "video/vsync"])
	return not _has_screen() or DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED


static func set_vsync(on: bool) -> void:
	_values[KEY + "video/vsync"] = on


## The scale of everything on the screen (the window's content_scale_factor).
static func scale() -> float:
	var root := _root()
	return float(_values.get(KEY + "video/scale", root.content_scale_factor if root != null else 1.0))


## The UI size the player chose, 1 until they choose one. A game whose screens
## already follow the window's size (as the demo does) multiplies its own fit by
## this, where scale() would give back the window's factor, fit included.
static func chosen_scale() -> float:
	return float(_values.get(KEY + "video/scale", 1.0))


static func set_scale(value: float) -> void:
	_values[KEY + "video/scale"] = clampf(value, SCALE_MIN, SCALE_MAX)


## The most frames a second the game draws; 0 is no cap.
static func max_fps() -> int:
	return int(_values.get(KEY + "video/max_fps", Engine.max_fps))


static func set_max_fps(value: int) -> void:
	_values[KEY + "video/max_fps"] = clampi(value, 0, FPS_MAX)


## How much larger the player wants text: 1 is your game's own size.
static func text_scale() -> float:
	return float(_values.get(KEY + "access/text_scale", 1.0))


static func set_text_scale(value: float) -> void:
	_values[KEY + "access/text_scale"] = clampf(value, TEXT_MIN, TEXT_MAX)


## True when the player asked for less movement on the screen (shake, flashes,
## sliding menus). Your game reads it; Rebind Ready's screens do not move.
static func reduced_motion() -> bool:
	return bool(_values.get(KEY + "access/reduced_motion", false))


static func set_reduced_motion(on: bool) -> void:
	_values[KEY + "access/reduced_motion"] = on


## The size of the game's window in windowed mode. A size never chosen is the
## window's size now.
static func resolution() -> Vector2i:
	if _values.has(KEY + "video/resolution"):
		return _values[KEY + "video/resolution"]
	if _has_screen():
		return DisplayServer.window_get_size()
	var root := _root()
	return root.size if root != null else RES_MIN


static func set_resolution(size: Vector2i) -> void:
	_values[KEY + "video/resolution"] = size.clamp(RES_MIN, RES_MAX)


## The window sizes the menu offers: the common sizes that fit the screen, and
## the size in use, smallest first.
static func resolutions() -> Array[Vector2i]:
	var fit := Vector2i(RES_MAX)
	if _has_screen():
		fit = DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var out: Array[Vector2i] = []
	for size in RESOLUTIONS:
		if size.x <= fit.x and size.y <= fit.y:
			out.append(size)
	if not out.has(resolution()):
		out.append(resolution())
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x * a.y < b.x * b.y)
	return out


## True when the player asked for strong contrast: light text on dark panels and
## a focus ring you cannot miss. KeybindSettingsMenu draws it; your game reads it
## for its own screens.
static func high_contrast() -> bool:
	return bool(_values.get(KEY + "access/high_contrast", false))


static func set_high_contrast(on: bool) -> void:
	_values[KEY + "access/high_contrast"] = on


## Whether the player wants subtitles. On until the player turns them off.
static func subtitles() -> bool:
	return bool(_values.get(KEY + "access/subtitles", true))


static func set_subtitles(on: bool) -> void:
	_values[KEY + "access/subtitles"] = on


## How much larger the player wants subtitles: 1 is your game's own size. It is
## its own choice, beside the text size.
static func subtitle_scale() -> float:
	return float(_values.get(KEY + "access/subtitle_scale", 1.0))


static func set_subtitle_scale(value: float) -> void:
	_values[KEY + "access/subtitle_scale"] = clampf(value, SUBTITLE_MIN, SUBTITLE_MAX)


## How solid the dark box behind a subtitle is, 0 (none) to 1 (black).
static func subtitle_background() -> float:
	return float(_values.get(KEY + "access/subtitle_background", SUBTITLE_BACK))


static func set_subtitle_background(value: float) -> void:
	_values[KEY + "access/subtitle_background"] = clampf(value, 0.0, 1.0)


## Gives your subtitle label the player's three choices: shown or hidden, the
## size (base_size is your own) and the box behind it. The words are white with a
## black outline, so they read with no box too. Call it again after a change.
static func style_subtitle(label: Label, base_size: int = 24) -> void:
	label.visible = subtitles()
	label.add_theme_font_size_override("font_size", roundi(base_size * subtitle_scale()))
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, subtitle_background())
	box.set_content_margin_all(8)
	label.add_theme_stylebox_override("normal", box)


## True when the Controls screen and the menu speak to a screen reader
## (KeybindSpeech). Until the player picks, it is on when the system says a
## screen reader runs; headless and on engines that cannot tell, it is off.
static func screen_reader() -> bool:
	return bool(_values.get(KEY + "access/screen_reader", KeybindSpeech.reader_state() == 1))


static func set_screen_reader(on: bool) -> void:
	_values[KEY + "access/screen_reader"] = on


## The language the player picked, as a locale ("de", "pt_BR"). A language never
## picked is the one in use.
static func language() -> String:
	return String(_values.get(KEY + "access/language", TranslationServer.get_locale()))


## Picks a language; an empty locale is ignored.
static func set_language(locale: String) -> void:
	if not locale.is_empty():
		_values[KEY + "access/language"] = locale


## The languages your game ships: every locale with a translation loaded in
## TranslationServer, in order. Rebind Ready ships none of its own.
static func locales() -> Array[String]:
	var out: Array[String] = []
	for locale in TranslationServer.get_loaded_locales():
		if not out.has(locale):
			out.append(locale)
	out.sort()
	return out


## Whose button names and pictures the prompts show (PromptStyle).
static func prompt_style() -> PromptStyle:
	return int(_values.get(KEY + "controls/prompts", PromptStyle.AUTO)) as PromptStyle


## Picks the family of the prompts; one out of range is AUTO. Puts it in
## KeybindActions.pad_style at once and redraws every prompt.
static func set_prompt_style(style: int) -> void:
	_values[KEY + "controls/prompts"] = style if style >= 0 and style < PromptStyle.size() else PromptStyle.AUTO
	KeybindActions.pad_style = KeybindDevices.shown_family()
	KeybindPrompt.refresh_all()


## The family the prompts show for a pad of family `detected`: `detected` under
## AUTO, else the family the player picked.
static func prompt_family(detected: KeybindActions.PadStyle) -> KeybindActions.PadStyle:
	return _PROMPT_FAMILY.get(prompt_style(), detected)


## Whether the pad's right face button confirms and its bottom one goes back, as
## on a Nintendo Switch. Off: the bottom button (A, Cross) confirms.
static func swap_confirm() -> bool:
	return bool(_values.get(KEY + "controls/swap_confirm", false))


## Turns the Nintendo swap on or off. The Controls screen and the Settings menu
## press and go back with it at once; your own menus read confirm_button(),
## back_button() or is_pad_back().
static func set_swap_confirm(on: bool) -> void:
	_values[KEY + "controls/swap_confirm"] = on


## The Controls view the player picked, a KeybindTiers.Tier; Basic (0) until
## one is picked.
static func controls_tier() -> int:
	return int(_values.get(KEY + "controls/tier", 0))


## Picks the Controls view (KeybindTiers.set_tier); one out of range is pulled in.
static func set_controls_tier(value: int) -> void:
	_values[KEY + "controls/tier"] = clampi(value, 0, 2)


## The pad button that presses the focused button: JOY_BUTTON_A (the bottom
## one), or JOY_BUTTON_B (the right one) under the swap.
static func confirm_button() -> JoyButton:
	return JOY_BUTTON_B if swap_confirm() else JOY_BUTTON_A


## The pad button that goes back: the other of the two.
static func back_button() -> JoyButton:
	return JOY_BUTTON_A if swap_confirm() else JOY_BUTTON_B


## Whether `event` is a press of the pad's back button (back_button()).
static func is_pad_back(event: InputEvent) -> bool:
	var pad := event as InputEventJoypadButton
	return pad != null and pad.pressed and pad.button_index == back_button()


## The choices as settings for the save file:
## KeybindStore.write_settings(KeybindSettings.settings()).
static func settings() -> Dictionary:
	return _values.duplicate()


## Takes the choices from the settings of a loaded file. A value of the wrong
## kind is skipped, one out of range is pulled back in, a bus your layout no
## longer has is dropped.
static func read_settings(values: Dictionary) -> void:
	for key in values:
		if not (key is String and (key as String).begins_with(KEY)):
			continue
		var v: Variant = values[key]
		var rest := (key as String).trim_prefix(KEY)
		var num := typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
		if rest.begins_with("audio/"):
			var parts := rest.split("/")
			if parts.size() != 3:
				continue
			if parts[2] == "volume" and num:
				set_volume(parts[1], float(v))
			elif parts[2] == "mute" and typeof(v) == TYPE_BOOL:
				set_muted(parts[1], v)
			continue
		match rest:
			"video/window_mode":
				if typeof(v) == TYPE_INT:
					set_window_mode(v)
			"video/vsync":
				if typeof(v) == TYPE_BOOL:
					set_vsync(v)
			"video/scale":
				if num:
					set_scale(float(v))
			"video/max_fps":
				if typeof(v) == TYPE_INT:
					set_max_fps(v)
			"access/text_scale":
				if num:
					set_text_scale(float(v))
			"access/reduced_motion":
				if typeof(v) == TYPE_BOOL:
					set_reduced_motion(v)
			"video/resolution":
				if typeof(v) == TYPE_VECTOR2I:
					set_resolution(v)
			"access/high_contrast":
				if typeof(v) == TYPE_BOOL:
					set_high_contrast(v)
			"access/subtitles":
				if typeof(v) == TYPE_BOOL:
					set_subtitles(v)
			"access/subtitle_scale":
				if num:
					set_subtitle_scale(float(v))
			"access/subtitle_background":
				if num:
					set_subtitle_background(float(v))
			"access/screen_reader":
				if typeof(v) == TYPE_BOOL:
					set_screen_reader(v)
			"access/language":
				if typeof(v) == TYPE_STRING:
					set_language(v)
			"controls/prompts":
				if typeof(v) == TYPE_INT:
					set_prompt_style(v)
			"controls/swap_confirm":
				if typeof(v) == TYPE_BOOL:
					set_swap_confirm(v)
			"controls/tier":
				if typeof(v) == TYPE_INT:
					set_controls_tier(v)


## Puts the stored choices into the engine: bus volumes and mutes, the window
## mode, vsync, the scale, the frame cap, the window size and the language. A
## choice the player never made is left as your game set it. With no screen (a
## headless run) the window mode, vsync and the window size wait. The window
## size applies in windowed mode only.
static func apply() -> void:
	for bus in bus_names():
		var i := AudioServer.get_bus_index(bus)
		if _values.has(_bus_key(bus, "volume")):
			AudioServer.set_bus_volume_db(i, linear_to_db(float(_values[_bus_key(bus, "volume")])))
		if _values.has(_bus_key(bus, "mute")):
			AudioServer.set_bus_mute(i, bool(_values[_bus_key(bus, "mute")]))
	if _values.has(KEY + "video/max_fps"):
		Engine.max_fps = int(_values[KEY + "video/max_fps"])
	var root := _root()
	if root != null and _values.has(KEY + "video/scale"):
		root.content_scale_factor = float(_values[KEY + "video/scale"])
	if _values.has(KEY + "access/language"):
		var locale: String = _values[KEY + "access/language"]
		if TranslationServer.get_locale() != locale:
			TranslationServer.set_locale(locale)
	if not _has_screen():
		return
	if _values.has(KEY + "video/vsync"):
		var want := DisplayServer.VSYNC_ENABLED if _values[KEY + "video/vsync"] else DisplayServer.VSYNC_DISABLED
		if DisplayServer.window_get_vsync_mode() != want:
			DisplayServer.window_set_vsync_mode(want)
	if _values.has(KEY + "video/window_mode"):
		var mode := DisplayServer.WINDOW_MODE_WINDOWED
		match int(_values[KEY + "video/window_mode"]):
			WindowMode.FULLSCREEN:
				mode = DisplayServer.WINDOW_MODE_FULLSCREEN
			WindowMode.EXCLUSIVE:
				mode = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
	if _values.has(KEY + "video/resolution") and root != null \
			and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		var size: Vector2i = _values[KEY + "video/resolution"]
		if root.size != size:
			root.size = size
			root.move_to_center()


static func _bus_key(bus: String, what: String) -> String:
	return "%saudio/%s/%s" % [KEY, bus, what]


static func _root() -> Window:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root if tree != null else null


static func _has_screen() -> bool:
	return DisplayServer.get_name() != "headless"
