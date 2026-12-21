extends Node
## Tells a browser what the demo shows. In a web export it keeps
## `window.rebindReadyDemo` up to date (where the square is, whether it hops, the
## device in use, whether the Controls screen is open), so a browser test can
## check that a key, a pad or a finger reached the game. Anywhere else it does
## nothing. The demo adds it; your own game does not need it.

const KINDS := {
	KeybindDevices.Kind.KEYBOARD_MOUSE: "keyboard",
	KeybindDevices.Kind.PAD: "pad",
	KeybindDevices.Kind.TOUCH: "touch",
}

var _last := ""


## What `demo` shows now, as plain values a page can read.
static func snapshot(demo: Node) -> Dictionary:
	var stick := demo.find_child("TouchStick", true, false) as Control
	var controls := demo.find_child("Controls", true, false) as Control
	var device := demo.find_child("Device", true, false) as Label
	var hint := demo.find_child("Hint", true, false) as Label
	var body := demo.find_child("Body", true, false) as ColorRect
	var player := demo.find_child("Player", true, false) as Node2D
	return {
		"x": player.position.x,
		"y": player.position.y,
		"hopping": float(demo.get("_hop")) > 0.0,
		"color": body.color.to_html(false),
		"controls_open": controls.visible,
		"settings_open": demo.get("settings_menu") != null,
		"paused": demo.get_tree().paused,
		"device": device.text,
		"kind": KINDS.get(KeybindDevices.kind, "keyboard"),
		"family": int(KeybindDevices.family),
		"pads": Input.get_connected_joypads().size(),
		"hint": hint.text,
		"touch_controls": stick != null and stick.is_visible_in_tree(),
		"touch_at": _touch_spots(demo),
	}


## The centre of each touch control in window pixels, where a test's finger goes.
static func _touch_spots(demo: Node) -> Dictionary:
	var spots := {}
	var to_screen := demo.get_viewport().get_final_transform()
	for pair in [["stick", "TouchStick"], ["jump", "TouchJump"], ["interact", "TouchInteract"],
			["pause", "TouchPause"]]:
		var c := demo.find_child(pair[1], true, false) as Control
		if c:
			var at := to_screen * c.get_global_rect().get_center()
			spots[pair[0]] = [at.x, at.y]
	return spots


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # it reports a paused game too


func _process(_delta: float) -> void:
	publish()


## Writes the snapshot to the page when it changed. Returns false outside a
## browser, where there is no page.
func publish() -> bool:
	if not OS.has_feature("web"):
		return false
	var parent := get_parent()
	if parent == null:
		return false
	var text := JSON.stringify(snapshot(parent))
	if text != _last:
		_last = text
		JavaScriptBridge.eval("window.rebindReadyDemo = %s;" % text, true)
	return true
