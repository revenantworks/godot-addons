extends SceneTree
## The game's side of check.py's strict step: it loads every script under the
## folder named by the first argument (the tests left out, as the zip leaves
## them out) and prints one line "RESULT <json>" with the scripts that did not
## compile. The project it runs in turns addon warnings on, or holds the addon
## outside res://addons/, so a warning Godot treats as an error stops a script.


func _initialize() -> void:
	var paths: Array[String] = []
	_scripts(OS.get_cmdline_user_args()[0], paths)
	var bad: Array[String] = []
	for path in paths:
		var script := load(path) as Script
		if script == null or not script.can_instantiate():
			bad.append(path)
	print("RESULT ", JSON.stringify({"scripts": paths.size(), "bad": bad}))
	quit()


func _scripts(folder: String, into: Array[String]) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() == "gd":
			into.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		if sub != "tests":
			_scripts(folder.path_join(sub), into)
