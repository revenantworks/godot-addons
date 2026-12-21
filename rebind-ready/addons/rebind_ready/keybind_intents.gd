class_name KeybindIntents
extends RefCounted
## Network-ready input: what one player is pressing on one tick, as a message of
## a few bytes that your game's own netcode sends. Rebind Ready ships no
## networking; it makes the message, reads it back and can press it into Input.
##
##     var intent := KeybindIntents.capture(tick, my_id)
##     var bytes := KeybindIntents.encode(intent)   # send these your own way
##     ...
##     var got := KeybindIntents.decode(bytes)      # null when the bytes are bad
##     if got and got.is_pressed("jump"): ...
##
## A message is 8 bytes of header (format, player id 0 to 255, a layout id and
## a 32-bit tick), one bit per action, and one byte of strength for each stick
## or trigger that is pushed. With the default table an idle player is 10 bytes.
##
## The layout is the action table: every action in table order, and an action
## whose default keys hold a stick or trigger axis is sent with its strength.
## setup() sends only the actions you name. The layout id is a hash of the
## layout, so a message from a build with another table is refused, not misread.
##
## capture() reads the actions the way the game does: hold or toggle, and a
## context that is off sends nothing. A seated local player (KeybindPlayers) is
## read from their own actions. pack() puts the last few ticks in one packet, so
## one lost packet loses no input. Ticks wrap at 32 bits; newer() compares two.

const FORMAT := 1
const HEADER := 8
const MAX_PLAYER := 255
const MAX_PACK := 255
const TICK_MASK := 0xFFFFFFFF

static var _custom := false
static var _key := ""
static var _names: Array[String] = []
static var _analog := {}
static var _schema := 0


## What one player pressed on one tick. `values` holds only the pressed
## actions, each with its strength (above 0, up to 1).
class Intent:
	extends RefCounted
	var tick: int = 0
	var player: int = 0
	var _values := {}

	func _init(at_tick: int = 0, player_id: int = 0, values: Dictionary = {}) -> void:
		tick = at_tick & 0xFFFFFFFF
		player = player_id
		for action in values:
			var v := clampf(float(values[action]), 0.0, 1.0)
			if v > 0.0:
				_values[String(action)] = v

	## Whether `action` was down on this tick.
	func is_pressed(action: String) -> bool:
		return _values.has(action)

	## How far `action` was pushed, 0 to 1; a button reads 1 when down.
	func strength(action: String) -> float:
		return float(_values.get(action, 0.0))

	## The actions that were down: in layout order for an intent from capture()
	## or decode(), in the order given for one you made yourself.
	func pressed() -> Array[String]:
		var out: Array[String] = []
		for action in _values:
			out.append(String(action))
		return out

	## Down now and not on `before` (the player's previous tick, or null).
	func is_just_pressed(action: String, before: Intent) -> bool:
		return is_pressed(action) and (before == null or not before.is_pressed(action))

	## Down on `before` and not now.
	func is_just_released(action: String, before: Intent) -> bool:
		return before != null and before.is_pressed(action) and not is_pressed(action)

	## The same input as `other`, whatever the ticks, to the byte the message keeps.
	func same_input(other: Intent) -> bool:
		if other == null:
			return false
		var a := KeybindIntents._kept(self)
		var b := KeybindIntents._kept(other)
		if a.size() != b.size():
			return false
		for action in a:
			if not b.has(action) or b[action] != a[action]:
				return false
		return true


## Sends only `names`, in that order, with a strength for those in `analog`.
## No names goes back to the whole action table. An unknown action, a name
## twice or an analog action not in `names` is refused (ERR_INVALID_PARAMETER)
## and the layout before stays. Both ends must use the same layout.
static func setup(names: Array = [], analog: Array = []) -> Error:
	if names.is_empty():
		if not analog.is_empty():
			return ERR_INVALID_PARAMETER
		_custom = false
		_key = ""
		_layout()
		return OK
	var table := KeybindActions.names()
	var chosen: Array[String] = []
	for n in names:
		var name := String(n)
		if name.is_empty() or chosen.has(name) or not (table.has(name) or InputMap.has_action(name)):
			return ERR_INVALID_PARAMETER
		chosen.append(name)
	var flags := {}
	for a in analog:
		if not chosen.has(String(a)):
			return ERR_INVALID_PARAMETER
		flags[String(a)] = true
	_custom = true
	_set_layout(chosen, flags)
	return OK


## The actions a message holds, in order.
static func layout() -> Array[String]:
	_layout()
	return _names.duplicate()


## The layout's id (0 to 65535), sent in every message.
static func schema_id() -> int:
	_layout()
	return _schema


## What `player` is pressing now, stamped with `tick`. A player seated in
## KeybindPlayers is read from their own actions; any other id reads the plain
## actions, with hold or toggle (KeybindActions.is_active).
static func capture(tick: int, player: int = 0) -> Intent:
	_layout()
	var seated := player > 0 and KeybindPlayers.players().has(player)
	var values := {}
	for action in _names:
		var on := false
		var v := 0.0
		if seated:
			on = KeybindActions.context_enabled(KeybindActions.context_of(action)) \
				and KeybindPlayers.is_pressed(player, action)
			v = KeybindPlayers.strength(player, action)
		else:
			on = KeybindActions.is_active(action)
			v = Input.get_action_strength(action) if InputMap.has_action(action) else 0.0
		if not on:
			continue
		values[action] = _byte(v) / 255.0 if _analog.has(action) and v > 0.0 else 1.0
	return Intent.new(tick, player, values)


## The message for `intent`. Empty for null or a player id outside 0 to 255.
## An action outside the layout is left out.
static func encode(intent: Intent) -> PackedByteArray:
	var out := PackedByteArray()
	if intent == null or intent.player < 0 or intent.player > MAX_PLAYER:
		return out
	_layout()
	var n := _names.size()
	out.resize(HEADER + ((n + 7) >> 3))
	out[0] = FORMAT
	out[1] = intent.player
	out.encode_u16(2, _schema)
	out.encode_u32(4, intent.tick & TICK_MASK)
	var strengths := PackedByteArray()
	for i in n:
		var action := _names[i]
		if not intent.is_pressed(action):
			continue
		out[HEADER + (i >> 3)] |= 1 << (i & 7)
		if _analog.has(action):
			strengths.append(_byte(intent.strength(action)))
	out.append_array(strengths)
	return out


## The intent in `bytes`, or null when they are empty, cut short, too long, of
## another format or of another layout.
static func decode(bytes: PackedByteArray) -> Intent:
	var read := _read(bytes, 0)
	if read[0] == null or read[1] != bytes.size():
		return null
	return read[0]


## Whether tick `a` comes after tick `b`, across the 32-bit wrap.
static func newer(a: int, b: int) -> bool:
	var d := (a - b) & TICK_MASK
	return d != 0 and d < 0x80000000


## Up to 255 intents in one packet (send the last few ticks each time). Empty
## when there are more, or one of them cannot be sent.
static func pack(intents: Array) -> PackedByteArray:
	var out := PackedByteArray()
	if intents.size() > MAX_PACK:
		return out
	out.append(intents.size())
	for intent in intents:
		var one := encode(intent as Intent)
		if one.is_empty():
			return PackedByteArray()
		out.append_array(one)
	return out


## The intents in a packet from pack(), oldest first; [] when any byte is wrong.
static func unpack(bytes: PackedByteArray) -> Array:
	if bytes.is_empty():
		return []
	var out: Array = []
	var at := 1
	for i in bytes[0]:
		var read := _read(bytes, at)
		if read[0] == null:
			return []
		out.append(read[0])
		at = read[1]
	return out if at == bytes.size() else []


## Presses the actions `intent` holds and lets go of the rest: the plain
## actions, or the actions of seated `player`. For a game that reads Input for
## every player (a replay, or a remote player on this screen).
static func play(intent: Intent, player: int = 0) -> void:
	if intent == null:
		return
	_layout()
	for action in _names:
		var target := action if player <= 0 else KeybindPlayers.action_for(player, action)
		if not InputMap.has_action(target):
			continue
		if intent.is_pressed(action):
			Input.action_press(target, intent.strength(action) if _analog.has(action) else 1.0)
		else:
			Input.action_release(target)


static func _layout() -> void:
	if _custom:
		return
	var names := KeybindActions.names()
	var flags := {}
	for name in names:
		for token in KeybindActions.defaults_for(name):
			if String(token).begins_with("axis+") or String(token).begins_with("axis-"):
				flags[name] = true
	if _key_of(names, flags) != _key:
		_set_layout(names, flags)


static func _set_layout(names: Array[String], flags: Dictionary) -> void:
	_names = names
	_analog = flags
	_key = _key_of(names, flags)
	_schema = _key.sha256_text().substr(0, 4).hex_to_int()


static func _key_of(names: Array[String], flags: Dictionary) -> String:
	var parts := PackedStringArray()
	for name in names:
		parts.append(name + ("~" if flags.has(name) else ""))
	return "intents/1:" + ",".join(parts)


static func _byte(v: float) -> int:
	return clampi(roundi(v * 255.0), 1, 255)


## What the message keeps of `intent`: a button as 1, a strength as its byte.
static func _kept(intent: Intent) -> Dictionary:
	_layout()
	var out := {}
	for action in intent._values:
		var digital := _names.has(action) and not _analog.has(action)
		out[action] = 1 if digital else _byte(intent._values[action])
	return out


## [intent or null, the offset after it].
static func _read(bytes: PackedByteArray, at: int) -> Array:
	_layout()
	var n := _names.size()
	var mask := (n + 7) >> 3
	if at + HEADER + mask > bytes.size():
		return [null, at]
	if bytes[at] != FORMAT or bytes.decode_u16(at + 2) != _schema:
		return [null, at]
	var spare := mask * 8 - n
	if spare > 0 and (bytes[at + HEADER + mask - 1] >> (8 - spare)) != 0:
		return [null, at]
	var pos := at + HEADER + mask
	var values := {}
	for i in n:
		if (bytes[at + HEADER + (i >> 3)] & (1 << (i & 7))) == 0:
			continue
		var action := _names[i]
		if _analog.has(action):
			if pos >= bytes.size() or bytes[pos] == 0:
				return [null, at]
			values[action] = bytes[pos] / 255.0
			pos += 1
		else:
			values[action] = 1.0
	return [Intent.new(bytes.decode_u32(at + 4), bytes[at + 1], values), pos]
