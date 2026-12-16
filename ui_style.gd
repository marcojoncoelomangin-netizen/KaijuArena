class_name UiStyle
extends RefCounted

const PANEL := Color(0.035, 0.07, 0.11, 0.96)
const PANEL_DEEP := Color(0.018, 0.04, 0.07, 0.98)
const BORDER := Color(0.18, 0.48, 0.58, 0.95)
const BORDER_DIM := Color(0.12, 0.28, 0.34, 0.9)
const ACCENT := Color(0.55, 0.88, 0.95)
const MUTED := Color(0.62, 0.73, 0.77)
const SIZE_TITLE := 22
const SIZE_SMALL := 13
const SIZE_BODY := 15

static func screen_root(parent: Node) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(root)
	return root

static func backdrop(root: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.005, 0.018, 0.03, 0.92)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	root.move_child(bg, 0)

static func panel(fill: Color, edge: Color, radius: float = 6.0) -> PanelContainer:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(int(radius))
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	var panel_node := PanelContainer.new()
	panel_node.add_theme_stylebox_override("panel", box)
	return panel_node

static func label(text: String, font_size: int, color: Color) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	return result

static func heading(text: String, font_size: int) -> Label:
	var result := label(text, font_size, ACCENT)
	result.text = text.to_upper()
	return result

static func para(text: String, font_size: int, color: Color) -> Label:
	var result := label(text, font_size, color)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return result
