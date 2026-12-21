class_name KeybindPlayers
extends RefCounted
## Local multiplayer: up to MAX_PLAYERS players on one machine, each with keys,
## a save file and a Controls screen of their own.
##
## A player joins with a pad (join, or join_from with the press that asked to
## join) or with the keyboard and mouse (join_keyboard). One player has the
## keyboard. Each player gets an action "pN_<name>" for every action in the
## table (action_for): its pad keys answer only that player's pad, and its keys
## and mouse buttons only the keyboard player. Read them with is_pressed,
## is_just_pressed, strength and vector.
##
## Player 1 is the plain game: their keys are the plain actions, saved in
## first_path, as with one player. The plain actions still answer every pad.
## Players 2 and up keep their keys in path_for(player) and only in their pN_
## actions.
##
## A pad that is unplugged keeps its player and its device number: the hub's
## pad_lost signal tells the game, and pad_back when a pad of that number comes
## back. If it comes back with another number, call join(device, player).
##
## Hold or toggle settings, stick settings and which contexts are on are shared
## by all players. After KeybindActions.install, configure or
## set_context_enabled, call refresh() so the players' actions follow.

## The most players this addon seats.
const MAX_PLAYERS := 4
## The prefix of a player's actions: "p2_jump" for player 2's "jump".
const PREFIX := "p%d_"

## How many players may join now, 1 to MAX_PLAYERS.
static var max_players := MAX_PLAYERS
## Player 1's save file. The others save beside it: "keybinds_p2.cfg" and so on.
static var first_path := KeybindStore.DEFAULT_PATH

static var _seats: Array[int] = []
static var _pads := {}  # player -> device number
static var _keyboard := 0  # the player with the keyboard, 0 for none
static var _bindings := {}  # player -> bindings, players 2 and up
static var _made := {}  # player -> the actions made for them
static var _hub: Hub


## The object that sends the players' signals.
class Hub extends RefCounted:
	## A player joined.
	signal joined(player: int)
	## A player left.
	signal left(player: int)
	## A player's pad was unplugged. The player keeps their seat and its number.
	signal pad_lost(player: int)
	## A player's pad came back.
	signal pad_back(player: int)

	func _init() -> void:
		Input.joy_connection_changed.connect(_on_joy_changed)

	func _on_joy_changed(device: int, connected: bool) -> void:
		var player := KeybindPlayers.player_of(device)
		if player <= 0:
			return
		if connected:
			KeybindPlayers._bind(player)
			pad_back.emit(player)
		else:
			pad_lost.emit(player)


## The hub whose signals say who joined, left, lost a pad or got it back.
static func events() -> Hub:
	if _hub == null:
		_hub = Hub.new()
	return _hub


## Seats the pad `device`. A pad that has a player keeps it. Given `player`,
## that player takes the pad (the keyboard player picks one up this way, and a
## pad that came back with a new number finds its player); otherwise the lowest
## free seat does. Returns the player, or -1 when no seat is left.
static func join(device: int, player: int = 0) -> int:
	if device < 0:
		return -1
	var had := player_of(device)
	if had > 0 and (player <= 0 or player == had):
		return had
	var seat := player if player > 0 else _free_seat()
	if seat <= 0 or seat > max_players:
		return -1
	_pads[seat] = device
	if had > 0:
		_pads.erase(had)
		_bind(had)
	_sit(seat)
	return seat


## Seats the keyboard and mouse. Only one player has them: a second call answers
## that player. Returns -1 when no seat is left.
static func join_keyboard() -> int:
	if _keyboard > 0:
		return _keyboard
	var seat := _free_seat()
	if seat <= 0:
		return -1
	_keyboard = seat
	_sit(seat)
	return seat


## Seats whoever pressed: a pad button joins that pad, a key or mouse button the
## keyboard. Anything else, a release included, answers -1.
static func join_from(event: InputEvent) -> int:
	if event == null or not event.is_pressed() or event.is_echo():
		return -1
	if event is InputEventJoypadButton:
		return join(event.device)
	if event is InputEventKey or event is InputEventMouseButton:
		return join_keyboard()
	return -1


## Frees the seat of `player` and removes their actions. Their keys stay in
## their file for the next time they join.
static func leave(player: int) -> void:
	if not _seats.has(player):
		return
	_erase_actions(player)
	_seats.erase(player)
	_pads.erase(player)
	_bindings.erase(player)
	if _keyboard == player:
		_keyboard = 0
	events().left.emit(player)


## Everyone leaves and max_players is MAX_PLAYERS again.
static func reset() -> void:
	for p in range(1, maxi(max_players, MAX_PLAYERS) + 1):
		_erase_actions(p)
	_seats.clear()
	_pads.clear()
	_bindings.clear()
	_keyboard = 0
	max_players = MAX_PLAYERS


## Binds every seated player's actions again, after the action table or a
## context changed.
static func refresh() -> void:
	for p in _seats:
		_bind(p)


## The players seated now, lowest first.
static func players() -> Array[int]:
	return _seats.duplicate()


## The device number of the pad of `player`, -1 when they have none. A pad that
## is unplugged keeps its number.
static func device_of(player: int) -> int:
	return _pads.get(player, -1)


## The player who has the pad `device`, -1 for none.
static func player_of(device: int) -> int:
	for p in _pads:
		if _pads[p] == device:
			return p
	return -1


## Whether `player` has the keyboard and mouse.
static func has_keyboard(player: int) -> bool:
	return player > 0 and _keyboard == player


## The player with the keyboard and mouse, 0 for none.
static func keyboard_player() -> int:
	return _keyboard


## The save file of `player`: first_path for player 1, and beside it
## "<name>_p<player>.<ext>" for the others.
static func path_for(player: int) -> String:
	if player <= 1:
		return first_path
	return "%s_p%d.%s" % [first_path.get_basename(), player, first_path.get_extension()]


## The action of `player` for `action`: "p2_jump".
static func action_for(player: int, action: String) -> String:
	return (PREFIX % player) + action


## The keys of `player`. Player 1's are the plain actions'; the others' are read
## from their file the first time.
static func bindings_of(player: int) -> Dictionary:
	if player <= 1:
		return KeybindStore.from_input_map()
	if not _bindings.has(player):
		_bindings[player] = KeybindStore.load(path_for(player))["bindings"]
	return (_bindings[player] as Dictionary).duplicate(true)


## Gives `player` these keys. Player 1's go on the plain actions as well. A
## player who is not seated gets them when they join.
static func apply(player: int, bindings: Dictionary) -> void:
	if player <= 1:
		KeybindStore.apply(bindings)
	else:
		_bindings[player] = bindings.duplicate(true)
	if _seats.has(player):
		_bind(player)


## Whether the action of `player` is held.
static func is_pressed(player: int, action: String) -> bool:
	var mine := action_for(player, action)
	return InputMap.has_action(mine) and Input.is_action_pressed(mine)


## Whether the action of `player` went down this frame.
static func is_just_pressed(player: int, action: String) -> bool:
	var mine := action_for(player, action)
	return InputMap.has_action(mine) and Input.is_action_just_pressed(mine)


## How far the action of `player` is pushed, 0 to 1.
static func strength(player: int, action: String) -> float:
	var mine := action_for(player, action)
	return Input.get_action_strength(mine) if InputMap.has_action(mine) else 0.0


## Input.get_vector over the actions of `player`.
static func vector(player: int, left: String, right: String, up: String, down: String) -> Vector2:
	for a in [left, right, up, down]:
		if not InputMap.has_action(action_for(player, a)):
			return Vector2.ZERO
	return Input.get_vector(action_for(player, left), action_for(player, right),
		action_for(player, up), action_for(player, down))


static func _free_seat() -> int:
	for p in range(1, max_players + 1):
		if not _seats.has(p):
			return p
	return -1


static func _sit(player: int) -> void:
	var new := not _seats.has(player)
	if new:
		_seats.append(player)
		_seats.sort()
	_bind(player)
	if new:
		events().joined.emit(player)


## Writes the pN_ actions of `player`: pad keys on their pad alone, keys and
## mouse buttons only for the keyboard player. A context that is off binds
## nothing, as with the plain actions.
static func _bind(player: int) -> void:
	var keys := bindings_of(player)
	var pad := device_of(player)
	for row in KeybindActions.actions:
		var name: String = row["name"]
		var mine := action_for(player, name)
		var deadzone := InputMap.action_get_deadzone(name) if InputMap.has_action(name) else 0.5
		if InputMap.has_action(mine):
			InputMap.action_erase_events(mine)
			InputMap.action_set_deadzone(mine, deadzone)
		else:
			InputMap.add_action(mine, deadzone)
			if not _made.has(player):
				_made[player] = []
			(_made[player] as Array).append(mine)
		if not KeybindActions.context_enabled(row["context"]) or not KeybindActions.binds_now(row):
			continue
		for token in keys.get(name, row["defaults"]):
			if KeybindActions.is_combo(token):
				continue  # combos are for the shared actions, not per player
			if KeybindActions.is_pad_token(token):
				var event := KeybindActions.decode(KeybindLayout.flip_token(token))
				if event == null or pad < 0:
					continue
				event.device = pad
				InputMap.action_add_event(mine, event)
			elif has_keyboard(player):
				KeybindActions.add_to_input_map(mine, token)


static func _erase_actions(player: int) -> void:
	for action in _made.get(player, []):
		if InputMap.has_action(action):
			InputMap.erase_action(action)
	_made.erase(player)
