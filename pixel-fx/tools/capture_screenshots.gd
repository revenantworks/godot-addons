extends SceneTree
## Takes store screenshots from the real demo scene (no mock-ups).
## Needs a real renderer, so do not pass --headless.
##
## Run from the project folder:
##   godot --path . --resolution 1920x1080 -s res://tools/capture_screenshots.gd
## Output: tools/out/*.png at the window size (1280x720 without --resolution).

const OUT_DIR := "res://tools/out"
## "at" is the demo's own clock in seconds, so a slow first frame cannot shift a
## shot. 01 is taken while the hit flash is on. 03 turns the screen pixelate on
## with bigger pixels than the sprite's own.
const SHOTS := [
	{"at": 1.54, "name": "01-all-effects", "pixelate": 0},
	{"at": 6.9, "name": "02-dissolve-and-palette", "pixelate": 0},
	{"at": 7.2, "name": "03-pixelate-screen", "pixelate": 12},
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var demo: Control = load("res://demo/demo.tscn").instantiate()
	root.add_child(demo)
	for shot: Dictionary in SHOTS:
		while demo._time < shot.at:
			await process_frame
		demo.screen_toggle.button_pressed = shot.pixelate > 0
		if shot.pixelate > 0:
			demo.drive("pixelate", "pixel_size", shot.pixelate)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var path := "%s/%s.png" % [OUT_DIR, shot.name]
		var err := img.save_png(ProjectSettings.globalize_path(path))
		print("shot ", path, " ", img.get_size(), " err=", err)
	quit(0)
