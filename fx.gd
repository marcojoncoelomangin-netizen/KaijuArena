extends Node

const WATER_LEVEL := 5.0
var splash_scene: PackedScene = preload("res://splash.tscn")
var dust_mat: StandardMaterial3D

# intensity: 0.1 (tiny) to 1.0 (big). On dry land (rural fields, quays) it kicks up dust instead.
func splash(pos: Vector3, intensity := 1.0) -> void:
	if get_tree().get_nodes_in_group("splash").size() > 12:
		return
	var s: GPUParticles3D = splash_scene.instantiate()
	s.amount_ratio = clampf(intensity, 0.1, 1.0)
	var y := WATER_LEVEL
	if not BattleMaps.is_water(pos):
		y = BattleMaps.ground_y(pos)
		if dust_mat == null:
			dust_mat = StandardMaterial3D.new()
			dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dust_mat.albedo_color = Color(0.55, 0.48, 0.36)
		s.material_override = dust_mat
	get_tree().current_scene.add_child(s)
	s.global_position = Vector3(pos.x, y, pos.z)

# Brief freeze on impact. Uses real time, so the freeze itself isn't slowed down.
func hit_stop(duration := 0.06, slow := 0.05) -> void:
	if Engine.time_scale < 1.0:
		return                      # already in slow-mo (e.g. death sequence)
	Engine.time_scale = slow
	await get_tree().create_timer(duration, true, false, true).timeout
	if is_equal_approx(Engine.time_scale, slow):   # don't undo someone else's slow-mo
		Engine.time_scale = 1.0
