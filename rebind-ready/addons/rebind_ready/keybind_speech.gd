class_name KeybindSpeech
extends Label
## What the Controls screen and the settings menu say to a screen reader.
##
## KeybindControls and KeybindSettingsMenu each make one; you do not need to.
## It is a hidden one-pixel Label. On Godot 4.5 and later it is an AccessKit
## live region: a screen reader (NVDA, JAWS, Narrator, VoiceOver, Orca) reads
## out each line put in it. Where the engine has no accessibility nodes, or no
## screen reader is running, it speaks through the system voice instead
## (DisplayServer.tts_speak), when your project turned on
## Audio > General > Text to Speech.
##
## It speaks only while KeybindSettings.screen_reader() is on. That setting is
## on by itself when the system says a screen reader runs, and the player can
## turn it on or off on the Accessibility tab. Each text it is given is
## already in the game's language: the screens pass it through tr().
##
## Every call that is new in Godot 4.5 is looked up by name first, so the same
## file runs on 4.5, 4.6 and 4.7.

## Keeps the last this many lines in `said`, for tests and for a log of your own.
const KEEP := 50

## "accesskit", "tts" or "" for the best one now (route_now()). Tests set it.
var route := ""
## What was said, oldest first: { text, route, assertive }.
var said: Array[Dictionary] = []


func _init() -> void:
	name = "Speech"
	top_level = true
	clip_text = true
	custom_minimum_size = Vector2.ZERO
	size = Vector2.ONE
	self_modulate = Color(1, 1, 1, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


## Says `text` now. `assertive` interrupts what the reader is saying (capture
## start, a conflict, a question); otherwise it waits its turn.
func announce(text: String, assertive := false) -> void:
	text = text.strip_edges()
	if text == "" or not KeybindSettings.screen_reader():
		return
	var way := route if route != "" else route_now()
	said.append({"text": text, "route": way, "assertive": assertive})
	if said.size() > KEEP:
		said.pop_front()
	match way:
		"accesskit":
			if "accessibility_live" in self:
				set("accessibility_live", 2 if assertive else 1)
			# The same words twice still count as a change for the reader.
			self.text = text + " " if self.text == text else text
		"tts":
			self.text = text
			if can_speak():
				DisplayServer.tts_speak(text, _voice(), 50, 1.0, 1.0, 0, assertive)


## The way the next line goes out: AccessKit while a screen reader runs, else
## the system voice where it can speak, else AccessKit where the engine has it,
## else "none".
func route_now() -> String:
	var live := "accessibility_live" in self
	if live and reader_state() == 1:
		return "accesskit"
	if can_speak():
		return "tts"
	return "accesskit" if live else "none"


## 1 when the system says a screen reader runs, 0 when it says none does, and
## -1 when it cannot tell (headless, or an engine without AccessKit).
static func reader_state() -> int:
	if DisplayServer.has_method("accessibility_screen_reader_active"):
		return int(DisplayServer.call("accessibility_screen_reader_active"))
	return -1


## True when the system voice can speak: the project setting is on, the
## display server has text to speech and at least one voice is installed.
static func can_speak() -> bool:
	if not bool(ProjectSettings.get_setting("audio/general/text_to_speech", false)):
		return false
	if not ClassDB.class_has_integer_constant("DisplayServer", "FEATURE_TEXT_TO_SPEECH"):
		return false
	var feature := ClassDB.class_get_integer_constant("DisplayServer", "FEATURE_TEXT_TO_SPEECH")
	return DisplayServer.has_feature(feature) and not DisplayServer.tts_get_voices().is_empty()


## Gives `c` a name and a description for the screen reader, where the engine
## has them. Use it on controls of your own that show a picture, not words.
static func name_it(c: Control, words: String, description := "") -> void:
	if c == null or not "accessibility_name" in c:
		return
	c.set("accessibility_name", words)
	if "accessibility_description" in c:
		c.set("accessibility_description", description)


func _voice() -> String:
	var lang := TranslationServer.get_locale().left(2)
	var voices := DisplayServer.tts_get_voices_for_language(lang)
	if voices.is_empty():
		voices = DisplayServer.tts_get_voices_for_language("en")
	if not voices.is_empty():
		return voices[0]
	var all := DisplayServer.tts_get_voices()
	return String(all[0].get("id", "")) if not all.is_empty() else ""
