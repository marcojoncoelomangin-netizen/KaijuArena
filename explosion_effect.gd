class_name ExplosionEffect
extends RefCounted

const FLASH_TIME := 0.08
const FLASH_SCALE := 0.65
const ORANGE_TIME := 0.65
const ORANGE_SCALE := 1.2
const ORANGE_COLOR := Color(1.0, 0.45, 0.08, 0.92)
const CORE_COLOR := Color(1.0, 0.88, 0.35, 0.95)
const FLASH_COLOR := Color(1.0, 0.98, 0.92, 1.0)

static func spawn(parent: Node, pos: Vector3, radius: float, explosive := false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var r: float = maxf(radius, 1.5)
	var big: float = 1.45 if explosive else 1.0

	_blast(parent, pos, r * FLASH_SCALE * big, FLASH_TIME, FLASH_COLOR, 10, 6)
	_blast_delayed(parent, pos, r * 0.55 * big, ORANGE_TIME * 0.65, CORE_COLOR, 0.02, 10, 6)
	_blast_delayed(parent, pos, r * ORANGE_SCALE * big, ORANGE_TIME, ORANGE_COLOR, 0.04, 12, 7)
	_shock_ring(parent, pos, r * 1.55 * big, ORANGE_TIME * 0.6, Color(1.0, 0.72, 0.2, 0.85))
	_shards(parent, pos, r * big, 7 if explosive else 4, Color(1.0, 0.58, 0.15, 1.0))

	if parent is Node3D:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.52, 0.18)
		light.light_energy = 10.0 * big
		light.omni_range = maxf(r * 5.0, 14.0)
		(parent as Node3D).add_child(light)
		light.global_position = pos
		var ltw := light.create_tween()
		ltw.tween_property(light, "light_energy", 0.0, ORANGE_TIME * 0.55).set_delay(FLASH_TIME * 0.5)
		ltw.tween_callback(light.queue_free)

	if BattleMaps.is_water(pos):
		var fx := parent.get_node_or_null("/root/Fx")
		if fx != null and fx.has_method("splash"):
			fx.splash(pos, 1.25 * big)

static func _blast(parent: Node, pos: Vector3, radius: float, time: float, color: Color,
		radial_segs := 10, rings := 6) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = radial_segs
	sm.rings = rings
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	mi.material_override = m
	parent.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * 0.45
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, time) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)

static func _blast_delayed(parent: Node, pos: Vector3, radius: float, time: float, color: Color,
		delay: float, radial_segs := 12, rings := 7) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = radial_segs
	sm.rings = rings
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	mi.material_override = m
	parent.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * 0.2
	mi.visible = false
	var tw := mi.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func(): mi.visible = true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, time) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)

static func _shock_ring(parent: Node, pos: Vector3, radius: float, time: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.25
	cm.radial_segments = 16
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	mi.material_override = m
	parent.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(0.4, 1.0, 0.4)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 1.0, radius), time) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, time)
	tw.chain().tween_callback(mi.queue_free)

static func _shards(parent: Node, pos: Vector3, scale_ref: float, count: int, color: Color) -> void:
	for i in count:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.32, 0.32, 1.4) * clampf(scale_ref * 0.14, 0.5, 2.2)
		mi.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = color
		mi.material_override = mat
		parent.add_child(mi)
		mi.global_position = pos
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.25, 1.15), randf_range(-1.0, 1.0)).normalized()
		mi.look_at(pos + dir, Vector3.UP)
		var dest := pos + dir * randf_range(scale_ref * 0.9, scale_ref * 2.1)
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "global_position", dest, 0.35) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "scale", Vector3(0.1, 0.1, 0.1), 0.35)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)
		tw.chain().tween_callback(mi.queue_free)
