class_name UiStyle
extends RefCounted

# Shared look for every non-combat menu (matches the battle recap).
# Apply with `control.theme = UiStyle.theme()` on a screen's root Control; it is deliberately
# not set window-wide so the in-fight HUD keeps its own styling.

const BG := Color(0.02, 0.04, 0.07)
const PANEL := Color(0.05, 0.09, 0.14)
const PANEL_DEEP := Color(0.035, 0.06, 0.095)
const BORDER := Color(0.25, 0.45, 0.6)
const BORDER_DIM := Color(0.16, 0.26, 0.35)
const TEXT := Color(0.88, 0.92, 0.96)
const MUTED := Color(0.62, 0.72, 0.82)
const DIM := Color(0.45, 0.52, 0.6)
const ACCENT := Color(0.45, 0.85, 1.0)
const HEADING := Color(0.55, 0.75, 0.92)
const GOLD := Color(1.0, 0.85, 0.4)
const GOOD := Color(0.5, 1.0, 0.7)
const BAD := Color(1.0, 0.45, 0.35)

const SIZE_BODY := 11
const SIZE_SMALL := 9
const SIZE_HEADING := 12
const SIZE_TITLE := 16
const SIZE_HERO := 28

static var _theme: Theme

static func box(bg: Color, border: Color, width := 1, pad := 4.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.content_margin_left = pad + 2.0
	sb.content_margin_right = pad + 2.0
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb

static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = SIZE_BODY

	t.set_color("font_color", "Label", TEXT)

	# Buttons: dark slate with a thin border that lights up on hover/focus
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, box(Color(0.07, 0.12, 0.18), BORDER_DIM, 1, 3.0))
		t.set_stylebox("hover", type, box(Color(0.1, 0.18, 0.26), ACCENT, 1, 3.0))
		t.set_stylebox("pressed", type, box(Color(0.12, 0.24, 0.33), ACCENT, 1, 3.0))
		t.set_stylebox("focus", type, box(Color(0, 0, 0, 0), ACCENT, 1, 3.0))
		t.set_stylebox("disabled", type, box(Color(0.04, 0.06, 0.09), Color(0.12, 0.16, 0.2), 1, 3.0))
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, Color.WHITE)
		t.set_color("font_focus_color", type, Color.WHITE)
		t.set_color("font_disabled_color", type, DIM)
	t.set_stylebox("panel", "PopupMenu", box(PANEL, BORDER, 1, 3.0))
	t.set_stylebox("hover", "PopupMenu", box(Color(0.12, 0.22, 0.3), ACCENT, 0, 2.0))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_font_size("font_size", "PopupMenu", SIZE_BODY)

	t.set_stylebox("panel", "PanelContainer", box(PANEL, BORDER, 1, 5.0))
	t.set_stylebox("panel", "Panel", box(PANEL, BORDER, 1, 5.0))
	t.set_stylebox("panel", "TooltipPanel", box(PANEL_DEEP, ACCENT, 1, 4.0))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", SIZE_SMALL + 1)

	t.set_color("default_color", "RichTextLabel", TEXT)
	for k in ["normal_font_size", "bold_font_size", "italics_font_size", "mono_font_size"]:
		t.set_font_size(k, "RichTextLabel", SIZE_BODY)

	t.set_stylebox("background", "ProgressBar", box(PANEL_DEEP, BORDER_DIM, 1, 0.0))
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	t.set_stylebox("fill", "ProgressBar", fill)

	# Slim scrollbars so they don't eat the narrow columns
	for type in ["VScrollBar", "HScrollBar"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0.04, 0.07, 0.1)
		track.content_margin_left = 2
		track.content_margin_right = 2
		var grab := StyleBoxFlat.new()
		grab.bg_color = BORDER_DIM
		grab.set_corner_radius_all(2)
		var grab_hi := grab.duplicate() as StyleBoxFlat
		grab_hi.bg_color = BORDER
		t.set_stylebox("scroll", type, track)
		t.set_stylebox("grabber", type, grab)
		t.set_stylebox("grabber_highlight", type, grab_hi)
		t.set_stylebox("grabber_pressed", type, grab_hi)
	_theme = t
	return t

# ---------- Building blocks ----------
static func label(text: String, size := SIZE_BODY, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func para(text: String, size := SIZE_BODY, color := TEXT) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func heading(text: String, size := SIZE_HEADING, color := HEADING) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	var l := para(text, size, color)
	v.add_child(l)
	var rule := ColorRect.new()
	rule.color = BORDER_DIM
	rule.custom_minimum_size = Vector2(0, 1)
	v.add_child(rule)
	return v

static func panel(bg := PANEL, border := BORDER, pad := 5.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, 1, pad))
	return p

static func backdrop(parent: Node, alpha := 1.0) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Color(BG, alpha)
	parent.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return bg

# A full-screen root Control carrying the shared theme
static func screen_root(parent: Node) -> Control:
	var root := Control.new()
	root.theme = theme()
	parent.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return root

# Centered title card with a column of buttons. options = [["Button text", callable], ...]
static func build_menu(parent: Node, title: String, subtitle: String, options: Array, dim := 0.65) -> Control:
	var root := screen_root(parent)
	backdrop(root, dim)

	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := panel(Color(PANEL, 0.96), BORDER, 14.0)
	card.custom_minimum_size = Vector2(260, 0)
	center.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)

	var t := label(title, SIZE_HERO if title.length() <= 14 else 22, ACCENT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	if subtitle != "":
		var s := para(subtitle, SIZE_BODY, MUTED)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.custom_minimum_size = Vector2(300, 0)
		box.add_child(s)
	var rule := ColorRect.new()
	rule.color = BORDER_DIM
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	for opt in options:
		var b := Button.new()
		b.text = opt[0]
		b.custom_minimum_size = Vector2(200, 26)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", SIZE_HEADING)
		b.pressed.connect(opt[1])
		box.add_child(b)
	return root
