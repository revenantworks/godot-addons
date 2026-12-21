extends SceneTree
## The game's side of check.py: one small job per run, named by the first
## argument. Each prints one line "RESULT <json>". It uses only what version
## 1.0.0 already had, so the same jobs run against an older copy of the addon.

const LEFT := 65
const RIGHT := 68
const JUMP := 32
const A := {"move_left": ["key:-:74"], "move_right": ["key:-:76"], "jump": ["key:-:73"]}
const B := {"move_left": ["key:-:70"], "move_right": ["key:-:72"], "jump": ["key:-:84"]}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	KeybindActions.configure([
		_row("move_left", LEFT), _row("move_right", RIGHT), _row("jump", JUMP),
	] as Array[Dictionary])
	match args[0]:
		"write":
			_write(args[1])
		"tally":
			_tally(args[1])
		"damage":
			_damage(args[1])
		"locked":
			_locked(args[1])
		"put":
			var keys: Dictionary = KeybindStore.reset_all()
			keys.merge(JSON.parse_string(args[2]) if args[2] != "{}" else A, true)
			var err := KeybindStore.save(_typed(keys), {"volume": 0.5}, args[1])
			_result({"error": err})
		"show":
			_result(KeybindStore.load(args[1], false))
		"setting":
			_result({"error": KeybindStore.set_setting("volume", 0.25, args[1])})
	quit()


func _row(id: String, code: int) -> Dictionary:
	return {"name": id, "label": id.capitalize(), "group": "Play", "defaults": ["key:-:%d" % code]}


func _typed(keys: Dictionary) -> Dictionary:
	var out := {}
	for id in keys:
		var tokens: Array[String] = []
		tokens.assign(keys[id])
		out[id] = tokens
	return out


func _result(value: Variant) -> void:
	print("RESULT ", JSON.stringify(value))


func _same(a: Variant, b: Variant) -> bool:
	return JSON.stringify(a, "", true) == JSON.stringify(b, "", true)


## Saves two different tables in turn, as fast as it can, until it is ended.
func _write(path: String) -> void:
	var pad := "x".repeat(4000)
	KeybindStore.save(A, {"n": 0, "pad": pad}, path)
	print("READY")
	var n := 0
	while true:
		n += 1
		KeybindStore.save(A if n % 2 == 0 else B, {"n": n, "pad": pad}, path)


## Loads what each ended writer left. "kept" is one of the two tables with its
## settings; "with a warning" when the end came while it was writing.
func _tally(root: String) -> void:
	var out := {}
	for folder in DirAccess.get_directories_at(root):
		var r := KeybindStore.load(root + "/" + folder + "/k.cfg")
		var settings: Dictionary = r["settings"]
		var what := "kept"
		if not (_same(r["bindings"], A) or _same(r["bindings"], B)):
			what = "lost the keys"
			print(folder, " ", DirAccess.get_files_at(root + "/" + folder), " ", r)
		elif str(settings.get("pad", "")).length() != 4000 or not settings.has("n"):
			what = "lost the settings"
		elif not (r["warnings"] as Array).is_empty():
			what = "kept with a warning"
		out[what] = int(out.get(what, 0)) + 1
	_result(out)


## Damages one saved file in every way and loads each. A case is good when the
## saved keys and settings load, or when a player is told: last_notice() is what
## the Controls screen shows, and the next start has to say it too.
func _damage(dir: String) -> void:
	Engine.print_error_messages = false
	var path := dir + "/k.cfg"
	var settings := {"volume": 0.5, "name": "Player one"}
	KeybindStore.save(B, settings, path)
	KeybindStore.save(A, settings, path)
	var good := FileAccess.get_file_as_bytes(path)
	var backup := PackedByteArray()
	if FileAccess.file_exists(path + ".bak"):
		backup = FileAccess.get_file_as_bytes(path + ".bak")
	var cut: Array[PackedByteArray] = []
	for n in good.size():
		cut.append(good.slice(0, n))
	var one_bit: Array[PackedByteArray] = []
	var all_bits: Array[PackedByteArray] = []
	for n in good.size():
		for bit in 8:
			var hit := good.duplicate()
			hit[n] = hit[n] ^ (1 << bit)
			all_bits.append(hit)
			if bit == 2:
				one_bit.append(hit)
	var out := []
	out.append(_cases("cut at every byte", cut, path, settings, PackedByteArray()))
	out.append(_cases("bit 2 of every byte flipped", one_bit, path, settings, PackedByteArray()))
	out.append(_cases("every bit flipped", all_bits, path, settings, PackedByteArray()))
	if not backup.is_empty():
		out.append(_cases("cut, with a last good save", cut, path, settings, backup))
		out.append(_cases("every bit flipped, with a last good save", all_bits, path, settings, backup))
	Engine.print_error_messages = true
	_result(out)


func _cases(title: String, files: Array[PackedByteArray], path: String, settings: Dictionary,
		backup: PackedByteArray) -> Dictionary:
	var out := {"name": title, "cases": files.size(), "kept": 0, "told": 0, "silent_keys": 0,
			"silent_settings": 0, "lost_with_backup": 0}
	var defaults := KeybindStore.reset_all()
	for bytes in files:
		for f in DirAccess.get_files_at(path.get_base_dir()):
			DirAccess.remove_absolute(path.get_base_dir() + "/" + f)
		_put(path, bytes)
		if not backup.is_empty():
			_put(path + ".bak", backup)
		var r := KeybindStore.load(path)
		var keys_same := _same(r["bindings"], A)
		if keys_same and _same(r["settings"], settings):
			out["kept"] += 1
		elif _told(path, r) and _told(path, KeybindStore.load(path)):
			out["told"] += 1
		elif not keys_same:
			out["silent_keys"] += 1
		else:
			out["silent_settings"] += 1
		if not backup.is_empty() and _same(r["bindings"], defaults):
			out["lost_with_backup"] += 1
	return out


## Version 1.0.0 had no last_notice(): there the game had to show the warnings.
func _told(path: String, r: Dictionary) -> bool:
	var store: Variant = KeybindStore.new()
	if not store.has_method("last_notice"):
		return not (r["warnings"] as Array).is_empty()
	return str(store.call("last_notice", path)) != ""


func _put(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


## Another program holds the file. Loads, changes one key, saves twice: once
## while the file is held, once after it was let go.
func _locked(path: String) -> void:
	var r := KeybindStore.load(path)
	var told := _told(path, r)
	var keys: Dictionary = KeybindStore.rebind(r["bindings"], "jump", 0, "key:-:90")["bindings"]
	var first := KeybindStore.save(keys, {}, path)
	print("WAITING")
	for i in 500:
		if FileAccess.file_exists(path.get_base_dir() + "/go"):
			break
		OS.delay_msec(20)
	KeybindStore.save(keys, {}, path)
	var after := KeybindStore.load(path)
	var bad := 0
	for f in DirAccess.get_files_at(path.get_base_dir()):
		if f.contains(".bad"):
			bad += 1
	_result({
		"told": told,
		"refused": first != OK,
		"kept": _same(after["bindings"]["move_left"], A["move_left"])
				and _same(after["bindings"]["move_right"], A["move_right"]),
		"new_key": _same(after["bindings"]["jump"], ["key:-:90"]),
		"bad_files": bad,
	})
