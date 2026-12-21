extends SceneTree
## One game for check.py: the player changes a key while another program holds
## the file, closes the screen and quits before the next try is due. The held
## file is the store's own test seam here; the quit is a real one.


func _initialize() -> void:
	var path := OS.get_cmdline_user_args()[0]
	KeybindActions.install()
	KeybindStore.save(KeybindStore.reset_all(), {}, path)
	KeybindStore.apply(KeybindStore.load(path)["bindings"])
	await process_frame
	var screen := KeybindControls.new()
	screen.save_path = path
	screen.closed.connect(screen.queue_free)
	root.add_child(screen)
	KeybindAtomicFile.held_seam = func(p: String) -> bool: return p == path
	screen.begin_capture("jump", 0)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_G
	press.pressed = true
	screen.capture_event(press)
	var refused := screen.save_failed
	screen.closed.emit()
	await process_frame
	await process_frame
	KeybindAtomicFile.held_seam = Callable()
	print("RESULT ", JSON.stringify({
		"refused": refused,
		"screen_gone": not is_instance_valid(screen),
		"saved_before_the_quit": FileAccess.get_file_as_string(path).contains("key:-:71"),
	}))
	quit()
