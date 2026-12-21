class_name KeybindStore
extends RefCounted
## Saving and loading the player's bindings, and the rules for changing them.
##
## `bindings` everywhere in this file is a plain Dictionary: one action name
## to its Array of tokens (see KeybindActions for the token grammar). It is the
## one source of truth once loaded. Whether an action differs from its default
## is always answered by comparing with KeybindActions.defaults_for(), and that
## comparison is what save() uses to decide what to write.
##
## The file is a ConfigFile:
##   [meta]      checksum, version (the file format, VERSION), and notice: what
##               the player has not read yet
##   [bindings]  only the actions that differ from their defaults, and whatever
##               the file holds for actions this version of the game doesn't have
##   [settings]  any other values your game keeps here (get_setting/set_setting)
##   [end]       shows that the file was not cut short
##
## What load() does with it:
## - The checksum fits, or there is none (version 1.0.0 wrote none): it loads.
## - The checksum does not fit, but everything in it can be read: somebody
##   edited the file. It loads, with a warning.
## - It cannot be read: the last good save beside it (`<path>.bak`) loads, or
##   the defaults when there is none, with a warning. The damaged file is kept
##   as `<path>.bad`, `.bad2` and so on.
## - A `<path>.tmp` beside it is a save that never finished: the newer whole one
##   of the two loads, with a warning.
## - Another program holds it, or a newer version of the game wrote it, however
##   that one checks its files: it stays as it is, and save() refuses with an Error until that has changed.
## An action only another version of the game has (a beta, or one you removed)
## keeps its entry through every save(), reset_all() included. It holds no key
## here and is not mentioned; it counts again when the action is back.
## A warning is kept in the file itself and returned by every load() until
## take_notice(), which the Controls screen calls once a player can read it.
## A power cut or a failing disk can still lose a save.
##
## The rules:
## - One token belongs to at most one action. Binding a taken token moves it
##   (rebind() returns the action that lost it as "displaced").
## - An action holds at most MAX_BINDINGS tokens.
## - Reset puts an action back to its defaults, and takes them back from any
##   action that has since claimed one: the player asked for the default.
## - In a file, an action the player changed beats an action still at its
##   default; between two changed actions, the earlier one in the table wins.

## The file format. Version 2 added profiles, version 3 combos ("combo:"
## tokens), version 4 the Nintendo swap of the pad's confirm and back buttons
## (the setting menu/controls/swap_confirm). A version 1, 2 or 3 file loads as
## is. A game of version 3 or older takes a version 4 file as newer and leaves
## it alone, so it never confirms with the button the player uses to go back.
const VERSION := 4

## The profile a file without profiles has, and the name it starts with.
const DEFAULT_PROFILE := "Default"  # i18n

## What rebind() does when the key the player picks belongs to another action.
## MOVE takes it from that action. SWAP gives that action the key it replaces.
## REFUSE keeps every key where it is and names the holder. ALLOW_BOTH lets
## both actions have it. A reserved key is refused under every rule.
enum ConflictRule { MOVE, SWAP, REFUSE, ALLOW_BOTH }

## Why rebind() said no, in its result's "reason". NONE: it did not say no.
## RESERVED: the key is reserved. FULL: the action already holds MAX_BINDINGS
## keys. TAKEN: another action holds the key and the rule is REFUSE (the result's
## "holder" names it). LOCKED: the action is locked, or the key belongs to a
## locked action ("holder" names it) and the rule is not ALLOW_BOTH.
enum Refusal { NONE, RESERVED, FULL, TAKEN, LOCKED }

const _REFUSAL_TEXTS := {
	Refusal.RESERVED: "The game needs that key, so you can't use it.",  # i18n
	Refusal.FULL: "That's the most keys this action can have.",  # i18n
	Refusal.TAKEN: "Something else already uses that key.",  # i18n
	Refusal.LOCKED: "That key can't be changed.",  # i18n
}

## Sent when the profile in use changes: a switch, a new profile put in use,
## the one in use renamed, or deleted so another takes its place. `bindings`
## are the keys now in use; apply them if your game holds its own copy.
## Connect through events(): KeybindStore.events().profile_changed.connect(...)
signal profile_changed(name: String, bindings: Dictionary)

static var _hub: RefCounted


## The object that sends profile_changed. There is one for the whole game.
static func events() -> KeybindStore:
	if _hub == null:
		_hub = KeybindStore.new()
	return _hub as KeybindStore


## The words for a refusal, in English, for a message or tr(): "" for NONE.
static func refusal_text(reason: Refusal) -> String:
	return _REFUSAL_TEXTS.get(reason, "")


## The rule load() and parse() read a file with: under ALLOW_BOTH a key two
## actions share stays with both; under the others the first action in the
## table keeps it. KeybindControls sets it from its own conflict_rule.
static var conflict_rule: ConflictRule = ConflictRule.MOVE
const DEFAULT_PATH := "user://keybinds.cfg"
const MAX_BINDINGS := KeybindActions.MAX_BINDINGS

## What a player reads when load() could not simply load the file. Each is one
## whole sentence, so a translation can use it as its key. They are in
## translations/rebind_ready.pot; the Controls screen shows them through tr().
# i18n: begin
const _UNREADABLE_NOTICE := "We couldn't read your saved keys, so you're back to the defaults."
const LAST_GOOD_NOTICE := "We couldn't read your saved keys, so you have the last good ones. Your latest change may be missing."
const UNFINISHED_NOTICE := "The last save didn't finish. Have a quick look at your keys."
const OTHER_GAME_NOTICE := "Another copy of the game changed your keys too. Have a quick look at them."
const CHANGED_NOTICE := "Your keys were changed outside the game. Have a quick look at them."
const HELD_NOTICE := "Another program is using the file with your keys. We'll save when it's free."
const NEWER_NOTICE := "Your keys are from a newer version of the game. They're safe, but new changes won't be saved."
const PANIC_NOTICE := "Your controls are back to the defaults. Your old keys are safe in a backup."
const SHARE_NOT_CODE := "That isn't a controls code."
const SHARE_DAMAGED := "That code doesn't work. Check for a typo or a missing piece."
const SHARE_NEWER := "That code is from a newer version of the game."
# i18n: end

## Share codes start with this, then the code's version.
const SHARE_PREFIX := "RR"
const SHARE_VERSION := 1
## The longest code from_share_code() reads, so a pasted page cannot stall it.
const SHARE_MAX := 8192

## The launch option that puts every control back to its default (see
## panic_reset_if_asked()). Steam players add it under Launch Options.
const PANIC_FLAG := "--reset-controls"
## Keys that, all held as the game starts, ask for the same reset:
## Ctrl+Shift+Backspace.
static var panic_keys: Array = ["key:-:%d" % KEY_CTRL, "key:-:%d" % KEY_SHIFT, "key:-:%d" % KEY_BACKSPACE]
## Pad buttons that, all held as the game starts, ask for it: View and Menu on
## an Xbox pad, Select and Start on others.
static var panic_pad: Array = ["joy:-:%d" % JOY_BUTTON_BACK, "joy:-:%d" % JOY_BUTTON_START]

## How many damaged files are kept beside the bindings file. The last name is
## used again after that.
const MAX_BAD_FILES := 5

enum _File { MISSING, HELD, GOOD, EDITED, DAMAGED, NEWER }

# path -> what a player has not read yet, "" when all was well.
static var _notices := {}
# path -> {"base", "touched"}: the file was held at load(), so the game plays
# with other keys than the file holds. save() then changes only what the player
# touched.
static var _held := {}
# path -> a list of the [bindings] this game last read or wrote there, of the
# actions it has. Others in the file are from a second copy of the game.
static var _saw := {}


## Reads the bindings file. Returns {"bindings", "settings", "warnings"}:
## the bindings for every action in the table, the [settings] section as a
## Dictionary, and the notices a player should see (empty when all is well).
## A missing file reads as defaults with no warning. The top of this file says
## what happens to a damaged, edited, held or newer one. While `quarantine` is
## true, a damaged file is renamed to `<path>.bad` and the last good save takes
## its place. Pass quarantine = false from tests and tools that must not touch a
## real file.
static func load(path: String = DEFAULT_PATH, quarantine: bool = true) -> Dictionary:
	var found := _find(path, 10)
	var notice := _lines(_kept_notice(path, found) + "\n" + found["notice"])
	var use: Dictionary = found["use"]
	var result := {"bindings": _defaults_map(KeybindActions.actions), "settings": {}, "warnings": []}
	if not use.is_empty():
		result = parse(use["cfg"], KeybindActions.actions)
	if quarantine:
		_repair(path, found, notice)
	notice = _lines(notice + "\n" + found["now"])
	_notices[path] = _lines(notice + "\n" + "\n".join(result.get("keyless", [])))
	_held.erase(path)
	# An unfinished save may stay beside the file it could not replace: both are known.
	_saw[path] = [_known(found["live"]["cfg"]), _known(use["cfg"]) if not use.is_empty() else {}]
	if found["live"]["state"] == _File.HELD:
		_saw.erase(path)
		_held[path] = {"base": (result["bindings"] as Dictionary).duplicate(true), "touched": {}}
	var warnings: Array[String] = []
	for line in notice.split("\n", false):
		push_warning("KeybindStore: " + line)
		warnings.append(line)
	warnings.append_array(result["warnings"])
	return {"bindings": result["bindings"], "settings": result["settings"], "warnings": warnings}


## What the last load() or save() of `path` found that no player has read yet,
## one sentence a line, "" when all is well.
static func last_notice(path: String = DEFAULT_PATH) -> String:
	return _notices.get(path, "")


## last_notice(), for a game that shows it to the player now: it is taken out of
## the file, so no later load() returns it. A file that is still held or from a
## newer version is said again, because that is still so.
static func take_notice(path: String = DEFAULT_PATH) -> String:
	var said := last_notice(path)
	if said == "":
		return ""
	var found := _find(path, 5)
	var live: Dictionary = found["live"]
	_notices[path] = found["now"]
	if live["state"] in [_File.GOOD, _File.EDITED] and found["use"] == live:
		var noticed := _lines(_kept_notice(path, found) + "\n" + found["notice"])
		if noticed != "":
			_write(path, live["cfg"], _lines(noticed, said))
	return said


## Whether another program held the file at the last load(), so that the game
## plays with other keys than the file holds. After the next save() that returns
## OK, load() gives you the file's keys with the player's changes.
static func is_waiting(path: String = DEFAULT_PATH) -> bool:
	return _held.has(path)


## Writes the bindings that differ from their defaults, plus [meta] version.
## [settings] keeps every value already in the file, with the values in
## `settings` written over them. Returns the write's error (OK on success).
## ERR_BUSY: another program holds the file, try again later.
## ERR_FILE_UNRECOGNIZED: a newer version wrote it. Neither touches the file.
## When the file was held at load() and is free now, its own keys are kept and
## only the actions changed since then are written over them.
static func save(bindings: Dictionary, settings: Dictionary = {}, path: String = DEFAULT_PATH) -> Error:
	return _save_with(bindings, settings, path, null)


## save() with the profiles to write: `shelf` {"active", "saved"}, or null to
## keep the file's own.
static func _save_with(bindings: Dictionary, settings: Dictionary, path: String, shelf: Variant) -> Error:
	var found := _find(path, 5)
	var err := _make_way(path, found)
	if err != OK:
		return err
	var use: Dictionary = found["use"]
	var old: ConfigFile = use["cfg"] if not use.is_empty() else ConfigFile.new()
	var keys := bindings
	if _held.has(path) and not use.is_empty():
		keys = _over(path, bindings, parse(old, KeybindActions.actions)["bindings"])
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	for row in KeybindActions.actions:
		var name: String = row["name"]
		var current: Array = keys.get(name, row["defaults"])
		if current != row["defaults"]:
			cfg.set_value("bindings", name, current)
	var in_file := _section(old, "bindings")
	for name in in_file:
		if KeybindActions.row_of(name).is_empty():
			cfg.set_value("bindings", name, in_file[name])
	var merged := _section(old, "settings")
	merged.merge(settings, true)
	for key in merged:
		cfg.set_value("settings", key, merged[key])
	if shelf == null:
		if old.has_section_key("meta", "profile"):
			cfg.set_value("meta", "profile", old.get_value("meta", "profile"))
		if old.has_section_key("profiles", "saved"):
			cfg.set_value("profiles", "saved", old.get_value("profiles", "saved"))
	else:
		if shelf["active"] != DEFAULT_PROFILE:
			cfg.set_value("meta", "profile", shelf["active"])
		if not (shelf["saved"] as Dictionary).is_empty():
			cfg.set_value("profiles", "saved", shelf["saved"])
	var notice := _carried(path, found)
	var live: Dictionary = found["live"]
	if _saw.has(path) and live["state"] == _File.GOOD and not _known(live["cfg"]) in _saw[path] + [_known(cfg)]:
		notice = _lines(notice + "\n" + OTHER_GAME_NOTICE)
	err = _write(path, cfg, notice)
	if err == OK:
		_notices[path] = notice
		_saw[path] = [_known(cfg)]
	return err


## The pure parse behind load(). `cfg` is an already-loaded ConfigFile;
## `action_rows` is the table (KeybindActions.actions). Returns {"bindings",
## "settings", "warnings", "invalid"}. "invalid" true means the whole file is
## judged unreadable (a missing, non-int, newer or below 1 [meta] version),
## and the bindings are then plain defaults. An older version is migrated first.
static func parse(cfg: ConfigFile, action_rows: Array[Dictionary]) -> Dictionary:
	if not cfg.has_section_key("meta", "version"):
		return _invalid_result(action_rows)
	var version = cfg.get_value("meta", "version", -1)
	if typeof(version) != TYPE_INT:
		return _invalid_result(action_rows)
	if version > VERSION or version < 1:
		return _invalid_result(action_rows)
	if version < VERSION:
		cfg = migrate(version, cfg)

	var warnings: Array[String] = []
	var bindings := _defaults_map(action_rows)
	var overridden: Array[String] = []
	var claimed := {}  # token -> the action names that hold it, in table order (file against file)
	var lost := {}  # action name -> its first token that an earlier action holds
	for row in action_rows:
		if bool(row.get("locked", false)):  # its defaults, first, whatever the file says
			for tok in row["defaults"]:
				(claimed.get_or_add(tok, []) as Array).append(row["name"])
			overridden.append(row["name"])

	for row in action_rows:
		var name: String = row["name"]
		if bool(row.get("locked", false)):
			continue
		if not cfg.has_section_key("bindings", name):
			continue
		var raw = cfg.get_value("bindings", name)
		if typeof(raw) != TYPE_ARRAY:
			continue  # keeps its default
		var any_valid := false
		var valid_tokens: Array[String] = []
		for tok in raw:
			if typeof(tok) != TYPE_STRING:
				continue
			if not KeybindActions.is_valid(tok):
				continue
			if KeybindActions.holds(KeybindActions.reserved, tok):
				continue
			any_valid = true
			if conflict_rule != ConflictRule.ALLOW_BOTH and _taken_in_context(claimed, tok, name):
				lost.get_or_add(name, tok)
				continue  # an earlier action of its context already took it
			if valid_tokens.size() >= MAX_BINDINGS:
				# A hand-edited file can list more than the cap. Extra tokens are
				# dropped, not the whole entry, and stay unclaimed so a later
				# action may still have them.
				continue
			valid_tokens.append(tok)
			(claimed.get_or_add(tok, []) as Array).append(name)
		if not any_valid and not (raw as Array).is_empty():
			continue  # every token was unusable: keep the default
		bindings[name] = valid_tokens
		overridden.append(name)

	bindings = resolve(bindings, overridden)

	# A new action whose default key the player gave to another one, or an
	# action of a beta whose key another one took while the beta was away.
	var keyless: Array[String] = []
	for row in action_rows:
		var name: String = row["name"]
		var wanted: Array = row["defaults"]
		if overridden.has(name):
			wanted = [lost[name]] if lost.has(name) else []
		if wanted.is_empty() or not (bindings[name] as Array).is_empty():
			continue
		for other in action_rows:
			if other["name"] == owner_of(bindings, wanted[0], name):
				keyless.append(KeybindActions.translated("%s has no key yet, because %s is used for %s.") % [
						KeybindActions.translated(row.get("label", name)), KeybindActions.label(wanted[0]),
						KeybindActions.translated(other.get("label", other["name"]))])
	for k in keyless:
		push_warning("KeybindStore: " + k)
	warnings.append_array(keyless)

	var settings := {}
	if cfg.has_section("settings"):
		for key in cfg.get_section_keys("settings"):
			settings[key] = cfg.get_value("settings", key)

	return {
		"bindings": bindings,
		"settings": settings,
		"warnings": warnings,
		"keyless": keyless,
		"invalid": false,
	}


## Whether an action that shares a context with `action` (see
## KeybindActions.share_context) already holds `tok` in `claimed`.
static func _taken_in_context(claimed: Dictionary, tok: String, action: String) -> bool:
	for other in claimed:
		if not KeybindActions.same_key(other, tok):
			continue
		for holder in claimed[other]:
			if KeybindActions.share_context(action, holder):
				return true
	return false


## Lifts a file of an older version to VERSION and returns it. Version 2 only
## added profiles, so a version 1 file keeps every entry: it holds the one
## profile, DEFAULT_PROFILE. Versions 3 (combos) and 4 (the Nintendo swap) only
## added what an older file has none of: no swap is the old layout, bottom
## button confirms. The next format change adds its step here.
static func migrate(from_version: int, cfg: ConfigFile) -> ConfigFile:
	if from_version < VERSION:
		cfg.set_value("meta", "version", VERSION)
	return cfg


## Puts `bindings` into the live InputMap. Every action of the table has its
## events erased and re-added, so no stale event lingers. An action missing
## from `bindings` gets its defaults; a dev_only row binds nothing while
## KeybindActions.dev_keys is off. An action of a context that is off (see
## KeybindActions.set_context_enabled) binds nothing yet and keeps its tokens
## for when the context comes back on.
static func apply(bindings: Dictionary) -> void:
	for row in KeybindActions.actions:
		var name: String = row["name"]
		KeybindActions.clear_events(name)
		if not KeybindActions.context_enabled(row["context"]):
			KeybindActions.park(name, bindings.get(name, row["defaults"]))
			continue
		if not KeybindActions.binds_now(row):
			continue
		var tokens: Array = bindings.get(name, row["defaults"])
		for token in tokens:
			KeybindActions.add_to_input_map(name, token)
	KeybindAxes.apply_triggers()


## The bindings the live InputMap holds now, for every action in the table.
## A dev_only row that is unbound only because dev_keys is off reads as its
## defaults, so a save never writes it as unbound; an action of a context that
## is off reads the keys it keeps for when the context comes back.
static func from_input_map() -> Dictionary:
	var out := {}
	for row in KeybindActions.actions:
		var name: String = row["name"]
		if not KeybindActions.context_enabled(row["context"]):
			out[name] = KeybindActions.parked_tokens(name)
		elif not KeybindActions.binds_now(row):
			out[name] = (row["defaults"] as Array).duplicate()
		else:
			out[name] = KeybindActions.tokens_in_map(name)
	return out


## The action that holds `token`, or "" when it is free. Given `action`, only
## the actions that share a context with it count (see
## KeybindActions.share_context): the holder that would clash with it.
static func owner_of(bindings: Dictionary, token: String, action: String = "") -> String:
	for name in bindings:
		if action != "" and not KeybindActions.share_context(action, name):
			continue
		if KeybindActions.holds(bindings[name], token):
			return name
	return ""


## Every action that holds `token`, in the order of `bindings`, whatever its
## context: "Shift" and "Left Shift" are one key here, as in owner_of().
static func actions_using(bindings: Dictionary, token: String) -> Array[String]:
	var out: Array[String] = []
	for name in bindings:
		if KeybindActions.holds(bindings[name], token):
			out.append(name)
	return out


## Gives `token` to `action`'s `slot`. A token the action already holds (in
## any slot) is a no-op. A token another action holds moves here, and that
## action is returned as "displaced". A new slot (slot >= the action's count)
## is refused once the action holds MAX_BINDINGS, and a reserved token is
## always refused. "Shift" and "Left Shift" are one key here (see
## KeybindActions.same_key); "Left Shift" and "Right Shift" are two. Returns {"bindings", "displaced": "" or an action name,
## "holder": "" or the action that held the token, "ok": bool}; a refused or
## no-op call returns `bindings` unchanged.
##
## `rule` (see ConflictRule) decides what happens to the holder: MOVE takes the
## token from it; SWAP also gives it the token `slot` held (into a new slot it is
## a move); REFUSE returns ok false; ALLOW_BOTH leaves it the token too, with
## no "displaced".
static func rebind(bindings: Dictionary, action: String, slot: int, token: String,
		rule: ConflictRule = ConflictRule.MOVE) -> Dictionary:
	var current: Array = (bindings.get(action, []) as Array).duplicate()
	if current.has(token):
		return _result(bindings, "", "", Refusal.NONE)
	if KeybindActions.is_locked(action):
		return _result(bindings, "", "", Refusal.LOCKED)
	if KeybindActions.holds(KeybindActions.reserved, token):
		return _result(bindings, "", "", Refusal.RESERVED)
	if KeybindActions.holds(current, token) and not (slot >= 0 and slot < current.size() \
			and KeybindActions.same_key(current[slot], token)):
		return _result(bindings, "", "", Refusal.NONE)
	if slot >= current.size() and current.size() >= MAX_BINDINGS:
		return _result(bindings, "", "", Refusal.FULL)
	var holder := ""
	for owner in bindings:
		if owner != action and KeybindActions.share_context(action, owner) \
				and KeybindActions.holds(bindings[owner], token):
			holder = owner
			break
	if holder != "" and KeybindActions.is_locked(holder) and rule != ConflictRule.ALLOW_BOTH:
		return _result(bindings, "", holder, Refusal.LOCKED)
	if holder != "" and rule == ConflictRule.REFUSE:
		return _result(bindings, "", holder, Refusal.TAKEN)
	var out: Dictionary = bindings.duplicate(true)
	var displaced := ""
	var old_token: String = current[slot] if slot >= 0 and slot < current.size() else ""
	if rule != ConflictRule.ALLOW_BOTH:
		for owner in bindings:
			if owner == action or not KeybindActions.share_context(action, owner) \
					or not KeybindActions.holds(out[owner], token):
				continue  # a key may serve one action in each context
			var kept: Array = []
			for t in out[owner]:
				if not KeybindActions.same_key(t, token):
					kept.append(t)
				elif rule == ConflictRule.SWAP and owner == holder and old_token != "" \
						and not KeybindActions.holds(kept + out[owner], old_token):
					kept.append(old_token)  # the old key takes the place of the new one
			out[owner] = kept
			if displaced == "":
				displaced = owner
	var action_tokens: Array = current.duplicate()
	if slot < action_tokens.size():
		action_tokens[slot] = token
	else:
		action_tokens.append(token)
	out[action] = action_tokens
	return _result(out, displaced, holder, Refusal.NONE)


static func _result(keys: Dictionary, displaced: String, holder: String, reason: Refusal) -> Dictionary:
	return {"bindings": keys, "displaced": displaced, "holder": holder, "ok": reason == Refusal.NONE,
		"reason": reason}


## One action back to its defaults: the action table's, with the pad keys of
## the pad family in use (`family`, -1: KeybindDevices.family) when
## KeybindPadModels.family_defaults has them. Any other action of its context
## that has since taken one of those tokens loses it.
static func reset_action(bindings: Dictionary, action: String, family: int = -1) -> Dictionary:
	var out: Dictionary = bindings.duplicate(true)
	var defaults := KeybindPadModels.reset_defaults(action, family)
	for other in out.keys():
		if other == action or not KeybindActions.share_context(action, other):
			continue
		var kept := _without(out[other], defaults)
		if kept.size() != (out[other] as Array).size():
			out[other] = kept
	out[action] = defaults.duplicate()
	return out


## `tokens` without the keys and buttons in `gone`.
static func _without(tokens: Array, gone: Array) -> Array:
	return tokens.duplicate().filter(func(t: String) -> bool: return not KeybindActions.holds(gone, t))


## Every action back to its defaults: KeybindPadModels.reset_all(), the action
## table's with the pad keys of the family in use when your game set
## KeybindPadModels.family_defaults. The table's defaults are conflict-free
## (KeybindActions.configure() refuses a table that is not); a family's pad key
## another action holds by default is taken from that action.
static func reset_all() -> Dictionary:
	return KeybindPadModels.reset_all()


# --- Share codes -----------------------------------------------------------

## A short code for `bindings` a player can paste in a chat or a forum post:
## "RR1-", eight hex characters, a dash, then the changed actions as JSON in
## URL-safe base64. The eight characters are the start of the JSON's SHA-256,
## so a mistyped or cut code is caught. It is a typo check, not a lock: anyone
## can make a code, and from_share_code() reads one by the same rules as a file.
static func share_code(bindings: Dictionary) -> String:
	var payload := JSON.stringify(_diffs(bindings), "", true).to_utf8_buffer()
	var b64 := Marshalls.raw_to_base64(payload).replace("+", "-").replace("/", "_").replace("=", "")
	return "%s%d-%s-%s" % [SHARE_PREFIX, SHARE_VERSION, _share_check(payload), b64]


## Reads a share code. Returns {"ok", "bindings", "error"}: on success every
## action's keys (actions the code leaves out keep their defaults); else empty
## bindings and one of SHARE_NOT_CODE, SHARE_DAMAGED or SHARE_NEWER, for tr().
## Spaces, line breaks and the prefix's case do not matter. Tokens that are
## reserved, broken or over the cap are dropped, as in a file.
static func from_share_code(code: String) -> Dictionary:
	var refuse := func(why: String) -> Dictionary: return {"ok": false, "bindings": {}, "error": why}
	if code.length() > SHARE_MAX:
		return refuse.call(SHARE_NOT_CODE)
	var squeezed := RegEx.create_from_string("\\s+").sub(code, "", true)
	var parts := squeezed.split("-", true, 2)
	var head := RegEx.create_from_string("^(?i)" + SHARE_PREFIX + "(\\d{1,4})$").search(parts[0])
	if parts.size() != 3 or head == null or parts[2] == "":
		return refuse.call(SHARE_NOT_CODE)
	if head.get_string(1).to_int() > SHARE_VERSION:
		return refuse.call(SHARE_NEWER)
	if head.get_string(1).to_int() < 1 or parts[1].length() != 8:
		return refuse.call(SHARE_NOT_CODE)
	var b64 := parts[2].replace("-", "+").replace("_", "/")
	b64 += "=".repeat((4 - b64.length() % 4) % 4)
	var payload := Marshalls.base64_to_raw(b64)
	if payload.is_empty() or _share_check(payload) != parts[1].to_lower():
		return refuse.call(SHARE_DAMAGED)
	var diffs: Variant = JSON.parse_string(payload.get_string_from_utf8())
	if not diffs is Dictionary:
		return refuse.call(SHARE_DAMAGED)
	for name: Variant in diffs:
		var tokens: Variant = diffs[name]
		if not name is String or not tokens is Array:
			return refuse.call(SHARE_DAMAGED)
		for t: Variant in tokens:
			if not t is String:
				return refuse.call(SHARE_DAMAGED)
	return {"ok": true, "bindings": _restore(diffs), "error": ""}


static func _share_check(payload: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(payload)
	return ctx.finish().hex_encode().substr(0, 8)


# --- Panic reset -------------------------------------------------------------

## True when the game was started with PANIC_FLAG, or with every key of
## panic_keys or every button of panic_pad held. `args` defaults to the
## command line; `held` (token -> bool) defaults to the keyboard and every
## connected pad. A key held before the game window had focus may not count,
## so the launch option is the sure way.
static func wants_panic_reset(args: PackedStringArray = PackedStringArray(), held: Callable = Callable()) -> bool:
	if args.is_empty():
		args = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if args.has(PANIC_FLAG):
		return true
	var is_held := held if held.is_valid() else func(t: String) -> bool: return _held_now(t)
	for combo: Array in [panic_keys, panic_pad]:
		if not combo.is_empty() and combo.all(func(t: String) -> bool: return bool(is_held.call(t))):
			return true
	return false


## The panic reset, for a player whose keys locked them out of the menus. Call
## it once at startup, after load() and apply(): when wants_panic_reset() says
## so, every control goes back to its default, is applied and saved, and
## returns true. The settings and profiles in the file stay, the old file is
## kept as `<path>.bak`, and last_notice() says PANIC_NOTICE.
static func panic_reset_if_asked(path: String = DEFAULT_PATH, args: PackedStringArray = PackedStringArray(),
		held: Callable = Callable()) -> bool:
	if not wants_panic_reset(args, held):
		return false
	var defaults := _defaults_map(KeybindActions.actions)  # the table's own: they reach the menus
	apply(defaults)
	var err := save(defaults, {}, path)
	if err != OK:
		push_warning("KeybindStore: the reset controls could not be saved (%s)" % error_string(err))
	_notices[path] = _lines(last_notice(path) + "\n" + PANIC_NOTICE)
	return true


static func _held_now(token: String) -> bool:
	var parts := token.split(":")
	if parts.size() != 3 or not parts[2].is_valid_int():
		return false
	var code := parts[2].to_int()
	if parts[0] == "key":
		return Input.is_physical_key_pressed(code)
	if parts[0] == "joy":
		for pad in Input.get_connected_joypads():
			if Input.is_joy_button_pressed(pad, code):
				return true
	return false


## Drops the token at `slot` from `action`, if that slot exists.
static func remove_slot(bindings: Dictionary, action: String, slot: int) -> Dictionary:
	if KeybindActions.is_locked(action):
		return bindings
	var out: Dictionary = bindings.duplicate(true)
	var arr: Array = (out.get(action, []) as Array).duplicate()
	if slot >= 0 and slot < arr.size():
		arr.remove_at(slot)
	out[action] = arr
	return out


## The file's rule when a changed action and an unchanged one share a token:
## the changed one keeps it. For every token an action in `overridden` holds,
## strip it from every action of its context that is not itself overridden.
## Contexts come from the table (KeybindActions.context_of); a name the table
## lacks plays in gameplay.
static func resolve(bindings: Dictionary, overridden: Array[String]) -> Dictionary:
	var out: Dictionary = bindings.duplicate(true)
	if conflict_rule == ConflictRule.ALLOW_BOTH:
		return out  # a shared key is the player's choice
	for name in overridden:
		for token in (out[name] as Array):
			for other in out.keys():
				if other == name or overridden.has(other) or not KeybindActions.share_context(name, other):
					continue
				if KeybindActions.holds(out[other], token):
					out[other] = _without(out[other], [token])
	return out


## One [settings] value, read on its own (no quarantine, no bindings parse).
## A missing file, a missing key, or a value of another type than `fallback`
## reads `fallback`; a damaged file reads the last good save. An int and a float
## count as one type: a float fallback reads an int as a float, and an int
## fallback a float as an int.
static func get_setting(key: String, fallback: Variant, path: String = DEFAULT_PATH) -> Variant:
	var use: Dictionary = _find(path, 1)["use"]
	if use.is_empty() or not (use["cfg"] as ConfigFile).has_section_key("settings", key):
		return fallback  # a null fallback on a missing key would make ConfigFile log an error
	var v = (use["cfg"] as ConfigFile).get_value("settings", key, fallback)
	var want := typeof(fallback)
	var got := typeof(v)
	if want == TYPE_FLOAT and got == TYPE_INT:
		return float(v)
	if want == TYPE_INT and got == TYPE_FLOAT:
		return int(v)
	if want != TYPE_NIL and got != want:
		return fallback
	return v


## Writes one [settings] value and keeps the rest of the file as it was. A
## missing file starts a fresh one at VERSION. Returns save()'s errors.
static func set_setting(key: String, value: Variant, path: String = DEFAULT_PATH) -> Error:
	return write_settings({key: value}, path)


## Writes several [settings] values at once, keeping the rest of the file.
static func write_settings(values: Dictionary, path: String = DEFAULT_PATH) -> Error:
	var found := _find(path, 5)
	var err := _make_way(path, found)
	if err != OK:
		return err
	var cfg := ConfigFile.new()
	if not (found["use"] as Dictionary).is_empty():
		cfg = found["use"]["cfg"]
	cfg.set_value("meta", "version", VERSION)
	for key in values:
		cfg.set_value("settings", key, values[key])
	var notice := _carried(path, found)
	err = _write(path, cfg, notice)
	if err == OK:
		_notices[path] = _lines(last_notice(path) + "\n" + notice)
	return err


# --- Profiles -----------------------------------------------------------------
# A profile is a named set of keys in the same file. The one in use is the
# [bindings] section, its name in [meta] profile (none means DEFAULT_PROFILE);
# the others wait in [profiles] saved, each as its changes from the defaults.
# Settings are shared by every profile. Each call below that changes profiles
# also saves `bindings`, the keys in use, and returns save()'s errors.

## Every profile's name, in natural order. A new file has DEFAULT_PROFILE.
static func profile_names(path: String = DEFAULT_PATH) -> Array[String]:
	var shelf := _shelf(path)
	var out: Array[String] = [shelf["active"]]
	for name: String in shelf["saved"]:
		out.append(name)
	out.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return out


## The name of the profile in use.
static func active_profile(path: String = DEFAULT_PATH) -> String:
	return _shelf(path)["active"]


## Puts `bindings` away under the profile in use and takes out `name`'s keys.
## Returns {"error", "bindings"}: the new keys, or `bindings` unchanged on an
## error. ERR_DOES_NOT_EXIST: no profile has that name.
static func switch_profile(bindings: Dictionary, name: String, path: String = DEFAULT_PATH) -> Dictionary:
	var shelf := _shelf(path)
	var saved: Dictionary = shelf["saved"]
	if name == shelf["active"]:
		return {"error": OK, "bindings": bindings}
	if not saved.has(name):
		return {"error": ERR_DOES_NOT_EXIST, "bindings": bindings}
	saved[shelf["active"]] = _diffs(bindings)
	var keys := _restore(saved[name])
	saved.erase(name)
	var err := _save_with(keys, {}, path, {"active": name, "saved": saved})
	if err == OK:
		events().profile_changed.emit(name, keys)
	return {"error": err, "bindings": keys if err == OK else bindings}


## Makes a new profile `to` with the keys of `from`: a profile, or a preset
## (KeybindActions.preset_names) no profile is named after. The one in use stays.
## ERR_INVALID_PARAMETER: `to` is blank. ERR_ALREADY_EXISTS: a profile has
## that name. ERR_DOES_NOT_EXIST: nothing is called `from`.
static func copy_profile(bindings: Dictionary, from: String, to: String, path: String = DEFAULT_PATH) -> Error:
	to = to.strip_edges()
	if to == "":
		return ERR_INVALID_PARAMETER
	var shelf := _shelf(path)
	var saved: Dictionary = shelf["saved"]
	if to == shelf["active"] or saved.has(to):
		return ERR_ALREADY_EXISTS
	if from == shelf["active"]:
		saved[to] = _diffs(bindings)
	elif saved.has(from):
		saved[to] = (saved[from] as Dictionary).duplicate(true)
	elif KeybindActions.preset_names().has(from):
		saved[to] = _diffs(KeybindActions.preset(from))
	else:
		return ERR_DOES_NOT_EXIST
	return _save_with(bindings, {}, path, shelf)


## Makes a new profile `to` with the keys of a preset, even one a profile is
## named after (KeybindActions.preset_names). Errors as copy_profile().
static func copy_preset(bindings: Dictionary, preset: String, to: String, path: String = DEFAULT_PATH) -> Error:
	to = to.strip_edges()
	if to == "":
		return ERR_INVALID_PARAMETER
	if not KeybindActions.preset_names().has(preset):
		return ERR_DOES_NOT_EXIST
	var shelf := _shelf(path)
	var saved: Dictionary = shelf["saved"]
	if to == shelf["active"] or saved.has(to):
		return ERR_ALREADY_EXISTS
	saved[to] = _diffs(KeybindActions.preset(preset))
	return _save_with(bindings, {}, path, shelf)


## Saves `keys` as profile `name` and puts it in use; the keys in use until now,
## `in_use`, stay under their own profile. This is how "Map my buttons"
## (KeybindWizard) ends. ERR_INVALID_PARAMETER: `name` is blank.
## ERR_ALREADY_EXISTS: a profile has that name and `replace` is false; with
## `replace` its keys give way to `keys`.
static func save_as_profile(in_use: Dictionary, keys: Dictionary, name: String, path: String = DEFAULT_PATH,
		replace: bool = false) -> Error:
	name = name.strip_edges()
	if name == "":
		return ERR_INVALID_PARAMETER
	var shelf := _shelf(path)
	var saved: Dictionary = shelf["saved"]
	if (name == shelf["active"] or saved.has(name)) and not replace:
		return ERR_ALREADY_EXISTS
	var changed: bool = name != shelf["active"]
	if changed:
		saved.erase(name)
		saved[shelf["active"]] = _diffs(in_use)
		shelf["active"] = name
	var err := _save_with(keys, {}, path, shelf)
	if err == OK and changed:
		events().profile_changed.emit(name, keys)
	return err


## Gives profile `old` the name `new`. Errors as copy_profile().
static func rename_profile(bindings: Dictionary, old: String, new: String, path: String = DEFAULT_PATH) -> Error:
	new = new.strip_edges()
	if new == "":
		return ERR_INVALID_PARAMETER
	var shelf := _shelf(path)
	var saved: Dictionary = shelf["saved"]
	if old != shelf["active"] and not saved.has(old):
		return ERR_DOES_NOT_EXIST
	if new == old:
		return OK
	if new == shelf["active"] or saved.has(new):
		return ERR_ALREADY_EXISTS
	var in_use: bool = old == shelf["active"]
	if in_use:
		shelf["active"] = new
	else:
		saved[new] = saved[old]
		saved.erase(old)
	var err := _save_with(bindings, {}, path, shelf)
	if err == OK and in_use:
		events().profile_changed.emit(new, bindings)
	return err


## Deletes profile `name`. Deleting the one in use takes out the first other
## in natural order. Returns {"error", "bindings"} as switch_profile().
## ERR_LOCKED: it is the last profile. ERR_DOES_NOT_EXIST: no such profile.
static func delete_profile(bindings: Dictionary, name: String, path: String = DEFAULT_PATH) -> Dictionary:
	var shelf := _shelf(path)
	var saved: Dictionary = shelf["saved"]
	if name != shelf["active"] and not saved.has(name):
		return {"error": ERR_DOES_NOT_EXIST, "bindings": bindings}
	if saved.is_empty():
		return {"error": ERR_LOCKED, "bindings": bindings}
	var keys := bindings
	var next: String = ""
	if name == shelf["active"]:
		next = profile_names(path).filter(func(n: String) -> bool: return n != name)[0]
		keys = _restore(saved[next])
		saved.erase(next)
		shelf["active"] = next
	else:
		saved.erase(name)
	var err := _save_with(keys, {}, path, shelf)
	if err == OK and next != "":
		events().profile_changed.emit(next, keys)
	return {"error": err, "bindings": keys if err == OK else bindings}


## The profiles of the file load() reads: {"active", "saved"}, with anything of
## the wrong type left out.
static func _shelf(path: String) -> Dictionary:
	var use: Dictionary = _find(path, 1)["use"]
	var cfg: ConfigFile = use["cfg"] if not use.is_empty() else ConfigFile.new()
	var active: Variant = cfg.get_value("meta", "profile", DEFAULT_PROFILE)
	if typeof(active) != TYPE_STRING or (active as String).strip_edges() == "":
		active = DEFAULT_PROFILE
	var saved := {}
	var raw: Variant = cfg.get_value("profiles", "saved", {})
	if typeof(raw) == TYPE_DICTIONARY:
		for name in raw:
			if typeof(name) == TYPE_STRING and name != active and typeof(raw[name]) == TYPE_DICTIONARY:
				saved[name] = (raw[name] as Dictionary).duplicate(true)
	return {"active": active, "saved": saved}


## The actions of `bindings` that differ from their defaults.
static func _diffs(bindings: Dictionary) -> Dictionary:
	var out := {}
	for row in KeybindActions.actions:
		var tokens: Array = bindings.get(row["name"], row["defaults"])
		if tokens != row["defaults"]:
			out[row["name"]] = tokens.duplicate()
	return out


## The keys a saved profile holds, read by the same rules as a file.
static func _restore(diffs: Dictionary) -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	for name in diffs:
		cfg.set_value("bindings", name, diffs[name])
	return parse(cfg, KeybindActions.actions)["bindings"]


# --- What the player has not read yet ----------------------------------------

## The lines of `text`, each once, without those of `minus`.
static func _lines(text: String, minus: String = "") -> String:
	var out := PackedStringArray()
	for line in text.split("\n", false):
		if not line in out and not line in minus.split("\n"):
			out.append(line)
	return "\n".join(out)


## The notice in the file that is used. The last good save's own is an old one.
static func _kept_notice(path: String, found: Dictionary) -> String:
	var use: Dictionary = found["use"]
	if use.is_empty() or use["path"] == path + ".bak":
		return ""
	return str((use["cfg"] as ConfigFile).get_value("meta", "notice", ""))


## The notice a write keeps. After a load() an unfinished save is one of this
## game's own, and this write finishes it.
static func _carried(path: String, found: Dictionary) -> String:
	var news := _lines(found["notice"], UNFINISHED_NOTICE if _notices.has(path) else "")
	return _lines(_kept_notice(path, found) + "\n" + news)


static func _write(path: String, cfg: ConfigFile, notice: String) -> Error:
	cfg.set_value("meta", "notice", notice if notice != "" else null)
	return KeybindAtomicFile.store_string(path, _sealed(cfg))


# --- The file and the copies beside it ---------------------------------------

## What `path` is: {"path", "state" (a _File), "cfg", "text"}.
static func _examine(path: String, tries: int = 1) -> Dictionary:
	var out := {"path": path, "state": _File.DAMAGED, "cfg": ConfigFile.new(), "text": ""}
	if path == "" or not FileAccess.file_exists(path):
		out["state"] = _File.MISSING
		return out
	var read: Variant = KeybindAtomicFile.read_bytes(path, tries)
	if read == null:
		out["state"] = _File.HELD
		return out
	var bytes: PackedByteArray = read
	if bytes.slice(0, 3) == PackedByteArray([0xEF, 0xBB, 0xBF]):
		bytes = bytes.slice(3)  # an editor's byte order mark
	if bytes.has(0):
		return out
	var text := bytes.get_string_from_utf8()
	if text.to_utf8_buffer() != bytes:
		return out
	var cfg: ConfigFile = out["cfg"]
	if text.strip_edges() == "" or cfg.parse(text) != OK:
		return out
	var version: Variant = cfg.get_value("meta", "version", "")
	if typeof(version) != TYPE_INT or version < 1:
		return out
	out["text"] = text
	var sum: Variant = cfg.get_value("meta", "checksum", "")
	if version < VERSION and typeof(sum) == TYPE_STRING:
		# A file of this version whose digit was damaged into an older one.
		var was := "\nversion=%d" % version
		var spot := text.find(was)
		if spot >= 0 and sum == _checksum(text.substr(0, spot) + "\nversion=%d" % VERSION + text.substr(spot + was.length())):
			return out
	if version > VERSION:
		# Only the newer version knows how it checks its file. One of this version
		# with a damaged digit is told by its own checksum.
		var line := "\nversion=%d" % version
		var at := text.find(line)
		var mended := text.substr(0, at) + "\nversion=%d" % VERSION + text.substr(at + line.length())
		if at < 0 or typeof(sum) != TYPE_STRING or sum != _checksum(mended):
			out["state"] = _File.NEWER
		return out
	var whole := cfg.has_section("end")
	if (not cfg.has_section_key("meta", "checksum") and not whole) or (typeof(sum) == TYPE_STRING and sum == _checksum(text)):
		out["state"] = _File.GOOD
	elif whole and _readable(cfg):
		out["state"] = _File.EDITED
	return out


## Whether every entry of [bindings] is a list of tokens this version knows.
static func _readable(cfg: ConfigFile) -> bool:
	var entries := _section(cfg, "bindings")
	for name in entries:
		if typeof(entries[name]) != TYPE_ARRAY:
			return false
		for token in entries[name]:
			if typeof(token) != TYPE_STRING or not KeybindActions.is_valid(token):
				return false
	if cfg.has_section_key("meta", "profile") and typeof(cfg.get_value("meta", "profile")) != TYPE_STRING:
		return false
	if cfg.has_section_key("profiles", "saved"):
		var saved: Variant = cfg.get_value("profiles", "saved")
		if typeof(saved) != TYPE_DICTIONARY:
			return false
		for profile in saved:
			if typeof(profile) != TYPE_STRING or typeof(saved[profile]) != TYPE_DICTIONARY:
				return false
			for name in saved[profile]:
				if typeof(name) != TYPE_STRING or typeof(saved[profile][name]) != TYPE_ARRAY:
					return false
				for token in saved[profile][name]:
					if typeof(token) != TYPE_STRING or not KeybindActions.is_valid(token):
						return false
	return true


## Whether a changed file holds a section, an entry or an action that nobody
## wrote here and the last good save doesn't have: more likely one damaged letter
## than an edit.
static func _strange(cfg: ConfigFile, last_good: ConfigFile) -> bool:
	for key in _section(cfg, "meta"):
		if not key in ["version", "checksum", "notice", "profile"]:
			return true
	for section in cfg.get_sections():
		if not section in ["meta", "bindings", "settings", "profiles", "end"]:
			return true
	for key in _section(cfg, "profiles"):
		if key != "saved":
			return true
	for name in _section(cfg, "bindings"):
		if KeybindActions.row_of(name).is_empty() and not last_good.has_section_key("bindings", name):
			return true
	return false


## Looks at `path` and, when it cannot be used, at the copies beside it.
## {"live": the file itself, "use": the one to read or {}, "notice": what the
## player should read once, "now": what is true only while it lasts}.
static func _find(path: String, tries: int) -> Dictionary:
	var live := _examine(path, tries)
	if live["state"] == _File.EDITED:
		var last := _examine(path + ".bak")
		if last["state"] == _File.GOOD and _strange(live["cfg"], last["cfg"]):
			live["state"] = _File.DAMAGED
	var out := {"live": live, "use": {}, "notice": "", "now": ""}
	var tmp := path + ".tmp"
	match live["state"]:
		_File.GOOD, _File.EDITED:
			out["use"] = live
			out["notice"] = CHANGED_NOTICE if live["state"] == _File.EDITED else ""
			if FileAccess.file_exists(tmp):
				out["notice"] = _lines(out["notice"] + "\n" + UNFINISHED_NOTICE)
				var left := _examine(tmp)
				if left["state"] == _File.GOOD and (left["cfg"] as ConfigFile).has_section("end") \
						and FileAccess.get_modified_time(tmp) >= FileAccess.get_modified_time(path):
					out["use"] = left
			return out
		_File.HELD:
			out["now"] = HELD_NOTICE
		_File.NEWER:
			out["now"] = NEWER_NOTICE
	if path == "":
		return out
	if live["state"] == _File.MISSING or live["state"] == _File.DAMAGED:
		# A whole .new is a repair, a whole .tmp a save, whose last step failed:
		# both are newer than the backup.
		for copy: String in [path + ".new", tmp] if live["state"] == _File.MISSING else [tmp]:
			var left := _examine(copy)
			if left["state"] == _File.GOOD or left["state"] == _File.EDITED:
				out["use"] = left
				if left["state"] == _File.EDITED:
					out["notice"] = CHANGED_NOTICE
				elif live["state"] == _File.DAMAGED:
					out["notice"] = UNFINISHED_NOTICE
				return out
	var backup := _examine(path + ".bak")
	if backup["state"] == _File.GOOD or backup["state"] == _File.EDITED:
		out["use"] = backup
	if live["state"] == _File.DAMAGED or (live["state"] == _File.MISSING and not out["use"].is_empty()):
		out["notice"] = _UNREADABLE_NOTICE if out["use"].is_empty() else LAST_GOOD_NOTICE
	elif live["state"] == _File.MISSING and FileAccess.file_exists(tmp):
		out["notice"] = UNFINISHED_NOTICE  # the very first save was cut short
	return out


## Puts what load() uses, with its notice, in the file's place, and keeps a
## damaged file under another name. The new file is written and checked before
## anything moves, so a notice is in it before the damage is gone.
static func _repair(path: String, found: Dictionary, notice: String) -> void:
	var state: _File = found["live"]["state"]
	var use: Dictionary = found["use"]
	var tmp := path + ".tmp"
	var left := FileAccess.file_exists(tmp)
	if path == "" or state == _File.HELD or state == _File.NEWER:
		return
	if not left and (state == _File.GOOD or state == _File.EDITED or (state == _File.MISSING and use.is_empty())):
		return
	var fresh := path + ".new"
	if use.is_empty() or use["path"] != fresh:
		for old in [fresh, fresh + ".tmp"]:
			KeybindAtomicFile.remove(old)
		var cfg := ConfigFile.new()
		cfg.set_value("meta", "version", VERSION)
		if _write(fresh, cfg if use.is_empty() else use["cfg"], notice) != OK:
			return
	if state == _File.DAMAGED and _set_aside(path) != OK:
		KeybindAtomicFile.remove(fresh)
		return
	if KeybindAtomicFile.atomic_replace(fresh, path) == OK and left:
		KeybindAtomicFile.remove(tmp)


## Before a write: refuses when the file must stay as it is, and keeps a damaged
## one under another name, so it never becomes the last good save.
static func _make_way(path: String, found: Dictionary) -> Error:
	var live: Dictionary = found["live"]
	var tmp := path + ".tmp"
	if live["state"] == _File.HELD:
		if not FileAccess.file_exists(tmp):
			FileAccess.open(tmp, FileAccess.WRITE)  # an unfinished save: the next start says so
		return ERR_BUSY
	if live["state"] == _File.NEWER:
		return ERR_FILE_UNRECOGNIZED
	if live["state"] == _File.DAMAGED:
		var err := _set_aside(path)
		if err != OK:
			return err
	if live["state"] != _File.GOOD and live["state"] != _File.EDITED and FileAccess.file_exists(tmp):
		if found["use"].is_empty() or found["use"]["path"] != tmp:
			KeybindAtomicFile.remove(tmp)  # cut short: nothing may promote it
	return OK


## Renames a damaged file to the first free name of `<path>.bad`, `.bad2` and so
## on up to MAX_BAD_FILES; the last one is replaced after that.
static func _set_aside(path: String) -> Error:
	var bad := path + ".bad"
	var n := 1
	while FileAccess.file_exists(bad) and n < MAX_BAD_FILES:
		n += 1
		bad = path + ".bad%d" % n
	KeybindAtomicFile.remove(bad)
	return DirAccess.rename_absolute(path, bad)


## The file's keys with only the player's changes since a held load() over them.
static func _over(path: String, bindings: Dictionary, in_file: Dictionary) -> Dictionary:
	var base: Dictionary = _held[path]["base"]
	var touched: Dictionary = _held[path]["touched"]
	for name in bindings:
		if bindings[name] != base.get(name):
			touched[name] = true
	var out := in_file.duplicate(true)
	var changed: Array[String] = []
	for name in touched:
		if bindings.has(name):
			out[name] = bindings[name]
			changed.append(name)
	return resolve(out, changed)


## The text of `cfg` with its checksum and its end. The checksum comes before the
## version, so no cut can leave a file that looks like one of version 1.0.0.
static func _sealed(cfg: ConfigFile) -> String:
	var out := ConfigFile.new()
	out.set_value("meta", "checksum", "")
	for section in cfg.get_sections():
		if section == "end":
			continue
		for key in cfg.get_section_keys(section):
			if section != "meta" or key != "checksum":
				out.set_value(section, key, cfg.get_value(section, key))
	out.set_value("end", "whole", true)
	var text := out.encode_to_text()
	return text.insert(text.find("checksum=\"") + 10, _checksum(text))


## SHA-256 of the text without its checksum line. Line ends and the space at the
## end do not count: an editor or a sync tool may change those.
static func _checksum(text: String) -> String:
	var clean := text.replace("\r\n", "\n")
	var from := clean.find("checksum=\"")
	if from >= 0:
		var to := clean.find("\n", from)
		clean = clean.substr(0, from) + (clean.substr(to + 1) if to >= 0 else "")
	return clean.strip_edges(false, true).sha256_text()


static func _section(cfg: ConfigFile, section: String) -> Dictionary:
	var out := {}
	if cfg.has_section(section):
		for key in cfg.get_section_keys(section):
			out[key] = cfg.get_value(section, key)
	return out


## The [bindings] of `cfg` without those of actions this version doesn't have.
static func _known(cfg: ConfigFile) -> Dictionary:
	var out := _section(cfg, "bindings")
	for name in out.keys():
		if KeybindActions.row_of(name).is_empty():
			out.erase(name)
	return out


## Every branch that judges the whole file unreadable comes here, so the
## engine log gets the same notice the player sees.
static func _invalid_result(action_rows: Array[Dictionary]) -> Dictionary:
	push_warning(_UNREADABLE_NOTICE)
	return {
		"bindings": _defaults_map(action_rows),
		"settings": {},
		"warnings": [_UNREADABLE_NOTICE],
		"invalid": true,
	}


static func _defaults_map(action_rows: Array[Dictionary]) -> Dictionary:
	var out := {}
	for row in action_rows:
		out[row["name"]] = (row["defaults"] as Array).duplicate()
	return out
