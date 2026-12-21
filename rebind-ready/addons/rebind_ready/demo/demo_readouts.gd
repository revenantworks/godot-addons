extends Control
## The demo's input readouts: what the pad in use sends this frame, beside the
## settings that shape it. Each stick is a plot of its raw push, with the inner
## dead zone as a filled disc and the outer dead zone as the ring past which the
## push counts as full; each trigger is a bar of its raw pull with its dead zone
## shaded and the point where its action fires marked; the gyro is two bars of
## turn, left and right of a middle line. Raw values, so a player sees where the
## dead zone cuts. With no pad, it says so. The colours come from `look`
## (demo_look.gd's palette), set by the demo.

const DemoLook := preload("demo_look.gd")
## The size it draws at, in the demo's 16-pixel text.
const SIZE := Vector2(216, 174)
## Its height with no pad: one or two lines of text.
const EMPTY_HEIGHT := 40.0
const PLOT := 64.0
## The gyro bar reads full at this turn, in radians per second.
const GYRO_FULL := 6.0
## The room for a trigger's name before its bar.
const CAPTION_WIDTH := 24.0
# i18n: begin
const LEFT_STICK := "Left stick"
const RIGHT_STICK := "Right stick"
const LEFT_TRIGGER := "LT"
const RIGHT_TRIGGER := "RT"
const TRIGGER_LINE := "Past the line counts as a press"
const GYRO := "Gyro"
const GYRO_OFF := "Gyro off"
const NO_SENSORS := "No motion sensors"
const NO_PAD := "Press any gamepad button to see your sticks and triggers here."
# i18n: end

## The role colours to draw with (DemoLook.DARK or DemoLook.LIGHT).
var look: Dictionary = DemoLook.DARK:
	set(value):
		look = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var height := SIZE.y if pad() >= 0 else EMPTY_HEIGHT
	if custom_minimum_size.y != height:
		custom_minimum_size = Vector2(SIZE.x, height)
	queue_redraw()


## The pad the readouts follow: the pad in use, else the first one connected,
## else -1 (no pad).
static func pad() -> int:
	if KeybindDevices.is_pad() and KeybindDevices.device >= 0:
		return KeybindDevices.device
	var pads := Input.get_connected_joypads()
	return pads[0] if not pads.is_empty() else -1


## This frame's values: each stick's raw push and its push after the dead zones,
## each trigger's raw pull, the gyro's turn, and the pad they came from.
func sample() -> Dictionary:
	var device := pad()
	var read := maxi(device, 0)
	var left := KeybindAxes.stick_vector(KeybindAxes.Stick.LEFT, read)
	var right := KeybindAxes.stick_vector(KeybindAxes.Stick.RIGHT, read)
	var gyro := Vector2.ZERO
	if KeybindGyro.enabled and KeybindGyro.available():
		gyro = KeybindGyro.aim(KeybindGyro.sensor_device())
	return {
		"pad": device,
		"left": left,
		"right": right,
		"left_out": KeybindAxes.apply_deadzone(left, KeybindAxes.Stick.LEFT),
		"right_out": KeybindAxes.apply_deadzone(right, KeybindAxes.Stick.RIGHT),
		"lt": clampf(Input.get_joy_axis(read, JOY_AXIS_TRIGGER_LEFT), 0.0, 1.0),
		"rt": clampf(Input.get_joy_axis(read, JOY_AXIS_TRIGGER_RIGHT), 0.0, 1.0),
		"gyro": gyro,
	}


func _draw() -> void:
	var font := get_theme_font("font", "Label")
	var small := DemoLook.SMALL_FONT_SIZE
	var s := sample()
	if s.pad < 0:
		_draw_wrapped(font, tr(NO_PAD), small, look.muted)
		return
	var gap := (size.x - PLOT * 2.0) / 3.0
	_stick(Vector2(gap, 0), tr(LEFT_STICK), s.left, s.left_out, KeybindAxes.Stick.LEFT, font)
	_stick(Vector2(gap * 2.0 + PLOT, 0), tr(RIGHT_STICK), s.right, s.right_out, KeybindAxes.Stick.RIGHT, font)
	var y := PLOT + 26.0
	y = _trigger(y, _trigger_name(JOY_AXIS_TRIGGER_LEFT, LEFT_TRIGGER, font), s.lt, KeybindAxes.Trigger.LEFT, font)
	y = _trigger(y, _trigger_name(JOY_AXIS_TRIGGER_RIGHT, RIGHT_TRIGGER, font), s.rt, KeybindAxes.Trigger.RIGHT, font)
	draw_string(font, Vector2(0, y + 8.0), tr(TRIGGER_LINE), HORIZONTAL_ALIGNMENT_LEFT, size.x, small, look.muted)
	_gyro(y + 18.0, s.gyro, font)


func _stick(at: Vector2, caption: String, raw: Vector2, out: Vector2, stick: KeybindAxes.Stick, font: Font) -> void:
	var r := PLOT / 2.0
	var c := at + Vector2(r, r)
	draw_circle(c, r, look.raised)
	draw_arc(c, r, 0.0, TAU, 48, look.outline, 1.0, true)
	# The dead zone: a filled disc the push must leave before it counts.
	draw_circle(c, r * KeybindAxes.deadzone(stick), look.container)
	draw_arc(c, r * KeybindAxes.deadzone(stick), 0.0, TAU, 32, look.border, 1.0, true)
	# The outer dead zone: past this ring the push counts as full.
	var outer := KeybindAxes.outer_deadzone(stick)
	if outer > 0.0:
		draw_arc(c, r * (1.0 - outer), 0.0, TAU, 48, look.border, 1.0, true)
	draw_line(c - Vector2(r, 0), c + Vector2(r, 0), look.border, 1.0)
	draw_line(c - Vector2(0, r), c + Vector2(0, r), look.border, 1.0)
	var dot := c + raw.limit_length(1.0) * r
	var live := out != Vector2.ZERO
	# Hollow inside the dead zone, as on the Controls screen: the colour is not the only sign.
	draw_circle(dot, 6.0, look.raised)
	if live:
		draw_circle(dot, 4.5, look.primary)
	else:
		draw_arc(dot, 3.5, 0.0, TAU, 24, look.text, 1.5, true)
	var small := DemoLook.SMALL_FONT_SIZE
	draw_string(font, Vector2(at.x - 8.0, at.y + PLOT + 16.0), caption,
			HORIZONTAL_ALIGNMENT_CENTER, PLOT + 16.0, small, look.muted)


## The trigger's name on the pad in use (LT, L2, ZL), or the short one when the
## pad's own name is too long for the caption.
func _trigger_name(axis: JoyAxis, short: String, font: Font) -> String:
	var called := KeybindActions.label("axis+:-:%d" % axis)
	if font.get_string_size(called, HORIZONTAL_ALIGNMENT_LEFT, -1, DemoLook.SMALL_FONT_SIZE).x > CAPTION_WIDTH:
		return tr(short)
	return called


## One trigger bar under its caption; returns the y below it.
func _trigger(y: float, caption: String, pull: float, trigger: KeybindAxes.Trigger, font: Font) -> float:
	var small := DemoLook.SMALL_FONT_SIZE
	var label_w := CAPTION_WIDTH + 6.0
	var x := 0.0
	var w := size.x - label_w - 44.0
	var bar := Rect2(x + label_w, y, w, 10.0)
	draw_string(font, Vector2(x, y + 10.0), caption, HORIZONTAL_ALIGNMENT_LEFT, label_w, small, look.muted)
	draw_rect(bar, look.raised)
	var dz := KeybindAxes.trigger_deadzone(trigger)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * dz, bar.size.y)), look.container)
	var fired := pull >= KeybindAxes.trigger_point(trigger)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * pull, bar.size.y)), look.primary if fired else look.muted)
	draw_rect(bar, look.outline, false, 1.0)
	var tick := bar.position.x + bar.size.x * KeybindAxes.trigger_point(trigger)
	draw_line(Vector2(tick, y - 3.0), Vector2(tick, y + bar.size.y + 3.0), look.accent, 2.0)
	draw_string(font, Vector2(bar.end.x + 6.0, y + 10.0), "%d%%" % roundi(pull * 100.0),
			HORIZONTAL_ALIGNMENT_RIGHT, 38.0, small, look.text)
	return y + 22.0


func _gyro(y: float, turn: Vector2, font: Font) -> void:
	var small := DemoLook.SMALL_FONT_SIZE
	if not KeybindGyro.available():
		draw_string(font, Vector2(0, y + 10.0), tr(NO_SENSORS), HORIZONTAL_ALIGNMENT_LEFT, size.x, small, look.muted)
		return
	if not KeybindGyro.enabled:
		draw_string(font, Vector2(0, y + 10.0), tr(GYRO_OFF), HORIZONTAL_ALIGNMENT_LEFT, size.x, small, look.muted)
		return
	draw_string(font, Vector2(0, y + 10.0), tr(GYRO), HORIZONTAL_ALIGNMENT_LEFT, 40.0, small, look.muted)
	var w := size.x - 44.0
	for i in 2:
		var bar := Rect2(44.0, y + i * 8.0, w, 5.0)
		draw_rect(bar, look.raised)
		var mid := bar.position.x + bar.size.x / 2.0
		var v := clampf((turn.x if i == 0 else turn.y) / GYRO_FULL, -1.0, 1.0)
		var from := minf(mid, mid + v * bar.size.x / 2.0)
		draw_rect(Rect2(from, bar.position.y, absf(v) * bar.size.x / 2.0, bar.size.y), look.primary)
		draw_line(Vector2(mid, bar.position.y - 1.0), Vector2(mid, bar.end.y + 1.0), look.outline, 1.0)


func _draw_wrapped(font: Font, text: String, font_size: int, color: Color) -> void:
	draw_multiline_string(font, Vector2(0, font_size), text, HORIZONTAL_ALIGNMENT_LEFT, size.x,
			font_size, -1, color)
