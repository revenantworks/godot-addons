class_name KeybindTiers
extends RefCounted
## The Controls view: how deep the controls settings go. Basic shows what every
## player needs; Moderate adds feel; Advanced shows everything. Each tier shows
## its own settings and the ones of the tiers under it. Basic is the view of a
## first run. The player's pick is a setting of KeybindSettings, so it is saved
## with the Settings menu's choices and read back by
## KeybindSettings.read_settings(). KeybindControls and KeybindSettingsMenu show
## the picker and hide what the view leaves out; a hidden setting keeps its value
## and still works.

enum Tier { BASIC, MODERATE, ADVANCED }

## The view of a first run.
const DEFAULT := Tier.BASIC

## The key of the view in the settings of the save file.
const SAVE_KEY := "menu/controls/tier"

## The words of each view, by Tier, for a picker.
const NAMES := ["Basic", "Moderate", "Advanced"]  # i18n

## Every setting of the controls, and its one tier. "guard" (KeybindControls.guard)
## and "capture_filter" (KeybindActions.capture_abort and a row's slot_kinds) are
## yours to set as the developer; they have no row for the player.
const SETTINGS := {
	"rebinding": Tier.BASIC,  # a key or button for each action
	"hold_toggle": Tier.BASIC,  # hold or toggle, per action
	"profiles": Tier.BASIC,  # named sets of keys and the presets
	"map_my_buttons": Tier.BASIC,  # the wizard for a pad of unknown buttons
	"prompts": Tier.BASIC,  # whose button names the prompts show
	"swap_confirm": Tier.BASIC,  # the Nintendo swap of confirm and back
	"invert": Tier.BASIC,  # invert per axis, and per gyro axis under "gyro"
	"layout": Tier.BASIC,  # swap the sticks, the triggers or the bumpers (KeybindLayout)
	"touch_layout": Tier.BASIC,  # moving the on-screen controls
	"motor": Tier.BASIC,  # motor assists: Off, Some or Full (KeybindMotor)
	"view": Tier.BASIC,  # this picker
	"sensitivity": Tier.MODERATE,  # speed per axis
	"deadzone": Tier.MODERATE,  # the inner dead zone per stick
	"response_curve": Tier.MODERATE,  # a stick's response curve and its strength
	"rumble": Tier.MODERATE,  # rumble strength
	"mash": Tier.MODERATE,  # tap, hold or auto for mash events
	"press_timing": Tier.MODERATE,  # hold time, double tap window, fast menu holds (KeybindPress)
	"turbo": Tier.MODERATE,  # turbo rate and each offered action's mode (KeybindTurbo)
	"gyro": Tier.MODERATE,  # gyro aim: on, calibrate, ratchet, speed, invert
	"scope": Tier.MODERATE,  # look speed while the scope is up (KeybindLookFeel)
	"trigger": Tier.ADVANCED,  # trigger actuation point and trigger dead zone
	"repeat_filter": Tier.ADVANCED,  # the tremor filter
	"outer_deadzone": Tier.ADVANCED,  # the outer dead zone per stick
	"turn_boost": Tier.ADVANCED,  # extra turn at full tilt, its ramp and wait (KeybindLookFeel)
	"guard": Tier.ADVANCED,  # the navigation guard (developer only)
	"capture_filter": Tier.ADVANCED,  # the capture abort filter (developer only)
}


## The view the player picked; DEFAULT until one is picked or read.
static func tier() -> Tier:
	return KeybindSettings.controls_tier() as Tier


## Picks the view; one out of range is pulled in. Save it with
## KeybindStore.write_settings(KeybindSettings.settings()).
static func set_tier(value: int) -> void:
	KeybindSettings.set_controls_tier(value)


## The tier of `setting`, or -1 for a name not in SETTINGS.
static func tier_of(setting: String) -> int:
	return int(SETTINGS.get(setting, -1))


## Whether the view in use shows `setting`. A name not in SETTINGS shows.
static func shows(setting: String) -> bool:
	return tier_of(setting) <= tier()


## The settings of exactly `value`, in name order.
static func settings_in(value: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in SETTINGS:
		if SETTINGS[id] == value:
			out.append(id)
	out.sort()
	return out


## The setting that a key of the save file's settings belongs to, or "" for a
## key that is not a controls setting (audio, video, the rest of the menu).
static func setting_of_key(key: String) -> String:
	if key == SAVE_KEY:
		return "view"
	if key.begins_with(KeybindAxes.KEY):
		return _axes_setting(key.trim_prefix(KeybindAxes.KEY))
	if key.begins_with(KeybindAssist.KEY):
		var rest := key.trim_prefix(KeybindAssist.KEY)
		if rest == "motor":
			return "motor"
		if rest == "mash":
			return "mash"
		if rest == "repeat_ms":
			return "repeat_filter"
		if rest.begins_with("rumble"):
			return "rumble"
		return ""
	if key.begins_with(KeybindLayout.KEY):
		return "layout"
	if key.begins_with(KeybindPress.KEY):
		return "press_timing"
	if key.begins_with(KeybindTurbo.KEY):
		return "turbo"
	if key.begins_with(KeybindGyro.KEY):
		return "gyro"
	if key.begins_with(KeybindLookFeel.KEY):
		return "scope" if key == KeybindLookFeel.KEY + "scope" else "turn_boost"
	if key.begins_with(KeybindTouch.KEY):
		return "touch_layout"
	if key.begins_with(KeybindActions.TOGGLE_KEY):
		return "hold_toggle"
	if key == KeybindSettings.KEY + "controls/prompts":
		return "prompts"
	if key == KeybindSettings.KEY + "controls/swap_confirm":
		return "swap_confirm"
	return ""


## The setting of a control of KeybindControls' "Look and sticks" part, by its
## focus id ("stick_x/invert", "deadzone_left/outer", "gyro/enabled", ...).
static func setting_of_control(focus_id: String) -> String:
	var line := focus_id.get_slice("/", 0)
	var part := focus_id.get_slice("/", 1)
	if line == "tier":
		return "view"
	if line.begins_with("gyro"):
		return "gyro"
	if line == "touch":
		return "touch_layout"
	if line in ["turn_boost", "scope"]:
		return line
	if line in ["layout", "layout_buttons"]:
		return "layout"
	if line.begins_with("curve_"):
		return "response_curve"
	if line.begins_with("deadzone_"):
		return "outer_deadzone" if part == "outer" else "deadzone"
	if line.begins_with("trigger_"):
		return "trigger"
	if line in KeybindAxes.AXES:
		return "invert" if part == "invert" else "sensitivity"
	return ""


static func _axes_setting(rest: String) -> String:
	if rest.begins_with("curve_"):
		return "response_curve"
	if rest.begins_with("invert_"):
		return "invert"
	if rest.begins_with("sensitivity_"):
		return "sensitivity"
	if rest.begins_with("deadzone_"):
		return "deadzone"
	if rest.begins_with("outer_"):
		return "outer_deadzone"
	if rest.begins_with("trigger_"):
		return "trigger"
	return ""
