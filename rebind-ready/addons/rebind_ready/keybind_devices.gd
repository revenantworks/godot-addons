class_name KeybindDevices
extends RefCounted
## The one place that knows the device the player used last: the keyboard and
## mouse, a pad, with its family (Xbox, PlayStation, Switch, Steam Deck or
## generic), or the touch screen.
##
## Feed it input events with feed(event). Every KeybindPrompt and the Controls
## screen do that by themselves; call it from your own _input when you show
## neither. It is not an autoload: its state is static, and one hub object,
## events(), sends `changed` when the device or the family changes.
##
##     KeybindDevices.events().changed.connect(_on_device_changed)
##
## A stick that rests a little off its middle does not count (deadzone), nor does
## a mouse that moves a pixel or two (mouse_slop). On a Steam Deck the trackpads
## and the touch screen move the mouse while the player holds the pad, so there
## (deck_safe) mouse motion and clicks do not take the prompts from the pad; a
## key on the Deck's own keyboard or a plugged-in keyboard still does. It never changes
## KeybindActions.pad_style: copy `family` there when the names on the screen
## should follow the pad too.
##
## A touch or a drag on the screen makes it TOUCH, and the prompts show the
## on-screen KeybindTouch buttons. The mouse clicks Godot makes from a touch
## (device -1) do not take it back to the keyboard and mouse; a real mouse does.
## With deck_safe on, a touch does not take the prompts from the pad either.

## Sent on events() when the device in use or its family changes.
signal changed(kind: Kind, family: KeybindActions.PadStyle)

enum Kind { KEYBOARD_MOUSE, PAD, TOUCH }

## How far a stick or trigger must move, 0 to 1, before it counts as using the pad.
const DEADZONE := 0.25
## How far the mouse must move in one event, in pixels, before it counts.
const MOUSE_SLOP := 4.0

## USB vendor ids, as they stand in an SDL GUID (bytes 4 and 5, little-endian hex).
const _SONY := "4c05"
const _NINTENDO := "7e05"
const _VALVE := "de28"
## The product id of the Deck's own built-in pad.
const _DECK_PAD := "0512"
## The Steam Controller of 2026, which has the Deck's buttons: by cable, by
## Bluetooth and by its two dongles (SDL usb_ids.h, 0x1302 to 0x1305). The first
## Steam Controller has other names on its shoulders and is not among them.
const _STEAM_PADS: Array[String] = ["0213", "0313", "0413", "0513"]

## The device the player used last.
static var kind: Kind = Kind.KEYBOARD_MOUSE
## The family of the pad used last (also while the keyboard is in use, for the
## pad prompts a screen may still show).
static var family: KeybindActions.PadStyle = KeybindActions.PadStyle.XBOX
## The pad's device number, or -1 before any pad was used.
static var device: int = -1
## See DEADZONE.
static var deadzone: float = DEADZONE
## See MOUSE_SLOP.
static var mouse_slop: float = MOUSE_SLOP
## True when the game runs on a Steam Deck (SteamOS sets SteamDeck=1). Set it by
## hand to test the Deck rules on a desktop.
static var steam_deck: bool = OS.get_environment("SteamDeck") == "1"
## While a pad is in use, mouse motion and mouse clicks do not switch the prompts
## to the keyboard and mouse (the Deck's trackpads and touch screen send them).
## On by itself on a Steam Deck; set it for any device where the same happens.
static var deck_safe: bool = steam_deck

static var _hub: RefCounted


## The object that sends `changed`. There is one for the whole game.
static func events() -> KeybindDevices:
	if _hub == null:
		_hub = KeybindDevices.new()
	return _hub as KeybindDevices


## The family the prompts show: `family`, unless the player picked one with
## KeybindSettings.set_prompt_style. Copy this to KeybindActions.pad_style.
static func shown_family() -> KeybindActions.PadStyle:
	return KeybindSettings.prompt_family(family)


## Whether the device in use is a pad.
static func is_pad() -> bool:
	return kind == Kind.PAD


## Whether the device in use is the touch screen.
static func is_touch() -> bool:
	return kind == Kind.TOUCH


## Reads one event. Returns true when it changed the device in use or its family.
static func feed(event: InputEvent) -> bool:
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	var mouse := event is InputEventMouseMotion or event is InputEventMouseButton
	if deck_safe and kind == Kind.PAD and (mouse or touch):
		return false
	if mouse and kind == Kind.TOUCH and event.device == InputEvent.DEVICE_ID_EMULATION:
		return false  # the mouse Godot makes from a touch
	if event is InputEventScreenTouch:
		if not event.is_pressed():
			return false
		return use(Kind.TOUCH, family, device)
	if event is InputEventScreenDrag:
		return use(Kind.TOUCH, family, device)
	if event is InputEventKey or event is InputEventMouseButton:
		if not event.is_pressed() or event.is_echo():
			return false
		return use(Kind.KEYBOARD_MOUSE, family, device)
	if event is InputEventMouseMotion:
		if (event as InputEventMouseMotion).relative.length() < mouse_slop:
			return false
		return use(Kind.KEYBOARD_MOUSE, family, device)
	if event is InputEventJoypadButton:
		if not event.is_pressed():
			return false
		return use(Kind.PAD, family_of(event.device), event.device)
	if event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) < deadzone:
			return false
		return use(Kind.PAD, family_of(event.device), event.device)
	return false


## Sets the device in use by hand, for a setting of your own ("Show PlayStation
## buttons"). Sends `changed` and returns true when something changed.
static func use(new_kind: Kind, new_family: KeybindActions.PadStyle, new_device: int = -1) -> bool:
	if new_kind == kind and new_family == family and new_device == device:
		return false
	var told := new_kind != kind or new_family != family
	kind = new_kind
	family = new_family
	device = new_device
	if told:
		events().changed.emit(kind, family)
	return told


## The family of the connected pad `pad_device`, from its name, its GUID and
## whether Godot's pad database knows it.
static func family_of(pad_device: int) -> KeybindActions.PadStyle:
	# Only a pad that is plugged in can be unknown; a device id with no pad
	# behind it (a made-up event) keeps the default family.
	var known := Input.is_joy_known(pad_device) or not Input.get_connected_joypads().has(pad_device)
	return family_for(Input.get_joy_name(pad_device), Input.get_joy_guid(pad_device), known)


## The family for a pad name and an SDL GUID. The name decides when it says
## Nintendo, PlayStation, Steam Deck or a generic pad. A Valve pad is the Deck's
## own pad or the new Steam Controller, which both show Deck names, or Steam
## Input's virtual pad, which shows Deck names on a Deck and Xbox names elsewhere. Then an Xbox name, then the maker in the GUID. A pad
## Godot does not know (`known` false) is GENERIC; anything else is XBOX.
static func family_for(joy_name: String, guid: String, known: bool = true) -> KeybindActions.PadStyle:
	var name := " ".join(joy_name.to_lower().split(" ", false))
	var by_name := KeybindActions.pad_style_for_name(name)  # Nintendo, Sony, Deck, generic words
	if by_name != KeybindActions.PadStyle.XBOX:
		return by_name
	var vendor := guid.to_lower().substr(8, 4) if guid.length() >= 12 else ""
	var product := guid.to_lower().substr(16, 4) if guid.length() >= 20 else ""
	if vendor == _VALVE:
		if product == _DECK_PAD or product in _STEAM_PADS or steam_deck:
			return KeybindActions.PadStyle.STEAM_DECK
		return KeybindActions.PadStyle.XBOX
	if steam_deck and name.contains("steam virtual"):
		return KeybindActions.PadStyle.STEAM_DECK
	if name.contains("xbox") or name.contains("xinput"):
		return KeybindActions.PadStyle.XBOX
	if vendor == _SONY:
		return KeybindActions.PadStyle.PLAYSTATION
	if vendor == _NINTENDO:
		return KeybindActions.PadStyle.SWITCH
	if not known:
		return KeybindActions.PadStyle.GENERIC
	return KeybindActions.PadStyle.XBOX


## Back to the start: the keyboard and mouse, Xbox prompts (Steam Deck prompts on
## a Deck), no pad. When a pad is connected, the first one is in use. Sends nothing.
static func reset() -> void:
	kind = Kind.KEYBOARD_MOUSE
	family = KeybindActions.PadStyle.STEAM_DECK if steam_deck else KeybindActions.PadStyle.XBOX
	device = -1
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		kind = Kind.PAD
		device = pads[0]
		family = family_of(device)


static func _static_init() -> void:
	reset()
