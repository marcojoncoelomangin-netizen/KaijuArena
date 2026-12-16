class_name PsxScreenFx
extends CanvasLayer

const SHADER_PATH := "res://psx_screen.gdshader"

var rect: ColorRect
var mat: ShaderMaterial
var base_aberration := 0.75
var base_dither := 0.2

func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sh := load(SHADER_PATH) as Shader
	if sh == null:
		return
	mat = ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("pixel_scale", 1.5)
	mat.set_shader_parameter("color_levels", 64.0)
	mat.set_shader_parameter("dither_strength", base_dither)
	mat.set_shader_parameter("scanline_strength", 0.06)
	mat.set_shader_parameter("aberration_px", base_aberration)
	mat.set_shader_parameter("vignette_strength", 0.22)

	rect = ColorRect.new()
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rect)

func update_intensity(trauma: float, overload_instability: float, is_hit_stop: bool) -> void:
	if mat == null:
		return
	var punch := (0.6 if is_hit_stop else 0.0) + trauma * trauma * 2.2 + (overload_instability / 100.0) * 1.8
	mat.set_shader_parameter("aberration_px", base_aberration + punch)
	mat.set_shader_parameter("dither_strength", clampf(base_dither + trauma * 0.18 + (overload_instability / 100.0) * 0.15, 0.0, 0.65))
