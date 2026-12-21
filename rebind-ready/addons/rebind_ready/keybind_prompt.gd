@tool
class_name KeybindPrompt
extends Control
## Shows the button an action is bound to, on the device the player uses now: a
## keycap for a key, the mouse for a click, the face button, stick, trigger,
## shoulder or d-pad of an Xbox, PlayStation, Switch, Steam Deck or generic pad
## (a pad nobody knows shows where the button sits), or the on-screen touch
## button or stick (KeybindTouch) on a touch screen. It changes by itself
## when the player picks up the pad, touches the keyboard or the screen (see
## KeybindDevices), and after a rebind when you call refresh().
##
## Everything is drawn with draw_* calls and the Label font, so it needs no
## image files. It reads from 24 to 64 px, on light and dark backgrounds.
## Pictures of your own can stand in for any token (see textures and
## glyph_textures); every token without one is still drawn.
## KeybindKenney.use() puts in Kenney's Input Prompts pictures (CC0), which
## ship as an option.
##
## [codeblock]
## var p := KeybindPrompt.new()
## p.action = "jump"
## $Hud/Hint.add_child(p)
## [/codeblock]
##
## The static helpers (glyph_for, colors_for, glyph_size_for, draw_glyph) let a
## screen of your own draw the same glyphs.

## LIGHT is dark ink on a light keycap, for a dark backdrop; DARK the other way.
## AUTO picks the one that matches the Label colour of the Theme in use.
enum Tone { AUTO, LIGHT, DARK }

## The action whose binding is shown.
@export var action: String = "":
	set(value):
		action = value
		refresh()
## A token to show instead of the action's binding ("joy:-:0" is the bottom
## face button). Empty follows the action and the device in use.
@export var token: String = "":
	set(value):
		token = value
		refresh()
@export var tone: Tone = Tone.AUTO:
	set(value):
		tone = value
		refresh()
## The height of the glyph in pixels.
@export_range(24, 64) var glyph_size: int = 32:
	set(value):
		glyph_size = value
		refresh()
## Pictures of your own for this prompt only: token -> Texture2D, the same keys
## as `textures`. They win over `textures`.
@export var glyph_textures: Dictionary = {}:
	set(value):
		glyph_textures = value
		refresh()

## Pictures of your own that replace the drawn glyphs in every prompt and on the
## Controls screen: token -> Texture2D, for example
## {"joy:-:0": preload("res://ui/pad_a.png")}. A key "<token>@xbox",
## "<token>@playstation", "<token>@switch", "<token>@steam_deck" or
## "<token>@generic" is for that pad family only and wins over the plain token. A token with no picture is drawn as before. Call
## refresh() on prompts already shown after you change it (see set_texture).
static var textures: Dictionary = {}

const ACCENTS := {
	"A": Color("#107C10"), "B": Color("#C4281C"), "X": Color("#1F5FC4"), "Y": Color("#F2C200"),
}
const _DARK_INK := Color("#1A1A1A")
const _WHITE_INK := Color("#FFFFFF")
## Where each face button sits: bottom, right, left, top.
const _FACE_DIR := {
	JOY_BUTTON_A: "bottom", JOY_BUTTON_B: "right", JOY_BUTTON_X: "left", JOY_BUTTON_Y: "top",
}
const _XBOX_FACE := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y"}  # i18n
const _SWITCH_FACE := {JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X"}  # i18n
const _PS_FACE := {JOY_BUTTON_A: "cross", JOY_BUTTON_B: "circle", JOY_BUTTON_X: "square", JOY_BUTTON_Y: "triangle"}
const _DPAD := {
	JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down", JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right",
}


## Like the Controls screen, a prompt follows the device in a paused game too
## (its process_mode is ALWAYS unless you set another one).
func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _enter_tree() -> void:
	var hub := KeybindDevices.events()
	if not hub.changed.is_connected(_on_device_changed):
		hub.changed.connect(_on_device_changed)
	refresh()


func _exit_tree() -> void:
	var hub := KeybindDevices.events()
	if hub.changed.is_connected(_on_device_changed):
		hub.changed.disconnect(_on_device_changed)


func _input(event: InputEvent) -> void:
	KeybindDevices.feed(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		refresh()


func _on_device_changed(_kind: KeybindDevices.Kind, _family: KeybindActions.PadStyle) -> void:
	refresh()


## Redraws the glyph: call it after a rebind.
func refresh() -> void:
	update_minimum_size()
	queue_redraw()


## The token on show: `token` if set; on the touch screen, the KeybindTouch
## control that presses the action; else the action's first binding on the
## device in use, else its first binding of any kind, else "".
func shown_token() -> String:
	if token != "":
		return token
	return token_for_action(action)


## The token on show for an action, picked as shown_token() picks it when no
## fixed `token` is set. KeybindRichText uses it for `[action=...]` tags.
static func token_for_action(action: String) -> String:
	if action == "" or not InputMap.has_action(action):
		return ""
	if KeybindDevices.is_touch():
		var on_screen := KeybindTouch.token_for(action)
		if on_screen != "":
			return on_screen
	var first := ""
	for ev in InputMap.action_get_events(action):
		var t := KeybindActions.encode(ev)
		if t == "":
			continue
		if first == "":
			first = t
		if KeybindActions.is_pad_token(t) == KeybindDevices.is_pad():
			return t
	return first


## The glyph on show (see glyph_for), with this prompt's glyph_textures.
func glyph() -> Dictionary:
	return glyph_for(shown_token(), KeybindDevices.shown_family(), glyph_textures)


## Puts `texture` in `textures` for `token` (null takes it out), for one pad
## family or, with family -1, for all. Prompts in the tree redraw.
static func set_texture(token: String, texture: Texture2D, family: int = -1) -> void:
	var key := token if family < 0 else "%s@%s" % [token, _family_word(family)]
	if texture == null:
		textures.erase(key)
	else:
		textures[key] = texture
	refresh_all()


## Redraws every prompt in the tree and every KeybindRichText, after you change
## `textures` by hand (set_texture and KeybindKenney do this for you).
static func refresh_all() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		for p in tree.root.find_children("*", "KeybindPrompt", true, false):
			(p as KeybindPrompt).refresh()
	KeybindRichText.refresh_all()


## Your picture for `token` on a pad of `family`: from `own` first, then from
## `textures`; the family key before the plain one. Null when there is none.
static func texture_for(token: String, family: KeybindActions.PadStyle, own: Dictionary = {}) -> Texture2D:
	if token == "":
		return null
	var keys := ["%s@%s" % [token, _family_word(family)], token]
	for map: Dictionary in [own, textures]:
		for key: String in keys:
			if map.get(key) is Texture2D:
				return map[key]
	return null


static func _family_word(family: int) -> String:
	return str(KeybindActions.PadStyle.find_key(family)).to_lower()


## The tone after AUTO is resolved against the Theme in use.
func resolved_tone() -> Tone:
	if tone != Tone.AUTO:
		return tone
	var ink := get_theme_color("font_color", "Label")
	return Tone.DARK if ink.get_luminance() > 0.5 else Tone.LIGHT


func _font() -> Font:
	var f := get_theme_font("font", "Label")
	return f if f != null else ThemeDB.fallback_font


func _get_minimum_size() -> Vector2:
	return glyph_size_for(glyph(), glyph_size, _font())


func _draw() -> void:
	var g := glyph()
	if g["shape"] == "none":
		return
	var box := glyph_size_for(g, glyph_size, _font())
	var at := ((size - box) * 0.5).floor()
	draw_glyph(self, Rect2(at, box), g, colors_for(g, resolved_tone()), _font())


## What to draw for `token` on a pad of `family`: {"shape", "text", "symbol",
## "dir", "accent"}. The shape is "keycap", "mouse", "face", "stick", "trigger",
## "shoulder", "dpad", "button" (a pill with a name), "touch" (an on-screen
## control: symbol "button" with the action's name, or "stick" with a "dir")
## or "none". The text is in
## the game's language where your project has a translation for it.
## When you gave a picture for the token (see `textures`; `own` is a map of the
## same kind that wins over it), the shape is "texture" and "texture" holds it;
## the text stays, for a tooltip or a screen reader.
static func glyph_for(token: String, family: KeybindActions.PadStyle, own: Dictionary = {}) -> Dictionary:
	var g := _glyph_words(token, family)
	g["text"] = KeybindActions.translated(g["text"]) if g["text"] != "" else ""
	var picture := texture_for(token, family, own)
	if picture != null:
		g["shape"] = "texture"
		g["texture"] = picture
	return g


static func _glyph_words(token: String, family: KeybindActions.PadStyle) -> Dictionary:
	var g := {"shape": "none", "text": "", "symbol": "", "dir": "", "accent": Color(0, 0, 0, 0)}
	var parts := token.split(":")
	if parts.size() != 3 or not parts[2].is_valid_int():
		return g
	var kind := parts[0]
	var plain := parts[1] == "-" or parts[1] == ""
	var code := parts[2].to_int()
	match kind:
		"touch":
			if code < 0 or code > KeybindTouch.DIRS.size():
				return g
			g["shape"] = "touch"
			g["text"] = KeybindTouch.label_for(parts[1], code)
			if code == 0:
				g["symbol"] = "button"
			else:
				g["symbol"] = "stick"
				g["dir"] = KeybindTouch.DIRS[code - 1]
		"key", "keycode", "mod", "modL", "modR":
			g["shape"] = "keycap"
			g["text"] = KeybindActions.label(token)
		"mouse":
			if not plain:
				g["shape"] = "keycap"
				g["text"] = KeybindActions.label(token)
				return g
			g["shape"] = "mouse"
			match code:
				MOUSE_BUTTON_LEFT:
					g["symbol"] = "left"
				MOUSE_BUTTON_RIGHT:
					g["symbol"] = "right"
				MOUSE_BUTTON_MIDDLE:
					g["symbol"] = "middle"
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT:
					g["symbol"] = "wheel"
					g["dir"] = {MOUSE_BUTTON_WHEEL_UP: "up", MOUSE_BUTTON_WHEEL_DOWN: "down",
							MOUSE_BUTTON_WHEEL_LEFT: "left", MOUSE_BUTTON_WHEEL_RIGHT: "right"}[code]
				MOUSE_BUTTON_XBUTTON1:
					g["text"] = "4"
				MOUSE_BUTTON_XBUTTON2:
					g["text"] = "5"
				_:
					g["shape"] = "keycap"
					g["text"] = KeybindActions.label(token)
		"joy":
			_pad_button(g, code, family, token)
		"axis+", "axis-":
			var plus := kind == "axis+"
			match code:
				JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT:
					g["shape"] = "trigger"
					var right := code == JOY_AXIS_TRIGGER_RIGHT
					g["text"] = ["LT", "L2", "ZL", "L2", "L"][family] if not right else ["RT", "R2", "ZR", "R2", "R"][family]  # i18n
				JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
					g["shape"] = "stick"
					g["text"] = "L" if code in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y] else "R"  # i18n
					if code in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X]:
						g["dir"] = "right" if plus else "left"
					else:
						g["dir"] = "down" if plus else "up"
				_:
					g["shape"] = "button"
					g["text"] = _named(token, family)
	return g


static func _pad_button(g: Dictionary, code: int, family: KeybindActions.PadStyle, token: String) -> void:
	if _FACE_DIR.has(code):
		g["shape"] = "face"
		g["dir"] = _FACE_DIR[code]
		match family:
			KeybindActions.PadStyle.PLAYSTATION:
				g["symbol"] = _PS_FACE[code]
			KeybindActions.PadStyle.SWITCH:
				g["text"] = _SWITCH_FACE[code]
			KeybindActions.PadStyle.STEAM_DECK:
				g["text"] = _XBOX_FACE[code]  # the Deck prints A B X Y in one colour
			KeybindActions.PadStyle.GENERIC:
				g["symbol"] = "diamond"  # the four buttons, the one to press filled in
			_:
				g["text"] = _XBOX_FACE[code]
				g["accent"] = ACCENTS[g["text"]]
		return
	if _DPAD.has(code):
		g["shape"] = "dpad"
		g["dir"] = _DPAD[code]
		return
	match code:
		JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK:
			g["shape"] = "stick"
			g["symbol"] = "press"
			var left := code == JOY_BUTTON_LEFT_STICK
			if family == KeybindActions.PadStyle.PLAYSTATION or family == KeybindActions.PadStyle.STEAM_DECK:
				g["text"] = "L3" if left else "R3"  # i18n
			else:
				g["text"] = "L" if left else "R"  # i18n
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			g["shape"] = "shoulder"
			var left := code == JOY_BUTTON_LEFT_SHOULDER
			g["text"] = ["LB", "L1", "L", "L1", "L"][family] if left else ["RB", "R1", "R", "R1", "R"][family]  # i18n
		_:
			g["shape"] = "button"
			g["text"] = _named(token, family)


## KeybindActions.label for `family`, leaving pad_style as it was.
static func _named(token: String, family: KeybindActions.PadStyle) -> String:
	var was := KeybindActions.pad_style
	KeybindActions.pad_style = family
	var text := KeybindActions.label(token)
	KeybindActions.pad_style = was
	return text


## The colours of `glyph` in `tone` (AUTO reads as LIGHT): {"fill", "ink",
## "outline", "backdrop"}. The backdrop is the background the tone is meant for.
## Every pair clears WCAG contrast: 4.5 for the ink, 3 for the outline.
static func colors_for(glyph: Dictionary, tone: Tone) -> Dictionary:
	var c := {}
	if tone == Tone.DARK:
		c = {"fill": Color("#2B2B2B"), "ink": Color("#F2F2F2"), "outline": Color("#D0D0D0"), "backdrop": Color(0.08, 0.08, 0.08)}
	else:
		c = {"fill": Color("#F4F4F4"), "ink": _DARK_INK, "outline": Color("#3A3A3A"), "backdrop": Color(1, 1, 1)}
	var accent: Color = glyph.get("accent", Color(0, 0, 0, 0))
	if accent.a > 0.0:
		c["fill"] = accent
		# white or near-black, whichever stands out more (WCAG luminance, linear light)
		var lum := accent.srgb_to_linear().get_luminance()
		c["ink"] = _DARK_INK if lum > 0.2 else _WHITE_INK
	return c


## The text size for `glyph` at height `h`, never below 10.
static func text_size_for(glyph: Dictionary, h: int) -> int:
	var k := 0.45
	match glyph["shape"]:
		"face":
			k = 0.55
		"stick":
			k = 0.36
		"trigger", "shoulder":
			k = 0.4
	return maxi(10, roundi(h * k))


## The size `glyph` takes at height `h`.
static func glyph_size_for(glyph: Dictionary, h: int, font: Font) -> Vector2:
	var hf := float(h)
	if glyph["shape"] == "none":
		return Vector2.ZERO
	if glyph["shape"] == "texture":
		var tex: Texture2D = glyph["texture"]
		var th := maxf(1.0, float(tex.get_height()))
		return Vector2(maxf(1.0, ceilf(hf * tex.get_width() / th)), hf)
	var text_w := 0.0
	if glyph["text"] != "" and font != null:
		text_w = font.get_string_size(glyph["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, text_size_for(glyph, h)).x
	match glyph["shape"]:
		"keycap", "button":
			return Vector2(ceilf(maxf(hf, text_w + hf * 0.5)), hf)
		"touch":
			# an on-screen stick is round and shows only its arrow
			if glyph["symbol"] == "stick":
				return Vector2(hf, hf)
			return Vector2(ceilf(maxf(hf, text_w + hf * 0.6)), hf)
		"trigger", "shoulder":
			return Vector2(ceilf(maxf(hf * 1.25, text_w + hf * 0.5)), hf)
		"mouse":
			return Vector2(ceilf(maxf(hf * 0.8, text_w + hf * 0.3)), hf)
		"stick":
			return Vector2(ceilf(maxf(hf, text_w + hf * 0.45)), hf)
	return Vector2(hf, hf)


## Draws `glyph` into `rect` on the CanvasItem `ci`, in `colors` (see colors_for).
static func draw_glyph(ci: CanvasItem, rect: Rect2, glyph: Dictionary, colors: Dictionary, font: Font) -> void:
	var h := rect.size.y
	var lw := maxf(1.5, h * 0.06)
	var fill: Color = colors["fill"]
	var ink: Color = colors["ink"]
	var line: Color = colors["outline"]
	var mid := rect.get_center()
	var fs := text_size_for(glyph, int(h))
	match glyph["shape"]:
		"texture":
			# your picture, as large as fits and centred, its proportions kept
			var tex: Texture2D = glyph["texture"]
			var tw := maxf(1.0, float(tex.get_width()))
			var th := maxf(1.0, float(tex.get_height()))
			var k := minf(rect.size.x / tw, rect.size.y / th)
			var fit := Vector2(tw, th) * k
			ci.draw_texture_rect(tex, Rect2(mid - fit * 0.5, fit), false)
		"keycap", "button":
			var sb := StyleBoxFlat.new()
			sb.bg_color = fill
			sb.border_color = line
			sb.set_border_width_all(int(ceilf(lw)))
			if glyph["shape"] == "keycap":
				sb.border_width_bottom = int(ceilf(lw * 2.5))  # the lip of the key
				sb.set_corner_radius_all(int(h * 0.18))
			else:
				sb.set_corner_radius_all(int(h * 0.5))
			sb.draw(ci.get_canvas_item(), rect)
			var lift := -lw * 0.75 if glyph["shape"] == "keycap" else 0.0
			_text(ci, font, glyph["text"], mid + Vector2(0, lift), fs, ink)
		"touch":
			if glyph["symbol"] == "stick":
				# the on-screen stick: a pad, a ring and an arrow the way it is pushed
				var r := h * 0.5 - lw * 0.5
				ci.draw_circle(mid, r, Color(fill, fill.a * 0.6))
				ci.draw_arc(mid, r, 0.0, TAU, 48, line, lw, true)
				ci.draw_circle(mid, r * 0.3, line)
				_arrow(ci, mid, glyph["dir"], r * 0.95, r * 0.24, ink)
				return
			# the on-screen button: a soft pill with a double ring and the action's name
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(fill, fill.a * 0.6)
			sb.border_color = line
			sb.set_border_width_all(int(ceilf(lw)))
			sb.set_corner_radius_all(int(h * 0.5))
			sb.draw(ci.get_canvas_item(), rect)
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.border_color = line
			ring.set_border_width_all(int(maxf(1.0, lw * 0.5)))
			ring.set_corner_radius_all(int(h * 0.5))
			ring.draw(ci.get_canvas_item(), rect.grow(-lw * 2.0))
			_text(ci, font, glyph["text"], mid, fs, ink)
		"trigger", "shoulder":
			var sb := StyleBoxFlat.new()
			sb.bg_color = fill
			sb.border_color = line
			sb.set_border_width_all(int(ceilf(lw)))
			if glyph["shape"] == "trigger":
				sb.corner_radius_top_left = int(h * 0.45)
				sb.corner_radius_top_right = int(h * 0.45)
				sb.corner_radius_bottom_left = int(h * 0.12)
				sb.corner_radius_bottom_right = int(h * 0.12)
			else:
				sb.corner_radius_top_left = int(h * 0.3)
				sb.corner_radius_top_right = int(h * 0.3)
				sb.corner_radius_bottom_left = int(h * 0.08)
				sb.corner_radius_bottom_right = int(h * 0.08)
				var thin := Rect2(rect.position + Vector2(0, h * 0.18), Vector2(rect.size.x, h * 0.64))
				sb.draw(ci.get_canvas_item(), thin)
				_text(ci, font, glyph["text"], mid, fs, ink)
				return
			sb.draw(ci.get_canvas_item(), rect)
			_text(ci, font, glyph["text"], mid + Vector2(0, h * 0.04), fs, ink)
		"face":
			var r := h * 0.5 - lw * 0.5
			ci.draw_circle(mid, r, fill)
			ci.draw_arc(mid, r, 0.0, TAU, 48, line, lw, true)
			if glyph["text"] != "":
				_text(ci, font, glyph["text"], mid, fs, ink)
			else:
				_symbol(ci, glyph["symbol"], mid, h * 0.2, ink, maxf(1.5, h * 0.08), glyph["dir"])
		"stick":
			var r := h * 0.5 - lw * 0.5
			ci.draw_circle(mid, r, fill)
			ci.draw_arc(mid, r, 0.0, TAU, 48, line, lw, true)
			ci.draw_arc(mid, r * 0.66, 0.0, TAU, 40, line, maxf(1.0, lw * 0.75), true)
			if glyph["symbol"] == "press":
				ci.draw_arc(mid, r * 0.5, 0.0, TAU, 32, line, maxf(1.0, lw * 0.6), true)
			if glyph["dir"] != "":
				_arrow(ci, mid, glyph["dir"], r * 0.95, r * 0.24, ink)
			_text(ci, font, glyph["text"], mid, fs, ink)
		"dpad":
			var arm := h * 0.32
			var half := h * 0.5 - lw * 0.5
			var pts := PackedVector2Array([
				Vector2(-arm * 0.5, -half), Vector2(arm * 0.5, -half), Vector2(arm * 0.5, -arm * 0.5),
				Vector2(half, -arm * 0.5), Vector2(half, arm * 0.5), Vector2(arm * 0.5, arm * 0.5),
				Vector2(arm * 0.5, half), Vector2(-arm * 0.5, half), Vector2(-arm * 0.5, arm * 0.5),
				Vector2(-half, arm * 0.5), Vector2(-half, -arm * 0.5), Vector2(-arm * 0.5, -arm * 0.5),
			])
			for i in pts.size():
				pts[i] += mid
			ci.draw_colored_polygon(pts, fill)
			var lit := {
				"up": Rect2(-arm * 0.5, -half, arm, half - arm * 0.5),
				"down": Rect2(-arm * 0.5, arm * 0.5, arm, half - arm * 0.5),
				"left": Rect2(-half, -arm * 0.5, half - arm * 0.5, arm),
				"right": Rect2(arm * 0.5, -arm * 0.5, half - arm * 0.5, arm),
			}
			if lit.has(glyph["dir"]):
				var r: Rect2 = lit[glyph["dir"]]
				ci.draw_rect(Rect2(r.position + mid, r.size), ink)
			pts.append(pts[0])
			ci.draw_polyline(pts, line, lw, true)
		"mouse":
			var w := minf(rect.size.x, h * 0.8)
			var body := Rect2(Vector2(mid.x - w * 0.5, rect.position.y), Vector2(w, h)).grow(-lw * 0.5)
			var sb := StyleBoxFlat.new()
			sb.bg_color = fill
			sb.border_color = line
			sb.set_border_width_all(int(ceilf(lw)))
			sb.set_corner_radius_all(int(w * 0.45))
			var split_y := body.position.y + body.size.y * 0.42
			var sym: String = glyph["symbol"]
			sb.draw(ci.get_canvas_item(), body)
			if sym == "left" or sym == "right":
				var inner := body.grow(-lw)
				var half_w := inner.size.x * 0.5
				var x0 := inner.position.x if sym == "left" else inner.position.x + half_w
				var q := StyleBoxFlat.new()
				q.bg_color = ink
				var rad := int(w * 0.4)
				if sym == "left":
					q.corner_radius_top_left = rad
				else:
					q.corner_radius_top_right = rad
				q.draw(ci.get_canvas_item(), Rect2(x0, inner.position.y, half_w, split_y - inner.position.y))
			ci.draw_line(Vector2(body.position.x, split_y), Vector2(body.end.x, split_y), line, lw * 0.75, true)
			if glyph["text"] == "":
				ci.draw_line(Vector2(mid.x, body.position.y), Vector2(mid.x, split_y), line, lw * 0.75, true)
			var slot := Rect2(mid.x - w * 0.09, body.position.y + h * 0.12, w * 0.18, h * 0.2)
			if sym == "middle" or sym == "wheel":
				ci.draw_rect(slot, ink)
			else:
				ci.draw_rect(slot, line, false, maxf(1.0, lw * 0.6))
			if sym == "wheel":
				_arrow(ci, Vector2(mid.x, body.position.y + body.size.y * 0.72), glyph["dir"], h * 0.16, h * 0.13, ink)
			elif glyph["text"] != "":
				_text(ci, font, glyph["text"], Vector2(mid.x, body.position.y + body.size.y * 0.7), fs, ink)


static func _text(ci: CanvasItem, font: Font, text: String, center: Vector2, fs: int, color: Color) -> void:
	if text == "" or font == null:
		return
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var asc := font.get_ascent(fs)
	var desc := font.get_descent(fs)
	var base := Vector2(center.x - w * 0.5, center.y + (asc - desc) * 0.5)
	ci.draw_string(font, base.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


## A solid triangle pointing `dir`, its tip `reach` from `center`.
static func _arrow(ci: CanvasItem, center: Vector2, dir: String, reach: float, half: float, color: Color) -> void:
	var d := {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}.get(dir, Vector2.ZERO) as Vector2
	if d == Vector2.ZERO:
		return
	var side := Vector2(-d.y, d.x)
	var tip := center + d * reach
	var back := center + d * (reach - half * 1.6)
	ci.draw_colored_polygon(PackedVector2Array([tip, back + side * half, back - side * half]), color)


## The PlayStation shapes, drawn in lines, and the generic pad's diamond of four
## buttons with the one at `dir` filled in.
static func _symbol(ci: CanvasItem, symbol: String, c: Vector2, r: float, color: Color, lw: float, dir: String = "") -> void:
	match symbol:
		"diamond":
			var spots := {"top": Vector2.UP, "bottom": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}
			for at: String in spots:
				var spot: Vector2 = c + (spots[at] as Vector2) * r * 1.25
				if at == dir:
					ci.draw_circle(spot, r * 0.55, color)
				else:
					ci.draw_arc(spot, r * 0.45, 0.0, TAU, 20, color, maxf(1.0, lw * 0.6), true)
		"cross":
			ci.draw_line(c + Vector2(-r, -r), c + Vector2(r, r), color, lw, true)
			ci.draw_line(c + Vector2(-r, r), c + Vector2(r, -r), color, lw, true)
		"circle":
			ci.draw_arc(c, r * 1.05, 0.0, TAU, 32, color, lw, true)
		"square":
			ci.draw_rect(Rect2(c - Vector2(r, r) * 0.9, Vector2(r, r) * 1.8), color, false, lw)
		"triangle":
			var t := PackedVector2Array([
				c + Vector2(0, -r * 1.1), c + Vector2(r * 1.05, r * 0.75), c + Vector2(-r * 1.05, r * 0.75), c + Vector2(0, -r * 1.1),
			])
			ci.draw_polyline(t, color, lw, true)
