@tool
class_name KeybindRichText
extends RichTextLabel
## A RichTextLabel that shows the player's keys inside a sentence. Write
## `Press [action=jump] to jump.` in source_text: the tag becomes the key or
## button bound to the action on the device in use, and the text follows a
## rebind, a device change and a picture you give with KeybindPrompt.set_texture.

# i18n: begin
const NOT_BOUND := "Not bound"
# i18n: end

const _TAG := "\\[action=([A-Za-z0-9_.]+)\\]"

## The text with `[action=name]` tags. Other BBCode stays as written.
@export_multiline var source_text: String = "":
	set(value):
		source_text = value
		refresh()

static var _tag: RegEx = null


func _init() -> void:
	bbcode_enabled = true
	fit_content = true


func _enter_tree() -> void:
	var hub := KeybindDevices.events()
	if not hub.changed.is_connected(_on_device_changed):
		hub.changed.connect(_on_device_changed)
	refresh()


func _exit_tree() -> void:
	var hub := KeybindDevices.events()
	if hub.changed.is_connected(_on_device_changed):
		hub.changed.disconnect(_on_device_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_TRANSLATION_CHANGED:
		refresh()


func _on_device_changed(_kind: KeybindDevices.Kind, _family: KeybindActions.PadStyle) -> void:
	refresh()


## Writes the text again from source_text: call it after you change bindings
## without the Controls screen (it calls refresh_all itself).
func refresh() -> void:
	text = expand(tr(source_text), get_theme_font_size("normal_font_size"))


## Refreshes every KeybindRichText in the tree.
static func refresh_all() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	for label in tree.root.find_children("*", "KeybindRichText", true, false):
		(label as KeybindRichText).refresh()


## `text` with each `[action=name]` tag replaced: a picture you gave for the
## key (an `[img]` tag, `height` pixels tall when height > 0), else the key's
## name in bold, else "Not bound". A tag for an action the game lacks stays.
static func expand(text: String, height: int = 0) -> String:
	if _tag == null:
		_tag = RegEx.create_from_string(_TAG)
	var out := ""
	var from := 0
	for m in _tag.search_all(text):
		out += text.substr(from, m.get_start() - from)
		out += _shown(m.get_string(1), m.get_string(), height)
		from = m.get_end()
	return out + text.substr(from)


static func _shown(action: String, tag: String, height: int) -> String:
	if not InputMap.has_action(action):
		return tag
	var token := KeybindPrompt.token_for_action(action)
	if token == "":
		return "[b]%s[/b]" % KeybindActions.translated(NOT_BOUND)
	var picture := KeybindPrompt.texture_for(token, KeybindDevices.shown_family())
	if picture != null and picture.resource_path != "":
		if height > 0:
			return "[img height=%d]%s[/img]" % [height, picture.resource_path]
		return "[img]%s[/img]" % picture.resource_path
	return "[b]%s[/b]" % KeybindPrompt.glyph_for(token, KeybindDevices.shown_family())["text"]
