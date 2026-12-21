extends RefCounted
## The demo's own look, light and dark: its ground, its grid, its cards, the
## picker bar and the input readouts. The colours are Revenantworks' brand roles
## (brand wheel 9), each text role 4.5:1 or more on the ground, the card and the
## raised step. It themes the demo only: the Controls screen, the Settings menu
## and Map my buttons keep the addon's own menu styles.

## The access looks, each named in the picker for the players it serves, with
## the house's special-use colours:
## CONTRAST, for low vision: light on near-black, no pure white (it blurs for
##   astigmatism), every text role 12:1 or more (WCAG 1.4.6 asks 7:1) and APCA
##   Lc 75 or more; it also turns on the addon's High contrast.
## COLOUR_SAFE, for colour blindness: the primary, ok, warn and error stay 14 or
##   more CIEDE2000 apart under normal, protan, deutan and tritan sight (Machado
##   2009), each 4.5:1 or more; the words carry the meaning too (WCAG 1.4.1).
## LOW_STIMULUS, for sensory sensitivity: an off-white ground, not a near-white
##   glare (luminance 0.64 to 0.73), dark-not-black text at APCA Lc 75 to 90,
##   soft colour; it also turns on Reduced motion (WCAG 2.3.3).
## GREYSCALE, for players with no colour vision and for grey screens: no hue;
##   each state its own step of lightness, every text role 4.5:1 or more.
## Light or dark: Auto follows the system.
enum Mode { AUTO, DARK, LIGHT }
## The theme: the house's own, or an access theme, each in light and dark (the
## other version of each is its design's other mode, held to the same floor).
enum Scheme { STANDARD, CONTRAST, COLOUR_SAFE, LOW_STIMULUS, GREYSCALE }

## The role colours. "ground" is the page, "card" a panel on it, "raised" a
## control on a card, "border" a quiet line, "outline" a control's edge.
const DARK := {
	"ground": Color("#011B20"), "card": Color("#072329"), "raised": Color("#102B31"),
	"high": Color("#183339"), "border": Color("#354D52"), "outline": Color("#637376"),
	"text": Color("#EDEDED"), "muted": Color("#A8BBBE"), "mark": Color("#00E5FF"),
	"primary": Color("#00E5FF"), "on_primary": Color("#162427"),
	"container": Color("#053D44"), "on_container": Color("#A0C4CB"),
	"secondary": Color("#FA96E4"), "accent": Color("#FFC4A1"), "focus": Color("#00E5FF"),
	"ok": Color("#86BAFC"), "warn": Color("#FCA258"), "error": Color("#FC99C1"),
}
const LIGHT := {
	"ground": Color("#DFF7FB"), "card": Color("#F4FCFE"), "raised": Color("#FBFEFF"),
	"high": Color("#FEFFFF"), "border": Color("#B7CED2"), "outline": Color("#7F8F92"),
	"text": Color("#0E2A2F"), "muted": Color("#3D5459"), "mark": Color("#006A77"),
	"primary": Color("#006A77"), "on_primary": Color("#E5F8FB"),
	"container": Color("#BDE7EE"), "on_container": Color("#3A5C61"),
	"secondary": Color("#A04A8F"), "accent": Color("#683208"), "focus": Color("#006A77"),
	"ok": Color("#0060BB"), "warn": Color("#944E00"), "error": Color("#BB006F"),
}
const CONTRAST := {
	"ground": Color("#000000"), "card": Color("#050606"), "raised": Color("#0B0B0C"),
	"high": Color("#111212"), "border": Color("#7B7D7F"), "outline": Color("#7B7D7F"),
	"text": Color("#EEECEB"), "muted": Color("#CBCCCF"), "mark": Color("#FEBF8A"),
	"primary": Color("#DEDEDE"), "on_primary": Color("#0F0F0F"), "container": Color("#111212"),
	"on_container": Color("#EEECEB"), "secondary": Color("#AAD2DE"), "accent": Color("#FEBF8A"),
	"focus": Color("#DEDEDE"), "ok": Color("#AFD6A7"), "warn": Color("#FEBF8A"),
	"error": Color("#FFBAC1"),
}
const CONTRAST_LIGHT := {
	"ground": Color("#FCFCFA"), "card": Color("#FEFEFD"), "raised": Color("#F4F3F2"),
	"high": Color("#ECEBEA"), "border": Color("#6C6A69"), "outline": Color("#6C6A69"),
	"text": Color("#151618"), "muted": Color("#4C4E50"), "mark": Color("#774002"),
	"primary": Color("#262626"), "on_primary": Color("#ECEBEA"), "container": Color("#ECEBEA"),
	"on_container": Color("#151618"), "secondary": Color("#2F535D"), "accent": Color("#774002"),
	"focus": Color("#262626"), "ok": Color("#35552D"), "warn": Color("#774002"),
	"error": Color("#7E3742"),
}
const COLOUR_SAFE := {
	"ground": Color("#FDF2E4"), "card": Color("#FFFAF5"), "raised": Color("#FFFDFB"),
	"high": Color("#E7DED2"), "border": Color("#DAD3CA"), "outline": Color("#958B80"),
	"text": Color("#231E19"), "muted": Color("#6A6257"), "mark": Color("#6E5137"),
	"primary": Color("#094A72"), "on_primary": Color("#FCF2E5"), "container": Color("#F1DABE"),
	"on_container": Color("#63523D"), "secondary": Color("#A95945"), "accent": Color("#69630E"),
	"focus": Color("#094A72"), "ok": Color("#137B5E"), "warn": Color("#A0600B"),
	"error": Color("#72111B"),
}
const COLOUR_SAFE_DARK := {
	"ground": Color("#261908"), "card": Color("#302311"), "raised": Color("#3A2C1B"),
	"high": Color("#3A342C"), "border": Color("#464038"), "outline": Color("#7E766A"),
	"text": Color("#EDE7DF"), "muted": Color("#C2B8AC"), "mark": Color("#CEAD91"),
	"primary": Color("#C7E5FD"), "on_primary": Color("#282017"), "container": Color("#463112"),
	"on_container": Color("#CDBAA1"), "secondary": Color("#FBA38D"), "accent": Color("#FEF89F"),
	"focus": Color("#C7E5FD"), "ok": Color("#4AA494"), "warn": Color("#D78C00"),
	"error": Color("#FDC9C6"),
}
const LOW_STIMULUS := {
	"ground": Color("#CBD4C7"), "card": Color("#D7DAD5"), "raised": Color("#DDDFDC"),
	"high": Color("#CAD8C3"), "border": Color("#B3BAAF"), "outline": Color("#70776C"),
	"text": Color("#252923"), "muted": Color("#4E554A"), "mark": Color("#3A5935"),
	"primary": Color("#3A5935"), "on_primary": Color("#DDDFDC"), "container": Color("#C2D0BB"),
	"on_container": Color("#4C5646"), "secondary": Color("#594C70"), "accent": Color("#5F512A"),
	"focus": Color("#3A5935"), "ok": Color("#305481"), "warn": Color("#76471F"),
	"error": Color("#7A4057"),
}
const LOW_STIMULUS_DARK := {
	"ground": Color("#182113"), "card": Color("#212A1C"), "raised": Color("#293225"),
	"high": Color("#2E3B26"), "border": Color("#3D433A"), "outline": Color("#7B8377"),
	"text": Color("#D0D5CD"), "muted": Color("#B4BDB0"), "mark": Color("#A3C69D"),
	"primary": Color("#A3C69D"), "on_primary": Color("#12180F"), "container": Color("#2E3B26"),
	"on_container": Color("#B5C2AE"), "secondary": Color("#C2B4DE"), "accent": Color("#C9B98E"),
	"focus": Color("#A3C69D"), "ok": Color("#9ABDEA"), "warn": Color("#E1B08C"),
	"error": Color("#E6AAC0"),
}
const GREYSCALE := {
	"ground": Color("#F3F3F3"), "card": Color("#FAFAFA"), "raised": Color("#FDFDFD"),
	"high": Color("#DEDEDE"), "border": Color("#D4D4D4"), "outline": Color("#8C8C8C"),
	"text": Color("#121212"), "muted": Color("#6E6E6E"), "mark": Color("#0B0B0B"),
	"primary": Color("#0B0B0B"), "on_primary": Color("#F3F3F3"), "container": Color("#DEDEDE"),
	"on_container": Color("#555555"), "secondary": Color("#5C5C5C"), "accent": Color("#393939"),
	"focus": Color("#0B0B0B"), "ok": Color("#6C6C6C"), "warn": Color("#484848"),
	"error": Color("#292929"),
}
const GREYSCALE_DARK := {
	"ground": Color("#161616"), "card": Color("#1E1E1E"), "raised": Color("#262626"),
	"high": Color("#353535"), "border": Color("#373737"), "outline": Color("#6F6F6F"),
	"text": Color("#E8E8E8"), "muted": Color("#B8B8B8"), "mark": Color("#EEEEEE"),
	"primary": Color("#EEEEEE"), "on_primary": Color("#222222"), "container": Color("#353535"),
	"on_container": Color("#BDBDBD"), "secondary": Color("#C1C1C1"), "accent": Color("#D3D3D3"),
	"focus": Color("#EEEEEE"), "ok": Color("#8F8F8F"), "warn": Color("#ABABAB"),
	"error": Color("#CACACA"),
}
## One spacing scale for the demo's own panels, in pixels.
const SPACE := [4, 8, 12, 16, 24]
const RADIUS := 8
const FONT_SIZE := 16
const SMALL_FONT_SIZE := 13


## Whether `mode` comes out dark: Auto follows the system's choice, and a system
## that has none (a headless run, a browser that does not say) gets the dark look,
## the house's own.
static func is_dark(mode: Mode) -> bool:
	match mode:
		Mode.DARK:
			return true
		Mode.LIGHT:
			return false
	if DisplayServer.is_dark_mode_supported():
		return DisplayServer.is_dark_mode()
	return true


static func palette(dark: bool) -> Dictionary:
	return DARK if dark else LIGHT


## The palette of `scheme` in its dark or light version.
static func palette_for(scheme: Scheme, dark: bool) -> Dictionary:
	match scheme:
		Scheme.CONTRAST:
			return CONTRAST if dark else CONTRAST_LIGHT
		Scheme.COLOUR_SAFE:
			return COLOUR_SAFE_DARK if dark else COLOUR_SAFE
		Scheme.LOW_STIMULUS:
			return LOW_STIMULUS_DARK if dark else LOW_STIMULUS
		Scheme.GREYSCALE:
			return GREYSCALE_DARK if dark else GREYSCALE
	return palette(dark)


static func _box(bg: Color, edge: Color, width: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(RADIUS)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


## The theme of the demo's own panels in the dark or the light look.
static func theme(dark: bool) -> Theme:
	return theme_of(palette(dark))


## The theme of the demo's own panels in palette `p`.
static func theme_of(p: Dictionary) -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	t.set_stylebox("panel", "PanelContainer", _box(p.card, p.border, 1, SPACE[3], SPACE[2]))
	for type in ["Label", "RichTextLabel"]:
		t.set_color("font_color", type, p.text)
	t.set_color("default_color", "RichTextLabel", p.text)
	t.set_color("font_outline_color", "Label", Color(p.ground, 0.0))
	# A muted line: the device in use, the network line, a readout's caption.
	t.set_type_variation("MutedLabel", "Label")
	t.set_color("font_color", "MutedLabel", p.muted)
	t.set_font_size("font_size", "MutedLabel", SMALL_FONT_SIZE)
	t.set_type_variation("CaptionLabel", "Label")
	t.set_color("font_color", "CaptionLabel", p.muted)
	t.set_font_size("font_size", "CaptionLabel", SMALL_FONT_SIZE)
	t.set_constant("modulate_arrow", "OptionButton", 1)  # the arrow in the colour of the words
	for type in ["Button", "OptionButton", "CheckBox"]:
		t.set_stylebox("normal", type, _box(p.raised, p.outline, 1, SPACE[2], SPACE[0]))
		t.set_stylebox("hover", type, _box(p.high, p.primary, 1, SPACE[2], SPACE[0]))
		t.set_stylebox("pressed", type, _box(p.container, p.primary, 1, SPACE[2], SPACE[0]))
		t.set_stylebox("hover_pressed", type, _box(p.container, p.primary, 1, SPACE[2], SPACE[0]))
		t.set_stylebox("disabled", type, _box(p.card, p.border, 1, SPACE[2], SPACE[0]))
		var focus := _box(Color(0, 0, 0, 0), p.focus, 2, SPACE[2], SPACE[0])
		focus.draw_center = false
		t.set_stylebox("focus", type, focus)
		t.set_color("font_color", type, p.text)
		t.set_color("font_hover_color", type, p.text)
		t.set_color("font_focus_color", type, p.text)
		t.set_color("font_pressed_color", type, p.on_container)
		t.set_color("font_hover_pressed_color", type, p.on_container)
		t.set_color("font_disabled_color", type, p.muted)
		t.set_color("icon_normal_color", type, p.text)
		t.set_color("icon_hover_color", type, p.text)
		t.set_color("icon_pressed_color", type, p.on_container)
	# A check box draws no box of its own around its words.
	var flat := StyleBoxEmpty.new()
	flat.content_margin_left = SPACE[0]
	flat.content_margin_right = SPACE[1]
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		t.set_stylebox(state, "CheckBox", flat)
	# The check box's own box, drawn in the role colours so it shows on both grounds.
	t.set_icon("unchecked", "CheckBox", _check_icon(p, false))
	t.set_icon("checked", "CheckBox", _check_icon(p, true))
	t.set_icon("unchecked_disabled", "CheckBox", _check_icon(p, false))
	t.set_icon("checked_disabled", "CheckBox", _check_icon(p, true))
	# The picker's drop-down list.
	t.set_stylebox("panel", "PopupMenu", _box(p.raised, p.outline, 1, SPACE[0], SPACE[0]))
	t.set_stylebox("hover", "PopupMenu", _box(p.container, p.container, 0, SPACE[1], SPACE[0]))
	t.set_color("font_color", "PopupMenu", p.text)
	t.set_color("font_hover_color", "PopupMenu", p.on_container)
	t.set_color("font_disabled_color", "PopupMenu", p.muted)
	return t


## A 16-pixel check box: an outlined box, filled with the primary colour and a
## tick when `checked`.
static func _check_icon(p: Dictionary, checked: bool) -> Texture2D:
	var n := 16
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var edge: Color = p.primary if checked else p.outline
	var fill: Color = p.primary if checked else p.raised
	for y in n:
		for x in n:
			var rim := x <= 1 or y <= 1 or x >= n - 2 or y >= n - 2
			var corner := (x == 0 or x == n - 1) and (y == 0 or y == n - 1)
			if not corner:
				img.set_pixel(x, y, edge if rim else fill)
	if checked:
		# The tick: down from (4, 8) to (7, 11), then up to (12, 5), two pixels thick.
		for i in 4:
			for t in 2:
				img.set_pixel(4 + i, 8 + i - t, p.on_primary)
		for i in 6:
			for t in 2:
				img.set_pixel(7 + i, 11 - i - t, p.on_primary)
	return ImageTexture.create_from_image(img)


## The WCAG contrast ratio of two colours, on linear light.
static func contrast(a: Color, b: Color) -> float:
	var la := a.srgb_to_linear().get_luminance() + 0.05
	var lb := b.srgb_to_linear().get_luminance() + 0.05
	return maxf(la, lb) / minf(la, lb)
