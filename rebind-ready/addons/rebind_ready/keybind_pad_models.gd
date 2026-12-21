class_name KeybindPadModels
extends RefCounted
## Profiles tied to a pad's model, and Reset defaults for each pad family.
##
## A pad's model is its SDL GUID (Input.get_joy_guid): every pad of the same make
## and model has the same one, so an arcade stick, a pad held a special way and a
## one-hand controller can each have their own keys. link(model, profile) ties a
## profile (KeybindStore.profile_names) to a model, and the save file keeps the
## link in its settings, under "pad_model/". When a pad of that model connects,
## follow() switches to its profile. Call watch() once and Rebind Ready does that
## by itself, applies the keys and sends `switched`. "Map my buttons"
## (KeybindWizard) links the profile it saves to the pad the player mapped it with.
##
## At startup, after KeybindStore.load():
##     KeybindPadModels.read_settings(loaded["settings"])
##     KeybindPadModels.watch()
##
## Your game can also give each pad family its own defaults, for Reset to put
## back: `family_defaults`, a family and the pad keys of the actions it changes.
## The keyboard and mouse keys of a row always come from the action table.
##     KeybindPadModels.family_defaults = {
##         KeybindActions.PadStyle.SWITCH: {"jump": ["joy:-:1"]}}
## KeybindStore.reset_all() and reset_action() then use the family of the pad in
## use (KeybindDevices.family). With `family_defaults` empty they are the table's
## defaults, as before.

## Sent on events() when watch() switched the profile for a pad that connected.
signal switched(profile: String, device: int)

## The prefix of every key this class writes to the settings of the save file.
const KEY := "pad_model/"

## The pad keys each family's Reset puts back, over the action table's: one
## family (KeybindActions.PadStyle) to {action: [pad tokens]}. Tokens that are
## not pad tokens, or not valid, are left out.
static var family_defaults: Dictionary = {}

## A test seam: device -> model. Empty reads Input.get_joy_guid.
static var model_probe: Callable = Callable()

static var _links: Dictionary = {}
static var _watched := ""
static var _watching := false
static var _hub: RefCounted


## The object that sends `switched`. There is one for the whole game.
static func events() -> KeybindPadModels:
	if _hub == null:
		_hub = KeybindPadModels.new()
	return _hub as KeybindPadModels


## Forgets every link and family default and stops watching. For tests and a
## fresh start; the save file keeps its links.
static func reset() -> void:
	_links.clear()
	family_defaults = {}
	model_probe = Callable()
	unwatch()


## The model of the connected pad `device`, or "" when there is none.
static func model_of(device: int) -> String:
	if model_probe.is_valid():
		return str(model_probe.call(device))
	if device < 0 or not Input.get_connected_joypads().has(device):
		return ""
	return Input.get_joy_guid(device)


## Ties `profile` to the pad model `model` and writes the link to the save file.
## ERR_INVALID_PARAMETER: `model` is blank. ERR_DOES_NOT_EXIST: no profile has
## that name. Otherwise KeybindStore.set_setting()'s error.
static func link(model: String, profile: String, path: String = KeybindStore.DEFAULT_PATH) -> Error:
	model = model.strip_edges()
	if model == "":
		return ERR_INVALID_PARAMETER
	if not KeybindStore.profile_names(path).has(profile):
		return ERR_DOES_NOT_EXIST
	_links[model] = profile
	return KeybindStore.set_setting(KEY + model, profile, path)


## Takes the link of `model` away, in the save file too.
static func unlink(model: String, path: String = KeybindStore.DEFAULT_PATH) -> Error:
	if not _links.has(model):
		return OK
	_links.erase(model)
	return KeybindStore.set_setting(KEY + model, "", path)


## The profile tied to `model`, or "".
static func profile_for(model: String) -> String:
	return _links.get(model, "")


## Every link: model to profile.
static func links() -> Dictionary:
	return _links.duplicate()


## The links as settings of the save file.
static func settings() -> Dictionary:
	var out := {}
	for model: String in _links:
		out[KEY + model] = _links[model]
	return out


## Reads the links from the settings of a loaded file. A blank profile is a link
## taken away; a value of the wrong type is left out.
static func read_settings(values: Dictionary) -> void:
	for key: Variant in values:
		if typeof(key) != TYPE_STRING or not (key as String).begins_with(KEY):
			continue
		var model := (key as String).trim_prefix(KEY).strip_edges()
		var value: Variant = values[key]
		if model == "" or typeof(value) != TYPE_STRING:
			continue
		if (value as String).strip_edges() == "":
			_links.erase(model)
		else:
			_links[model] = value


## Switches to the profile tied to the model of pad `device`, when it has one
## and it is not already in use. Returns {"error", "bindings", "profile"}: the
## keys to apply and the profile switched to, or `bindings` and "" when nothing
## changed. ERR_DOES_NOT_EXIST: the tied profile was deleted.
static func follow(bindings: Dictionary, device: int, path: String = KeybindStore.DEFAULT_PATH) -> Dictionary:
	var none := {"error": OK, "bindings": bindings, "profile": ""}
	var profile := profile_for(model_of(device))
	if profile == "" or profile == KeybindStore.active_profile(path):
		return none
	if not KeybindStore.profile_names(path).has(profile):
		none["error"] = ERR_DOES_NOT_EXIST
		return none
	var r := KeybindStore.switch_profile(bindings, profile, path)
	return {"error": r["error"], "bindings": r["bindings"], "profile": profile if r["error"] == OK else ""}


## Follows every pad that connects from now on: the saved keys go under the
## profile in use, the pad's profile is applied and `switched` is sent. A pad
## already connected is followed at once.
static func watch(path: String = KeybindStore.DEFAULT_PATH) -> void:
	_watched = path
	if not _watching:
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
		_watching = true
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		_on_joy_connection_changed(pads[0], true)


## Stops following pads.
static func unwatch() -> void:
	if _watching and Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)
	_watching = false


## Whether watch() is on.
static func watching() -> bool:
	return _watching


static func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected or profile_for(model_of(device)) == "":
		return
	var saved: Dictionary = KeybindStore.load(_watched, false)["bindings"]
	var r := follow(saved, device, _watched)
	if r["profile"] == "":
		return
	KeybindStore.apply(r["bindings"])
	events().switched.emit(r["profile"], device)


## What Reset puts back for `action` on a pad of `family` (-1: the family in
## use): the table's keyboard and mouse keys, then the family's pad keys when
## `family_defaults` has them, else the table's pad keys.
static func reset_defaults(action: String, family: int = -1) -> Array:
	var base := KeybindActions.defaults_for(action)
	if family < 0:
		family = KeybindDevices.family
	var fam: Variant = family_defaults.get(family)
	var own: Variant = (fam as Dictionary).get(action) if fam is Dictionary else null
	if not own is Array:
		return base
	var out: Array = base.filter(func(t: String) -> bool: return not KeybindActions.is_pad_token(t))
	for t: Variant in own:
		if t is String and KeybindActions.is_valid(t) and KeybindActions.is_pad_token(t) and not out.has(t):
			out.append(t)
	return out.slice(0, KeybindActions.MAX_BINDINGS)


## Every action back to its defaults for `family` (-1: the family in use): the
## table's, then each action `family_defaults` names gets its reset_defaults(),
## and an action that held one of those pad keys by default gives it up.
static func reset_all(family: int = -1) -> Dictionary:
	var out := {}
	for name in KeybindActions.names():
		out[name] = KeybindActions.defaults_for(name)
	if family < 0:
		family = KeybindDevices.family
	var fam: Variant = family_defaults.get(family)
	if not fam is Dictionary:
		return out
	for name in KeybindActions.names():
		if (fam as Dictionary).has(name):
			out = KeybindStore.reset_action(out, name, family)
	return out
